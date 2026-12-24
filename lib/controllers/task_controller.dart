import 'package:monteage_employee/utils/constants/color_constants.dart';
import 'dart:convert';
import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;

import '../models/empdropdownmode.dart' as empdrop;
import '../models/givenmodelpm.dart' as given;
import '../models/project_model.dart';
import '../models/recevedmodel.dart' as received;
import '../services/push_notification_service.dart';
import '../utils/api_error.dart';

// One progress update an employee wrote on a task. [author] is only set when
// the update came from someone other than the card's assignee (a PM seeing
// their TL's developers).
class ProgressEntry {
  final String description;
  final String progress;
  final String date;
  final String author;
  const ProgressEntry({
    required this.description,
    required this.progress,
    required this.date,
    this.author = '',
  });

  ProgressEntry by(String name) => ProgressEntry(
    description: description,
    progress: progress,
    date: date,
    author: name,
  );
}

class TaskController extends GetxController {
  final _box = GetStorage();

  static const String _apiBase =
      'https://montempep.eduagentapp.com/api/MonteageEmpErp';

  // ── State ──────────────────────────────────────────────────────────────────
  var empid = ''.obs;

  final projects = <ProjectModel>[].obs;
  final isLoading = false.obs;
  final errorMessage = ''.obs;

  final taskWorks = <given.Data>[].obs;
  final isTaskWorksLoading = false.obs;
  final taskWorksError = ''.obs;

  // Every progress update per TokenId, newest first.
  final progressHistory = <String, List<ProgressEntry>>{}.obs;

  final receivedWorks = <received.RData>[].obs;
  final isReceivedLoading = false.obs;
  final receivedError = ''.obs;

  final boundEmployees = <empdrop.Data>[].obs;
  final isEmpLoading = false.obs;

  final teamLeaders = <empdrop.Data>[].obs;
  final isTlLoading = false.obs;

  // ── Auth ───────────────────────────────────────────────────────────────────
  Map<String, String> get _headers => {
    'Authorization':
        'Bearer ${(_box.read('access_token') ?? '').toString().trim()}',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  // ── Designation ────────────────────────────────────────────────────────────
  // Normalized by stripping everything but letters so stray casing/spacing/
  // punctuation from the API ("Team Leader", "TeamLeader", "team_leader", ...)
  // still matches.
  String get _normalizedDesignation {
    final raw = (_box.read('Designation') ?? _box.read('designation') ?? '')
        .toString();
    final normalized = raw.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    debugPrint(
      'TaskController designation raw="$raw" normalized="$normalized"',
    );
    return normalized;
  }

  bool get _isTeamLeader => _normalizedDesignation == 'teamleader';
  bool get _isProjectManager => _normalizedDesignation == 'projectmanager';

  // Everyone below Team Leader (Developer, UI/UX, Content Writer, SEO, Sales,
  // ...) only receives tasks: no My Projects or Given lists.
  bool get isTaskMember => !_isTeamLeader && !_isProjectManager;

  // ── API URLs ───────────────────────────────────────────────────────────────
  String get _projectsUrl => _isTeamLeader
      ? '$_apiBase/MobProjectAllocateTL/${empid.value}'
      : '$_apiBase/AppPMAssignProjectList/${empid.value}';

  String get _taskWorksUrl => (_isTeamLeader || _isProjectManager)
      ? '$_apiBase/MObProjectGivenWorkTL/${empid.value}'
      : _taskProgressUrl;

  // One row per progress update (EmpDescription / Progress /
  // ProgressUpdateDate) on the tasks this employee has given.
  String get _taskProgressUrl => '$_apiBase/MObProjectTaskWork/${empid.value}';

  String get _receivedUrl => '$_apiBase/MObProjectReciveWorkTL/${empid.value}';

  @override
  void onInit() {
    super.onInit();
    empid.value = (_box.read('EmployeeId') ?? '').toString();
    fetchProjects();
    fetchTaskWorks();
    fetchReceivedWorks();
  }

  Future<void> fetchProjects() async {
    if (isTaskMember) return;
    try {
      isLoading(true);
      errorMessage('');
      final res = await http
          .get(Uri.parse(_projectsUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));

      debugPrint('fetchProjects [${res.statusCode}]');

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final list = decoded['data'] as List?;
        if (list != null) {
          projects.value = list
              .map<ProjectModel>((e) => ProjectModel.fromJson(e))
              .toList();
        }
      } else {
        errorMessage(apiErrorMessage(res.body));
      }
    } catch (e) {
      errorMessage(apiErrorMessage(e));
      debugPrint('fetchProjects error: $e');
    } finally {
      isLoading(false);
    }
  }

