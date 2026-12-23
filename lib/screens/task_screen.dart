import 'package:monteage_employee/utils/constants/color_constants.dart';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher.dart';
import '../controllers/task_controller.dart';
import '../models/empdropdownmode.dart' as empdrop;
import '../models/givenmodelpm.dart' as given;
import '../models/project_model.dart';
import '../models/recevedmodel.dart' as received;
import 'employee_tasks_screen.dart';

// ── Palette ──────────────────────────────────────────────────────────────────

const _kBrand = AppColor.primary;
const _kBrandDark = AppColor.primaryDark;
const _kBg = AppColor.background;
const _kSurface = Colors.white;
const _kTextPrimary = AppColor.textPrimary;
const _kTextSecondary = AppColor.textSecondary;
const _kTextMuted = AppColor.textMuted;
const _kBorder = AppColor.border;
const _kSuccess = AppColor.success;
const _kWarning = AppColor.warning;
const _kDanger = AppColor.danger;

Color _statusColor(String? status) {
  switch ((status ?? '').trim().toLowerCase()) {
    case 'pending':
      return _kDanger;
    case 'active':
    case 'running':
    case 'in progress':
      return _kWarning;
    case 'done':
    case 'complete':
    case 'completed':
      return _kSuccess;
    case 'on hold':
    case 'inactive':
      return _kWarning;
    default:
      return _kTextMuted;
  }
}

Color _priorityColor(String? priority) {
  switch ((priority ?? '').trim().toLowerCase()) {
    case 'high':
      return _kDanger;
    case 'medium':
      return _kWarning;
    case 'low':
      return _kSuccess;
    default:
      return _kTextMuted;
  }
}

const _kProjectStatusFilters = [
  'Pending',
  'In Progress',
  'On Hold',
  'Completed',
];

String? _projectStatusBucket(String? status) {
  switch ((status ?? '').trim().toLowerCase()) {
    case 'pending':
      return 'Pending';
    case 'active':
    case 'running':
    case 'in progress':
      return 'In Progress';
    case 'on hold':
    case 'on-hold':
    case 'onhold':
    case 'inactive':
      return 'On Hold';
    case 'done':
    case 'complete':
    case 'completed':
      return 'Completed';
    default:
      return null;
  }
}

Color _projectStatusFilterColor(String bucket) {
  switch (bucket) {
    case 'Pending':
      return _kDanger;
    case 'In Progress':
      return _kWarning;
    case 'On Hold':
      return _kBrand;
    case 'Completed':
      return _kSuccess;
    default:
      return _kTextMuted;
  }
}

String _fmtDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';

  final value = raw.trim();
  final candidate = value.split('T').first;
  final parsed = DateTime.tryParse(candidate);
  if (parsed == null) return candidate;

  const monthNames = <int, String>{
    1: 'January',
    2: 'February',
    3: 'March',
    4: 'April',
    5: 'May',
    6: 'June',
    7: 'July',
    8: 'August',
    9: 'September',
    10: 'October',
    11: 'November',
    12: 'December',
  };

  return '${parsed.day} ${monthNames[parsed.month] ?? parsed.month} ${parsed.year}';
}

String _initials(String? name) {
  final trimmed = (name ?? '').trim();
  if (trimmed.isEmpty) return '?';
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

void _showDescriptionDialog(
  BuildContext context,
  String title,
  String description,
) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: _kSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: _kTextPrimary,
              ),
            ),
            SizedBox(height: 10.h),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 320.h),
              child: SingleChildScrollView(
                child: Text(
                  description,
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    color: _kTextSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Close',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    color: _kBrand,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// The received API sends "0001-01-01T00:00:00" when there is no date.
String _realDate(String date) => date.startsWith('0001') ? '' : date;

void _showProgressHistoryDialog(
  BuildContext context,
  String title,
  List<ProgressEntry> entries,
) {
  Widget row(IconData icon, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15.sp, color: _kBrand),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: _kTextMuted,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    color: _kTextSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: _kSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: _kTextPrimary,
              ),
            ),
            SizedBox(height: 14.h),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 320.h),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) Divider(color: _kBorder, height: 20.h),
                      if (entries.length > 1)
                        Padding(
                          padding: EdgeInsets.only(bottom: 10.h),
                          child: Text(
                            [
                              'Update ${entries.length - i}',
                              if (i == 0) '(latest)',
                              if (entries[i].author.isNotEmpty)
                                '· ${entries[i].author}',
                            ].join(' '),
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                              color: _kTextPrimary,
                            ),
                          ),
                        ),
                      if (entries[i].progress.isNotEmpty)
                        row(
                          Icons.donut_large_rounded,
                          'Progress',
                          '${entries[i].progress}%',
                        ),
                      if (_realDate(entries[i].date).isNotEmpty)
                        row(
                          Icons.event_rounded,
                          'Updated On',
                          _fmtDate(entries[i].date),
                        ),
                      row(
                        Icons.notes_rounded,
                        'Description',
                        entries[i].description,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 6.h),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Close',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    color: _kBrand,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── Full project details popup — description, client, dates, people,
// modules, reference link and any uploaded file, all in one place. ──────────

Future<void> _openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

