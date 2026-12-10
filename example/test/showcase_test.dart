import 'package:example/showcase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _height = 720.0;

Future<void> _pumpShowcase(WidgetTester tester, double width) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, _height);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: showcaseTheme, home: const ShowcasePage()),
  );
  await tester.pumpAndSettle();
}

/// Resizes the window to [width] and checks every frame of the transition.
Future<void> _resize(
  WidgetTester tester,
  double width, {
  required void Function() everyFrame,
}) async {
  tester.view.physicalSize = Size(width, _height);
  for (var frame = 0; frame < 30; frame++) {
    await tester.pump(const Duration(milliseconds: 20));
    everyFrame();
  }
}

void main() {
  group('shrinking to phone width', () {
    for (final (from, to) in [
      (1320.0, 390.0),
      (1320.0, 360.0),
      (1000.0, 320.0),
      (1000.0, 300.0),
      (740.0, 390.0),
    ]) {
      testWidgets('in one step from $from to $to does not overflow', (
        tester,
      ) async {
        await _pumpShowcase(tester, from);

        await _resize(
          tester,
          to,
          everyFrame: () => expect(tester.takeException(), isNull),
        );
      });
    }

    for (final (from, to) in [
      (1320.0, 390.0),
      (1000.0, 700.0),
      (902.0, 898.0),
    ]) {
      testWidgets('from $from to $to moves the title without a jump', (
        tester,
      ) async {
        await _pumpShowcase(tester, from);
        // The subtitle: at `large` the navigation is labelled 'Bestiary' too.
        final title = find.text('Eight creatures, one widget tree');
        var left = tester.getTopLeft(title).dx;

        await _resize(
          tester,
          to,
          everyFrame: () {
            final next = tester.getTopLeft(title).dx;
            expect((next - left).abs(), lessThan(40));
            left = next;
          },
        );
      });
    }

    testWidgets('keeps one title of constant height', (tester) async {
      await _pumpShowcase(tester, 1000);
      final title = find.text('Bestiary');
      final height = tester.getSize(title).height;

      for (final width in [880.0, 740.0, 620.0, 580.0, 520.0, 460.0, 390.0]) {
        await _resize(
          tester,
          width,
          everyFrame: () {
            expect(title, findsOneWidget);
            expect(tester.getSize(title).height, height);
          },
        );
      }
    });
  });
}
