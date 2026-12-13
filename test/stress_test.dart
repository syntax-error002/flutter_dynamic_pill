import 'dart:async';
import 'package:dynamic_pill/dynamic_pill.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

PageRoute<T> _route<T>(RouteSettings s, WidgetBuilder b) =>
    PageRouteBuilder<T>(settings: s, pageBuilder: (c, a, b2) => b(c));

Widget app(DynamicPillQueueMode mode, {DynamicPillTheme? theme}) => WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: _route,
      builder: (c, child) =>
          DynamicPillScope(queueMode: mode, theme: theme, child: child!),
      home: const SizedBox.expand(),
    );

void main() {
  tearDown(DynamicPill.reset);

  for (final mode in DynamicPillQueueMode.values) {
    testWidgets('stress: spam mixed API in $mode', (tester) async {
      await tester.pumpWidget(app(mode, theme: DynamicPillTheme.glass));
      final futures = <Future<Object?>>[];
      for (var i = 0; i < 40; i++) {
        switch (i % 8) {
          case 0:
            DynamicPill.info('info $i', id: i.isEven ? 'a' : null);
          case 1:
            futures.add(DynamicPill.runSafely(
                'run $i',
                () => Future<int>.delayed(Duration(milliseconds: 50 * (i % 5)),
                        () {
                      if (i % 3 == 0) throw StateError('x');
                      return i;
                    })));
          case 2:
            DynamicPill.timer('timer $i',
                duration: const Duration(milliseconds: 700),
                completedTitle: i % 4 == 2 ? 'done $i' : null);
          case 3:
            DynamicPill.show(DynamicPillEntry(
              title: 'card $i',
              expandedChild: const SizedBox(height: 80),
              initiallyExpanded: true,
              showCountdown: true,
            ));
          case 4:
            DynamicPill.updateProgress(0.5, id: 'missing');
            DynamicPill.updateProgress(double.nan);
          case 5:
            DynamicPill.toggleExpanded();
          case 6:
            DynamicPill.dismiss();
          case 7:
            DynamicPill.loading('load $i',
                progressStream: Stream<double>.periodic(
                    const Duration(milliseconds: 30), (n) => n / 10).take(12));
        }
        await tester.pump(const Duration(milliseconds: 37));
      }
      await Future.wait(futures.map((f) => f.catchError((_) => null)));
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (DynamicPill.currentEntry?.tone == DynamicPillTone.loading) {
          DynamicPill.dismissAll();
        }
      }
      expect(tester.takeException(), isNull);
      DynamicPill.dismissAll();
      await tester.pump(const Duration(seconds: 1));
      expect(DynamicPill.isVisible, isFalse);
    });
  }

  testWidgets('hover + tap expand/collapse + exit dismisses', (tester) async {
    await tester.pumpWidget(app(DynamicPillQueueMode.replace));
    DynamicPill.show(const DynamicPillEntry(
        title: 'Hover me',
        expandedChild: SizedBox(height: 60),
        duration: Duration(seconds: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('Hover me')));
    await tester.pump();
    await tester.tap(find.text('Hover me'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    expect(DynamicPill.isExpanded, isTrue);
    await tester.tap(find.text('Hover me'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 2));
    expect(DynamicPill.isVisible, isTrue, reason: 'still hovered');
    await mouse.moveTo(const Offset(1, 500));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(DynamicPill.isVisible, isFalse);
    await mouse.removePointer();
  });

  testWidgets('swipe dismiss with stacked queue shows next cleanly',
      (tester) async {
    await tester.pumpWidget(app(DynamicPillQueueMode.stack));
    DynamicPill.info('One', duration: null);
    DynamicPill.info('Two', duration: null);
    DynamicPill.info('Three', duration: null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final before = tester.getTopLeft(find.text('One'));
    await tester.drag(find.text('One'), const Offset(0, -120));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(DynamicPill.currentEntry!.title, 'Two');
    final after = tester.getTopLeft(find.text('Two'));
    expect((after - before).distance, lessThan(30));
    expect(tester.takeException(), isNull);
  });
}