void _showProjectDetailsDialog(
  BuildContext context,
  ProjectModel project, {
  bool isPM = false,
}) {
  final people = project.assignedTo
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  final service = [
    project.productService,
    project.subProductService,
  ].where((s) => s.isNotEmpty).join(' • ');
  final isPM = _isCurrentUserProjectManager();

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: _kSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 32.h),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 560.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      project.projectName,
                      style: GoogleFonts.inter(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: _kTextPrimary,
                      ),
                    ),
                  ),
                  if (project.projectStatus.isNotEmpty) ...[
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: _statusColor(
                          project.projectStatus,
                        ).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        project.projectStatus,
                        style: GoogleFonts.inter(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                          color: _statusColor(project.projectStatus),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (project.assignDate.isNotEmpty ||
                  project.projectDate.isNotEmpty ||
                  project.deliveryDate.isNotEmpty) ...[
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 6.h,
                  children: [
                    if (project.projectDate.isNotEmpty)
                      _MetaChip(
                        icon: Icons.event_rounded,
                        label: 'Started',
                        value: _fmtDate(project.projectDate),
                      ),
                    if (project.assignDate.isNotEmpty)
                      _MetaChip(
                        icon: Icons.calendar_today_rounded,
                        label: 'Assigned',
                        value: _fmtDate(project.assignDate),
                      ),
                    if (project.deliveryDate.isNotEmpty)
                      _MetaChip(
                        icon: Icons.flag_rounded,
                        label: 'Due',
                        value: _fmtDate(project.deliveryDate),
                        highlight: true,
                      ),
                  ],
                ),
              ],
              SizedBox(height: 12.h),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (project.description.isNotEmpty)
                        _DetailSection(
                          label: 'Description',
                          child: Text(
                            project.description,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (project.projectDetails.isNotEmpty &&
                          project.projectDetails != project.description)
                        _DetailSection(
                          label: 'Project Details',
                          child: Text(
                            project.projectDetails,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      // Client contact info is only for the Project Manager.
                      if (isPM &&
                          (project.clientName.isNotEmpty ||
                              project.mobileNo.isNotEmpty ||
                              project.email.isNotEmpty))
                        _DetailSection(
                          label: 'Client',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (project.clientName.isNotEmpty)
                                _DetailRow(
                                  Icons.business_rounded,
                                  project.clientName,
                                ),
                              if (project.mobileNo.isNotEmpty)
                                _DetailRow(
                                  Icons.call_rounded,
                                  project.mobileNo,
                                ),
                              if (project.email.isNotEmpty)
                                _DetailRow(Icons.email_rounded, project.email),
                            ],
                          ),
                        ),
                      if (service.isNotEmpty)
                        _DetailSection(
                          label: 'Service',
                          child: Text(
                            service,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextSecondary,
                            ),
                          ),
                        ),
                      if (people.isNotEmpty)
                        _DetailSection(
                          label: 'People Involved',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final p in people)
                                Padding(
                                  padding: EdgeInsets.only(bottom: 8.h),
                                  child: _PersonRow(name: p),
                                ),
                            ],
                          ),
                        ),
                      if (project.modules.isNotEmpty)
                        _DetailSection(
                          label: 'Modules',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final m in project.modules)
                                Padding(
                                  padding: EdgeInsets.only(bottom: 6.h),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 14.sp,
                                        color: _kBrand,
                                      ),
                                      SizedBox(width: 8.w),
                                      Expanded(
                                        child: Text(
                                          m,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5.sp,
                                            color: _kTextSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if ((project.referenceUrl ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Reference URL',
                          child: _AttachmentLink(
                            icon: Icons.link_rounded,
                            label: project.referenceUrl!,
                            onTap: () => _openUrl(project.referenceUrl!),
                          ),
                        ),
                      if ((project.uploadProjectImg ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Attachment',
                          child: _AttachmentDownloadTile(
                            url: project.uploadProjectImg!.startsWith('http')
                                ? project.uploadProjectImg!
                                : 'https://montempep.eduagentapp.com/${project.uploadProjectImg}',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      color: _kBrand,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ── Full task details popup for the Given tab — same idea as the project
// details popup above, but built from a task's own fields. There is no
// client info on a task at all, so nothing to hide here. ────────────────────

void _showTaskDetailsDialog(BuildContext context, given.Data task) {
  final service = [
    task.productService,
    task.subProductService,
  ].where((s) => s != null && s.toString().trim().isNotEmpty).join(' • ');
  final title = task.projectName ?? task.taskTittle ?? 'Task';
  final status = task.aStatus ?? '';

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: _kSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 32.h),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 560.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: _kTextPrimary,
                      ),
                    ),
                  ),
                  if (status.isNotEmpty) ...[
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: _statusColor(status).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        status,
                        style: GoogleFonts.inter(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                          color: _statusColor(status),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if ((task.allocateDate ?? '').isNotEmpty ||
                  (task.endDeliveryEstimateDate ?? '').isNotEmpty) ...[
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 6.h,
                  children: [
                    if ((task.allocateDate ?? '').isNotEmpty)
                      _MetaChip(
                        icon: Icons.calendar_today_rounded,
                        label: 'Start',
                        value: _fmtDate(task.allocateDate),
                      ),
                    if ((task.endDeliveryEstimateDate ?? '').isNotEmpty)
                      _MetaChip(
                        icon: Icons.flag_rounded,
                        label: 'Delivery',
                        value: _fmtDate(task.endDeliveryEstimateDate),
                        highlight: true,
                      ),
                  ],
                ),
              ],
              SizedBox(height: 12.h),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((task.proDescription ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Description',
                          child: Text(
                            task.proDescription!,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (service.isNotEmpty)
                        _DetailSection(
                          label: 'Service',
                          child: Text(
                            service,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextSecondary,
                            ),
                          ),
                        ),
                      if ((task.priority ?? '').isNotEmpty ||
                          (task.recurrence ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Priority & Recurrence',
                          child: Wrap(
                            spacing: 8.w,
                            runSpacing: 6.h,
                            children: [
                              if ((task.priority ?? '').isNotEmpty)
                                _MetaChip(
                                  icon: Icons.flag_outlined,
                                  label: 'Priority',
                                  value: task.priority!,
                                ),
                              if ((task.recurrence ?? '').isNotEmpty)
                                _MetaChip(
                                  icon: Icons.repeat_rounded,
                                  label: 'Recurrence',
                                  value: task.recurrence!,
                                ),
                            ],
                          ),
                        ),
                      if ((task.employeeName ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Assigned To',
                          child: _PersonRow(name: task.employeeName!),
                        ),
                      if (task.progress != null &&
                          task.progress.toString().trim().isNotEmpty)
                        _DetailSection(
                          label: 'Progress',
                          child: Text(
                            '${task.progress}%',
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: _kTextSecondary,
                            ),
                          ),
                        ),
                      if ((task.uploadAllotFile ?? '').isNotEmpty)
                        _DetailSection(
                          label: 'Attachment',
                          child: _AttachmentLink(
                            icon: Icons.attach_file_rounded,
                            label: task.uploadAllotFile!,
                            onTap: () => _openUrl(
                              task.uploadAllotFile!.startsWith('http')
                                  ? task.uploadAllotFile!
                                  : 'https://montempep.eduagentapp.com/${task.uploadAllotFile}',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      color: _kBrand,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DetailSection extends StatelessWidget {
  final String label;
  final Widget child;
  const _DetailSection({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: _kTextMuted,
            ),
          ),
          SizedBox(height: 6.h),
          child,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _DetailRow(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 13.sp, color: _kTextMuted),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 12.5.sp,
                color: _kTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _AttachmentLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: _kBg,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15.sp, color: _kBrand),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  color: _kBrand,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Icon(Icons.open_in_new_rounded, size: 14.sp, color: _kTextMuted),
          ],
        ),
      ),
    );
  }
}

/// Downloads the attachment on tap (Android, via [FileDownloader]) and opens
/// it with the device's default viewer. Falls back to launching the URL
/// externally on platforms the downloader plugin doesn't support.
class _AttachmentDownloadTile extends StatefulWidget {
  final String url;
  const _AttachmentDownloadTile({required this.url});

  @override
  State<_AttachmentDownloadTile> createState() =>
      _AttachmentDownloadTileState();
}

class _AttachmentDownloadTileState extends State<_AttachmentDownloadTile> {
  bool _downloading = false;
  double _progress = 0;
  String? _localPath;

  Future<void> _handleTap() async {
    if (_downloading) return;
    if (_localPath != null) {
      await OpenFile.open(_localPath);
      return;
    }
    if (!Platform.isAndroid) {
      await _openUrl(widget.url);
      return;
    }

    setState(() {
      _downloading = true;
      _progress = 0;
    });
    try {
      final file = await FileDownloader.downloadFile(
        url: widget.url,
        onProgress: (name, progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onDownloadCompleted: (path) {
          if (!mounted) return;
          setState(() {
            _downloading = false;
            _localPath = path;
          });
          OpenFile.open(path);
        },
        onDownloadError: (error) {
          if (!mounted) return;
          setState(() => _downloading = false);
          Get.snackbar(
            'Download failed',
            error,
            backgroundColor: _kDanger,
            colorText: Colors.white,
          );
        },
      );
      if (file == null && mounted) {
        setState(() => _downloading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _downloading = false);
      Get.snackbar(
        'Download failed',
        '$e',
        backgroundColor: _kDanger,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _downloading
        ? 'Downloading… ${_progress.toStringAsFixed(0)}%'
        : (_localPath != null ? 'Open File' : 'View File');

    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: _kBg,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            if (_downloading)
              SizedBox(
                width: 15.sp,
                height: 15.sp,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _kBrand,
                  value: _progress > 0 ? _progress / 100 : null,
                ),
              )
            else
              Icon(Icons.attach_file_rounded, size: 15.sp, color: _kBrand),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: _kBrand,
                ),
              ),
            ),
            if (!_downloading)
              Icon(Icons.open_in_new_rounded, size: 14.sp, color: _kTextMuted),
          ],
        ),
      ),
    );
  }
}

// Normalized by stripping everything but letters so stray casing/spacing/
// punctuation from the API ("Team Leader", "TeamLeader", "team_leader", ...)
// still matches.
String _readDesignation() {
  final box = GetStorage();
  final raw = (box.read('Designation') ?? box.read('designation') ?? '')
      .toString();
  return raw.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
}

bool _isCurrentUserProjectManager() => _readDesignation() == 'projectmanager';

// ── Task Screen ────────────────────────────────────────────────────────────

class TaskScreen extends GetView<TaskController> {
  const TaskScreen({super.key});

  String get _designation => _readDesignation();

  bool get _isProjectManager => _isCurrentUserProjectManager();
  bool get _isTeamLeader => _designation == 'teamleader';

