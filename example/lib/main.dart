import 'dart:async';

import 'package:dynamic_pill/dynamic_pill.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const DynamicPillShowcaseApp());
}

enum PillThemePreset { dark, light, glassDark, glassLight }

class DynamicPillShowcaseApp extends StatefulWidget {
  const DynamicPillShowcaseApp({super.key});

  @override
  State<DynamicPillShowcaseApp> createState() => _DynamicPillShowcaseAppState();
}

class _DynamicPillShowcaseAppState extends State<DynamicPillShowcaseApp> {
  Alignment _alignment = Alignment.topCenter;
  PillThemePreset _themePreset = PillThemePreset.dark;
  DynamicPillQueueMode _queueMode = DynamicPillQueueMode.replace;

  DynamicPillTheme get _resolvedPillTheme => switch (_themePreset) {
        PillThemePreset.dark => DynamicPillTheme.dark,
        PillThemePreset.light => DynamicPillTheme.light,
        PillThemePreset.glassDark => DynamicPillTheme.glass,
        PillThemePreset.glassLight => DynamicPillTheme.glassLight,
      };

  @override
  Widget build(BuildContext context) {
    final isDarkPage = _themePreset == PillThemePreset.glassDark;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'dynamic_pill — Live Playground',
      // Neutral page chrome so the pill is the only thing with color.
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A84FF),
          brightness: isDarkPage ? Brightness.dark : Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.neutral,
        ),
        scaffoldBackgroundColor:
            isDarkPage ? const Color(0xFF000000) : const Color(0xFFF5F5F7),
      ),
      builder: (context, child) {
        return DynamicPillScope(
          alignment: _alignment,
          theme: _resolvedPillTheme,
          queueMode: _queueMode,
          child: child!,
        );
      },
      home: ShowcaseHomePage(
        isBottom: _alignment == Alignment.bottomCenter,
        themePreset: _themePreset,
        queueMode: _queueMode,
        onTogglePosition: () {
          setState(() {
            _alignment = _alignment == Alignment.topCenter
                ? Alignment.bottomCenter
                : Alignment.topCenter;
          });
        },
        onThemePresetChanged: (preset) {
          setState(() => _themePreset = preset);
        },
        onQueueModeChanged: (mode) {
          setState(() => _queueMode = mode);
        },
      ),
    );
  }
}

class ShowcaseHomePage extends StatelessWidget {
  const ShowcaseHomePage({
    super.key,
    required this.isBottom,
    required this.themePreset,
    required this.queueMode,
    required this.onTogglePosition,
    required this.onThemePresetChanged,
    required this.onQueueModeChanged,
  });

  final bool isBottom;
  final PillThemePreset themePreset;
  final DynamicPillQueueMode queueMode;
  final VoidCallback onTogglePosition;
  final ValueChanged<PillThemePreset> onThemePresetChanged;
  final ValueChanged<DynamicPillQueueMode> onQueueModeChanged;

  Future<void> _runPromiseDemo({required bool shouldFail}) async {
    await DynamicPill.runSafely<String>(
      'Syncing workspace…',
      () async {
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        if (shouldFail) {
          throw Exception('Network timeout');
        }
        return '42 files synced';
      },
      loadingSubtitle: 'Connecting to edge cache',
      onSuccess: (summary) => summary,
      onSuccessSubtitle: (_) => 'All devices up to date',
      onError: (_) => 'Sync failed',
      onErrorSubtitle: (_) => 'Edge cache unreachable — retry later',
    );
  }

