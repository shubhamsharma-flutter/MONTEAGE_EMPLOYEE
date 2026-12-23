import 'package:get/get.dart';
import 'package:monteage_employee/screens/permission_boot_screen.dart';
import '../../bindings/FaceRegisterBinding.dart';
import '../../bindings/NotificationBinding.dart';
import '../../bindings/attendance_binding.dart';
import '../../bindings/attendance_history_binding.dart';
import '../../bindings/attendance_today_binding.dart';
import '../../bindings/check_out_attendance_binding.dart';
import '../../bindings/face_id_login_binding.dart';
import '../../bindings/forgot_passwordbinding.dart';
import '../../bindings/home_binding.dart';
import '../../bindings/login_binding.dart';
import '../../bindings/mark_face_attendance_binding.dart';
import '../../bindings/profile_binding.dart';
import '../../bindings/register_binding.dart';
import '../../screens/FaceRegisterScreen.dart';
import '../../screens/NotificationScreen.dart';
import '../../screens/admin_splash_screen.dart';
import '../../screens/attendance_details_page.dart';
import '../../screens/attendance_history_screen.dart';
import '../../screens/attendance_today_screen.dart';
import '../../screens/check_out_attendance_screen.dart';
import '../../screens/employee_profile_screen.dart';
import '../../screens/face_id_login_screen.dart';
import '../../screens/forgot_passwordscreen.dart';
import '../../screens/home_screen.dart';
import '../../screens/login_screen.dart';
import '../../screens/mark_face_attendance_screen.dart';
import '../../screens/register_screen.dart';
import '../../screens/sync_logs_screen.dart';
import '../../bindings/leave_management_binding.dart';
import '../../screens/leave_management_screen.dart';
import '../../bindings/leave_list_binding.dart';
import '../../screens/leave_list_screen.dart';
import '../../bindings/team_leave_binding.dart';
import '../../screens/team_leave_screen.dart';
import 'package:flutter/material.dart' show Scaffold;
import '../../bindings/totalattendanceview_binding.dart';
import '../../controllers/hr_today_attendance_controller.dart';
import '../../screens/all_attendance_screen.dart';

import '../../bindings/task_binding.dart';
import '../../screens/task_screen.dart';
import '../../screens/main_screen.dart';
import '../../screens/attendance_screen.dart';
import '../../screens/calendar_screen.dart';
import '../../bindings/crm_binding.dart';
import '../../screens/crm_home_screen.dart';
import '../../bindings/sales_binding.dart';
import '../../screens/sales_home_screen.dart';
import '../../screens/sales_lead_list_screen.dart';
import '../../screens/sales_lead_detail_screen.dart';
import '../../screens/sales_add_visit_screen.dart';

class AdminRoutes {
  // ==================
  // Route Names
  // ==================
  static const ADMIN_SPLASH = '/admin/splash';
  static const login = '/login';
  static const HOME = '/home';
  static const NOTIFICATIONS = '/notifications';
  static const MARK_FACE_ATTENDANCE = "/mark-face-attendance";
  static const attendanceDetails = '/attendance-details';
  static const attendanceHistory = "/attendance-history";
  static const syncLogs = "/sync-logs";
  static const registerScreen = '/register';
  static const faceRegister = '/face-register';
  static const attendanceToday = "/attendance-today";
  static const BOOT = "/boot";
  static const checkoutattendace = "/checkoutattendace";
  static const profile = "/profile";
  static const forgotpassword = "/forgotpassword";
  static const leaveManagement = "/leave-management";
  static const leaveList = "/leave-list";
  static const teamLeave = "/team-leave";
  static const faceidlogin = "/faceid-login";
  static const attendance = '/attendance';
  static const mainScreen = '/main';
  static const projects = '/projects';
  static const allEmployeeAttendance = '/all-employee-attendance';
  static const crmHome = '/crm-home';
  static const salesHome = '/sales';
  static const salesLeads = '/sales/leads';
  static const salesLeadDetail = '/sales/lead';
  static const salesAddVisit = '/sales/add-visit';


  // New Task Routes
  static const taskGiven = '/task-given';
  static const taskReceived = '/task-received';
  static const task = '/task';

