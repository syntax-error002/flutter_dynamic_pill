import 'dart:async';

import 'package:dynamic_pill/dynamic_pill.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const DynamicPillExampleApp());
}

class DynamicPillExampleApp extends StatefulWidget {
  const DynamicPillExampleApp({super.key});

  @override
  State<DynamicPillExampleApp> createState() => _DynamicPillExampleAppState();
}

class _DynamicPillExampleAppState extends State<DynamicPillExampleApp> {
  Alignment _alignment = Alignment.topCenter;
  bool _lightPill = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'dynamic_pill Demo',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2563EB),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return DynamicPillScope(
          alignment: _alignment,
          theme: _lightPill ? DynamicPillTheme.light : DynamicPillTheme.dark,
          child: child!,
        );
      },
      home: DemoHomePage(
        isBottom: _alignment == Alignment.bottomCenter,
        isLightPill: _lightPill,
        onTogglePosition: () {
          setState(() {
            _alignment = _alignment == Alignment.topCenter
                ? Alignment.bottomCenter
                : Alignment.topCenter;
          });
        },
        onTogglePillTheme: () {
          setState(() => _lightPill = !_lightPill);
        },
      ),
    );
  }
}

class DemoHomePage extends StatelessWidget {
  const DemoHomePage({
    super.key,
    required this.isBottom,
    required this.isLightPill,
    required this.onTogglePosition,
    required this.onTogglePillTheme,
  });

  final bool isBottom;
  final bool isLightPill;
  final VoidCallback onTogglePosition;
  final VoidCallback onTogglePillTheme;

  Future<void> _runPromiseDemo({required bool shouldFail}) async {
    try {
      await DynamicPill.run<String>(
        'Syncing workspace…',
        () async {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (shouldFail) {
            throw Exception('Network timeout');
          }
          return '42 files synced';
        },
        onSuccess: (summary) => summary,
        onError: (_) => 'Sync failed — Retry later',
      );
    } catch (_) {
      // Handled visually by DynamicPill.run.
    }
  }

  void _startStreamUpload() {
    late StreamController<double> controller;
    controller = StreamController<double>();

    DynamicPill.loading(
      'Uploading build.ipa',
      subtitle: 'Preparing bundle…',
      progress: 0.0,
      progressStream: controller.stream,
    );

    var step = 0;
    Timer.periodic(const Duration(milliseconds: 180), (timer) {
      step++;
      final progress = (step / 12).clamp(0.0, 1.0);
      controller.add(progress);
      DynamicPill.updateProgress(
        progress,
        subtitle: '${(progress * 100).round()}% uploaded',
      );
      if (step >= 12) {
        timer.cancel();
        controller.close();
        DynamicPill.success(
          'Upload complete',
          subtitle: 'Ready for review',
        );
      }
    });
  }

  void _showExpandableOrderCard() {
    DynamicPill.show(
      DynamicPillEntry(
        tone: DynamicPillTone.info,
        title: 'Rider arriving in 4 min',
        subtitle: 'Tap to view order details',
        duration: const Duration(seconds: 8),
        expandedChild: Theme(
          data: ThemeData(
            brightness: isLightPill ? Brightness.light : Brightness.dark,
            colorSchemeSeed: const Color(0xFF38BDF8),
            useMaterial3: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Order #4829 • Artisan Coffee Co.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                '2x Flat White, 1x Almond Croissant',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () {
                        DynamicPill.info('Calling rider…');
                      },
                      child: const Text('Call Rider'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: DynamicPill.dismiss,
                      child: const Text('Got it'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('dynamic_pill Showcase'),
        actions: [
          IconButton(
            tooltip: isBottom ? 'Pin to top' : 'Pin to bottom',
            onPressed: onTogglePosition,
            icon: Icon(
              isBottom ? Icons.vertical_align_top : Icons.vertical_align_bottom,
            ),
          ),
          IconButton(
            tooltip: isLightPill ? 'Dark pill theme' : 'Light pill theme',
            onPressed: onTogglePillTheme,
            icon: Icon(isLightPill ? Icons.dark_mode : Icons.light_mode),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Tap any scenario below to watch the pill morph smoothly:',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => DynamicPill.success(
                  'Copied to clipboard',
                  subtitle: 'https://pub.dev/packages/dynamic_pill',
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Success'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => DynamicPill.info(
                  'AirPods Connected',
                  subtitle: 'Battery 92%',
                ),
                icon: const Icon(Icons.info_outline),
                label: const Text('Info'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => DynamicPill.warning(
                  'Low disk space',
                  subtitle: '1.2 GB remaining',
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
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Promise Morph (Loading → Success)'),
                  subtitle: const Text('Uses DynamicPill.run()'),
                  onTap: () => _runPromiseDemo(shouldFail: false),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_off),
                  title: const Text('Promise Morph (Loading → Error)'),
                  subtitle: const Text('Automatic error handling'),
                  onTap: () => _runPromiseDemo(shouldFail: true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: const Text('Live Upload Progress Stream'),
                  subtitle: const Text('Determinate progress bar + stream'),
                  onTap: _startStreamUpload,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delivery_dining),
                  title: const Text('Expandable Live Activity Card'),
                  subtitle: const Text('Tap the pill to expand & pause timer'),
                  onTap: _showExpandableOrderCard,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Undo Action Toast'),
                  subtitle: const Text('Instant inline undo pill'),
                  onTap: () => DynamicPill.info(
                    'Archived 3 messages',
                    actionLabel: 'Undo',
                    onAction: () => DynamicPill.success('Restored 3 messages'),
                    dismissOnAction: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