  Future<void> fetchTaskWorks() async {
    if (isTaskMember) return;
    try {
      isTaskWorksLoading(true);
      taskWorksError('');
      final res = await http
          .get(Uri.parse(_taskWorksUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));

      debugPrint('fetchTaskWorks [${res.statusCode}]');

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final parsed = given.givemprojectpm.fromJson(decoded);
        final tasks = parsed.data ?? [];
        final updates = (_isTeamLeader || _isProjectManager)
            ? await _fetchTaskProgress()
            : tasks;
        progressHistory.addAll(_historyByToken(updates));
        final merged = _mergeProgress(tasks, updates);
        if (_isProjectManager) await _applyTeamUpdates(merged, updates);
        taskWorks.value = merged;
      } else {
        taskWorksError(apiErrorMessage(res.body));
      }
    } catch (e) {
      taskWorksError(apiErrorMessage(e));
      debugPrint('fetchTaskWorks error: $e');
    } finally {
      isTaskWorksLoading(false);
    }
  }

  // Progress is optional for the Given tab, so a failure here only logs and
  // leaves the given tasks without progress.
  Future<List<given.Data>> _fetchTaskProgress() async {
    try {
      final res = await http
          .get(Uri.parse(_taskProgressUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));
      debugPrint('fetchTaskProgress [${res.statusCode}]');
      if (res.statusCode == 200) {
        return given.givemprojectpm.fromJson(jsonDecode(res.body)).data ?? [];
      }
    } catch (e) {
      debugPrint('fetchTaskProgress error: $e');
    }
    return [];
  }

  // A PM's tasks go to Team Leaders, who pass the work on to their developers.
  // Updates only show up on each assignee's own received list, so load the
  // received lists of every TL and every TL's team member, then attach to each
  // PM task:
  //   - the TL's own updates on it (same TokenId), and
  //   - updates on tasks that TL gave out for the same project. The PM's rows
  //     come back with SProjectId 0, so the project is matched by name.
  Future<void> _applyTeamUpdates(
    List<given.Data> tasks,
    List<given.Data> updates,
  ) async {
    if (tasks.isEmpty) return;
    final rows = await _fetchTeamReceived();
    if (rows.isEmpty) return;

    final history = _receivedHistory(rows, updates);
    final latest = {
      for (final r in _mergeReceived(rows, updates))
        (r.tokenId ?? '').trim(): r,
    };

    for (final t in tasks) {
      final token = (t.tokenId ?? '').trim();
      final tl = _norm(t.employeeName);
      final project = _norm(t.projectName ?? t.taskTittle);
      if (token.isEmpty || tl.isEmpty) continue;

      final entries = <ProgressEntry>[...?history[token]];
      final seen = <String>{token};
      for (final r in rows) {
        final devToken = (r.tokenId ?? '').trim();
        if (devToken.isEmpty ||
            _norm(r.employeeName1) != tl ||
            _norm(r.projectName ?? r.taskTittle) != project ||
            !seen.add(devToken)) {
          continue;
        }
        final author = (r.employeeName ?? '').trim();
        entries.addAll((history[devToken] ?? []).map((e) => e.by(author)));
      }
      if (entries.isEmpty) continue;
      progressHistory[token] = _newestFirst(entries);

      // Only the TL's own update changes the task's progress and status.
      final own = latest[token];
      if (own != null && (own.empDescription ?? '').trim().isNotEmpty) {
        t
          ..progress = own.progress
          ..empDescription = own.empDescription
          ..progressUpdateDate = own.progressUpdateDate;
        if ((own.aStatus ?? '').isNotEmpty) t.aStatus = own.aStatus;
      }
    }
  }

  String _norm(String? s) => (s ?? '').trim().toLowerCase();

  // Dated entries newest first; undated ones (date '') keep their order and go
  // last.
  List<ProgressEntry> _newestFirst(List<ProgressEntry> entries) {
    final indexed = entries.asMap().entries.toList()
      ..sort((a, b) {
        final byDate = b.value.date.compareTo(a.value.date);
        return byDate != 0 ? byDate : a.key.compareTo(b.key);
      });
    return indexed.map((e) => e.value).toList();
  }

  // Received rows of every Team Leader under this PM and of each TL's team.
  // Failures are logged and skipped so one bad request doesn't hide the rest.
  Future<List<received.RData>> _fetchTeamReceived() async {
    final tls = await _fetchEmployees('ProjectManagerTeamList/${empid.value}');
    final perTl = await Future.wait(
      tls.map((tl) async {
        final devs = await _fetchEmployees(
          'MObTeamLeaderTeamList/${tl.employeeId}',
        );
        final lists = await Future.wait(
          [tl, ...devs].map((e) => _fetchReceivedOf(e.employeeId!)),
        );
        return lists.expand((l) => l);
      }),
    );
    return perTl.expand((l) => l).toList();
  }

  Future<List<empdrop.Data>> _fetchEmployees(String path) async {
    try {
      final res = await http
          .get(Uri.parse('$_apiBase/$path'), headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final list =
          empdrop.empdropdown.fromJson(jsonDecode(res.body)).data ?? [];
      return list.where((e) => e.employeeId != null).toList();
    } catch (e) {
      debugPrint('fetchEmployees $path error: $e');
      return [];
    }
  }

  Future<List<received.RData>> _fetchReceivedOf(int employeeId) async {
    try {
      final res = await http
          .get(
            Uri.parse('$_apiBase/MObProjectReciveWorkTL/$employeeId'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      return received.receivedmodel.fromJson(jsonDecode(res.body)).data ?? [];
    } catch (e) {
      debugPrint('fetchReceivedOf $employeeId error: $e');
      return [];
    }
  }

  // Latest progress update (newest ProgressUpdateDate) per TokenId. Tasks and
  // updates are matched by TokenId because ProAllocatId comes back as 0.
  Map<String, given.Data> _latestByToken(List<given.Data> updates) {
    final latest = <String, given.Data>{};
    for (final u in updates) {
      final token = (u.tokenId ?? '').trim();
      if (token.isEmpty) continue;
      final prev = latest[token];
      if (prev == null ||
          (u.progressUpdateDate ?? '').compareTo(
                prev.progressUpdateDate ?? '',
              ) >
              0) {
        latest[token] = u;
      }
    }
    return latest;
  }

  // All updates that carry an EmpDescription, grouped by TokenId, newest
  // first.
  Map<String, List<ProgressEntry>> _historyByToken(List<given.Data> updates) {
    final history = <String, List<ProgressEntry>>{};
    for (final u in updates) {
      final token = (u.tokenId ?? '').trim();
      final description = u.empDescription?.toString().trim() ?? '';
      if (token.isEmpty || description.isEmpty) continue;
      history
          .putIfAbsent(token, () => [])
          .add(
            ProgressEntry(
              description: description,
              progress: u.progress?.toString().trim() ?? '',
              date: u.progressUpdateDate ?? '',
            ),
          );
    }
    for (final entries in history.values) {
      entries.sort((a, b) => b.date.compareTo(a.date));
    }
    return history;
  }

  // Each task appears once, carrying its latest progress update. Updates for
  // tasks missing from the list are dropped: MObProjectTaskWork currently
  // returns the same rows for every employee id, so they may be someone
  // else's tasks.
  List<given.Data> _mergeProgress(
    List<given.Data> tasks,
    List<given.Data> updates,
  ) {
    final latest = _latestByToken(updates);

    final seen = <String>{};
    final result = <given.Data>[];
    for (final t in tasks) {
      final token = (t.tokenId ?? '').trim();
      if (token.isEmpty) {
        result.add(t);
        continue;
      }
      if (!seen.add(token)) continue;
      final u = latest[token];
      if (u != null && !identical(tasks, updates)) {
        t
          ..progress = u.progress
          ..empDescription = u.empDescription
          ..progressUpdateDate = u.progressUpdateDate;
        if ((u.aStatus ?? '').isNotEmpty) t.aStatus = u.aStatus;
        if ((t.sProjectId ?? 0) == 0) t.sProjectId = u.sProjectId;
      }
      // When tasks and updates are the same list, keep its latest row.
      result.add(identical(tasks, updates) ? (u ?? t) : t);
    }
    return result;
  }

  Future<void> fetchReceivedWorks() async {
    try {
      isReceivedLoading(true);
      receivedError('');
      final updatesFuture = _fetchTaskProgress();
      final res = await http
          .get(Uri.parse(_receivedUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));

      debugPrint('fetchReceivedWorks [${res.statusCode}]');

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final parsed = received.receivedmodel.fromJson(decoded);
        final items = parsed.data ?? [];
        final updates = await updatesFuture;
        progressHistory.addAll(_receivedHistory(items, updates));
        receivedWorks.value = _mergeReceived(items, updates);
      } else {
        receivedError(apiErrorMessage(res.body));
      }
    } catch (e) {
      receivedError(apiErrorMessage(e));
      debugPrint('fetchReceivedWorks error: $e');
    } finally {
      isReceivedLoading(false);
    }
  }

  // History for this employee's received tasks only. Dated updates come from
  // MObProjectTaskWork; if a task has none there, fall back to the received
  // rows themselves (undated, oldest first in the API, so reversed).
  Map<String, List<ProgressEntry>> _receivedHistory(
    List<received.RData> items,
    List<given.Data> updates,
  ) {
    final dated = _historyByToken(updates);
    final history = <String, List<ProgressEntry>>{};
    for (final item in items) {
      final token = (item.tokenId ?? '').trim();
      final description = item.empDescription?.trim() ?? '';
      if (token.isEmpty) continue;
      if (dated.containsKey(token)) {
        history[token] = dated[token]!;
      } else if (description.isNotEmpty) {
        history
            .putIfAbsent(token, () => [])
            .insert(
              0,
              ProgressEntry(
                description: description,
                progress: item.progress?.trim() ?? '',
                date: '',
              ),
            );
      }
    }
    return history;
  }

  // MObProjectReciveWorkTL returns one row per progress update (oldest first)
  // with no real ProgressUpdateDate. Keep one row per task (TokenId, else
  // ProAllocatId), then fill in the dated latest update from
  // MObProjectTaskWork. That API isn't limited to this employee, so it is
  // only used for tasks already in the received list.
  List<received.RData> _mergeReceived(
    List<received.RData> items,
    List<given.Data> updates,
  ) {
    final indexByKey = <String, int>{};
    final result = <received.RData>[];
    for (final item in items) {
      final token = (item.tokenId ?? '').trim();
      final id = item.proAllocatId ?? 0;
      final key = token.isNotEmpty ? token : (id != 0 ? 'pa$id' : '');
      if (key.isEmpty) {
        result.add(item);
        continue;
      }
      final index = indexByKey[key];
      if (index == null) {
        indexByKey[key] = result.length;
        result.add(item);
      } else {
        result[index] = item;
      }
    }

    final latest = _latestByToken(updates);
    for (final item in result) {
      final u = latest[(item.tokenId ?? '').trim()];
      if (u == null) continue;
      item
        ..progress = u.progress?.toString()
        ..empDescription = u.empDescription?.toString()
        ..progressUpdateDate = u.progressUpdateDate;
      if ((u.aStatus ?? '').isNotEmpty) item.aStatus = u.aStatus;
    }
    return result;
  }

  // ── Bound Employees ────────────────────────────────────────────────────────
  Future<void> fetchBindEmployees() async {
    try {
      isEmpLoading(true);
      boundEmployees.clear();
      final url = _isTeamLeader
          ? '$_apiBase/MObTeamLeaderTeamList/${empid.value}'
          : '$_apiBase/AppBindEmployee';
      debugPrint(
        'fetchBindEmployees url: $url (isTeamLeader=$_isTeamLeader, empid=${empid.value})',
      );
      final res = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 12));
      debugPrint('fetchBindEmployees [${res.statusCode}]: ${res.body}');
      if (res.statusCode == 200) {
        final parsed = empdrop.empdropdown.fromJson(jsonDecode(res.body));
        boundEmployees.value = parsed.data ?? [];
      }
    } catch (e) {
      debugPrint('fetchBindEmployees error: $e');
    } finally {
      isEmpLoading(false);
    }
  }

  // ── Project Manager's Team Leaders ────────────────────────────────────────
  Future<void> fetchProjectManagerTeamList() async {
    try {
      isTlLoading(true);
      teamLeaders.clear();
      final url = '$_apiBase/ProjectManagerTeamList/${empid.value}';
      debugPrint('fetchProjectManagerTeamList url: $url');
      final res = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 12));
      debugPrint(
        'fetchProjectManagerTeamList [${res.statusCode}]: ${res.body}',
      );
      if (res.statusCode == 200) {
        final parsed = empdrop.empdropdown.fromJson(jsonDecode(res.body));
        teamLeaders.value = parsed.data ?? [];
      }
    } catch (e) {
      debugPrint('fetchProjectManagerTeamList error: $e');
    } finally {
      isTlLoading(false);
    }
  }

  // ── Assign Project To Team Leader ─────────────────────────────────────────
  final isAssigningToTl = false.obs;

  static const String _assignToTlUrl = '$_apiBase/AddAssignProjectTeam';

  Future<bool> assignProjectToTeamLead({
    required int sProjectId,
    required int employeeId,
  }) async {
    try {
      isAssigningToTl(true);
      final body = {
        'employeeId': employeeId,
        'sProjectId': sProjectId,
        'assignBy': empid.value,
      };

      debugPrint('assignProjectToTeamLead body: ${jsonEncode(body)}');

      final res = await http
          .post(
            Uri.parse(_assignToTlUrl),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('assignProjectToTeamLead [${res.statusCode}]: ${res.body}');

      if (res.statusCode == 200) {
        fetchProjects();
        final assignedBy = (_box.read('EmployeeName') ?? 'Your manager')
            .toString();
        PushNotificationService.instance.sendToEmployee(
          employeeId: employeeId.toString(),
          title: 'New Project Assigned',
          body: '$assignedBy assigned you a project',
          data: {
            'type': 'project_assigned',
            'sProjectId': sProjectId.toString(),
          },
        );
        return true;
      } else {
        Get.snackbar(
          'Failed',
          apiErrorMessage(res.body),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColor.accent,
          colorText: Colors.white,
        );
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        apiErrorMessage(e),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColor.accent,
        colorText: Colors.white,
      );
      debugPrint('assignProjectToTeamLead error: $e');
      return false;
    } finally {
      isAssigningToTl(false);
    }
  }

  // ── Assign Task ────────────────────────────────────────────────────────────
  final isAssigning = false.obs;

  static const String _assignUrl = '$_apiBase/MobProjectAllocateTeam';

  String _generateToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rng = Random();
    final suffix = List.generate(
      6,
      (_) => chars[rng.nextInt(chars.length)],
    ).join();
    return 'TKN$suffix';
  }

  Future<bool> assignTask({
    required int sProjectId,
    required int employeeId,
    required String taskTitle,
    required String description,
    required String deliveryDate,
    required String endDeliveryDate,
    required String priority,
    required String recurrence,
  }) async {
    try {
      isAssigning(true);
      final body = {
        'SProjectId': sProjectId,
        'EmployeeId': employeeId,
        'TaskTittle': taskTitle,
        'ProDescription': description,
        'UploadAllotFile': '',
        'DeliveryEstimateDate1': deliveryDate,
        'EndDeliveryEstimateDate1': endDeliveryDate,
        'Recurrence': recurrence,
        'Priority': priority,
        'TokenId': _generateToken(),
        'AssignBy': empid.value,
      };

      debugPrint('assignTask body: ${jsonEncode(body)}');

      final res = await http
          .post(
            Uri.parse(_assignUrl),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('assignTask [${res.statusCode}]: ${res.body}');

      if (res.statusCode == 200) {
        fetchTaskWorks();
        final assignedBy = (_box.read('EmployeeName') ?? 'Your manager')
            .toString();
        PushNotificationService.instance.sendToEmployee(
          employeeId: employeeId.toString(),
          title: 'New Task Assigned',
          body: '$assignedBy assigned you: $taskTitle',
          data: {'type': 'task_assigned', 'sProjectId': sProjectId.toString()},
        );
        return true;
      } else {
        Get.snackbar(
          'Failed',
          apiErrorMessage(res.body),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColor.accent,
          colorText: Colors.white,
        );
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        apiErrorMessage(e),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColor.accent,
        colorText: Colors.white,
      );
      debugPrint('assignTask error: $e');
      return false;
    } finally {
      isAssigning(false);
    }
  }

  // ── Progress Update ────────────────────────────────────────────────────────
  final isUpdatingProgress = false.obs;

  static const String _progressUpdateUrl = '$_apiBase/MObProjectProgressUpdate';

  Future<bool> updateProgress({
    required int proAllocatId,
    required String empDescription,
    required int progress,
    required String status,
    String? taskTitle,
    int? notifyEmployeeId,
    String? notifyEmployeeName,
  }) async {
    try {
      isUpdatingProgress(true);
      final body = {
        'ProAllocatId': proAllocatId,
        'EmpDescription': empDescription,
        'Progress': progress,
        'AStatus': status,
        'ProgressUpdateBy': empid.value,
      };

      debugPrint('updateProgress body: ${jsonEncode(body)}');

      final res = await http
          .post(
            Uri.parse(_progressUpdateUrl),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('updateProgress [${res.statusCode}]: ${res.body}');

      if (res.statusCode == 200) {
        fetchReceivedWorks();
        fetchTaskWorks();
        if (notifyEmployeeId != null && notifyEmployeeId > 0) {
          final updatedBy = (_box.read('EmployeeName') ?? 'A team member')
              .toString();
          final recipientName = (notifyEmployeeName ?? '').trim();
          final greeting = recipientName.isEmpty ? '' : 'Hi $recipientName, ';
          PushNotificationService.instance.sendToEmployee(
            employeeId: notifyEmployeeId.toString(),
            title: 'Progress Updated',
            body:
                '$greeting$updatedBy updated progress on ${taskTitle ?? 'a task'} to $progress%',
            data: {
              'type': 'progress_updated',
              'proAllocatId': proAllocatId.toString(),
            },
          );
        }
        return true;
      } else {
        Get.snackbar(
          'Failed',
          apiErrorMessage(res.body),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColor.accent,
          colorText: Colors.white,
        );
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        apiErrorMessage(e),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColor.accent,
        colorText: Colors.white,
      );
      debugPrint('updateProgress error: $e');
      return false;
    } finally {
      isUpdatingProgress(false);
    }
  }

  // ── Project Status Update (PM) ────────────────────────────────────────────
  final isUpdatingStatus = false.obs;

  static const String _statusUpdateUrl =
      '$_apiBase/MObProjectAllotedStatusUpdate';

  Future<bool> updateProjectStatus({
    required int proAllocatId,
    required String status,
  }) async {
    if (proAllocatId <= 0) {
      // Sending 0 would update nothing (or the wrong row) on the server.
      Get.snackbar(
        'Cannot update',
        'This project has no ID from the server.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColor.accent,
        colorText: Colors.white,
      );
      debugPrint('updateProjectStatus skipped: ProAllocatId is 0');
      return false;
    }
    try {
      isUpdatingStatus(true);
      final body = {
        'AStatus': status,
        'ProAllocatId': proAllocatId.toString(),
      };

      debugPrint('updateProjectStatus body: ${jsonEncode(body)}');
      debugPrint('updateProjectStatus url: $_statusUpdateUrl');

      final res = await http
          .post(
            Uri.parse(_statusUpdateUrl),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('updateProjectStatus [${res.statusCode}]: ${res.body}');

      if (res.statusCode == 200) {
        fetchProjects();
        return true;
      } else {
        Get.snackbar(
          'Failed',
          apiErrorMessage(res.body),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColor.accent,
          colorText: Colors.white,
        );
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        apiErrorMessage(e),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColor.accent,
        colorText: Colors.white,
      );
      debugPrint('updateProjectStatus error: $e');
      return false;
    } finally {
      isUpdatingStatus(false);
    }
  }
}
