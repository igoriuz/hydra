import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydra/hydra.dart';

const _side = Key('side');
const _bottom = Key('bottom');
const _body = Key('body');
const _height = 600.0;

class _Stats {
  int created = 0;
  int builds = 0;
}

/// A body that counts how often it was created and built.
class _Body extends StatefulWidget {
  const _Body({required this.stats}) : super(key: _body);

  final _Stats stats;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  @override
  void initState() {
    super.initState();
    widget.stats.created++;
  }

  @override
  Widget build(BuildContext context) {
    widget.stats.builds++;
    return const SizedBox.expand();
  }
}

Widget _host(
  double width, {
  _Stats? stats,
  bool withSide = true,
  bool withBottom = true,
  Breakpoint sideFrom = Breakpoint.medium,
  HydraBehaviour? behaviour,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, _height)),
    child: Directionality(
      textDirection: textDirection,
      child: HydraNavigationLayout(
        sideFrom: sideFrom,
        behaviour: behaviour,
        duration: const Duration(milliseconds: 100),
        curve: Curves.linear,
        side: withSide ? const SizedBox(key: _side, width: 80) : null,
        bottom: withBottom ? const SizedBox(key: _bottom, height: 60) : null,
        body: _Body(stats: stats ?? _Stats()),
      ),
    ),
  );
}

Future<void> _pumpAt(WidgetTester tester, double width, Widget widget) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, _height);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(widget);
  await tester.pumpAndSettle();
}

/// The width the side navigation takes right now, 0 when it is gone.
double _sideWidth(WidgetTester tester) {
  final side = find.byKey(_side);
  if (side.evaluate().isEmpty) return 0;
  return tester
      .getRect(find.ancestor(of: side, matching: find.byType(ClipRect)).first)
      .width;
}

