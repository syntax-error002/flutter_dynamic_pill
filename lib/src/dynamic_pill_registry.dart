import 'dynamic_pill_controller.dart';

/// Internal LIFO global binding shared between `DynamicPillScope` and the
/// static `DynamicPill` convenience facade. Not exported from the package barrel.
class DynamicPillRegistry {
  DynamicPillRegistry._();

  static final List<DynamicPillController> _stack = <DynamicPillController>[];

  static DynamicPillController? get activeController =>
      _stack.isEmpty ? null : _stack.last;

  static void attach(DynamicPillController controller) {
    _stack.removeWhere((c) => identical(c, controller));
    _stack.add(controller);
  }

  static void detach(DynamicPillController controller) {
    _stack.removeWhere((c) => identical(c, controller));
  }

  static void reset() {
    _stack.clear();
  }
}
