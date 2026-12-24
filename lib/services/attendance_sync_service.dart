import 'package:monteage_employee/utils/constants/color_constants.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/pending_attendance_model.dart';

/// One line in the offline attendance log shown in the app drawer.
class SyncLogEntry {
  final DateTime at;
  final String level; // 'info', 'success' or 'error'
  final String message;

  const SyncLogEntry({
    required this.at,
    required this.level,
    required this.message,
  });

  factory SyncLogEntry.fromJson(Map<String, dynamic> json) => SyncLogEntry(
    at: DateTime.tryParse((json['at'] ?? '').toString()) ?? DateTime.now(),
    level: (json['level'] ?? 'info').toString(),
    message: (json['message'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'level': level,
    'message': message,
  };
}

class AttendanceSyncService {
  static const String boxName = 'pending_attendance';
  static const String _logKey = 'attendance_sync_logs';
  static const int _maxLogs = 200;

  static const String checkInUrl =
      'https://att.monteage.co.in/api/attendance/mark/';
  static const String checkOutUrl =
      'https://att.monteage.co.in/api/attendance/checkout/';

  /// Records waiting to be uploaded, kept in step with the Hive box.
  static final RxInt pending = 0.obs;
  static final RxBool isSyncing = false.obs;

  /// Newest first.
  static final RxList<SyncLogEntry> logs = <SyncLogEntry>[].obs;

  // ── Initialize Hive ───────────────────────────────────────────────────
  static Future<void> init() async {
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(PendingAttendanceModelAdapter().typeId)) {
      Hive.registerAdapter(PendingAttendanceModelAdapter());
    }

    Object? recoveryError;
    try {
      await Hive.openBox<PendingAttendanceModel>(boxName);
    } catch (e) {
      // Never delete unreadable attendance: move the file aside so it can
      // still be recovered by hand, then start with an empty box.
      final dir = await getApplicationDocumentsDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final data = File('${dir.path}/$boxName.hive');
      if (data.existsSync() && data.lengthSync() > 0) {
        data.renameSync('${dir.path}/$boxName.unreadable-$stamp.bak');
      } else if (data.existsSync()) {
        data.deleteSync();
      }
      final lock = File('${dir.path}/$boxName.lock');
      if (lock.existsSync()) lock.deleteSync();
      await Hive.openBox<PendingAttendanceModel>(boxName);
      recoveryError = e;
    }

    final saved = GetStorage().read<List>(_logKey) ?? [];
    logs.assignAll(
      saved.map((e) => SyncLogEntry.fromJson(Map<String, dynamic>.from(e))),
    );
    pending.value = pendingCount();
    if (recoveryError != null) {
      log(
        'Pending attendance could not be read; kept as a backup file — '
        '$recoveryError',
        level: 'error',
      );
    }
  }

  // ── Log ───────────────────────────────────────────────────────────────
  static void log(String message, {String level = 'info'}) {
    debugPrint('[AttendanceSync] $message');
    logs.insert(
      0,
      SyncLogEntry(at: DateTime.now(), level: level, message: message),
    );
    if (logs.length > _maxLogs) logs.removeRange(_maxLogs, logs.length);
    GetStorage().write(_logKey, logs.map((e) => e.toJson()).toList());
  }

  static void clearLogs() {
    logs.clear();
    GetStorage().remove(_logKey);
  }

  // ── Save to Hive when offline ─────────────────────────────────────────
  static Future<void> savePending({
    required String type,
    required String latitude,
    required String longitude,
    required String imagePath,
    String reason = 'No internet',
  }) async {
    final box = Hive.box<PendingAttendanceModel>(boxName);
    await box.add(
      PendingAttendanceModel(
        type: type,
        latitude: latitude,
        longitude: longitude,
        imagePath: await _keepImage(imagePath),

        savedAt: DateTime.now(),
      ),
    );
    pending.value = box.length;
    log('${_label(type)} saved offline — $reason');
  }

  /// Saves the attendance for later upload and tells the user. [headline]
  /// is shown to them ("No internet"), [reason] goes to the sync log.
  /// Returns false when it could not be saved either.
  static Future<bool> saveOffline({
    required String type,
    required String latitude,
    required String longitude,
    required String imagePath,
    required String headline,
    required String reason,
  }) async {
    try {
      await savePending(
        type: type,
        latitude: latitude,
        longitude: longitude,
        imagePath: imagePath,
        reason: reason,
      );
    } catch (e) {
      log('${_label(type)} could not be saved offline — $e', level: 'error');
      return false;
    }
    Get.snackbar(
      'Saved Offline',
      '$headline. ${_label(type)} saved and will upload automatically, '
          'or tap Upload in Attendance History.',
      snackPosition: SnackPosition.TOP,
      backgroundColor: AppColor.warning,
      colorText: Colors.white,
      duration: const Duration(seconds: 4),
    );
    return true;
  }

  /// A 404, a 5xx, or an HTML page instead of JSON means the server could
  /// not handle the request at all (as opposed to rejecting it, e.g. face
  /// mismatch), so it is worth saving and retrying later.
  static bool isServerUnavailable(int statusCode, String body) {
    if (statusCode == 404 || statusCode >= 500) return true;
    final text = body.trim();
    return !(text.startsWith('{') || text.startsWith('['));
  }

  // The camera's photo lives in the cache folder, which Android may clear
  // before the upload happens, so keep a copy in the app's own storage.
  static Future<String> _keepImage(String path) async {
    try {
      final dir = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/$boxName',
      );
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final name = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      return (await File(path).copy('${dir.path}/$name')).path;
    } catch (_) {
      return path;
    }
  }