  @override
  Widget build(BuildContext context) {
    final isPM = _isProjectManager;
    final isTL = _isTeamLeader;
    // Hierarchy: PM → Team Leader → everyone else (Developer, UI/UX, Content
    // Writer, SEO, Sales, Trainee, ...), who only receive and update tasks.
    final isDev = !isPM && !isTL;

    final tabs = <Tab>[
      if (!isDev) const Tab(text: 'My Projects'),
      if (!isDev) const Tab(text: 'Given'),
      if (!isPM) const Tab(text: 'Received'),
    ];

    final tabViews = <Widget>[
      if (!isDev)
        _MyProjectsTab(canAssignToTl: isPM, canUpdateStatus: isPM, isPM: isPM),
      if (!isDev) _GivenProjectsTab(canUpdate: true),
      if (!isPM)
        _ReceivedProjectsTab(canAssign: isTL, canUpdate: !isPM),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        backgroundColor: _kBg,
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_kBrand, _kBrandDark],
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 16.h),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40.w,
                              height: 40.w,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(
                                Icons.task_alt_rounded,
                                color: Colors.white,
                                size: 22.sp,
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Task Management',
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    'Track and manage your work',
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withValues(
                                        alpha: 0.75,
                                      ),
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 18.h),
                        Container(
                          height: 46.h,
                          padding: EdgeInsets.all(4.w),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: TabBar(
                            indicator: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(11.r),
                            ),
                            indicatorSize: TabBarIndicatorSize.tab,
                            dividerColor: Colors.transparent,
                            splashBorderRadius: BorderRadius.circular(11.r),
                            labelColor: _kBrand,
                            unselectedLabelColor: Colors.white,
                            labelStyle: GoogleFonts.inter(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w700,
                            ),
                            unselectedLabelStyle: GoogleFonts.inter(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w600,
                            ),
                            tabs: tabs,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            body: TabBarView(children: tabViews),
          ),
        ),
      ),
    );
  }
}

// ── Tab 1: My Projects ────────────────────────────────────────────────────────

class _MyProjectsTab extends StatefulWidget {
  final bool canAssignToTl;
  final bool canUpdateStatus;
  final bool isPM;
  const _MyProjectsTab({
    this.canAssignToTl = false,
    this.canUpdateStatus = false,
    this.isPM = false,
  });

  @override
  State<_MyProjectsTab> createState() => _MyProjectsTabState();
}

class _MyProjectsTabState extends State<_MyProjectsTab> {
  final _c = Get.find<TaskController>();
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _statusFilter;
  // null = all, true = assigned only, false = unassigned only.
  bool? _assignedFilter;

  // ProAssName lists who the project is assigned to; empty means unassigned.
  static bool _isAssigned(ProjectModel p) => p.assignedTo.trim().isNotEmpty;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_c.isLoading.value) {
        return const _LoadingView();
      }
      if (_c.errorMessage.value.isNotEmpty) {
        return _ErrorView(
          message: _c.errorMessage.value,
          onRetry: _c.fetchProjects,
        );
      }
      if (_c.projects.isEmpty) {
        return const _EmptyView(
          icon: Icons.folder_open_rounded,
          message: 'No projects assigned',
        );
      }

      final query = _query.trim().toLowerCase();
      final filtered = _c.projects.where((p) {
        if (query.isNotEmpty &&
            !p.projectName.toLowerCase().contains(query) &&
            !p.clientName.toLowerCase().contains(query)) {
          return false;
        }
        if (_statusFilter != null &&
            _projectStatusBucket(p.projectStatus) != _statusFilter) {
          return false;
        }
        if (_assignedFilter != null && _isAssigned(p) != _assignedFilter) {
          return false;
        }
        return true;
      }).toList();

      final assignedCount = _c.projects.where(_isAssigned).length;
      final unassignedCount = _c.projects.length - assignedCount;

      return Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
            child: SearchField(
              controller: _searchCtrl,
              hint: 'Search projects...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          // Only Project Managers assign projects, so only they get the
          // assigned / unassigned breakdown.
          if (widget.isPM)
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
            child: Row(
              children: [
                Expanded(
                  child: _StatSummaryCard(
                    label: 'Unassigned',
                    count: unassignedCount,
                    color: _kDanger,
                    icon: Icons.assignment_late_rounded,
                    selected: _assignedFilter == false,
                    onTap: () => setState(() {
                      _assignedFilter = _assignedFilter == false ? null : false;
                    }),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: _StatSummaryCard(
                    label: 'Assigned',
                    count: assignedCount,
                    color: _kSuccess,
                    icon: Icons.assignment_ind_rounded,
                    selected: _assignedFilter == true,
                    onTap: () => setState(() {
                      _assignedFilter = _assignedFilter == true ? null : true;
                    }),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
          SizedBox(
            height: 34.h,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              children: [
                for (final bucket in _kProjectStatusFilters)
                  Padding(
                    padding: EdgeInsets.only(right: 8.w),
                    child: _StatusFilterChip(
                      label: bucket,
                      color: _projectStatusFilterColor(bucket),
                      selected: _statusFilter == bucket,
                      onTap: () => setState(() {
                        _statusFilter = _statusFilter == bucket ? null : bucket;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: _kBrand,
              onRefresh: _c.fetchProjects,
              child: filtered.isEmpty
                  ? ListView(
                      padding: EdgeInsets.fromLTRB(16.w, 40.h, 16.w, 24.h),
                      children: [
                        Center(
                          child: Text(
                            query.isNotEmpty
                                ? 'No projects match "${_query.trim()}"'
                                : 'No projects match this filter',
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextMuted,
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => _ProjectCard(
                        project: filtered[i],
                        canAssignToTl: widget.canAssignToTl,
                        canUpdateStatus: widget.canUpdateStatus,
                        isPM: widget.isPM,
                      ),
                    ),
            ),
          ),
        ],
      );
    });
  }
}

class _StatusFilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _StatusFilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : _kSurface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: selected ? color : _kBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6.w,
              height: 6.w,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            SizedBox(width: 6.w),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: selected ? color : _kTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46.h,
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: _kBorder),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: GoogleFonts.inter(fontSize: 13.5.sp, color: _kTextPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 13.sp,
            color: AppColor.borderStrong,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20.sp,
            color: _kTextMuted,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18.sp,
                    color: _kTextMuted,
                  ),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 12.h),
        ),
      ),
    );
  }
}

// ── Tab 2: Given Projects ─────────────────────────────────────────────────────

/// Buckets a raw status string into one of the three summary buckets used
/// by the Given-tab stats, mirroring `_statusColor`'s grouping.
String? _statusBucket(String? status) {
  switch ((status ?? '').trim().toLowerCase()) {
    case 'pending':
      return 'Pending';
    case 'active':
    case 'running':
    case 'in progress':
    case 'on hold':
    case 'inactive':
      return 'Running';
    case 'done':
    case 'complete':
    case 'completed':
      return 'Completed';
    default:
      return null;
  }
}

const _kStatusBuckets = ['Pending', 'Running', 'Completed'];

Color _bucketColor(String bucket) {
  switch (bucket) {
    case 'Pending':
      return _kDanger;
    case 'Running':
      return _kWarning;
    case 'Completed':
      return _kSuccess;
    default:
      return _kTextMuted;
  }
}

IconData _bucketIcon(String bucket) {
  switch (bucket) {
    case 'Pending':
      return Icons.hourglass_empty_rounded;
    case 'Running':
      return Icons.autorenew_rounded;
    case 'Completed':
      return Icons.check_circle_rounded;
    default:
      return Icons.circle;
  }
}

class _GivenProjectsTab extends StatefulWidget {
  final bool canUpdate;
  const _GivenProjectsTab({this.canUpdate = false});

  @override
  State<_GivenProjectsTab> createState() => _GivenProjectsTabState();
}