  void _startStreamUpload() {
    final controller = StreamController<double>();
    const jobId = 'ipa-upload';

    DynamicPill.loading(
      'Uploading release build',
      id: jobId,
      subtitle: 'Preparing archive…',
      progress: 0.0,
      progressStream: controller.stream,
    );

    var step = 0;
    Timer.periodic(const Duration(milliseconds: 150), (timer) {
      step++;
      final progress = (step / 14).clamp(0.0, 1.0);
      controller.add(progress);
      // Target the upload pill by id so another pill shown meanwhile is
      // never overwritten with upload progress.
      DynamicPill.updateProgress(
        progress,
        id: jobId,
        subtitle: '${(progress * 100).round()}% uploaded • 14.2 MB/s',
      );
      if (step >= 14) {
        timer.cancel();
        controller.close();
        DynamicPill.success(
          'Build uploaded',
          id: jobId,
          subtitle: 'Ready for TestFlight review',
          showCountdown: true,
        );
      }
    });
  }

  void _showExpandableOrderCard() {
    DynamicPill.show(
      DynamicPillEntry(
        tone: DynamicPillTone.info,
        title: 'Rider arriving in 4 min',
        subtitle: 'Tap to inspect live order',
        duration: const Duration(seconds: 8),
        showCountdown: true,
        expandedChild: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Order #4829 • Artisan Coffee Co.',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const _MutedText('2x Flat White, 1x Almond Croissant'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DynamicPillButton.outlined(
                    label: 'Call Rider',
                    icon: const Icon(Icons.phone_outlined),
                    onPressed: () => DynamicPill.info('Dialing rider…'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DynamicPillButton.filled(
                    label: 'Got it',
                    tone: DynamicPillTone.info,
                    onPressed: DynamicPill.dismiss,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _triggerTimerDemo() {
    DynamicPill.timer(
      'OTP verification code',
      duration: const Duration(seconds: 12),
      completedTitle: 'OTP expired',
      completedSubtitle: 'Request a new code',
      completedTone: DynamicPillTone.warning,
      actionLabel: 'Copy',
      onAction: () => DynamicPill.success('Copied 482-910'),
    );
  }

  void _triggerNowPlayingPill() {
    DynamicPill.show(
      DynamicPillEntry(
        tone: DynamicPillTone.neutral,
        title: 'Now Playing',
        duration: null,
        customBuilder: (context, entry, isExpanded) {
          final theme = DynamicPillTheme.of(context);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFFEC4899)],
                  ),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Midnight City',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'M83 • Hurry Up, We\'re Dreaming',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.equalizer_rounded,
                size: 18,
                color: theme.accentFor(DynamicPillTone.info),
              ),
            ],
          );
        },
        expandedChild: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _MutedText('Lossless Spatial Audio • 2:14 / 4:03'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DynamicPillButton.outlined(
                    label: 'Previous',
                    onPressed: () {},
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DynamicPillButton.filled(
                    label: 'Pause',
                    tone: DynamicPillTone.neutral,
                    onPressed: DynamicPill.dismiss,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _burstQueueDemo() {
    DynamicPill.info(
      'New PR review requested',
      subtitle: '#418 • fix/morph-spring',
      showCountdown: true,
      duration: const Duration(seconds: 3),
    );
    DynamicPill.success(
      'CI workflow passed',
      subtitle: '24/24 widget tests green',
      showCountdown: true,
      duration: const Duration(seconds: 3),
    );
    DynamicPill.warning(
      'Cache hit ratio dropped',
      subtitle: 'Edge region ap-south-1',
      showCountdown: true,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('dynamic_pill'),
        actions: [
          IconButton(
            tooltip: isBottom ? 'Pin to top' : 'Pin to bottom',
            onPressed: onTogglePosition,
            icon: Icon(
              isBottom ? Icons.vertical_align_top : Icons.vertical_align_bottom,
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Surface & Queue Controls',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Dark'),
                          selected: themePreset == PillThemePreset.dark,
                          onSelected: (_) =>
                              onThemePresetChanged(PillThemePreset.dark),
                        ),
                        ChoiceChip(
                          label: const Text('Light'),
                          selected: themePreset == PillThemePreset.light,
                          onSelected: (_) =>
                              onThemePresetChanged(PillThemePreset.light),
                        ),
                        ChoiceChip(
                          label: const Text('Glass Dark'),
                          selected: themePreset == PillThemePreset.glassDark,
                          onSelected: (_) =>
                              onThemePresetChanged(PillThemePreset.glassDark),
                        ),
                        ChoiceChip(
                          label: const Text('Glass Light'),
                          selected: themePreset == PillThemePreset.glassLight,
                          onSelected: (_) =>
                              onThemePresetChanged(PillThemePreset.glassLight),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<DynamicPillQueueMode>(
                      segments: const [
                        ButtonSegment<DynamicPillQueueMode>(
                          value: DynamicPillQueueMode.replace,
                          label: Text('Replace'),
                        ),
                        ButtonSegment<DynamicPillQueueMode>(
                          value: DynamicPillQueueMode.enqueue,
                          label: Text('Enqueue'),
                        ),
                        ButtonSegment<DynamicPillQueueMode>(
                          value: DynamicPillQueueMode.stack,
                          label: Text('Stack'),
                        ),
                      ],
                      selected: {queueMode},
                      onSelectionChanged: (set) =>
                          onQueueModeChanged(set.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => DynamicPill.success(
                      'Copied to clipboard',
                      subtitle: 'pub.dev/packages/dynamic_pill',
                      showCountdown: true,
                    ),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Success'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => DynamicPill.info(
                      'AirPods Connected',
                      subtitle: 'Battery 92%',
                      showCountdown: true,
                    ),
                    icon: const Icon(Icons.headphones),
                    label: const Text('Info'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => DynamicPill.warning(
                      'Low disk space',
                      subtitle: '1.2 GB remaining',
                      showCountdown: true,
                    ),
                    icon: const Icon(Icons.warning_amber_rounded),
                    label: const Text('Warning'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => DynamicPill.error(
                      'Payment declined',
                      actionLabel: 'Retry',
                      onAction: () => DynamicPill.success('Payment verified'),
                    ),
                    icon: const Icon(Icons.error_outline),
                    label: const Text('Error + Action'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.sync),
                      title: const Text('Promise Morph (Loading → Success)'),
                      subtitle: const Text('DynamicPill.runSafely()'),
                      onTap: () => _runPromiseDemo(shouldFail: false),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.cloud_off),
                      title: const Text('Promise Morph (Loading → Error)'),
                      subtitle: const Text('Zero try/catch boilerplate'),
                      onTap: () => _runPromiseDemo(shouldFail: true),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.upload_file),
                      title: const Text('Live Upload Progress Stream'),
                      subtitle: const Text('Zero-jitter 60fps progress + %'),
                      onTap: _startStreamUpload,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.delivery_dining),
                      title: const Text('Expandable Live Activity Card'),
                      subtitle: const Text(
                        'Tap to expand with auto-themed DynamicPillButtons',
                      ),
                      onTap: _showExpandableOrderCard,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.timer_outlined),
                      title: const Text('Live Countdown Timer Pill'),
                      subtitle: const Text('DynamicPill.timer() with progress'),
                      onTap: _triggerTimerDemo,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.music_note_rounded),
                      title: const Text('Custom Now Playing Island'),
                      subtitle:
                          const Text('Uses customBuilder + expandedChild'),
                      onTap: _triggerNowPlayingPill,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.layers_outlined),
                      title: const Text('Burst 3 Queued Notifications'),
                      subtitle: const Text('Try with Stack or Enqueue mode'),
                      onTap: _burstQueueDemo,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: const Text('Undo Action Toast + Countdown Bar'),
                      subtitle: const Text('Hover or expand to pause timer'),
                      onTap: () => DynamicPill.info(
                        'Archived 3 messages',
                        actionLabel: 'Undo',
                        showCountdown: true,
                        onAction: () =>
                            DynamicPill.success('Restored 3 messages'),
                        dismissOnAction: false,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary text that follows the active pill theme, so it stays readable
/// on dark, light, and glass surfaces.
class _MutedText extends StatelessWidget {
  const _MutedText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: DynamicPillTheme.of(context).subtitleColor,
      ),
    );
  }
}
