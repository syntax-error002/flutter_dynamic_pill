## 0.1.1

* Migrated library internals to pure `package:flutter/widgets.dart` with custom vector glyphs and progress spinner (zero `material.dart` deprecation warnings on Flutter 3.47+ and compatible across Material, Cupertino, and WidgetsApp).
* Replaced `SizeTransition.axisAlignment` with `Align(heightFactor: ...)` for zero deprecation warnings across Flutter 3.41+.
* Added `DynamicPillThemeScope` for inherited pill theming.
* Fixed edge-case timer freeze on non-dismissible pan gestures, LIFO nested scope restoration, `DynamicPillTheme.merge` inheritance, `NaN`/`Infinity` progress handling, small-screen overflows, and expanded-to-compact collapse transitions.

## 0.1.0

* Initial release of `dynamic_pill`.
* Added `DynamicPillScope`, `DynamicPillController`, and static `DynamicPill` facade.
* Added tone presets (`neutral`, `info`, `success`, `warning`, `error`, `loading`).
* Added `DynamicPill.run` promise-toast morphing (`loading` → `success`/`error`).
* Added `progressStream` support, expandable `expandedChild` cards, swipe-to-dismiss, hover/expand timer pause, and `DynamicPillTheme`.
