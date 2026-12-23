import 'package:monteage_employee/utils/constants/color_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../services/attendance_sync_service.dart';

/// What happened to attendance saved offline: when it was saved, and each
/// upload attempt with the server's answer.
class SyncLogsScreen extends StatelessWidget {
  const SyncLogsScreen({super.key});

  Color _levelColor(String level) {
    switch (level) {
      case 'success':
        return AppColor.success;
      case 'error':
        return AppColor.danger;
      default:
        return AppColor.info;
    }
  }

  IconData _levelIcon(String level) {
    switch (level) {
      case 'success':
        return Icons.check_circle_rounded;
      case 'error':
        return Icons.error_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  void _confirmClear() {
    Get.dialog(
      AlertDialog(
        title: const Text('Clear logs?'),
        content: const Text(
          'Pending attendance is kept; only the log history is removed.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              AttendanceSyncService.clearLogs();
              Get.back();
            },
            child: Text('Clear', style: TextStyle(color: AppColor.danger)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColor.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        titleSpacing: 0,
        title: Text(
          'Sync Logs',
          style: GoogleFonts.inter(
            fontSize: 20.sp,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Upload now',
              icon: AttendanceSyncService.isSyncing.value
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_rounded, color: Colors.white),
              onPressed: AttendanceSyncService.isSyncing.value
                  ? null
                  : () => AttendanceSyncService.syncPending(manual: true),
            ),
          ),
          IconButton(
            tooltip: 'Clear logs',
            icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white),
            onPressed: _confirmClear,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Obx(() {
          final logs = AttendanceSyncService.logs;
          final pending = AttendanceSyncService.pending.value;

          return Column(
            children: [
              Container(
                width: double.infinity,
                margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: AppColor.border),
                ),
                child: Text(
                  pending > 0
                      ? '$pending attendance record(s) waiting to upload'
                      : 'No attendance waiting to upload',
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: pending > 0
                        ? AppColor.warning
                        : AppColor.textPrimary,
                  ),
                ),
              ),
              Expanded(
                child: logs.isEmpty
                    ? Center(
                        child: Text(
                          'No sync activity yet',
                          style: GoogleFonts.inter(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColor.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
                        itemCount: logs.length,
                        separatorBuilder: (_, __) => SizedBox(height: 8.h),
                        itemBuilder: (_, i) {
                          final entry = logs[i];
                          final color = _levelColor(entry.level);
                          return Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(color: AppColor.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _levelIcon(entry.level),
                                  color: color,
                                  size: 18.sp,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SelectableText(
                                        entry.message,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5.sp,
                                          fontWeight: FontWeight.w500,
                                          color: AppColor.textPrimary,
                                        ),
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        DateFormat('dd MMM yyyy, h:mm:ss a')
                                            .format(entry.at),
                                        style: GoogleFonts.inter(
                                          fontSize: 11.sp,
                                          color: AppColor.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
