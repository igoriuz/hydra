import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydra/hydra.dart';

Widget _host(double width, HydraTransition? transition) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, 800)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: HydraWidget(
        transition: transition,
        mini: const Text('mini'),
        large: const Text('large'),
      ),
    ),
  );
}

void main() {
  group('HydraTransition', () {
    testWidgets('swaps instantly without a transition', (tester) async {
      await tester.pumpWidget(_host(300, null));
      await tester.pumpWidget(_host(1400, null));

      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(find.text('mini'), findsNothing);
      expect(find.text('large'), findsOneWidget);
    });

    testWidgets('fade shows both widgets until it finished', (tester) async {
      const transition = HydraTransition.fade();

      await tester.pumpWidget(_host(300, transition));
      await tester.pumpWidget(_host(1400, transition));
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('mini'), findsOneWidget);
      expect(find.text('large'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('mini'), findsNothing);
      expect(find.text('large'), findsOneWidget);
    });

    testWidgets('does not animate while the widget stays the same', (
      tester,
    ) async {
      const transition = HydraTransition.fade();

      await tester.pumpWidget(_host(300, transition));
      await tester.pumpWidget(_host(500, transition));

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('mini'), findsOneWidget);
    });

    testWidgets('uses the given duration and curve', (tester) async {
      await tester.pumpWidget(
        _host(
          300,
          const HydraTransition.fade(
            duration: Duration(seconds: 1),
            curve: Curves.linear,
          ),
        ),
      );

      final switcher = tester.widget<AnimatedSwitcher>(
        find.byType(AnimatedSwitcher),
      );
      expect(switcher.duration, const Duration(seconds: 1));
      expect(switcher.switchInCurve, Curves.linear);
      expect(switcher.switchOutCurve, Curves.linear);
    });

    testWidgets('scale scales the incoming widget', (tester) async {
      const transition = HydraTransition.scale();

      await tester.pumpWidget(_host(300, transition));
      await tester.pumpWidget(_host(1400, transition));
      await tester.pump(const Duration(milliseconds: 150));

      expect(
        find.ancestor(
          of: find.text('large'),
          matching: find.byType(ScaleTransition),
        ),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(find.text('mini'), findsNothing);
    });

    test('fade and scale accept a runtime duration', () {
      final duration = Duration(milliseconds: [200].first);

      expect(HydraTransition.fade(duration: duration).duration, duration);
      expect(HydraTransition.scale(duration: duration).duration, duration);
    });

    testWidgets('aligns differently sized widgets as configured', (
      tester,
    ) async {
      const transition = HydraTransition.fade(alignment: Alignment.centerLeft);

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(300, 800)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: HydraWidget(
                transition: transition,
                mini: SizedBox(key: Key('narrow'), width: 80, height: 50),
                large: SizedBox(key: Key('wide'), width: 200, height: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(1400, 800)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: HydraWidget(
                transition: transition,
                mini: SizedBox(key: Key('narrow'), width: 80, height: 50),
                large: SizedBox(key: Key('wide'), width: 200, height: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      // Both are on screen mid-transition; the narrow one must stay at the
      // left edge instead of being centred over the wide one.
      expect(tester.getTopLeft(find.byKey(const Key('narrow'))).dx, 0);
      expect(tester.getTopLeft(find.byKey(const Key('wide'))).dx, 0);

      await tester.pumpAndSettle();
    });

    for (final axis in Axis.values) {
      testWidgets('size collapses along the $axis axis', (tester) async {
        final transition = HydraTransition.size(axis: axis);

        await tester.pumpWidget(_host(300, transition));
        await tester.pumpWidget(_host(1400, transition));
        await tester.pump(const Duration(milliseconds: 150));

        final sizes = tester.widgetList<SizeTransition>(
          find.byType(SizeTransition),
        );
        expect(sizes, hasLength(2));
        expect(sizes.map((size) => size.axis), everyElement(axis));

        await tester.pumpAndSettle();
        expect(find.text('mini'), findsNothing);
      });
    }

    testWidgets('uses a custom builder', (tester) async {
      final transition = HydraTransition(
        builder: (child, animation) {
          return SizeTransition(sizeFactor: animation, child: child);
        },
      );

      await tester.pumpWidget(_host(300, transition));

      expect(transition.duration, HydraTransition.defaultDuration);
      expect(find.byType(SizeTransition), findsOneWidget);
    });

    testWidgets('animates the outgoing widget with the reverse values', (
      tester,
    ) async {
      const transition = HydraTransition.fade(
        duration: Duration(seconds: 1),
        reverseDuration: Duration(milliseconds: 200),
        curve: Curves.linear,
        reverseCurve: Curves.easeIn,
      );

      await tester.pumpWidget(_host(300, transition));
      final switcher = tester.widget<AnimatedSwitcher>(
        find.byType(AnimatedSwitcher),
      );
      expect(switcher.reverseDuration, const Duration(milliseconds: 200));
      expect(switcher.switchOutCurve, Curves.easeIn);

      await tester.pumpWidget(_host(1400, transition));
      await tester.pump(const Duration(milliseconds: 300));

      // The outgoing widget is gone, the incoming one still fades in.
      expect(find.text('mini'), findsNothing);
      expect(find.text('large'), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
    });

    test('reverse values default to the forward ones', () {
      const transition = HydraTransition.slide();

      expect(transition.reverseDuration, isNull);
      expect(transition.reverseCurve, isNull);
    });

    group('slide', () {
      Widget host({
        required double width,
        required HydraEdge from,
        TextDirection textDirection = TextDirection.ltr,
        Curve curve = Curves.linear,
      }) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: Directionality(
            textDirection: textDirection,
            child: Center(
              child: SizedBox(
                width: 400,
                height: 400,
                child: HydraVisibility(
                  visibleFrom: Breakpoint.large,
                  transition: HydraTransition.slide(
                    from: from,
                    duration: const Duration(milliseconds: 100),
                    curve: curve,
                  ),
                  child: const SizedBox(
                    key: Key('panel'),
                    width: 100,
                    height: 100,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      /// Where the panel is halfway in, relative to where it ends up.
      Future<Offset> halfwayOffset(
        WidgetTester tester,
        HydraEdge from, {
        TextDirection textDirection = TextDirection.ltr,
      }) async {
        final panel = find.byKey(const Key('panel'));
        await tester.pumpWidget(
          host(width: 300, from: from, textDirection: textDirection),
        );
        await tester.pumpWidget(
          host(width: 1400, from: from, textDirection: textDirection),
        );
        await tester.pump(const Duration(milliseconds: 50));
        final halfway = tester.getTopLeft(panel);
        final clip = tester.getRect(
          find.ancestor(of: panel, matching: find.byType(ClipRect)).first,
        );
        await tester.pumpAndSettle();
        final end = tester.getTopLeft(panel);

        // Half of it is visible and the whole panel keeps its size.
        expect(clip.width * clip.height, closeTo(5000, 1));
        expect(tester.getSize(panel), const Size(100, 100));
        return halfway - end;
      }

      final expected = {
        HydraEdge.start: const Offset(-50, 0),
        HydraEdge.end: const Offset(50, 0),
        HydraEdge.top: const Offset(0, -50),
        HydraEdge.bottom: const Offset(0, 50),
      };
      for (final from in HydraEdge.values) {
        testWidgets('moves in from the $from edge', (tester) async {
          // Halfway in, the panel is shifted by half its size towards the
          // edge it comes from.
          final offset = await halfwayOffset(tester, from);
          expect(offset.dx, closeTo(expected[from]!.dx, 1));
          expect(offset.dy, closeTo(expected[from]!.dy, 1));
        });
      }

      testWidgets('start is the right edge in right-to-left text', (
        tester,
      ) async {
        final offset = await halfwayOffset(
          tester,
          HydraEdge.start,
          textDirection: TextDirection.rtl,
        );
        expect(offset.dx, closeTo(50, 1));
      });

      test('aligns the widgets at the edge they come from', () {
        expect(
          const HydraTransition.slide().alignment,
          AlignmentDirectional.centerStart,
        );
        expect(
          const HydraTransition.slide(from: HydraEdge.end).alignment,
          AlignmentDirectional.centerEnd,
        );
        expect(
          const HydraTransition.slide(from: HydraEdge.top).alignment,
          Alignment.topCenter,
        );
        expect(
          const HydraTransition.slide(from: HydraEdge.bottom).alignment,
          Alignment.bottomCenter,
        );
        expect(
          const HydraTransition.slide(alignment: Alignment.center).alignment,
          Alignment.center,
        );
      });

      testWidgets('takes no room while a curve overshoots below zero', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(width: 300, from: HydraEdge.start, curve: Curves.easeInBack),
        );
        await tester.pumpWidget(
          host(width: 1400, from: HydraEdge.start, curve: Curves.easeInBack),
        );
        await tester.pump(const Duration(milliseconds: 10));

        final clip = find.ancestor(
          of: find.byKey(const Key('panel')),
          matching: find.byType(ClipRect),
        );
        expect(tester.getSize(clip.first).width, 0);
        await tester.pumpAndSettle();
      });
    });
  });
}