  // ── Check internet ────────────────────────────────────────────────────
  static Future<bool> isConnected() async {
    final result = await Connectivity().checkConnectivity();
    return result.any((r) => r != ConnectivityResult.none);
  }

  // ── Count pending records ─────────────────────────────────────────────
  static int pendingCount() {
    final box = Hive.box<PendingAttendanceModel>(boxName);
    return box.length;
  }

  // ── Sync all pending to API ───────────────────────────────────────────
  /// [manual] is true when the user tapped "Upload now": they then get a
  /// message even when there was nothing to upload or nothing succeeded.
  static Future<void> syncPending({bool manual = false}) async {
    if (isSyncing.value) return;
    final box = Hive.box<PendingAttendanceModel>(boxName);
    if (box.isEmpty) {
      if (manual) {
        log('Upload tapped — nothing pending');
        _snack('Nothing to upload', 'All attendance is already uploaded.');
      }
      return;
    }

    final connected = await isConnected();
    if (!connected) {
      if (manual) {
        log('Upload skipped — no internet', level: 'error');
        _snack(
          'No internet',
          'Connect to the internet and try again.',
          color: AppColor.warning,
        );
      }
      return;
    }

    isSyncing.value = true;
    log(
      'Uploading ${box.length} pending record(s)${manual ? ' (manual)' : ''}',
    );

    final List<dynamic> successKeys = [];
    var failed = 0;

    try {
      for (final key in box.keys.toList()) {
        final record = box.get(key);
        if (record == null) continue;

        final label =
            '${_label(record.type)} of ${_formatTime(record.savedAt)}';
        final url = record.type == 'checkin' ? checkInUrl : checkOutUrl;
        final imageFile = File(record.imagePath);
        // Same shape as the request that works in Postman:
        // ?employee_id=<code> plus employee_id / image / captured_at fields.
        final employeeCode = (GetStorage().read('employee_code') ?? '')
            .toString()
            .trim();
        final uri = employeeCode.isEmpty
            ? Uri.parse(url)
            : Uri.parse(url).replace(
                queryParameters: {
                  'employee_id': employeeCode,
                  'employee_code': employeeCode,
                },
              );
        // When the attendance was actually marked, not when it uploads.
        final capturedAt = _isoWithOffset(record.savedAt.toLocal());

        // Skip if image no longer exists
        if (!imageFile.existsSync()) {
          successKeys.add(key);
          log('$label dropped — photo no longer on device', level: 'error');
          continue;
        }

        try {
          final req = http.MultipartRequest('POST', uri);

          req.headers['Accept'] = 'application/json';
          req.fields['employee_id'] = employeeCode;
          req.fields['captured_at'] = capturedAt;
          req.fields['latitude'] = record.latitude;
          req.fields['longitude'] = record.longitude;
          req.files.add(
            await http.MultipartFile.fromPath('image', record.imagePath),
          );

          debugLogRequest('OFFLINE SYNC ${_label(record.type)}', req);
          debugPrint('  (photo on device: ${record.imagePath})');

          final res = await req.send();
          final body = await res.stream.bytesToString();

          debugLogResponse(res.statusCode, body);

          if (res.statusCode == 200 || res.statusCode == 201) {
            successKeys.add(key);
            log('$label uploaded (marked at $capturedAt)', level: 'success');
            if (imageFile.path.contains('/$boxName/')) {
              try {
                imageFile.deleteSync();
              } catch (_) {}
            }
          } else {
            failed++;
            log(
              '$label failed — HTTP ${res.statusCode}: ${_shortBody(body)}',
              level: 'error',
            );
          }
        } catch (e) {
          // Skip failed — will retry next time
          failed++;
          log('$label failed — $e', level: 'error');
        }
      }

      // Remove successfully synced records
      for (final key in successKeys) {
        await box.delete(key);
      }
    } finally {
      pending.value = box.length;
      isSyncing.value = false;
    }

    if (successKeys.isNotEmpty) {
      _snack(
        'Synced',
        '${successKeys.length} pending attendance record(s) synced successfully!',
        color: AppColor.success,
      );
    } else if (manual && failed > 0) {
      _snack(
        'Upload failed',
        '$failed record(s) could not be uploaded. See Sync Logs for details.',
        color: AppColor.danger,
      );
    }
  }