class _GivenProjectsTabState extends State<_GivenProjectsTab> {
  final _c = Get.find<TaskController>();
  final _searchCtrl = TextEditingController();
  String? _statusFilter;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_c.isTaskWorksLoading.value) {
        return const _LoadingView();
      }
      if (_c.taskWorksError.value.isNotEmpty) {
        return _ErrorView(
          message: _c.taskWorksError.value,
          onRetry: _c.fetchTaskWorks,
        );
      }
      final tasks = _c.taskWorks;
      if (tasks.isEmpty) {
        return const _EmptyView(
          icon: Icons.send_rounded,
          message: 'No given projects found',
        );
      }

      final statusCounts = <String, int>{for (final b in _kStatusBuckets) b: 0};
      final Map<String, Map<String, int>> byEmployee = {};
      for (final t in tasks) {
        final bucket = _statusBucket(t.aStatus);
        if (bucket == null) continue;
        statusCounts[bucket] = (statusCounts[bucket] ?? 0) + 1;

        final name = (t.employeeName ?? '').trim();
        if (name.isEmpty) continue;
        final entry = byEmployee.putIfAbsent(
          name,
          () => {for (final b in _kStatusBuckets) b: 0},
        );
        entry[bucket] = (entry[bucket] ?? 0) + 1;
      }

      final searchQuery = _query.trim().toLowerCase();
      final filtered = tasks.where((t) {
        if (_statusFilter != null &&
            _statusBucket(t.aStatus) != _statusFilter) {
          return false;
        }
        if (searchQuery.isNotEmpty) {
          final haystack = [
            t.projectName,
            t.taskTittle,
            t.employeeName,
            t.proDescription,
          ].join(' ').toLowerCase();
          if (!haystack.contains(searchQuery)) {
            return false;
          }
        }
        return true;
      }).toList();

      final hasFilter = _statusFilter != null;

      return RefreshIndicator(
        color: _kBrand,
        onRefresh: _c.fetchTaskWorks,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
          children: [
            SearchField(
              controller: _searchCtrl,
              hint: 'Search tasks...',
              onChanged: (v) => setState(() => _query = v),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                for (final bucket in _kStatusBuckets) ...[
                  Expanded(
                    child: _StatSummaryCard(
                      label: bucket,
                      count: statusCounts[bucket] ?? 0,
                      color: _bucketColor(bucket),
                      icon: _bucketIcon(bucket),
                      selected: _statusFilter == bucket,
                      onTap: () => setState(() {
                        _statusFilter = _statusFilter == bucket ? null : bucket;
                      }),
                    ),
                  ),
                  if (bucket != _kStatusBuckets.last) SizedBox(width: 10.w),
                ],
              ],
            ),
            if (byEmployee.isNotEmpty) ...[
              SizedBox(height: 20.h),
              Text(
                'By Employee',
                style: GoogleFonts.inter(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                ),
              ),
              SizedBox(height: 10.h),
              ...byEmployee.entries.map(
                (e) => _EmployeeStatRow(
                  name: e.key,
                  counts: e.value,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EmployeeTasksScreen(
                        employeeName: e.key,
                        canUpdate: widget.canUpdate,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(height: 20.h),
            Row(
              children: [
                Text(
                  'Tasks',
                  style: GoogleFonts.inter(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  '(${filtered.length})',
                  style: GoogleFonts.inter(
                    fontSize: 12.5.sp,
                    color: _kTextMuted,
                  ),
                ),
                const Spacer(),
                if (hasFilter)
                  GestureDetector(
                    onTap: () => setState(() {
                      _statusFilter = null;
                    }),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.close_rounded, size: 14.sp, color: _kBrand),
                        SizedBox(width: 3.w),
                        Text(
                          'Clear filter',
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: _kBrand,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            SizedBox(height: 10.h),
            if (filtered.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                child: Center(
                  child: Text(
                    'No tasks match this filter',
                    style: GoogleFonts.inter(
                      fontSize: 13.sp,
                      color: _kTextMuted,
                    ),
                  ),
                ),
              )
            else
              ...filtered.map(
                (t) => TaskWorkCard(task: t, canUpdate: widget.canUpdate),
              ),
          ],
        ),
      );
    });
  }
}

class _StatSummaryCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _StatSummaryCard({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 8.w),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : _kSurface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: selected ? color : _kBorder,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? []
              : [
                  BoxShadow(
                    color: _kBrand.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20.sp, color: color),
            SizedBox(height: 6.h),
            Text(
              '$count',
              style: GoogleFonts.inter(
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10.5.sp,
                fontWeight: FontWeight.w600,
                color: selected ? color : _kTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmployeeStatRow extends StatelessWidget {
  final String name;
  final Map<String, int> counts;
  final VoidCallback onTap;
  const _EmployeeStatRow({
    required this.name,
    required this.counts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        margin: EdgeInsets.only(bottom: 8.h),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 26.w,
              height: 26.w,
              decoration: BoxDecoration(
                color: _kBrand.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _initials(name),
                  style: GoogleFonts.inter(
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.w700,
                    color: _kBrand,
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                ),
              ),
            ),
            for (final bucket in _kStatusBuckets)
              Padding(
                padding: EdgeInsets.only(left: 6.w),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: _bucketColor(bucket).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(7.r),
                  ),
                  child: Text(
                    '${counts[bucket] ?? 0}',
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: _bucketColor(bucket),
                    ),
                  ),
                ),
              ),
            SizedBox(width: 4.w),
            Icon(Icons.chevron_right_rounded, size: 18.sp, color: _kTextMuted),
          ],
        ),
      ),
    );
  }
}

// ── Tab 3: Received Projects ──────────────────────────────────────────────────

class _ReceivedProjectsTab extends StatefulWidget {
  final bool canAssign;
  final bool canUpdate;
  const _ReceivedProjectsTab({this.canAssign = false, this.canUpdate = false});

  @override
  State<_ReceivedProjectsTab> createState() => _ReceivedProjectsTabState();
}

class _ReceivedProjectsTabState extends State<_ReceivedProjectsTab> {
  final _c = Get.find<TaskController>();
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_c.isReceivedLoading.value) {
        return const _LoadingView();
      }
      if (_c.receivedError.value.isNotEmpty) {
        return _ErrorView(
          message: _c.receivedError.value,
          onRetry: _c.fetchReceivedWorks,
        );
      }
      if (_c.receivedWorks.isEmpty) {
        return const _EmptyView(
          icon: Icons.inbox_rounded,
          message: 'No received projects found',
        );
      }

      final query = _query.trim().toLowerCase();
      final filtered = query.isEmpty
          ? _c.receivedWorks
          : _c.receivedWorks.where((item) {
              return (item.taskTittle ?? '').toLowerCase().contains(query) ||
                  (item.projectName ?? '').toLowerCase().contains(query) ||
                  (item.employeeName ?? '').toLowerCase().contains(query);
            }).toList();

      return Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
            child: SearchField(
              controller: _searchCtrl,
              hint: 'Search received tasks...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: _kBrand,
              onRefresh: _c.fetchReceivedWorks,
              child: filtered.isEmpty
                  ? ListView(
                      padding: EdgeInsets.fromLTRB(16.w, 40.h, 16.w, 24.h),
                      children: [
                        Center(
                          child: Text(
                            'No tasks match "${_query.trim()}"',
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: _kTextMuted,
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => _ReceivedCard(
                        item: filtered[i],
                        canAssign: widget.canAssign,
                        canUpdate: widget.canUpdate,
                      ),
                    ),
            ),
          ),
        ],
      );
    });
  }
}

// ── Shared card shell ──────────────────────────────────────────────────────