  // ==================
  // Route Definitions
  // ==================
  static final List<GetPage> routes = [
    // ---------- SPLASH ----------
    GetPage(
      name: ADMIN_SPLASH,
      page: () => AdminSplashScreen(),
      transition: Transition.rightToLeft,
      transitionDuration: Duration(milliseconds: 400),
    ),

    GetPage(
      name: BOOT,
      page: () => PermissionBootScreen(),
      transition: Transition.rightToLeft,
      transitionDuration: Duration(milliseconds: 200),
    ),

    // ---------- LOGIN ----------
    GetPage(
      name: login,
      page: () => LoginScreen(),
      transition: Transition.rightToLeft,
      binding: LoginBinding(),
    ),

    GetPage(
      name: faceidlogin,
      page: () => FaceIdLoginScreen(),
      transition: Transition.rightToLeft,
      binding: FaceIdLoginBinding(),
    ),

    GetPage(
      name: MARK_FACE_ATTENDANCE,
      page: () => MarkFaceAttendanceScreen(),
      transition: Transition.rightToLeft,
      binding: MarkFaceAttendanceBinding(),
    ),

    GetPage(
      name: profile,
      page: () => EmployeeProfileScreen(),
      transition: Transition.rightToLeft,
      binding: EmployeeProfileBinding(),
    ),

    GetPage(
      name: checkoutattendace,
      page: () => CheckOutAttendanceScreen(),
      transition: Transition.rightToLeft,
      binding: checkoutAttendanceBinding(),
    ),

    // ---------- HOME ----------
    GetPage(
      name: HOME,
      page: () => HomeScreen(),
      transition: Transition.rightToLeft,
      binding: HomeBinding(),
    ),

    // ---------- NOTIFICATIONS ----------
    GetPage(
      name: NOTIFICATIONS,
      page: () => NotificationScreen(),
      transition: Transition.rightToLeft,
      binding: NotificationBinding(),
    ),

    GetPage(
      name: attendanceDetails,
      page: () => AttendanceDetailsPage(),
      transition: Transition.rightToLeft,
      binding: AttendanceBinding(),
    ),

    GetPage(
      name: attendanceHistory,
      page: () => AttendanceHistoryScreen(),
      transition: Transition.rightToLeft,
      binding: AttendanceHistoryBinding(),
    ),

    GetPage(
      name: syncLogs,
      page: () => const SyncLogsScreen(),
      transition: Transition.rightToLeft,
    ),

    GetPage(
      name: registerScreen,
      page: () => RegisterScreen(),
      transition: Transition.rightToLeft,
      binding: RegisterBinding(),
    ),

    GetPage(
      name: forgotpassword,
      page: () => ForgotPasswordScreen(),
      transition: Transition.rightToLeft,
      binding: ForgotPasswordBinding(),
    ),

    GetPage(
      name: faceRegister,
      page: () => FaceRegisterScreen(),
      transition: Transition.rightToLeft,
      binding: FaceRegisterBinding(),
    ),

    GetPage(
      name: attendanceToday,
      page: () => AttendanceTodayScreen(),
      transition: Transition.rightToLeft,
      binding: AttendanceTodayBinding(),
    ),

    // ---------- TASKS GIVEN ----------
   

    // ---------- TASKS RECEIVED ----------
    

    GetPage(
      name: task,
      page: () => TaskScreen(),
      transition: Transition.rightToLeft,
      binding: TaskBinding(),
    ),

  GetPage(
     name: leaveManagement,
     page: () => LeaveManagementScreen(),
     transition: Transition.rightToLeft,
     binding: LeaveManagementBinding(),
),

  GetPage(
     name: leaveList,
     page: () => const LeaveListScreen(),
     transition: Transition.rightToLeft,
     binding: LeaveListBinding(),
),

  GetPage(
     name: teamLeave,
     page: () => const TeamLeaveScreen(),
     transition: Transition.rightToLeft,
     binding: TeamLeaveBinding(),
),


GetPage(
  name: attendance,
  page: () => const AttendanceScreen(),
  transition: Transition.rightToLeft,
),

GetPage(
  name: mainScreen,
  page: () => const MainScreen(),
  transition: Transition.fadeIn,
  bindings: [
    HomeBinding(),
    TaskBinding(),
    EmployeeProfileBinding(),
  ],
),

// Same two tabs HR gets in the bottom nav: history + today's attendance.
GetPage(
  name: allEmployeeAttendance,
  page: () => const Scaffold(body: AllAttendanceScreen()),
  transition: Transition.rightToLeft,
  bindings: [
    TotalAttendanceViewBinding(),
    BindingsBuilder(() {
      if (!Get.isRegistered<HrTodayAttendanceController>()) {
        Get.put(HrTodayAttendanceController());
      }
    }),
  ],
),

GetPage(
  name: crmHome,
  page: () => const CrmHomeScreen(),
  transition: Transition.rightToLeft,
  binding: CrmBinding(),
),

// ---------- SALES ----------
GetPage(
  name: salesHome,
  page: () => const SalesHomeScreen(),
  transition: Transition.rightToLeft,
  binding: SalesBinding(refresh: true),
),

GetPage(
  name: salesLeads,
  page: () => const SalesLeadListScreen(),
  transition: Transition.rightToLeft,
  binding: SalesBinding(),
),

GetPage(
  name: salesLeadDetail,
  page: () => const SalesLeadDetailScreen(),
  transition: Transition.rightToLeft,
  binding: SalesLeadDetailBinding(),
),

GetPage(
  name: salesAddVisit,
  page: () => const SalesAddVisitScreen(),
  transition: Transition.rightToLeft,
  binding: SalesAddVisitBinding(),
),



  ];
}

