import 'package:get/get.dart';
import '../controllers/sales_add_visit_controller.dart';
import '../controllers/sales_controller.dart';
import '../controllers/sales_lead_detail_controller.dart';

class SalesBinding extends Bindings {
  /// True for the Sales home, which refreshes the lists each time it opens.
  final bool refresh;

  SalesBinding({this.refresh = false});

  @override
  void dependencies() {
    // Kept for the whole session so reopening Sales shows the lists at once
    // instead of downloading every list again from scratch.
    if (!Get.isRegistered<SalesController>()) {
      Get.put(SalesController(), permanent: true);
    } else if (refresh) {
      Get.find<SalesController>().relink();
    }
  }
}

class SalesAddVisitBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SalesAddVisitController>(() => SalesAddVisitController());
  }
}

class SalesLeadDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SalesLeadDetailController>(() => SalesLeadDetailController());
  }
}
