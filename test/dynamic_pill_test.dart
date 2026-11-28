import 'dart:async';

import 'package:dynamic_pill/dynamic_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    DynamicPill.reset();
  });

  Widget wrapWithScope({
    required Widget home,
    DynamicPillController? controller,
    DynamicPillTheme? theme,
    AlignmentGeometry alignment = Alignment.topCenter,
  }) {
    return MaterialApp(
      builder: (context, child) => DynamicPillScope(
        controller: controller,
        theme: theme,
        alignment: alignment,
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
        wrapWithScope(home: const Scaffold(body: Text('Body'))),
      );

      DynamicPill.success(
        'Saved',
        subtitle: 'Profile updated',
        duration: const Duration(seconds: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Profile updated'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Saved'), findsNothing);
    });

    testWidgets('hidden overlay does not block taps on underlying widgets',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrapWithScope(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: ElevatedButton(
                onPressed: () => tapped = true,
                child: const Text('Tap Me'),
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

  group('DynamicPill.run (promise morphing)', () {
    testWidgets('morphs loading -> success and returns result', (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
      );

      final completer = Completer<int>();
      final future = DynamicPill.run<int>(
        'Uploading…',
        () => completer.future,
        onSuccess: (count) => 'Uploaded $count files',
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

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Uploaded 5 files'), findsNothing);
    });

    testWidgets('morphs loading -> error and rethrows', (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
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

    testWidgets('does not overwrite newer pill if replaced mid-flight',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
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

  group('Progress stream & expandable card', () {
    testWidgets('listens to progressStream and clamps values', (tester) async {
      final controller = DynamicPillController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrapWithScope(
          controller: controller,
          home: const Scaffold(body: SizedBox()),
        ),
      );

      final streamController = StreamController<double>();
      addTearDown(streamController.close);

      controller.loading('Downloading',
          progressStream: streamController.stream);
      await tester.pump();

      streamController.add(0.45);
      await tester.pump();
      expect(controller.currentEntry?.progress, 0.45);

      streamController.add(1.8);
      await tester.pump();
      expect(controller.currentEntry?.progress, 1.0);
    });

    testWidgets('tapping pill toggles expandedChild and pauses auto-dismiss',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
      );

      DynamicPill.show(
        const DynamicPillEntry(
          tone: DynamicPillTone.info,
          title: 'Rider arriving',
          duration: Duration(seconds: 2),
          expandedChild: Text('Order #99 details'),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Order #99 details'), findsNothing);

      await tester.tap(find.text('Rider arriving'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Order #99 details'), findsOneWidget);

      // Should remain visible past initial 2s duration while expanded.
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Order #99 details'), findsOneWidget);

      // Collapse again -> resumes timer and dismisses after remaining time.
      await tester.tap(find.text('Rider arriving'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rider arriving'), findsNothing);
    });
  });

  group('Actions, swipe dismissal & theme', () {
    testWidgets('inline action button fires callback and dismisses by default',
        (tester) async {
      var undone = false;
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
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

    testWidgets('swipe up dismisses top-aligned dismissible pill',
        (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        wrapWithScope(home: const Scaffold(body: SizedBox())),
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
        wrapWithScope(home: const Scaffold(body: SizedBox())),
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

    test('DynamicPillTheme.lerp interpolates smoothly', () {
      final mid = DynamicPillTheme.dark.lerp(DynamicPillTheme.light, 0.5);
      expect(mid.backgroundColor, isNotNull);
      expect(mid.foregroundColor, isNotNull);
    });
  });
}
