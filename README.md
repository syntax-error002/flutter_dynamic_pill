# dynamic_pill

[![pub package](https://img.shields.io/pub/v/dynamic_pill.svg)](https://pub.dev/packages/dynamic_pill)
[![pub points](https://img.shields.io/pub/points/dynamic_pill)](https://pub.dev/packages/dynamic_pill/score)
[![CI](https://github.com/syntax-error002/flutter_dynamic_pill/actions/workflows/ci.yml/badge.svg)](https://github.com/syntax-error002/flutter_dynamic_pill/actions/workflows/ci.yml)
[![Live Demo](https://img.shields.io/badge/demo-live%20playground-2563EB.svg)](https://syntax-error002.github.io/flutter_dynamic_pill/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE)

Replace static `SnackBar`s, blocking loading dialogs, and scattered toast overlays with a **single spring-morphing Dynamic Island status pill** — supporting promise morphing (`Future`), live progress streams, frosted glass, FIFO/stacked queues, countdown timers, and expandable live-activity cards with **zero external dependencies**.

Works across **Android, iOS, Web, macOS, Windows, and Linux**, and in **Material, Cupertino, and pure `WidgetsApp`** apps.

**[Try the Live Interactive Web Demo →](https://syntax-error002.github.io/flutter_dynamic_pill/)**

![dynamic_pill demo](https://raw.githubusercontent.com/syntax-error002/flutter_dynamic_pill/main/screenshots/demo.gif)

---

## Why `dynamic_pill`?

| Capability | `SnackBar` | Generic Toasts | `dynamic_pill` |
|---|---|---|---|
| Context-free global calls | No (`ScaffoldMessenger` key) | Sometimes | **Yes (`DynamicPill.success(...)`)** |
| In-place `Future` morphing | No | Rare | **Yes (`run` / `runSafely`)** |
| Live `Stream<double>` progress + `%` | No | No | **Yes (zero-jitter updates)** |
| Expandable live-activity card | No | No | **Yes (`expandedChild` + `DynamicPillButton`)** |
| Frosted glass (`BackdropFilter`) | No | Rare | **Yes (`glass` / `glassLight` / `adaptive`)** |
| Queue & peeking stack mode | Basic FIFO | Queue only | **Replace, Enqueue, or Stack (`+N`)** |
| External dependencies | Material only | Often 2–5 | **0 dependencies (`widgets.dart` only)** |

---

## Install

```bash
flutter pub add dynamic_pill
```

## Setup (1 wrapper, 0 `BuildContext` needed)

Wrap your app once in `DynamicPillScope` inside `MaterialApp.builder` (or `CupertinoApp.builder` / `WidgetsApp.builder`):

```dart
MaterialApp(
  builder: (context, child) => DynamicPillScope(
    queueMode: DynamicPillQueueMode.stack,
    theme: DynamicPillTheme.glass, // or .dark, .light, .glassLight, .adaptive(context)
    child: child!,
  ),
  home: const HomePage(),
);
```

Trigger pills from anywhere (controllers, blocs, repositories, services):

```dart
DynamicPill.success('Saved', subtitle: 'Profile updated');
```

---

## Recipes

### 1. Async `Future` Morphing (`run` / `runSafely`)

Show a loading pill while a `Future` runs, then morph in-place to `success` or `error` (automatically ignoring stale completions if another pill replaced it mid-flight):

```dart
final count = await DynamicPill.run<int>(
  'Syncing notes…',
  () => api.syncNotes(),
  loadingSubtitle: 'Connecting to edge cache',
  onSuccess: (n) => 'Synced $n notes',
  onSuccessSubtitle: (_) => 'All devices up to date',
  onError: (err) => 'Sync failed',
);

// Or use runSafely() when you want null returned on error without try/catch:
final maybeCount = await DynamicPill.runSafely<int>(
  'Syncing notes…',
  () => api.syncNotes(),
  errorTitle: 'Offline',
  errorSubtitle: 'Changes saved locally',
);
```

### 2. Live Progress Stream

Pipe any `Stream<double>` (`0.0..1.0`) or call `DynamicPill.updateProgress(...)` without title jitter:

```dart
DynamicPill.loading(
  'Uploading build.ipa',
  id: 'ipa-upload',
  subtitle: 'Compressing bundle…',
  progress: 0.0,
  progressStream: uploadProgressStream,
);

// Or update imperatively. Passing `id` targets only that pill, so progress
// never lands on an unrelated pill that replaced it:
DynamicPill.updateProgress(
  0.65,
  id: 'ipa-upload',
  subtitle: '65% uploaded • 14.2 MB/s',
);
```

### 3. Expandable Live-Activity Card & Adaptive Buttons

Attach `expandedChild` so users can tap the pill to expand (auto-dismiss pauses while expanded or hovered). Use `DynamicPillButton.filled` / `DynamicPillButton.outlined` so buttons automatically match `dark`, `light`, `glass`, and `glassLight` themes:

```dart
DynamicPill.show(
  DynamicPillEntry(
    tone: DynamicPillTone.info,
    title: 'Rider arriving in 4 min',
    subtitle: 'Tap to view order details',
    duration: const Duration(seconds: 8),
    showCountdown: true,
    expandedChild: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Order #4829 • Artisan Coffee Co.'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DynamicPillButton.outlined(
                label: 'Call Rider',
                onPressed: callRider,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DynamicPillButton.filled(
                label: 'Got it',
                onPressed: DynamicPill.dismiss,
              ),
            ),
          ],
        ),
      ],
    ),
  ),
);
```

Read the active pill colors inside `expandedChild` or `customBuilder` with `DynamicPillTheme.of(context)`, so your own text stays readable on dark, light, and glass surfaces:

```dart
Text(
  '2x Flat White, 1x Almond Croissant',
  style: TextStyle(color: DynamicPillTheme.of(context).subtitleColor),
)
```

> **Note:** If you place Material widgets (e.g., `FilledButton`, `OutlinedButton`) inside `expandedChild`, wrap them in a `Theme` matching `DynamicPillTheme.of(context).effectiveBrightness`.

### 4. Live Countdown Timer Pill

```dart
DynamicPill.timer(
  'OTP verification code',
  duration: const Duration(seconds: 30),
  completedTitle: 'OTP expired',
  completedTone: DynamicPillTone.warning,
  actionLabel: 'Copy',
  onAction: copyOtp,
);
```

### 5. In-Place Updates by `id` & Stacked Queues

```dart
// Update an existing pill in-place (or queue entry) by id:
DynamicPill.updateById(
  'ipa-upload',
  (current) => current.copyWith(subtitle: 'Finalizing signature…'),
);

// Dismiss a specific entry by id (active or queued):
DynamicPill.dismiss(id: 'ipa-upload');
```

### 6. Custom Compact Layout (`customBuilder`)

Build rich Dynamic Island layouts (such as a Now Playing capsule) while keeping spring entrance, frosted glass, swipe-to-dismiss, and `expandedChild`:

```dart
DynamicPill.show(
  DynamicPillEntry(
    title: 'Now Playing',
    duration: null,
    customBuilder: (context, entry, isExpanded) => MyNowPlayingRow(),
    expandedChild: MyPlayerControls(),
  ),
);
```

### 7. Undo Toast with Countdown Bar

```dart
DynamicPill.info(
  'Archived 3 messages',
  actionLabel: 'Undo',
  showCountdown: true,
  dismissOnAction: false,
  onAction: () {
    restoreMessages();
    DynamicPill.success('Restored 3 messages');
  },
);
```

---

## Configuration Reference

### `DynamicPillScope`

| Parameter | Default | Purpose |
|---|---|---|
| `alignment` | `Alignment.topCenter` | Viewport anchor (`Alignment.bottomCenter`, etc.) |
| `theme` | `DynamicPillTheme.dark` | `dark`, `light`, `glass`, `glassLight`, `adaptive(context)`, or custom |
| `queueMode` | `DynamicPillQueueMode.replace` | `replace`, `enqueue` (FIFO), or `stack` (peeking cards + `+N` badge) |
| `maxVisibleStack` | `2` | Maximum peeking cards behind the active pill in `stack` mode |
| `margin` | `horizontal: 16, vertical: 12` | Outer margin inside safe area |
| `useSafeArea` | `true` | Avoid notches, status bars, and home indicators |
| `avoidKeyboard` | `true` | Automatically shift bottom-aligned pills above the keyboard |
| `controller` | auto-created | Pass your own `DynamicPillController` for scoped/test use |
| `registerAsGlobal` | `true` | Bind this scope to static `DynamicPill.*` calls |

### `DynamicPillEntry`

| Parameter | Default | Purpose |
|---|---|---|
| `id` | `null` | Identifier for in-place updates, deduplication, and targeted dismissal |
| `tone` | `DynamicPillTone.neutral` | `neutral`, `info`, `success`, `warning`, `error`, `loading` |
| `title` / `subtitle` | `required` / `null` | Primary text and optional secondary line |
| `leading` / `trailing` | `null` | Override default icon/spinner or add trailing widget |
| `progress` / `progressStream` | `null` | Determinate progress bar (`0.0..1.0`) + `%` chip |
| `actionLabel` / `onAction` | `null` | Inline action button |
| `expandedChild` | `null` | Widget revealed smoothly on tap |
| `customBuilder` | `null` | Custom builder for compact pill contents |
| `showCountdown` | `false` | Render an auto-dismiss countdown progress bar |
| `queueMode` | `null` | Per-entry override for `replace` / `enqueue` / `stack` |
| `duration` | `3s`; `4s` for `error`; persistent for `loading` | Auto-dismiss delay (`null` = persistent) |
| `dismissible` | `false` loading, `true` others | Swipe up/down/sideways to dismiss |
| `haptics` | `true` | Subtle mobile haptic feedback |

### `DynamicPillTheme`

Compact pills hug their content (between a small minimum and `compactMaxWidth`), and expanded cards grow to `expandedMaxWidth`. Pills built with `customBuilder` use the full compact width.

Includes `DynamicPillTheme.dark`, `DynamicPillTheme.light`, `DynamicPillTheme.glass`, `DynamicPillTheme.glassLight`, and `DynamicPillTheme.adaptive(context, frosted: ...)`, or customize via `DynamicPillThemeScope`. Exposes `backgroundColor`, `foregroundColor`, `subtitleColor`, `borderColor`, `shadowColor`, `backdropBlur`, per-tone accent colors (`neutralColor`, `infoColor`, `successColor`, `warningColor`, `errorColor`, `loadingColor`), `compactBorderRadius`, `expandedBorderRadius`, `compactMaxWidth`, `expandedMaxWidth`, `elevation`, `animationDuration`, `animationCurve`, and `titleStyle` / `subtitleStyle` / `actionStyle`.

## Accessibility

* Each pill is a single live region: screen readers announce the title and subtitle once, and the inline action is its own focusable button.
* Progress pills expose their percentage as the semantics value instead of re-announcing the changing subtitle on every update.
* Dismissible pills expose a dismiss action to assistive technologies.
* Honors **Reduce Motion** (`MediaQuery.disableAnimations`) and clamps very large text scales so the capsule stays legible.

## Testing

Give each test its own controller and keep it off the global facade, or reset the facade between tests:

```dart
testWidgets('shows a saved pill', (tester) async {
  final controller = DynamicPillController();
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => DynamicPillScope(
        controller: controller,
        registerAsGlobal: false,
        child: child!,
      ),
      home: const SizedBox(),
    ),
  );

  controller.success('Saved');
  await tester.pump();
  expect(find.text('Saved'), findsOneWidget);
});

// When your app code calls DynamicPill.* directly:
tearDown(DynamicPill.reset);
```

## Example

Run the interactive showcase in [`example/`](https://github.com/syntax-error002/flutter_dynamic_pill/tree/main/example):

```bash
cd example
flutter run
```

## License

MIT — see [LICENSE](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE).
