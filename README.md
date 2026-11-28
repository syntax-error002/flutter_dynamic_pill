# dynamic_pill

[![pub package](https://img.shields.io/pub/v/dynamic_pill.svg)](https://pub.dev/packages/dynamic_pill)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE)

A morphing status pill overlay for Flutter — loading spinners, live progress bars, async `Future` toasts, undo actions, and expandable cards in a single widget. Zero external dependencies, works on Android, iOS, Web, macOS, Windows, and Linux.

![dynamic_pill demo](https://raw.githubusercontent.com/syntax-error002/flutter_dynamic_pill/main/screenshots/demo.gif)

## Install

```bash
flutter pub add dynamic_pill
```

## Setup

Wrap your app once in `DynamicPillScope` inside `MaterialApp.builder`:

```dart
MaterialApp(
  builder: (context, child) => DynamicPillScope(child: child!),
  home: const HomePage(),
);
```

Then trigger pills from anywhere without `BuildContext`:

```dart
DynamicPill.success('Saved', subtitle: 'Profile updated');
```

---

## Recipes

### Status pills

```dart
DynamicPill.info('AirPods Connected', subtitle: 'Battery 92%');
DynamicPill.warning('Storage 88% full');
DynamicPill.error(
  'Payment declined',
  subtitle: 'Card ending in 4242',
  actionLabel: 'Retry',
  onAction: retryPayment,
);
```

### Async `Future` morphing (`DynamicPill.run`)

Shows a loading pill while the `Future` runs, then morphs in-place to `success` or `error` (and ignores stale completions if another pill replaced it mid-flight):

```dart
final count = await DynamicPill.run<int>(
  'Syncing notes…',
  () => api.syncNotes(),
  loadingSubtitle: 'Connecting to edge cache',
  onSuccess: (n) => 'Synced $n notes',
  onError: (err) => 'Sync failed',
);
```

### Live progress stream

Pipe any `Stream<double>` (`0.0..1.0`) or update manually via `DynamicPill.updateProgress`:

```dart
DynamicPill.loading(
  'Uploading build.ipa',
  subtitle: 'Compressing bundle…',
  progress: 0.0,
  progressStream: uploadProgressStream,
);

// Or update imperatively:
DynamicPill.updateProgress(0.65, subtitle: '65% uploaded');
```

### Expandable card

Attach `expandedChild` so users can tap the pill to expand (auto-dismiss pauses while expanded or hovered):

```dart
DynamicPill.show(
  DynamicPillEntry(
    tone: DynamicPillTone.success,
    title: 'Backup ready',
    subtitle: 'notes-backup.zip • 1.4 MB',
    duration: const Duration(seconds: 7),
    expandedChild: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Snapshot encrypted with AES-256.'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: copyLink,
                child: const Text('Copy Link'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: DynamicPill.dismiss,
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ],
    ),
  ),
);
```

Material buttons and text inside `expandedChild` automatically adapt to the pill's dark/light surface brightness.

### Undo toast

Set `dismissOnAction: false` when the action button replaces the pill with a confirmation:

```dart
DynamicPill.info(
  'Archived 3 messages',
  actionLabel: 'Undo',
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
| `theme` | `DynamicPillTheme.dark` | Visual theme (`DynamicPillTheme.light` or custom) |
| `margin` | `horizontal: 16, vertical: 12` | Outer margin inside safe area |
| `useSafeArea` | `true` | Avoid notches, status bars, and home indicators |
| `controller` | auto-created | Pass your own `DynamicPillController` for scoped/test use |
| `registerAsGlobal` | `true` | Bind this scope to static `DynamicPill.*` calls |

### `DynamicPillEntry`

| Parameter | Default | Purpose |
|---|---|---|
| `tone` | `DynamicPillTone.neutral` | `neutral`, `info`, `success`, `warning`, `error`, `loading` |
| `title` / `subtitle` | `required` / `null` | Primary text and optional secondary line |
| `leading` / `trailing` | `null` | Override default icon/spinner or add trailing widget |
| `progress` / `progressStream` | `null` | Determinate progress bar (`0.0..1.0`) + `%` chip |
| `actionLabel` / `onAction` | `null` | Inline action button |
| `expandedChild` | `null` | Widget revealed on tap |
| `duration` | `3s` (`4s` error, `null` loading) | Auto-dismiss delay (`null` = persistent) |
| `dismissible` | `false` loading, `true` others | Swipe up/down/sideways to dismiss |
| `haptics` | `true` | Subtle mobile haptic feedback |

### `DynamicPillTheme`

Can be passed to `DynamicPillScope(theme: ...)` or scoped to a subtree via `DynamicPillThemeScope(theme: ..., child: ...)`. Exposes `backgroundColor`, `foregroundColor`, `subtitleColor`, `borderColor`, `shadowColor`, per-tone accent colors (`infoColor`, `successColor`, `warningColor`, `errorColor`, `loadingColor`), `compactBorderRadius`, `expandedBorderRadius`, `compactMaxWidth`, `expandedMaxWidth`, `elevation`, `animationDuration`, `animationCurve`, and `titleStyle` / `subtitleStyle` / `actionStyle`.

## Example

Run the interactive demo app in [`example/`](https://github.com/syntax-error002/flutter_dynamic_pill/tree/main/example):

```bash
cd example
flutter run
```

## License

MIT — see [LICENSE](https://github.com/syntax-error002/flutter_dynamic_pill/blob/main/LICENSE).
