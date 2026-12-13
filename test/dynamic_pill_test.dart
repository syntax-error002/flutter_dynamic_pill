import 'dart:async';

import 'package:dynamic_pill/dynamic_pill.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    DynamicPill.reset();
  });

  PageRoute<T> testRouteBuilder<T>(
    RouteSettings settings,
    WidgetBuilder builder,
  ) {
    return PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, anim1, anim2) => builder(context),
    );
  }

  Widget wrapWithScope({
    required Widget home,
    DynamicPillController? controller,
    DynamicPillTheme? theme,
    AlignmentGeometry alignment = Alignment.topCenter,
    DynamicPillQueueMode queueMode = DynamicPillQueueMode.replace,
    bool avoidKeyboard = true,
  }) {
    return WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: testRouteBuilder,
      builder: (context, child) => DynamicPillScope(
        controller: controller,
        theme: theme,
        alignment: alignment,
        queueMode: queueMode,
        avoidKeyboard: avoidKeyboard,
        child: child!,
      ),
      home: home,
    );
  }

  group('DynamicPill facade & lifecycle', () {
    testWidgets('throws helpful StateError when no scope is mounted',
        (tester) async {
      DynamicPill.reset();
      expect(
        () => DynamicPill.info('Hello'),
        throwsA(isA<StateError>()),
      );
    });

    testWidgets('shows and auto-dismisses transient pill after duration',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const Center(child: Text('Body'))),
      );

      DynamicPill.success(
        'Saved',
        subtitle: 'Profile updated',
        duration: const Duration(seconds: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(DynamicPill.isVisible, isTrue);
      expect(DynamicPill.currentEntry?.title, 'Saved');
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Profile updated'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));

      expect(DynamicPill.isVisible, isFalse);
      expect(find.text('Saved'), findsNothing);
    });

    testWidgets('hidden overlay does not block taps on underlying widgets',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrapWithScope(
          home: Align(
            alignment: Alignment.topCenter,
            child: GestureDetector(
              onTap: () => tapped = true,
              child: const SizedBox(
                width: 120,
                height: 48,
                child: Center(child: Text('Tap Me')),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      await tester.pump();

      expect(tapped, isTrue);
    });
  });

  group('DynamicPill.run & runSafely (promise morphing)', () {
    testWidgets('morphs loading -> success and returns result', (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      final completer = Completer<int>();
      final future = DynamicPill.run<int>(
        'Uploading…',
        () => completer.future,
        onSuccess: (count) => 'Uploaded $count files',
        onSuccessSubtitle: (count) => '$count/5 complete',
        resultDuration: const Duration(seconds: 2),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Uploading…'), findsOneWidget);

      completer.complete(5);
      final value = await future;
      expect(value, 5);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Uploaded 5 files'), findsOneWidget);
      expect(find.text('5/5 complete'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Uploaded 5 files'), findsNothing);
    });

    testWidgets('morphs loading -> error and rethrows', (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      final completer = Completer<void>();
      final future = DynamicPill.run<void>(
        'Saving…',
        () => completer.future,
        onError: (_) => 'Save failed',
        resultDuration: const Duration(seconds: 2),
      );

      await tester.pump();
      completer.completeError(StateError('boom'));

      await expectLater(future, throwsA(isA<StateError>()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Save failed'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('runSafely catches errors and returns null', (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      final result = await DynamicPill.runSafely<String>(
        'Fetching…',
        () async => throw Exception('offline'),
        errorTitle: 'Offline',
        errorSubtitle: 'Check your connection',
        resultDuration: const Duration(seconds: 2),
      );

      expect(result, isNull);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Check your connection'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('does not overwrite newer pill if replaced mid-flight',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      final completer = Completer<String>();
      final future = DynamicPill.run<String>(
        'First task…',
        () => completer.future,
        successTitle: 'First done',
      );
      await tester.pump();

      DynamicPill.info('Newer notice', duration: null);
      await tester.pump();

      completer.complete('ok');
      await future;
      await tester.pump();

      expect(find.text('Newer notice'), findsOneWidget);
      expect(find.text('First done'), findsNothing);
    });
  });

  group('Progress stream, countdown & expandable card', () {
    testWidgets('listens to progressStream and clamps values', (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrapWithScope(
          controller: controller,
          home: const SizedBox.expand(),
        ),
      );

      final streamController = StreamController<double>();
      addTearDown(streamController.close);

      controller.loading(
        'Downloading',
        progress: 0.0,
        progressStream: streamController.stream,
      );
      await tester.pump();

      streamController.add(0.45);
      await tester.pump();
      expect(controller.currentEntry?.progress, 0.45);

      streamController.add(1.8);
      await tester.pump();
      expect(controller.currentEntry?.progress, 1.0);
    });

    testWidgets('subtitle-only updateProgress does not swap title text widget',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.loading(
        'Uploading bundle',
        progress: 0.1,
        subtitle: 'Starting…',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final titleElementBefore = tester.element(find.text('Uploading bundle'));

      DynamicPill.updateProgress(0.5, subtitle: 'Halfway there');
      await tester.pump();

      final titleElementAfter = tester.element(find.text('Uploading bundle'));
      expect(identical(titleElementBefore, titleElementAfter), isTrue);
      expect(find.text('Halfway there'), findsOneWidget);
    });

    testWidgets('tapping pill toggles expandedChild and pauses auto-dismiss',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.show(
        const DynamicPillEntry(
          tone: DynamicPillTone.info,
          title: 'Rider arriving',
          duration: Duration(seconds: 2),
          showCountdown: true,
          expandedChild: Text('Order #99 details'),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Order #99 details'), findsNothing);

      await tester.tap(find.text('Rider arriving'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(DynamicPill.isExpanded, isTrue);
      expect(find.text('Order #99 details'), findsOneWidget);

      // Should remain visible past initial 2s duration while expanded.
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Order #99 details'), findsOneWidget);

      // Collapse again -> resumes timer and dismisses after remaining time.
      await tester.tap(find.text('Rider arriving'));
      await tester.pump();
      expect(DynamicPill.isExpanded, isFalse);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rider arriving'), findsNothing);
    });

    testWidgets('DynamicPill.timer ticks and transitions on completion',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.timer(
        'OTP Expires',
        duration: const Duration(seconds: 2),
        completedTitle: 'OTP Expired',
        completedDuration: const Duration(seconds: 1),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('OTP Expires'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('OTP Expired'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('OTP Expired'), findsNothing);
    });
  });

  group('Entry IDs, queues & stacking', () {
    testWidgets('matching entry id updates in place and dismiss(id) targets id',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.show(
        const DynamicPillEntry(
          id: 'sync-job',
          tone: DynamicPillTone.info,
          title: 'Syncing',
          duration: null,
          expandedChild: Text('Details'),
          initiallyExpanded: true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(DynamicPill.isExpanded, isTrue);

      DynamicPill.show(
        const DynamicPillEntry(
          id: 'sync-job',
          tone: DynamicPillTone.success,
          title: 'Synced',
          duration: null,
          expandedChild: Text('Details'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Synced'), findsOneWidget);
      expect(DynamicPill.isExpanded, isTrue);

      final updated = DynamicPill.updateById(
        'sync-job',
        (current) => current.copyWith(subtitle: 'All 12 items up to date'),
      );
      expect(updated, isTrue);
      await tester.pump();
      expect(find.text('All 12 items up to date'), findsOneWidget);

      // Dismissing unrelated id is a no-op.
      DynamicPill.dismiss(id: 'other-id');
      await tester.pump();
      expect(DynamicPill.isVisible, isTrue);

      // Dismissing matching id hides the pill.
      DynamicPill.dismiss(id: 'sync-job');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(DynamicPill.isVisible, isFalse);
    });

    testWidgets('enqueue and stack modes queue entries FIFO and show +N badge',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(
          queueMode: DynamicPillQueueMode.stack,
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.info('First', duration: const Duration(seconds: 1));
      DynamicPill.success('Second', duration: const Duration(seconds: 1));
      DynamicPill.warning('Third', duration: const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('First'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      expect(DynamicPill.queueCount, 2);

      // First expires -> Second promotes.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);

      // Clear remaining queue and dismiss all.
      DynamicPill.clearQueue();
      await tester.pump();
      expect(DynamicPill.queueCount, 0);

      DynamicPill.dismissAll();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(DynamicPill.isVisible, isFalse);
    });
  });

  group('Actions, swipe dismissal, glass theme & buttons', () {
    testWidgets('inline action button fires callback and dismisses by default',
        (tester) async {
      var undone = false;
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.info(
        'Item deleted',
        actionLabel: 'Undo',
        onAction: () => undone = true,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(undone, isTrue);
      expect(find.text('Item deleted'), findsNothing);
    });

    testWidgets('swipe up dismisses top-aligned dismissible pill smoothly',
        (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.show(
        DynamicPillEntry(
          tone: DynamicPillTone.success,
          title: 'Swipe me',
          duration: null,
          onDismissed: () => dismissed = true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.fling(find.text('Swipe me'), const Offset(0, -120), 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(dismissed, isTrue);
      expect(find.text('Swipe me'), findsNothing);
    });

    testWidgets('loading pill is not swipe-dismissible by default',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.loading('Processing payment');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.fling(
        find.text('Processing payment'),
        const Offset(0, -120),
        800,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Processing payment'), findsOneWidget);
    });

    testWidgets('DynamicPillTheme.glass applies BackdropFilter blur',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(
          theme: DynamicPillTheme.glass,
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.info('Frosted glass', duration: null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('DynamicPillButton and customBuilder render inside theme scope',
        (tester) async {
      var filledTapped = false;
      var outlinedTapped = false;

      await tester.pumpWidget(
        wrapWithScope(
          theme: DynamicPillTheme.light,
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.show(
        DynamicPillEntry(
          tone: DynamicPillTone.info,
          title: 'Ignored title',
          initiallyExpanded: true,
          duration: null,
          customBuilder: (_, entry, isExpanded) =>
              Text('Custom:${entry.tone.name}:$isExpanded'),
          expandedChild: Row(
            children: [
              DynamicPillButton.outlined(
                label: 'Later',
                onPressed: () => outlinedTapped = true,
              ),
              const SizedBox(width: 8),
              DynamicPillButton.filled(
                label: 'Confirm',
                onPressed: () => filledTapped = true,
              ),
            ],
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Custom:info:true'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.tap(find.text('Confirm'));
      expect(outlinedTapped, isTrue);
      expect(filledTapped, isTrue);
    });

    test('DynamicPillTheme.lerp interpolates smoothly including backdropBlur',
        () {
      final mid = DynamicPillTheme.lerp(
        DynamicPillTheme.dark,
        DynamicPillTheme.glass,
        0.5,
      );
      expect(mid.backgroundColor, isNotNull);
      expect(mid.foregroundColor, isNotNull);
      expect(mid.backdropBlur, closeTo(10.0, 0.01));
    });
  });

  group('Regression & edge-case guards', () {
    test('ignores NaN and Infinity in updateProgress without jumping to 100%',
        () {
      final c = DynamicPillController();
      addTearDown(c.dispose);

      c.loading('Uploading', progress: 0.4);
      c.updateProgress(double.nan);
      expect(c.currentEntry?.progress, 0.4);

      c.updateProgress(double.infinity);
      expect(c.currentEntry?.progress, 0.4);
    });

    testWidgets(
        'panning a dismissible:false pill does not freeze its auto-dismiss timer',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.show(
        const DynamicPillEntry(
          tone: DynamicPillTone.info,
          title: 'Locked pill',
          dismissible: false,
          duration: Duration(seconds: 2),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.drag(find.text('Locked pill'), const Offset(0, -30));
      await tester.pump();

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Locked pill'), findsNothing);
    });

    testWidgets(
        'nested DynamicPillScope restores outer global controller when popped',
        (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: testRouteBuilder,
          builder: (context, child) => DynamicPillScope(child: child!),
          home: Builder(
            builder: (context) => Center(
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    PageRouteBuilder<void>(
                      pageBuilder: (routeContext, anim1, anim2) =>
                          const DynamicPillScope(
                        child: Center(child: Text('Inner')),
                      ),
                    ),
                  );
                },
                child: const SizedBox(
                  width: 100,
                  height: 48,
                  child: Center(child: Text('Push')),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push'));
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();

      DynamicPill.success('Back home', duration: null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Back home'), findsOneWidget);
    });

    testWidgets('DynamicPillTheme.merge preserves DynamicPillThemeScope fields',
        (tester) async {
      DynamicPillTheme? resolved;
      const customRed = Color(0xFFE53935);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: testRouteBuilder,
          builder: (context, child) => DynamicPillThemeScope(
            theme: const DynamicPillTheme(
              compactBorderRadius: 12.0,
              elevation: 4.0,
            ),
            child: Builder(
              builder: (innerContext) {
                resolved = DynamicPillTheme.resolve(
                  innerContext,
                  const DynamicPillTheme(backgroundColor: customRed),
                );
                return child!;
              },
            ),
          ),
          home: const SizedBox.expand(),
        ),
      );

      expect(resolved!.backgroundColor, customRed);
      expect(resolved!.compactBorderRadius, 12.0);
      expect(resolved!.elevation, 4.0);
    });

    testWidgets(
        'tall expandedChild and 2.0x textScale on small screens do not overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: testRouteBuilder,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: DynamicPillScope(child: child!),
          ),
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.show(
        DynamicPillEntry(
          tone: DynamicPillTone.loading,
          title: 'Synchronizing very long enterprise workspace backup file',
          subtitle: 'Attempting reconnect to primary cluster node',
          progress: 0.64,
          actionLabel: 'Cancel',
          onAction: () {},
          initiallyExpanded: true,
          duration: null,
          expandedChild: const SizedBox(height: 500, child: Text('Tall body')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow 100px parent scope renders without overflow',
        (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: testRouteBuilder,
          home: Center(
            child: SizedBox(
              width: 100,
              height: 200,
              child: DynamicPillScope(
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

      DynamicPill.info(
        'Very long title in narrow container',
        actionLabel: 'Undo',
        onAction: () {},
        duration: null,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
    });

    testWidgets('bottom-aligned pill shifts up above keyboard viewInsets',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapWithScope(
          alignment: Alignment.bottomCenter,
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.info('Above keyboard', duration: null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final rect = tester.getRect(find.text('Above keyboard'));
      expect(rect.bottom, lessThan(500));
    });

    testWidgets('reduce motion snaps entrance without exceptions',
        (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: testRouteBuilder,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: DynamicPillScope(child: child!),
          ),
          home: const SizedBox.expand(),
        ),
      );

      DynamicPill.success('Instant', duration: null);
      await tester.pump();
      expect(find.text('Instant'), findsOneWidget);
      DynamicPill.dismiss();
      await tester.pump();
      expect(find.text('Instant'), findsNothing);
    });

    testWidgets('mid-exit re-show preserves opacity instead of snapping to 0',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.info('First', duration: null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      DynamicPill.dismiss();
      await tester.pump(const Duration(milliseconds: 110));

      DynamicPill.info('Second', duration: null);
      await tester.pump();

      final opacity = tester.widget<Opacity>(
        find
            .descendant(
              of: find.byType(DynamicPillScope),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, greaterThan(0.2));
    });

    testWidgets(
        'replacing expanded pill with compact pill animates collapse smoothly',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const SizedBox.expand()),
      );

      DynamicPill.show(
        const DynamicPillEntry(
          tone: DynamicPillTone.success,
          title: 'Expanded first',
          initiallyExpanded: true,
          duration: null,
          expandedChild: SizedBox(height: 150, child: Text('Details')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Details'), findsOneWidget);

      DynamicPill.info('Now compact', duration: null);
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Details'), findsNothing);
    });
  });

  group('Queue, timer & run correctness', () {
    testWidgets('queued timer() never mutates the active pill', (tester) async {
      final controller =
          DynamicPillController(queueMode: DynamicPillQueueMode.enqueue);
      addTearDown(controller.dispose);

      controller.info('Active', duration: null, haptics: false);
      controller.timer(
        'Countdown',
        duration: const Duration(seconds: 1),
        completedTitle: 'Countdown done',
        haptics: false,
      );
      await tester.pump(const Duration(seconds: 2));

      expect(controller.currentEntry!.title, 'Active');
      expect(controller.currentEntry!.subtitle, isNull);
      expect(controller.currentEntry!.progress, isNull);

      controller.dismiss();
      expect(controller.currentEntry!.title, 'Countdown');
      await tester.pump(const Duration(milliseconds: 1200));
      expect(controller.currentEntry!.title, 'Countdown done');
      await tester.pump(const Duration(seconds: 4));
      expect(controller.isVisible, isFalse);
    });

    testWidgets('run() in enqueue mode without id never leaves a stuck pill',
        (tester) async {
      final controller =
          DynamicPillController(queueMode: DynamicPillQueueMode.enqueue);
      addTearDown(controller.dispose);

      controller.info('Active',
          duration: const Duration(seconds: 1), haptics: false);
      await controller.run('Saving', () async => 1, haptics: false);
      expect(controller.queue.single.tone, DynamicPillTone.success);

      await tester.pump(const Duration(seconds: 2));
      expect(controller.currentEntry!.title, 'Done');
      await tester.pump(const Duration(seconds: 4));
      expect(controller.isVisible, isFalse);
    });

    testWidgets('run() still morphs after an in-place update of its id',
        (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);
      final task = Completer<int>();

      final future = controller.run('Uploading', () => task.future, id: 'job');
      controller.loading('Uploading', id: 'job', progress: 0.5);
      task.complete(1);
      await future;

      expect(controller.currentEntry!.tone, DynamicPillTone.success);
      expect(controller.currentEntry!.id, 'job');

      // Let the success pill auto-dismiss so no timer outlives the test.
      await tester.pump(const Duration(seconds: 4));
      expect(controller.isVisible, isFalse);
    });

    testWidgets('timer() with zero duration and no completion shows nothing',
        (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);
      controller.info('Keep me', duration: null, haptics: false);
      controller.timer('Instant',
          duration: Duration.zero,
          queueMode: DynamicPillQueueMode.enqueue,
          haptics: false);
      expect(controller.currentEntry!.title, 'Keep me');
      expect(controller.queueCount, 0);
    });

    test('updateProgress with id never touches an unrelated pill', () {
      final controller =
          DynamicPillController(queueMode: DynamicPillQueueMode.enqueue);
      addTearDown(controller.dispose);

      controller.info('Unrelated', duration: null, haptics: false);
      controller.loading('Upload', id: 'up', haptics: false);
      controller.updateProgress(0.4, id: 'up', subtitle: '40%');

      expect(controller.currentEntry!.progress, isNull);
      expect(controller.currentEntry!.subtitle, isNull);
      expect(controller.queue.single.progress, 0.4);
      expect(controller.queue.single.subtitle, '40%');

      controller.updateProgress(0.9, id: 'missing');
      expect(controller.currentEntry!.progress, isNull);
    });

    test('in-place show() keeps a single-subscription progress stream', () {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);
      final stream = StreamController<double>();
      addTearDown(stream.close);

      controller.loading('Sync', id: 's', progressStream: stream.stream);
      expect(
        () => controller.show(
          controller.currentEntry!.copyWith(title: 'Sync (2/3)'),
        ),
        returnsNormally,
      );
    });
  });

  group('Pause holds & countdown sync', () {
    testWidgets('removing expandedChild while expanded releases the timer',
        (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);

      controller.show(
        const DynamicPillEntry(
          title: 'Card',
          expandedChild: SizedBox(),
          duration: Duration(seconds: 1),
          haptics: false,
        ),
      );
      controller.expand();
      expect(controller.isPaused, isTrue);

      controller.updateEntry(
        (e) => const DynamicPillEntry(
          title: 'Card',
          duration: Duration(seconds: 1),
          haptics: false,
        ),
      );
      expect(controller.isPaused, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.isVisible, isFalse);
    });

    testWidgets('collapse keeps an explicit pauseTimer hold', (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);

      controller.show(
        const DynamicPillEntry(
          title: 'Card',
          expandedChild: SizedBox(),
          duration: Duration(seconds: 1),
          haptics: false,
        ),
      );
      controller.pauseTimer();
      controller.expand();
      controller.collapse();
      await tester.pump(const Duration(seconds: 2));
      expect(controller.isVisible, isTrue);

      controller.resumeTimer();
      await tester.pump(const Duration(seconds: 2));
      expect(controller.isVisible, isFalse);
    });

    test('updateEntry(resetTimer: true) advances timerEpoch', () {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);
      controller.info('Hello', haptics: false);
      final epoch = controller.timerEpoch;
      controller.updateEntry((e) => e, resetTimer: true);
      expect(controller.timerEpoch, epoch + 1);
    });

    testWidgets('hovering keeps a replacement pill on screen', (tester) async {
      await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));

      DynamicPill.info('First', duration: const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: tester.getCenter(find.text('First')));
      await tester.pump();

      DynamicPill.info('Second', duration: const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(DynamicPill.currentEntry?.title, 'Second');

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(DynamicPill.isVisible, isFalse);
    });

    test('DynamicPillTheme has value equality', () {
      // merge() builds fresh (non-canonical) instances on every call.
      final a = DynamicPillTheme.dark.merge(
        const DynamicPillTheme(backgroundColor: Color(0xFF101010)),
      );
      final b = DynamicPillTheme.dark.merge(
        const DynamicPillTheme(backgroundColor: Color(0xFF101010)),
      );
      expect(identical(a, b), isFalse);
      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
      expect(a == DynamicPillTheme.dark, isFalse);
    });
  });

  group('UI/UX polish', () {
    testWidgets('compact pill hugs short content instead of max width',
        (tester) async {
      await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));
      DynamicPill.success('Saved', duration: null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final short = tester.getSize(find.byType(DecoratedBox).first).width;

      DynamicPill.success(
        'A considerably longer confirmation title',
        duration: null,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final long = tester.getSize(find.byType(DecoratedBox).first).width;

      expect(short, lessThan(DynamicPillTheme.dark.compactMaxWidth - 60));
      expect(long, greaterThan(short));
      expect(tester.takeException(), isNull);
    });

    testWidgets('screen readers get one label and a separate action button',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));
      DynamicPill.info(
        'Saved',
        subtitle: 'Profile updated',
        actionLabel: 'Undo',
        onAction: () {},
        duration: null,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        find.bySemanticsLabel('Saved. Profile updated'),
        findsOneWidget,
      );
      final undo = tester.getSemantics(find.text('Undo'));
      expect(undo.label, 'Undo');
      expect(undo.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets('progress pills keep volatile subtitles out of the label',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));
      DynamicPill.loading('Uploading',
          subtitle: '12% • 4 MB/s', progress: 0.12);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final node = tester.getSemantics(find.bySemanticsLabel('Uploading'));
      expect(node.value, '12%');
      semantics.dispose();
    });

    testWidgets('countdown bar hides while expanded', (tester) async {
      await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));
      DynamicPill.show(
        const DynamicPillEntry(
          title: 'Card',
          showCountdown: true,
          expandedChild: SizedBox(height: 40),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
          find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == 'PillCountdownBar'),
          findsOneWidget);

      DynamicPill.expand();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
          find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == 'PillCountdownBar'),
          findsNothing);
    });

    test('omitted duration depends on tone', () {
      expect(
        const DynamicPillEntry(title: 'x', tone: DynamicPillTone.loading)
            .duration,
        isNull,
      );
      expect(
        const DynamicPillEntry(title: 'x', tone: DynamicPillTone.error)
            .duration,
        DynamicPillEntry.errorDuration,
      );
      expect(
        const DynamicPillEntry(title: 'x').duration,
        DynamicPillEntry.defaultDuration,
      );
      expect(
        const DynamicPillEntry(
          title: 'x',
          tone: DynamicPillTone.loading,
          duration: Duration(seconds: 1),
        ).duration,
        const Duration(seconds: 1),
      );
      expect(
        const DynamicPillEntry(title: 'x', duration: null).duration,
        isNull,
      );
    });

    testWidgets('DynamicPillTheme.of resolves inside expanded content',
        (tester) async {
      DynamicPillTheme? seen;
      await tester.pumpWidget(
        wrapWithScope(
          home: const SizedBox.expand(),
          theme: DynamicPillTheme.light,
        ),
      );
      DynamicPill.show(
        DynamicPillEntry(
          title: 'Card',
          initiallyExpanded: true,
          duration: null,
          expandedChild: Builder(
            builder: (context) {
              seen = DynamicPillTheme.of(context);
              return const SizedBox(height: 10);
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(seen?.backgroundColor, DynamicPillTheme.light.backgroundColor);
    });
  });

  group('Action button sizing', () {
    for (final title in ['Payment declined', 'A much longer title here']) {
      testWidgets('action label is never truncated in a hugging pill: $title',
          (tester) async {
        await tester.pumpWidget(wrapWithScope(home: const SizedBox.expand()));
        DynamicPill.error(
          title,
          actionLabel: 'Retry',
          onAction: () {},
          duration: null,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final paragraph =
            tester.renderObject<RenderParagraph>(find.text('Retry'));
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
          paragraph.size.width,
          closeTo(paragraph.getMaxIntrinsicWidth(double.infinity), 0.5),
        );
      });
    }
  });
}
