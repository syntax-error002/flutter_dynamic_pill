# dynamic_pill

[![pub package](https://img.shields.io/pub/v/dynamic_pill.svg)](https://pub.dev/packages/dynamic_pill)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE)

Cross-platform **Dynamic Island–style morphing status pill**, **progress HUD**, **promise toast**, and **expandable live-activity card** for Flutter — with **zero external dependencies**.

> Replace stacked snackbars, blocking loading dialogs, and custom `OverlayEntry` hacks with one smooth, adaptive capsule across **Android, iOS, Web, macOS, Windows, and Linux**.

| Progress HUD | Expanded Card |
|---|---|
| ![Compact progress pill](https://raw.githubusercontent.com/syntax-error002/flutter_dynamic_pill/main/screenshots/compact_progress.png) | ![Expanded live card](https://raw.githubusercontent.com/syntax-error002/flutter_dynamic_pill/main/screenshots/expanded_card.png) |

## Why `dynamic_pill`?

* **True in-place morphing:** Transitions smoothly from loading spinner → determinate progress bar → success checkmark → expanded card without janky overlay jumps.
* **Promise-aware (`DynamicPill.run`):** Automatically shows loading while a `Future` runs, then morphs to success or error and dismisses.
* **Live progress streams:** Pipe any `Stream<double>` directly into a determinate progress pill.
* **Expandable cards:** Attach any `expandedChild` widget to let users tap for quick actions or live details.
* **Smart timer pause:** Auto-dismiss countdown pauses on hover, drag, or expansion, and resumes automatically afterward.
* **Zero dependencies:** Pure Flutter SDK (`flutter` only), Wasm-ready, themeable via `DynamicPillTheme` (`ThemeExtension`).

## Install

```yaml
dependencies:
  dynamic_pill: ^0.1.0
```

## Quick Start

### 1. Mount `DynamicPillScope` once

```dart
MaterialApp(
  builder: (context, child) => DynamicPillScope(child: child!),
  home: const HomePage(),
);
```

### 2. Trigger from anywhere (no `BuildContext` needed)

```dart
// Status pills
DynamicPill.success('Copied to clipboard');
DynamicPill.info('AirPods Connected', subtitle: 'Battery 92%');
DynamicPill.warning('Low storage', subtitle: '1.2 GB remaining');
DynamicPill.error(
  'Payment declined',
  actionLabel: 'Retry',
  onAction: () => retryPayment(),
);
```

### 3. Promise Toast (`Loading` → `Success` / `Error`)

```dart
final files = await DynamicPill.run(
  'Syncing workspace…',
  () => api.syncFiles(),
  onSuccess: (count) => 'Synced $count files',
  onError: (err) => 'Sync failed',
);
```

### 4. Streamed Progress & Expandable Cards

```dart
DynamicPill.loading(
  'Uploading build.ipa',
  progressStream: uploadProgressStream,
);

DynamicPill.show(
  DynamicPillEntry(
    tone: DynamicPillTone.info,
    title: 'Rider arriving in 4 min',
    subtitle: 'Tap for order details',
    expandedChild: OrderDetailsCard(),
  ),
);
```

## Theming & Placement

Use `DynamicPillTheme.dark` (default), `DynamicPillTheme.light`, or register your own `DynamicPillTheme` inside `ThemeData.extensions`. Change placement via `DynamicPillScope(alignment: Alignment.bottomCenter, ...)`.

## License

MIT — see [LICENSE](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE).
