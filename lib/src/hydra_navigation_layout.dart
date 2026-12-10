import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hydra/src/breakpoint.dart';
import 'package:hydra/src/hydra_behaviour.dart';
import 'package:hydra/src/hydra_transition.dart';

/// [HydraNavigationLayout] places a [body] next to a [side] navigation on
/// larger screens and above a [bottom] navigation on smaller ones, and
/// slides between them when the breakpoint changes.
///
/// It is the adaptive frame of an app, built from any navigation widgets -
/// Material's `NavigationRail` and `NavigationBar`, Cupertino's tab bar or
/// your own:
///
/// ```dart
/// HydraNavigationLayout(
///   side: NavigationRail(
///     selectedIndex: index,
///     onDestinationSelected: select,
///     destinations: railDestinations,
///   ),
///   bottom: NavigationBar(
///     selectedIndex: index,
///     onDestinationSelected: select,
///     destinations: barDestinations,
///   ),
///   body: pages[index],
/// )
/// ```
///
/// The [side] navigation is shown from [sideFrom] on, the [bottom] one
/// below it. The [body] keeps its state when they swap.
///
/// While the side navigation leaves, the body already has the width it
/// ends up with and follows the navigation out, instead of being squeezed
/// into the space that is left for a moment. The part of it that is still
/// outside the layout is clipped.
///
/// It needs a bounded size, like the body of a `Scaffold`.
class HydraNavigationLayout extends StatelessWidget {
  /// Creates a [HydraNavigationLayout] around [body].
  const HydraNavigationLayout({
    required this.body,
    this.side,
    this.bottom,
    this.sideFrom = Breakpoint.medium,
    this.behaviour,
    this.duration = HydraTransition.defaultDuration,
    this.curve = Curves.easeInOutCubic,
    super.key,
  });

  /// The content next to or above the navigation.
  final Widget body;

  /// The navigation at the leading edge, shown from [sideFrom] on. It gets
  /// the full height next to the [body] and takes the width it needs.
  ///
  /// To label it on the largest screens, build it with `HydraBuilder`:
  ///
  /// ```dart
  /// side: HydraBuilder(
  ///   builder: (context, breakpoint) => NavigationRail(
  ///     extended: breakpoint == Breakpoint.large,
  ///     ...
  ///   ),
  /// ),
  /// ```
  final Widget? side;

  /// The navigation at the bottom edge, shown below [sideFrom]. It gets the
  /// full width and takes the height it needs.
  final Widget? bottom;

  /// The smallest breakpoint that shows the [side] navigation instead of
  /// the [bottom] one. With [Breakpoint.mini], the bottom one is never
  /// shown.
  final Breakpoint sideFrom;

  /// {@macro hydra_behaviour}
  ///
  /// When `null`, the behaviour of the nearest `HydraScope` is used.
  final HydraBehaviour? behaviour;

  /// How long the navigations take to slide in and out.
  final Duration duration;

  /// The curve the navigations slide with.
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final showSide =
        Breakpoint.current(context, behaviour: behaviour) >= sideFrom;
    final side = this.side;
    final bottom = this.bottom;

    Widget slot(HydraEdge from, {required bool shown, required Widget? child}) {
      final transition = HydraTransition.slide(
        from: from,
        duration: duration,
        curve: curve,
      );
      return transition.animate(
        state: shown,
        child: shown && child != null ? child : const SizedBox.shrink(),
      );
    }

    return ClipRect(
      child: CustomMultiChildLayout(
        delegate: _NavigationDelegate(
          showSide: showSide,
          textDirection: Directionality.of(context),
        ),
        children: [
          LayoutId(
            id: _Slot.side,
            child: slot(
              HydraEdge.start,
              shown: showSide,
              child: side == null
                  ? null
                  : SizedBox(height: double.infinity, child: side),
            ),
          ),
          LayoutId(id: _Slot.body, child: body),
          LayoutId(
            id: _Slot.bottom,
            child: slot(
              HydraEdge.bottom,
              shown: !showSide,
              child: bottom == null
                  ? null
                  : SizedBox(width: double.infinity, child: bottom),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Slot { side, body, bottom }

class _NavigationDelegate extends MultiChildLayoutDelegate {
  _NavigationDelegate({required this.showSide, required this.textDirection});

  final bool showSide;
  final TextDirection textDirection;

  @override
  void performLayout(Size size) {
    final bottomHeight = layoutChild(
      _Slot.bottom,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    ).height;
    final height = math.max<double>(size.height - bottomHeight, 0);

    final sideWidth = layoutChild(
      _Slot.side,
      BoxConstraints(
        maxWidth: size.width,
        minHeight: height,
        maxHeight: height,
      ),
    ).width;

    // While the side navigation leaves, the body already gets the full
    // width and only its position follows the navigation.
    final bodyWidth =
        showSide ? math.max<double>(size.width - sideWidth, 0) : size.width;
    layoutChild(_Slot.body, BoxConstraints.tight(Size(bodyWidth, height)));

    final ltr = textDirection == TextDirection.ltr;
    positionChild(_Slot.side, Offset(ltr ? 0 : size.width - sideWidth, 0));
    positionChild(
      _Slot.body,
      Offset(ltr ? sideWidth : size.width - sideWidth - bodyWidth, 0),
    );
    positionChild(_Slot.bottom, Offset(0, height));
  }

  @override
  bool shouldRelayout(_NavigationDelegate oldDelegate) {
    return oldDelegate.showSide != showSide ||
        oldDelegate.textDirection != textDirection;
  }
}
