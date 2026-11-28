import 'dynamic_pill_controller.dart';

/// Internal global binding shared between `DynamicPillScope` and the static
/// `DynamicPill` convenience facade. Not exported from the package barrel.
class DynamicPillRegistry {
  DynamicPillRegistry._();

  static DynamicPillController? activeController;

  static void attach(DynamicPillController controller) {
    activeController = controller;
  }

  static void detach(DynamicPillController controller) {
    if (identical(activeController, controller)) {
      activeController = null;
    }
  }

  static void reset() {
    activeController = null;
  }
}