void main() {
  group('HydraNavigationLayout', () {
    testWidgets('shows the bottom navigation below sideFrom', (tester) async {
      await _pumpAt(tester, 400, _host(400));

      expect(find.byKey(_side), findsNothing);
      expect(
        tester.getRect(find.byKey(_bottom)),
        const Rect.fromLTWH(0, 540, 400, 60),
      );
      expect(
        tester.getRect(find.byKey(_body)),
        const Rect.fromLTWH(0, 0, 400, 540),
      );
    });

    testWidgets('shows the side navigation from sideFrom on', (tester) async {
      await _pumpAt(tester, 1000, _host(1000));

      expect(find.byKey(_bottom), findsNothing);
      expect(
        tester.getRect(find.byKey(_side)),
        const Rect.fromLTWH(0, 0, 80, 600),
      );
      expect(
        tester.getRect(find.byKey(_body)),
        const Rect.fromLTWH(80, 0, 920, 600),
      );
    });

    testWidgets('puts the side navigation at the right in right-to-left', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        1000,
        _host(1000, textDirection: TextDirection.rtl),
      );

      expect(
        tester.getRect(find.byKey(_side)),
        const Rect.fromLTWH(920, 0, 80, 600),
      );
      expect(
        tester.getRect(find.byKey(_body)),
        const Rect.fromLTWH(0, 0, 920, 600),
      );
    });

    testWidgets('keeps the state of the body when the navigations swap', (
      tester,
    ) async {
      final stats = _Stats();
      await _pumpAt(tester, 400, _host(400, stats: stats));

      await tester.pumpWidget(_host(1000, stats: stats));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_host(400, stats: stats));
      await tester.pumpAndSettle();

      expect(stats.created, 1);
    });

    testWidgets('does not rebuild the body within a breakpoint', (
      tester,
    ) async {
      final stats = _Stats();
      final body = _Body(stats: stats);
      Widget host(double width) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: HydraNavigationLayout(body: body),
          ),
        );
      }

      await tester.pumpWidget(host(1000));
      await tester.pumpWidget(host(1010));
      await tester.pumpWidget(host(1020));

      expect(stats.builds, 1);
    });

    for (final direction in TextDirection.values) {
      testWidgets(
        'gives the body its final width while the side leaves ($direction)',
        (tester) async {
          await _pumpAt(tester, 1000, _host(1000, textDirection: direction));

          tester.view.physicalSize = const Size(400, _height);
          await tester.pumpWidget(_host(400, textDirection: direction));
          var previousSide = double.infinity;
          for (var frame = 0; frame < 6; frame++) {
            await tester.pump(const Duration(milliseconds: 20));
            final body = tester.getRect(find.byKey(_body));
            final sideWidth = _sideWidth(tester);

            // Full width at once, next to the part of the side still shown.
            expect(body.width, 400);
            expect(sideWidth, lessThanOrEqualTo(previousSide));
            if (direction == TextDirection.ltr) {
              expect(body.left, sideWidth);
            } else {
              expect(body.right, 400 - sideWidth);
            }
            previousSide = sideWidth;
          }

          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(_body)).left, 0);
        },
      );
    }

    testWidgets('makes room for the side while it enters', (tester) async {
      await _pumpAt(tester, 400, _host(400));

      tester.view.physicalSize = const Size(1000, _height);
      await tester.pumpWidget(_host(1000));
      await tester.pump(const Duration(milliseconds: 50));

      final body = tester.getRect(find.byKey(_body));
      expect(body.left, closeTo(40, 1));
      expect(body.right, 1000);

      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_body)).left, 80);
    });

    testWidgets('never shows the bottom navigation with sideFrom mini', (
      tester,
    ) async {
      await _pumpAt(tester, 300, _host(300, sideFrom: Breakpoint.mini));

      expect(find.byKey(_bottom), findsNothing);
      expect(find.byKey(_side), findsOneWidget);
    });

    testWidgets('uses the given behaviour', (tester) async {
      const behaviour = HydraBehaviour(
        breakpointSmall: 200,
        breakpointMedium: 300,
        breakpointLarge: 400,
      );
      await _pumpAt(tester, 350, _host(350, behaviour: behaviour));

      expect(find.byKey(_side), findsOneWidget);
      expect(find.byKey(_bottom), findsNothing);
    });

    testWidgets('gives the body all the space without navigations', (
      tester,
    ) async {
      for (final width in [400.0, 1000.0]) {
        await _pumpAt(
          tester,
          width,
          _host(width, withSide: false, withBottom: false),
        );
        expect(
          tester.getRect(find.byKey(_body)),
          Rect.fromLTWH(0, 0, width, _height),
        );
      }
    });

    testWidgets('slides for the given duration', (tester) async {
      await _pumpAt(tester, 400, _host(400));

      await tester.pumpWidget(_host(1000));
      await tester.pump(const Duration(milliseconds: 99));
      expect(find.byKey(_bottom), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2));
      expect(find.byKey(_bottom), findsNothing);
    });

    testWidgets('fills the height for the side and the width for the bottom', (
      tester,
    ) async {
      Widget host(double width) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: HydraNavigationLayout(
              side: SizedBox(key: _side, width: 80, height: 10),
              bottom: SizedBox(key: _bottom, width: 10, height: 60),
              body: SizedBox.expand(),
            ),
          ),
        );
      }

      await _pumpAt(tester, 1000, host(1000));
      expect(tester.getSize(find.byKey(_side)), const Size(80, 600));

      await _pumpAt(tester, 400, host(400));
      expect(tester.getSize(find.byKey(_bottom)), const Size(400, 60));
    });

    testWidgets('turns a navigation around when the breakpoint flips back', (
      tester,
    ) async {
      final sideKey = GlobalKey();
      Widget host(double width) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: HydraNavigationLayout(
              duration: const Duration(milliseconds: 100),
              curve: Curves.linear,
              side: SizedBox(key: sideKey, width: 80),
              body: const SizedBox.expand(key: _body),
            ),
          ),
        );
      }

      await _pumpAt(tester, 1000, host(1000));
      await tester.pumpWidget(host(400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(find.byKey(_body)).left, closeTo(40, 1));

      // Back to the side navigation while it is halfway out: one instance,
      // and it comes back from where it is instead of leaving first.
      await tester.pumpWidget(host(1000));
      expect(tester.takeException(), isNull);
      expect(find.byKey(sideKey), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.getRect(find.byKey(_body)).left, closeTo(56, 1));

      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_body)).left, 80);
    });

    testWidgets('slides out with the reverse duration and curve', (
      tester,
    ) async {
      Widget host(double width) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: HydraNavigationLayout(
              duration: Duration(milliseconds: 400),
              reverseDuration: Duration(milliseconds: 100),
              reverseCurve: Curves.linear,
              side: SizedBox(key: _side, width: 80),
              body: SizedBox.expand(key: _body),
            ),
          ),
        );
      }

      await _pumpAt(tester, 1000, host(1000));
      await tester.pumpWidget(host(400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(find.byKey(_body)).left, closeTo(40, 1));

      await tester.pump(const Duration(milliseconds: 51));
      expect(find.byKey(_side), findsNothing);
    });

    testWidgets('takes new durations and curves', (tester) async {
      Widget host(double width, Duration duration) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: HydraNavigationLayout(
              duration: duration,
              curve: Curves.linear,
              side: const SizedBox(key: _side, width: 80),
              body: const SizedBox.expand(key: _body),
            ),
          ),
        );
      }

      await _pumpAt(tester, 400, host(400, const Duration(seconds: 1)));
      await tester.pumpWidget(host(1000, const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.getRect(find.byKey(_body)).left, closeTo(40, 1));
      await tester.pumpAndSettle();
    });

    testWidgets('follows a new sideFrom', (tester) async {
      await _pumpAt(tester, 700, _host(700));
      expect(find.byKey(_side), findsNothing);

      await tester.pumpWidget(_host(700, sideFrom: Breakpoint.small));
      await tester.pumpAndSettle();

      expect(find.byKey(_side), findsOneWidget);
      expect(find.byKey(_bottom), findsNothing);
    });

    testWidgets('rebuilds per breakpoint below a HydraScope', (tester) async {
      var builds = 0;
      final side = Builder(
        builder: (context) {
          builds++;
          return const SizedBox(width: 80);
        },
      );
      Widget host(double width) {
        return MediaQuery(
          data: MediaQueryData(size: Size(width, _height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: HydraScope(
              behaviour: const HydraBehaviour(),
              child: HydraNavigationLayout(
                side: side,
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(host(1000));
      await tester.pumpWidget(host(1010));
      await tester.pumpWidget(host(1020));

      expect(builds, 1);
    });

    testWidgets('explains that it needs a bounded size', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(400, _height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [HydraNavigationLayout(body: SizedBox())],
            ),
          ),
        ),
      );
      FlutterError.onError = onError;

      // Follow-up errors of the failed layout come after the explanation.
      expect(
        errors.first.exceptionAsString(),
        contains('HydraNavigationLayout needs a bounded size'),
      );
    });
  });
}