class _CardShell extends StatelessWidget {
  final Color accentColor;
  final Widget child;
  const _CardShell({required this.accentColor, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: AppShadow.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5.w, color: accentColor),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTitleRow extends StatelessWidget {
  final String title;
  final String status;
  final Color statusColor;
  const _CardTitleRow({
    required this.title,
    required this.status,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: _kTextPrimary,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        _StatusPill(label: status, color: statusColor),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.w,
            height: 6.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: 5.w),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  final String priority;
  const _PriorityPill({required this.priority});

  @override
  Widget build(BuildContext context) {
    if (priority.isEmpty) return const SizedBox.shrink();
    final color = _priorityColor(priority);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_rounded, size: 11.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            priority,
            style: GoogleFonts.inter(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String value;
  final bool highlight;
  const _MetaChip({
    required this.icon,
    this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = highlight ? _kDanger : _kTextMuted;
    final textColor = highlight ? _kDanger : _kTextSecondary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: highlight ? _kDanger.withValues(alpha: 0.1) : _kBg,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(
          color: highlight ? _kDanger.withValues(alpha: 0.35) : _kBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.sp, color: color),
          SizedBox(width: 4.w),
          if (label != null) ...[
            Text(
              '$label ',
              style: GoogleFonts.inter(
                fontSize: 10.5.sp,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 10.5.sp,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w400,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  final String name;
  const _PersonRow({required this.name});

  @override
  Widget build(BuildContext context) {
    if (name.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Container(
          width: 22.w,
          height: 22.w,
          decoration: BoxDecoration(
            color: _kBrand.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              _initials(name),
              style: GoogleFonts.inter(
                fontSize: 9.5.sp,
                fontWeight: FontWeight.w700,
                color: _kBrand,
              ),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
              color: _kTextSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _CardActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;
  const _CardActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16.sp),
          label: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _kBrand,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: EdgeInsets.symmetric(vertical: 11.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10.r),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16.sp, color: _kBrand),
        label: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
            color: _kBrand,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: _kBrand),
          padding: EdgeInsets.symmetric(vertical: 11.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.r),
          ),
        ),
      ),
    );
  }
}

// ── Latest progress update box ───────────────────────────────────────────────

// Every update for [tokenId] from the controller's history; falls back to the
// single update on the row itself when the history has none.
List<ProgressEntry> _progressEntries(
  String? tokenId, {
  required String description,
  required String progress,
  required String date,
}) {
  final token = (tokenId ?? '').trim();
  if (token.isNotEmpty && Get.isRegistered<TaskController>()) {
    final history = Get.find<TaskController>().progressHistory[token];
    if (history != null && history.isNotEmpty) return history;
  }
  if (description.isEmpty) return const [];
  return [
    ProgressEntry(description: description, progress: progress, date: date),
  ];
}

class _ProgressUpdatesBox extends StatelessWidget {
  final String heading;
  final String dialogTitle;
  final List<ProgressEntry> entries;
  const _ProgressUpdatesBox({
    required this.heading,
    required this.dialogTitle,
    required this.entries,
  });

  Widget _entry(ProgressEntry e) {
    final date = _realDate(e.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (e.author.isNotEmpty) ...[
          Text(
            e.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: _kTextSecondary,
            ),
          ),
          SizedBox(height: 2.h),
        ],
        Text(
          e.description,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(fontSize: 12.sp, color: _kTextPrimary),
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 6.h,
          children: [
            _MetaChip(
              icon: Icons.donut_large_rounded,
              label: 'Progress',
              value: e.progress.isNotEmpty ? '${e.progress}%' : '—',
              highlight: true,
            ),
            if (date.isNotEmpty)
              _MetaChip(
                icon: Icons.update_rounded,
                label: 'Updated',
                value: _fmtDate(date),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showProgressHistoryDialog(context, dialogTitle, entries),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(10.w),
        decoration: BoxDecoration(
          color: _kBrand.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: _kBrand.withValues(alpha: 0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 14.sp,
                  color: _kBrand,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    entries.length > 1
                        ? '$heading (${entries.length})'
                        : heading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: _kBrand,
                    ),
                  ),
                ),
              ],
            ),
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0)
                Divider(
                  color: _kBrand.withValues(alpha: 0.15),
                  height: 16.h,
                ),
              if (i == 0) SizedBox(height: 6.h),
              _entry(entries[i]),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Received Card ─────────────────────────────────────────────────────────────

class _ReceivedCard extends StatelessWidget {
  final received.RData item;
  final bool canAssign;
  final bool canUpdate;
  const _ReceivedCard({
    required this.item,
    this.canAssign = false,
    this.canUpdate = false,
  });

  void _showAssignSheet(BuildContext context) {
    Get.bottomSheet(
      _AssignTaskSheet(
        projectId: item.sProjectId ?? 0,
        projectName: item.projectName ?? item.taskTittle ?? '',
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  void _showUpdateSheet(BuildContext context) {
    Get.bottomSheet(
      _UpdateProgressSheet(
        proAllocatId: item.proAllocatId ?? 0,
        taskTitle: item.taskTittle ?? item.projectName ?? '',
        currentProgress: item.progress,
        notifyEmployeeId: item.employeeId1,
        notifyEmployeeName: item.employeeName1,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = item.aStatus ?? '';
    final priority = item.priority ?? '';
    final person = item.employeeName ?? '';
    final updates = _progressEntries(
      item.tokenId,
      description: item.empDescription?.trim() ?? '',
      progress: item.progress?.trim() ?? '',
      date: item.progressUpdateDate?.trim() ?? '',
    );

    return _CardShell(
      accentColor: _statusColor(status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitleRow(
            title: item.taskTittle ?? item.projectName ?? 'Untitled',
            status: status,
            statusColor: _statusColor(status),
          ),
          if ((item.proDescription ?? '').isNotEmpty) ...[
            SizedBox(height: 8.h),
            GestureDetector(
              onTap: () => _showDescriptionDialog(
                context,
                item.taskTittle ?? item.projectName ?? 'Description',
                item.proDescription!,
              ),
              child: Text(
                item.proDescription!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  color: _kTextSecondary,
                ),
              ),
            ),
          ],
          if ((item.allocateDate ?? '').isNotEmpty ||
              (item.deliveryEstimateDate ?? '').isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                if ((item.allocateDate ?? '').isNotEmpty)
                  _MetaChip(
                    icon: Icons.calendar_today_rounded,
                    label: 'Start',
                    value: _fmtDate(item.allocateDate),
                  ),
                if ((item.deliveryEstimateDate ?? '').isNotEmpty)
                  _MetaChip(
                    icon: Icons.flag_rounded,
                    label: 'Due',
                    value: _fmtDate(item.endDeliveryEstimateDate),
                    highlight: true,
                  ),
              ],
            ),
          ],
          if (person.isNotEmpty || priority.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(child: _PersonRow(name: person)),
                if (priority.isNotEmpty) _PriorityPill(priority: priority),
              ],
            ),
          ],
          if (updates.isNotEmpty) ...[
            SizedBox(height: 10.h),
            _ProgressUpdatesBox(
              heading: 'Your updates',
              dialogTitle:
                  item.taskTittle ?? item.projectName ?? 'Progress Updates',
              entries: updates,
            ),
          ],
          if (canAssign) ...[
            SizedBox(height: 12.h),
            _CardActionButton(
              label: 'Assign Task',
              icon: Icons.add_task_rounded,
              onPressed: () => _showAssignSheet(context),
            ),
          ],
          if (canUpdate) ...[
            SizedBox(height: canAssign ? 8.h : 12.h),
            _CardActionButton(
              label: 'Update',
              icon: Icons.update_rounded,
              filled: false,
              onPressed: () => _showUpdateSheet(context),
            ),
          ],
        ],
      ),
    );
  }
}

// ── My Project Card ───────────────────────────────────────────────────────────

class _ProjectCard extends StatelessWidget {
  final ProjectModel project;
  final bool canAssignToTl;
  final bool canUpdateStatus;
  final bool isPM;
  const _ProjectCard({
    required this.project,
    this.canAssignToTl = false,
    this.canUpdateStatus = false,
    this.isPM = false,
  });

  void _showAssignSheet(BuildContext context) {
    Get.bottomSheet(
      _AssignTaskSheet(
        projectId: project.projectId,
        projectName: project.projectName,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  void _showAssignToTlSheet(BuildContext context) {
    Get.bottomSheet(
      _Assignprojecttotl(
        projectId: project.projectId,
        projectName: project.projectName,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  void _showUpdateStatusSheet(BuildContext context) {
    Get.bottomSheet(
      _UpdateStatusSheet(
        // For the PM's project list, SProjectId is the allotment id.
        proAllocatId: project.projectId,
        projectName: project.projectName,
        currentStatus: project.projectStatus,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      accentColor: _statusColor(project.projectStatus),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitleRow(
            title: project.projectName,
            status: project.projectStatus,
            statusColor: _statusColor(project.projectStatus),
          ),
          if (project.clientName.isNotEmpty) ...[
            SizedBox(height: 8.h),
            Row(
              children: [
                Icon(Icons.business_rounded, size: 13.sp, color: _kTextMuted),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    project.clientName,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      color: _kTextMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (project.description.isNotEmpty) ...[
            SizedBox(height: 8.h),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  _showProjectDetailsDialog(context, project, isPM: isPM),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        project.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12.sp,
                          color: _kTextSecondary,
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14.sp,
                      color: _kTextMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (project.assignDate.isNotEmpty ||
              project.deliveryDate.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                if (project.assignDate.isNotEmpty)
                  _MetaChip(
                    icon: Icons.calendar_today_rounded,
                    label: 'Start',
                    value: _fmtDate(project.assignDate),
                  ),
                if (project.deliveryDate.isNotEmpty)
                  _MetaChip(
                    icon: Icons.flag_rounded,
                    label: 'Due',
                    value: _fmtDate(project.deliveryDate),
                    highlight: true,
                  ),
              ],
            ),
          ],
          if (project.assignedTo.isNotEmpty) ...[
            SizedBox(height: 10.h),
            _PersonRow(name: project.assignedTo),
          ],
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: _CardActionButton(
                  label: 'Assign Task',
                  icon: Icons.add_task_rounded,
                  onPressed: () => _showAssignSheet(context),
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                decoration: BoxDecoration(
                  color: _kBrand.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: IconButton(
                  tooltip: 'View in Given',
                  onPressed: () {
                    final tabController = DefaultTabController.of(context);
                    tabController.animateTo(1);
                  },
                  icon: Icon(Icons.remove_red_eye_rounded, color: _kBrand),
                ),
              ),
            ],
          ),
          if (canAssignToTl || canUpdateStatus) ...[
            SizedBox(height: 8.h),
            Row(
              children: [
                if (canAssignToTl)
                  Expanded(
                    child: _CardActionButton(
                      label: 'Assign Project To TL',
                      icon: Icons.assignment_ind_rounded,
                      onPressed: () => _showAssignToTlSheet(context),
                    ),
                  ),
                if (canAssignToTl && canUpdateStatus) SizedBox(width: 8.w),
                if (canUpdateStatus)
                  Expanded(
                    child: _CardActionButton(
                      label: 'Update Project Status',
                      icon: Icons.update_rounded,
                      filled: false,
                      onPressed: () => _showUpdateStatusSheet(context),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Given Project (Task Work) Card ────────────────────────────────────────────

class TaskWorkCard extends StatelessWidget {
  final given.Data task;
  final bool canUpdate;
  const TaskWorkCard({super.key, required this.task, this.canUpdate = false});

  void _showUpdateSheet(BuildContext context) {
    if (_isCurrentUserProjectManager()) {
      Get.bottomSheet(
        _AssignTaskSheet(
          projectId: task.sProjectId ?? 0,
          projectName: task.projectName ?? task.taskTittle ?? '',
          initialEmployeeId: task.employeeId,
          initialEmployeeName: task.employeeName,
        ),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
      );
      return;
    }
    Get.bottomSheet(
      _UpdateProgressSheet(
        proAllocatId: task.proAllocatId ?? 0,
        taskTitle: task.projectName ?? task.taskTittle ?? '',
        currentProgress: task.progress?.toString(),
        notifyEmployeeId: task.employeeId1,
        notifyEmployeeName: task.employeeName1,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = task.aStatus ?? '';
    final priority = task.priority ?? '';
    final person = task.employeeName ?? '';

    // Progress is only shown once the employee has written an update.
    final updates = _progressEntries(
      task.tokenId,
      description: task.empDescription?.toString().trim() ?? '',
      progress: task.progress?.toString().trim() ?? '',
      date: task.progressUpdateDate?.toString().trim() ?? '',
    );

    return _CardShell(
      accentColor: _statusColor(status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitleRow(
            title: task.projectName ?? task.taskTittle ?? 'Untitled',
            status: status,
            statusColor: _statusColor(status),
          ),
          if ((task.proDescription ?? '').isNotEmpty) ...[
            SizedBox(height: 8.h),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _showTaskDetailsDialog(context, task),
              child: Text(
                task.proDescription!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  color: _kTextSecondary,
                ),
              ),
            ),
          ],
          if ((task.allocateDate ?? '').isNotEmpty ||
              (task.deliveryEstimateDate ?? '').isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                if ((task.allocateDate ?? '').isNotEmpty)
                  _MetaChip(
                    icon: Icons.calendar_today_rounded,
                    label: 'Start',
                    value: _fmtDate(task.allocateDate),
                  ),
                if ((task.deliveryEstimateDate ?? '').isNotEmpty)
                  _MetaChip(
                    icon: Icons.flag_rounded,
                    label: 'Delivery',
                    value: _fmtDate(task.endDeliveryEstimateDate),
                    highlight: true,
                  ),
              ],
            ),
          ],
          if (person.isNotEmpty || priority.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(child: _PersonRow(name: person)),
                if (priority.isNotEmpty) _PriorityPill(priority: priority),
              ],
            ),
          ],
          if (updates.isNotEmpty) ...[
            SizedBox(height: 10.h),
            _ProgressUpdatesBox(
              // A PM's card can also carry updates from the TL's developers.
              heading: updates.any((e) => e.author.isNotEmpty)
                  ? 'Team updates'
                  : person.isNotEmpty
                  ? 'Updates from $person'
                  : 'Updates',
              dialogTitle:
                  task.projectName ?? task.taskTittle ?? 'Progress Updates',
              entries: updates,
            ),
          ],
          if (canUpdate) ...[
            SizedBox(height: 12.h),
            _CardActionButton(
              label: 'Update',
              icon: Icons.update_rounded,
              filled: false,
              onPressed: () => _showUpdateSheet(context),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Loading / Empty / Error states ──────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: _kBrand, strokeWidth: 2.5),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyView({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84.w,
            height: 84.w,
            decoration: BoxDecoration(
              color: _kBrand.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 36.sp,
              color: _kBrand.withValues(alpha: 0.5),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
              color: _kTextMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76.w,
              height: 76.w,
              decoration: BoxDecoration(
                color: _kDanger.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 34.sp,
                color: _kDanger,
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13.5.sp,
                color: _kTextSecondary,
              ),
            ),
            SizedBox(height: 18.h),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kBrand,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 12.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared bottom-sheet chrome ──────────────────────────────────────────────

class _SheetHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _SheetHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 40.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: _kBorder,
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
        ),
        SizedBox(height: 18.h),
        Row(
          children: [
            Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(
                color: _kBrand.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(11.r),
              ),
              child: Icon(icon, color: _kBrand, size: 19.sp),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                      color: _kTextPrimary,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.5.sp,
                      color: _kTextMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Widget _sheetLabel(String text) => Padding(
  padding: EdgeInsets.only(bottom: 6.h),
  child: Text(
    text,
    style: GoogleFonts.inter(
      fontSize: 12.sp,
      fontWeight: FontWeight.w600,
      color: _kBrand,
    ),
  ),
);

InputDecoration _sheetFieldDecoration(String hint, {IconData? prefixIcon}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        fontSize: 13.sp,
        color: AppColor.borderStrong,
      ),
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, size: 18, color: _kTextMuted),
      filled: true,
      fillColor: _kSurface,
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: _kBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: _kBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: _kBrand, width: 1.5),
      ),
    );

// ── Assign Task Bottom Sheet ───────────────────────────────────────────────────

class _AssignTaskSheet extends StatefulWidget {
  final int projectId;
  final String projectName;
  final int? initialEmployeeId;
  final String? initialEmployeeName;
  const _AssignTaskSheet({
    required this.projectId,
    required this.projectName,
    this.initialEmployeeId,
    this.initialEmployeeName,
  });

  @override
  State<_AssignTaskSheet> createState() => _AssignTaskSheetState();
}

class _AssignTaskSheetState extends State<_AssignTaskSheet> {
  final _c = Get.find<TaskController>();
  final _titleCtrl = TextEditingController();
  final _empNameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _deliveryCtrl = TextEditingController();
  final _endDeliveryCtrl = TextEditingController();
  String _priority = 'High';
  final String _recurrence = 'Daily';
  int? _selectedEmpId;
  String? _selectedEmpName;

  bool get _hasFixedEmployee => widget.initialEmployeeId != null;

  static const _priorities = ['High', 'Medium', 'Low'];

  @override
  void initState() {
    super.initState();
    _titleCtrl.text = widget.projectName;
    _selectedEmpId = widget.initialEmployeeId;
    _selectedEmpName = widget.initialEmployeeName;
    _empNameCtrl.text = widget.initialEmployeeName ?? '';
    _c.fetchBindEmployees();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _empNameCtrl.dispose();
    _descCtrl.dispose();
    _deliveryCtrl.dispose();
    _endDeliveryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (ctx, child) => Theme(
        data: Theme.of(
          ctx,
        ).copyWith(colorScheme: const ColorScheme.light(primary: _kBrand)),
        child: child!,
      ),
    );
    if (picked != null) {
      ctrl.text = _fmtDate(
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}',
      );
    }
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty) {
      Get.snackbar(
        'Missing',
        'Task title is required',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_selectedEmpId == null) {
      Get.snackbar(
        'Missing',
        'Please select an employee',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final ok = await _c.assignTask(
      sProjectId: widget.projectId,
      employeeId: _selectedEmpId!,
      taskTitle: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      deliveryDate: _deliveryCtrl.text.trim(),
      endDeliveryDate: _endDeliveryCtrl.text.trim(),
      priority: _priority,
      recurrence: _recurrence,
    );
    if (ok) {
      Get.back();
      Get.snackbar(
        'Success',
        'Task assigned successfully',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: _kSuccess,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 12.h,
        bottom: 24.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SheetHeader(
              icon: Icons.add_task_rounded,
              title: 'Assign Task',
              subtitle: widget.projectName,
            ),
            SizedBox(height: 20.h),
            _sheetLabel('Task Title *'),
            TextField(
              controller: _titleCtrl,
              style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
              decoration: _sheetFieldDecoration(
                'Enter task title',
                prefixIcon: Icons.title_rounded,
              ),
            ),
            SizedBox(height: 14.h),
            _sheetLabel('Employee *'),
            if (_hasFixedEmployee)
              TextField(
                controller: _empNameCtrl,
                readOnly: true,
                style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
                decoration: _sheetFieldDecoration(
                  'Employee name',
                  prefixIcon: Icons.person_rounded,
                ),
              )
            else
              Obx(() {
                if (_c.isEmpLoading.value) {
                  return Container(
                    height: 48.h,
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: _kBorder),
                    ),
                    child: const Center(
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: _kBrand,
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                  );
                }
                if (_c.boundEmployees.isEmpty) {
                  return Container(
                    height: 48.h,
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: _kBorder),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'No employees bound to this project',
                        style: GoogleFonts.inter(
                          fontSize: 13.sp,
                          color: AppColor.borderStrong,
                        ),
                      ),
                    ),
                  );
                }
                return _EmployeeSearchField(
                  employees: _c.boundEmployees
                      .where((e) => e.employeeId != null)
                      .toList(),
                  selectedId: _selectedEmpId,
                  hint: 'Select employee',
                  onSelected: (e) => setState(() {
                    _selectedEmpId = e.employeeId;
                    _selectedEmpName = e.employeeName;
                  }),
                );
              }),
            SizedBox(height: 14.h),
            _sheetLabel('Description'),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
              decoration: _sheetFieldDecoration('Enter task description'),
            ),
            SizedBox(height: 14.h),
            _sheetLabel('Priority'),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w),
              decoration: BoxDecoration(
                color: _kSurface,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: _kBorder),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _priority,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _kTextMuted,
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 14.sp,
                    color: _kTextPrimary,
                  ),
                  items: _priorities
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _priority = v!),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            _sheetLabel('End Delivery Date'),
            TextField(
              controller: _endDeliveryCtrl,
              readOnly: true,
              onTap: () => _pickDate(_endDeliveryCtrl),
              style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
              decoration: _sheetFieldDecoration(
                'YYYY-MM-DD',
                prefixIcon: Icons.event_rounded,
              ),
            ),
            SizedBox(height: 24.h),
            Obx(
              () => SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _c.isAssigning.value ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBrand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: _c.isAssigning.value
                      ? SizedBox(
                          height: 20.h,
                          width: 20.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Assign Task',
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Searchable employee picker ──────────────────────────────────────────────

// Looks like the other sheet fields; tapping opens a searchable list.
class _EmployeeSearchField extends StatelessWidget {
  final List<empdrop.Data> employees;
  final int? selectedId;
  final String hint;
  final ValueChanged<empdrop.Data> onSelected;
  const _EmployeeSearchField({
    required this.employees,
    required this.selectedId,
    required this.hint,
    required this.onSelected,
  });

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<empdrop.Data>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _EmployeeSearchSheet(employees: employees, selectedId: selectedId),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final selected = employees
        .where((e) => e.employeeId == selectedId)
        .firstOrNull;
    final name = selected?.employeeName ?? '';

    return GestureDetector(
      onTap: () => _open(context),
      child: Container(
        height: 48.h,
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.person_search_rounded, size: 20.sp, color: _kTextMuted),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                name.isNotEmpty ? name : hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: name.isNotEmpty ? 14.sp : 13.sp,
                  color: name.isNotEmpty
                      ? _kTextPrimary
                      : AppColor.borderStrong,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: _kTextMuted),
          ],
        ),
      ),
    );
  }
}

class _EmployeeSearchSheet extends StatefulWidget {
  final List<empdrop.Data> employees;
  final int? selectedId;
  const _EmployeeSearchSheet({required this.employees, this.selectedId});

  @override
  State<_EmployeeSearchSheet> createState() => _EmployeeSearchSheetState();
}

class _EmployeeSearchSheetState extends State<_EmployeeSearchSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final results = query.isEmpty
        ? widget.employees
        : widget.employees.where((e) {
            final haystack = '${e.employeeName ?? ''} ${e.designation ?? ''}'
                .toLowerCase();
            return haystack.contains(query);
          }).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        decoration: BoxDecoration(
          color: _kBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select employee',
              style: GoogleFonts.inter(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: _kTextPrimary,
              ),
            ),
            SizedBox(height: 12.h),
            SearchField(
              controller: _searchCtrl,
              hint: 'Search employee...',
              onChanged: (v) => setState(() => _query = v),
            ),
            SizedBox(height: 8.h),
            Flexible(
              child: results.isEmpty
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 24.h),
                      child: Center(
                        child: Text(
                          'No employees match "${_query.trim()}"',
                          style: GoogleFonts.inter(
                            fontSize: 13.sp,
                            color: _kTextMuted,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final e = results[i];
                        final selected = e.employeeId == widget.selectedId;
                        final designation = (e.designation ?? '')
                            .toString()
                            .trim();
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 4.w,
                          ),
                          title: Text(
                            e.employeeName ?? 'ID ${e.employeeId}',
                            style: GoogleFonts.inter(
                              fontSize: 14.sp,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected ? _kBrand : _kTextPrimary,
                            ),
                          ),
                          subtitle: designation.isEmpty
                              ? null
                              : Text(
                                  designation,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.sp,
                                    color: _kTextMuted,
                                  ),
                                ),
                          trailing: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  color: _kBrand,
                                  size: 20.sp,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(e),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Update Progress Bottom Sheet ────────────────────────────────────────────

class _Assignprojecttotl extends StatefulWidget {
  final int projectId;
  final String projectName;
  const _Assignprojecttotl({
    required this.projectId,
    required this.projectName,
  });

  @override
  State<_Assignprojecttotl> createState() => _AssignprojecttotlState();
}

class _AssignprojecttotlState extends State<_Assignprojecttotl> {
  final _c = Get.find<TaskController>();
  int? _selectedEmpId;

  @override
  void initState() {
    super.initState();
    _c.fetchProjectManagerTeamList();
  }

  Future<void> _submit() async {
    if (_selectedEmpId == null) {
      Get.snackbar(
        'Missing',
        'Please select a team leader',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final ok = await _c.assignProjectToTeamLead(
      sProjectId: widget.projectId,
      employeeId: _selectedEmpId!,
    );
    if (ok) {
      Get.back();
      Get.snackbar(
        'Success',
        'Project assigned to team leader',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: _kSuccess,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 12.h,
        bottom: 24.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SheetHeader(
              icon: Icons.add_task_rounded,
              title: 'Assign Project To TL',
              subtitle: widget.projectName,
            ),
            SizedBox(height: 20.h),
            _sheetLabel('Team Leader *'),
            Obx(() {
              if (_c.isTlLoading.value) {
                return Container(
                  height: 48.h,
                  decoration: BoxDecoration(
                    color: _kSurface,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: _kBorder),
                  ),
                  child: const Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: _kBrand,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                );
              }
              if (_c.teamLeaders.isEmpty) {
                return Container(
                  height: 48.h,
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  decoration: BoxDecoration(
                    color: _kSurface,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: _kBorder),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No team leaders found',
                      style: GoogleFonts.inter(
                        fontSize: 13.sp,
                        color: AppColor.borderStrong,
                      ),
                    ),
                  ),
                );
              }
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w),
                decoration: BoxDecoration(
                  color: _kSurface,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: _kBorder),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedEmpId,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _kTextMuted,
                    ),
                    hint: Text(
                      'Select team leader',
                      style: GoogleFonts.inter(
                        fontSize: 13.sp,
                        color: AppColor.borderStrong,
                      ),
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      color: _kTextPrimary,
                    ),
                    items: _c.teamLeaders
                        .where((e) => e.employeeId != null)
                        .map(
                          (e) => DropdownMenuItem<int>(
                            value: e.employeeId,
                            child: Text(e.employeeName ?? 'ID ${e.employeeId}'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedEmpId = v),
                  ),
                ),
              );
            }),
            SizedBox(height: 24.h),
            Obx(
              () => SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _c.isAssigningToTl.value ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBrand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: _c.isAssigningToTl.value
                      ? SizedBox(
                          height: 20.h,
                          width: 20.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Assign Project',
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Update Progress Bottom Sheet ────────────────────────────────────────────

class _StatusOption {
  final String label;
  final IconData icon;
  final Color color;
  const _StatusOption(this.label, this.icon, this.color);
}

class _StatusCard extends StatelessWidget {
  final _StatusOption option;
  final bool selected;
  final VoidCallback onTap;
  const _StatusCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 6.w),
        decoration: BoxDecoration(
          color: selected ? option.color.withValues(alpha: 0.12) : _kSurface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: selected ? option.color : _kBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(option.icon, size: 20.sp, color: option.color),
            SizedBox(height: 5.h),
            Text(
              option.label,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 10.5.sp,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? option.color : _kTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateProgressSheet extends StatefulWidget {
  final int proAllocatId;
  final String taskTitle;
  final String? currentProgress;
  final int? notifyEmployeeId;
  final String? notifyEmployeeName;
  const _UpdateProgressSheet({
    required this.proAllocatId,
    required this.taskTitle,
    this.currentProgress,
    this.notifyEmployeeId,
    this.notifyEmployeeName,
  });

  @override
  State<_UpdateProgressSheet> createState() => _UpdateProgressSheetState();
}

class _UpdateProgressSheetState extends State<_UpdateProgressSheet> {
  final _c = Get.find<TaskController>();
  final _descCtrl = TextEditingController();
  final _progressCtrl = TextEditingController();
  String? _selectedStatus;

  static const _statusOptions = [
    _StatusOption('Pending', Icons.hourglass_empty_rounded, _kDanger),
    _StatusOption('Running', Icons.autorenew_rounded, _kWarning),
    _StatusOption('Completed', Icons.check_circle_rounded, _kSuccess),
  ];

  @override
  void initState() {
    super.initState();
    _progressCtrl.text = widget.currentProgress ?? '';
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_descCtrl.text.trim().isEmpty) {
      Get.snackbar(
        'Missing',
        'Description is required',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final progress = int.tryParse(_progressCtrl.text.trim());
    if (progress == null || progress < 0 || progress > 100) {
      Get.snackbar(
        'Missing',
        'Enter a valid progress (0-100)',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_selectedStatus == null) {
      Get.snackbar(
        'Missing',
        'Please select a status',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final ok = await _c.updateProgress(
      proAllocatId: widget.proAllocatId,
      empDescription: _descCtrl.text.trim(),
      progress: progress,
      status: _selectedStatus!,
      taskTitle: widget.taskTitle,
      notifyEmployeeId: widget.notifyEmployeeId,
      notifyEmployeeName: widget.notifyEmployeeName,
    );
    if (ok) {
      Get.back();
      Get.snackbar(
        'Success',
        'Progress updated successfully',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: _kSuccess,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 12.h,
        bottom: 24.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SheetHeader(
              icon: Icons.update_rounded,
              title: 'Update Progress',
              subtitle: widget.taskTitle,
            ),
            SizedBox(height: 20.h),
            _sheetLabel('Description *'),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
              decoration: _sheetFieldDecoration('Enter progress description'),
            ),
            SizedBox(height: 14.h),
            _sheetLabel('Progress (%) *'),
            TextField(
              controller: _progressCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.inter(fontSize: 14.sp, color: _kTextPrimary),
              decoration: _sheetFieldDecoration(
                '0 - 100',
                prefixIcon: Icons.percent_rounded,
              ),
            ),
            SizedBox(height: 14.h),
            _sheetLabel('Status *'),
            Row(
              children: _statusOptions
                  .map(
                    (opt) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: opt == _statusOptions.last ? 0 : 8.w,
                        ),
                        child: _StatusCard(
                          option: opt,
                          selected: _selectedStatus == opt.label,
                          onTap: () =>
                              setState(() => _selectedStatus = opt.label),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            SizedBox(height: 24.h),
            Obx(
              () => SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _c.isUpdatingProgress.value ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBrand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: _c.isUpdatingProgress.value
                      ? SizedBox(
                          height: 20.h,
                          width: 20.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Update',
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Update Project Status Bottom Sheet (PM) ─────────────────────────────────

class _UpdateStatusSheet extends StatefulWidget {
  final int proAllocatId;
  final String projectName;
  final String? currentStatus;
  const _UpdateStatusSheet({
    required this.proAllocatId,
    required this.projectName,
    this.currentStatus,
  });

  @override
  State<_UpdateStatusSheet> createState() => _UpdateStatusSheetState();
}

class _UpdateStatusSheetState extends State<_UpdateStatusSheet> {
  final _c = Get.find<TaskController>();
  String? _selectedStatus;

  static const _statusOptions = [
    _StatusOption('Pending', Icons.hourglass_empty_rounded, _kDanger),
    _StatusOption('On Hold', Icons.pause_circle_rounded, _kBrand),
    _StatusOption('Completed', Icons.check_circle_rounded, _kSuccess),
  ];

  @override
  void initState() {
    super.initState();
    // Preselect the current status when it is one of the options.
    final bucket = _projectStatusBucket(widget.currentStatus);
    if (_statusOptions.any((o) => o.label == bucket)) _selectedStatus = bucket;
  }

  Future<void> _submit() async {
    if (_selectedStatus == null) {
      Get.snackbar(
        'Missing',
        'Please select a status',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final ok = await _c.updateProjectStatus(
      proAllocatId: widget.proAllocatId,
      status: _selectedStatus!,
    );
    if (ok) {
      Get.back();
      Get.snackbar(
        'Success',
        'Status updated successfully',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: _kSuccess,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 12.h,
        bottom: 24.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SheetHeader(
              icon: Icons.update_rounded,
              title: 'Update Project Status',
              subtitle: widget.projectName,
            ),
            SizedBox(height: 20.h),
            _sheetLabel('Status *'),
            Row(
              children: _statusOptions
                  .map(
                    (opt) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: opt == _statusOptions.last ? 0 : 8.w,
                        ),
                        child: _StatusCard(
                          option: opt,
                          selected: _selectedStatus == opt.label,
                          onTap: () =>
                              setState(() => _selectedStatus = opt.label),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            SizedBox(height: 24.h),
            Obx(
              () => SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _c.isUpdatingStatus.value ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBrand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: _c.isUpdatingStatus.value
                      ? SizedBox(
                          height: 20.h,
                          width: 20.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Update',
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