  // ── Auto sync ─────────────────────────────────────────────────────────
  static const Duration retryInterval = Duration(minutes: 5);
  static Timer? _retryTimer;

  /// Uploads pending attendance when the network comes back, when the app
  /// starts or returns to the foreground, and every [retryInterval] while
  /// it is open (covers the server being down while the phone is online).
  static void startAutoSync() {
    Connectivity().onConnectivityChanged.listen((result) {
      if (result.any((r) => r != ConnectivityResult.none)) {
        syncPending();
      }
    });
    WidgetsBinding.instance.addObserver(_AppResumeObserver());
    _startRetryTimer();
    // Called before runApp: give the app a moment so the result snackbar
    // has somewhere to show.
    Future.delayed(const Duration(seconds: 3), _syncIfPending);
  }

  static void _startRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(retryInterval, (_) => _syncIfPending());
  }

  static void _syncIfPending() {
    if (pending.value > 0) syncPending();
  }

  static String _label(String type) =>
      type == 'checkin' ? 'Check-in' : 'Checkout';

  /// Debug builds only: everything a multipart request sends to the API.
  static void debugLogRequest(String title, http.MultipartRequest req) {
    if (!kDebugMode) return;
    debugPrint('── $title ${'─' * (36 - title.length).clamp(0, 36)}');
    debugPrint('${req.method} ${req.url}');
    debugPrint('Headers:');
    req.headers.forEach((k, v) {
      // Never print the login token itself.
      final shown = k.toLowerCase() == 'authorization' ? 'Bearer ***' : v;
      debugPrint('  $k: $shown');
    });
    debugPrint('Fields:');
    req.fields.forEach((k, v) => debugPrint('  $k = "$v"'));
    debugPrint('Files:');
    for (final f in req.files) {
      final kb = (f.length / 1024).toStringAsFixed(1);
      debugPrint(
        '  ${f.field} = ${f.filename} ($kb KB, ${f.contentType.mimeType})',
      );
    }
  }

  /// Debug builds only: the API's answer, pretty-printed when it is JSON.
  static void debugLogResponse(int statusCode, String body) {
    if (!kDebugMode) return;
    var text = body;
    try {
      text = const JsonEncoder.withIndent('  ').convert(jsonDecode(body));
    } catch (_) {}
    debugPrint('STATUS    : $statusCode');
    debugPrint('RESPONSE  :');
    for (final line in text.split('\n')) {
      debugPrint(line, wrapWidth: 900);
    }
    debugPrint('─' * 40);
  }

  /// "2026-12-15T15:50:00+05:30": local time with its UTC offset, the format
  /// the API takes for captured_at.
  static String _isoWithOffset(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final offset = d.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final oh = two(offset.inHours.abs());
    final om = two(offset.inMinutes.abs() % 60);
    return '${d.year}-${two(d.month)}-${two(d.day)}'
        'T${two(d.hour)}:${two(d.minute)}:${two(d.second)}$sign$oh:$om';
  }

  static String _formatTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}-${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  // Server error pages are full HTML documents; keep the log readable.
  static String _shortBody(String body) {
    final text = body.trim();
    if (text.isEmpty) return 'empty response';
    if (text.startsWith('<')) return 'server returned an HTML error page';
    return text.length > 200 ? '${text.substring(0, 200)}…' : text;
  }

  static void _snack(String title, String message, {Color? color}) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: color ?? AppColor.info,
      colorText: Colors.white,
    );
  }
}

// Timers don't run while the app is in the background, so retry as soon as
// it comes back and restart the 5-minute clock from then.
class _AppResumeObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AttendanceSyncService._startRetryTimer();
      AttendanceSyncService._syncIfPending();
    }
  }
}
