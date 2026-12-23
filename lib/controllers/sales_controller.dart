import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:monteage_employee/models/sales_lead_model.dart';
import 'package:monteage_employee/services/sales_api.dart';
import 'package:monteage_employee/utils/api_error.dart';

/// Load state of one lead list.
class SalesListState {
  final RxList<SalesLead> leads = <SalesLead>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool hasLoaded = false.obs;
  final RxString errorMessage = ''.obs;
}

/// Owns every Sales lead list so the home counts and the list screens share
/// one copy of the data and refresh together after a follow-up update.
class SalesController extends GetxController {
  static const List<String> followupActions = [
    'Next Session',
    'Not eligible',
    'Registered',
    'In Progress',
    'Invalid',
    'Contacted',
    'Not Reachable',
    'Not Interested',
    'Duplicate',
    'Closed',
  ];

  final Map<SalesListType, SalesListState> lists = {
    for (final type in SalesListType.values) type: SalesListState(),
  };

  final RxString cId = ''.obs;
  final RxString salesName = ''.obs;
  final RxBool isSaving = false.obs;

  bool get isLinked => cId.value.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    relink();
  }

  SalesListState stateOf(SalesListType type) => lists[type]!;

  final GetStorage _box = GetStorage();

  /// Re-reads the CRM id saved at login, shows the lists saved on the device
  /// straight away, then reloads every list in the background.
  Future<void> relink() {
    final newCId = SalesApi.storedCId();
    // Another account logged in: drop the previous person's lists.
    if (newCId != cId.value) {
      for (final state in lists.values) {
        state.leads.clear();
        state.hasLoaded.value = false;
        state.errorMessage.value = '';
      }
    }
    cId.value = newCId;
    salesName.value = (_box.read("EmployeeName") ?? '').toString();
    if (isLinked) _loadCached();
    return refreshAll();
  }

  String _cacheKey(SalesListType type) => 'sales_${type.name}_${cId.value}';

  void _loadCached() {
    for (final type in SalesListType.values) {
      final state = stateOf(type);
      if (state.hasLoaded.value) continue;
      final cached = _box.read<List>(_cacheKey(type));
      if (cached == null) continue;
      state.leads.assignAll(
        cached.map((e) => SalesLead.fromJson(Map<String, dynamic>.from(e))),
      );
      state.hasLoaded.value = true;
    }
  }

  Future<void> refreshAll() {
    return Future.wait(SalesListType.values.map(load));
  }

  Future<void> load(SalesListType type) async {
    final state = stateOf(type);
    if (!isLinked) {
      state.errorMessage.value = '';
      return;
    }

    state.isLoading.value = true;
    state.errorMessage.value = '';
    try {
      final leads = await SalesApi.fetchLeads(type, cId.value);
      state.leads.assignAll(leads);
      state.hasLoaded.value = true;
      _box.write(_cacheKey(type), leads.map((l) => l.toJson()).toList());
    } catch (e) {
      // Keep showing the last list when a background refresh fails.
      if (!state.hasLoaded.value) {
        state.errorMessage.value =
            e is SalesApiException ? e.message : apiErrorMessage(e);
      }
      debugPrint('Sales load ${type.name} error: $e');
    } finally {
      state.isLoading.value = false;
    }
  }

  /// Saves a follow-up for [lead]. Returns an error message, or null when it
  /// was saved.
  Future<String?> updateFollowup({
    required SalesLead lead,
    required String action,
    required String remarks,
    DateTime? nextFollowup,
  }) async {
    if (isSaving.value) return null;
    isSaving.value = true;
    try {
      await SalesApi.updateFollowup({
        'LeadsId': lead.leadsId,
        'LSubstatus': lead.subStatus,
        'LAction': action,
        // The API requires a date: when no next follow-up was picked, keep
        // the lead's current follow-up date, or use now if it has none.
        'LFollowupdate': _formatForApi(
          nextFollowup ??
              DateTime.tryParse(lead.followupDate) ??
              DateTime.now(),
        ),
        'LRemarks': remarks.trim(),
        'Updateby': cId.value,
      });
      refreshAll();
      return null;
    } on SalesApiException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('Sales updateFollowup error: $e');
      return apiErrorMessage(e);
    } finally {
      isSaving.value = false;
    }
  }

  // The API is ASP.NET and only parses ISO 8601 (yyyy-MM-ddTHH:mm:ss);
  // "yyyy/MM/dd HH:mm" is rejected with a 400.
  static String _formatForApi(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}T${two(d.hour)}:${two(d.minute)}:00';
  }
}
