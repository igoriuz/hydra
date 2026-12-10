import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hydra/src/breakpoint.dart';
import 'package:hydra/src/hydra_behaviour.dart';
import 'package:hydra/src/hydra_slide.dart';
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
/// outside the layout is clipped. If the breakpoint changes back while a
/// navigation is still moving, it turns around where it is.
///
/// It needs a bounded size, like the body of a `Scaffold`.
class HydraNavigationLayout extends StatefulWidget {
  /// Creates a [HydraNavigationLayout] around [body].
  const HydraNavigationLayout({
    required this.body,
    this.side,
    this.bottom,
    this.sideFrom = Breakpoint.medium,
    this.behaviour,
    this.duration = HydraTransition.defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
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

  /// How long a navigation takes to slide in.
  final Duration duration;

  /// How long a navigation takes to slide out. Defaults to [duration].
  final Duration? reverseDuration;

  /// The curve a navigation slides in with.
  final Curve curve;

  /// The curve a navigation slides out with. Defaults to [curve].
  final Curve? reverseCurve;

  @override
  State<HydraNavigationLayout> createState() => _HydraNavigationLayoutState();
}

class _HydraNavigationLayoutState extends State<HydraNavigationLayout>
    with TickerProviderStateMixin {
  // One controller per navigation, turned around when the breakpoint flips
  // back mid-animation, so a navigation is never in the tree twice.
  late final AnimationController _side = _controller();
  late final AnimationController _bottom = _controller();
  late final CurvedAnimation _sideCurve = _curved(_side);
  late final CurvedAnimation _bottomCurve = _curved(_bottom);

  /// Whether the side navigation is the one to show, `null` before the
  /// first breakpoint was read.
  bool? _showSide;

  AnimationController _controller() {
    return AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: widget.reverseDuration,
    )..addStatusListener(_onStatus);
  }

  CurvedAnimation _curved(AnimationController parent) {
    return CurvedAnimation(
      parent: parent,
      curve: widget.curve,
      reverseCurve: widget.reverseCurve,
    );
  }

  /// Mounts a navigation when it starts to enter and unmounts it once it
  /// has left.
  void _onStatus(AnimationStatus status) => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(HydraNavigationLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final controller in [_side, _bottom]) {
      controller
        ..duration = widget.duration
        ..reverseDuration = widget.reverseDuration;
    }
    for (final curved in [_sideCurve, _bottomCurve]) {
      curved
        ..curve = widget.curve
        ..reverseCurve = widget.reverseCurve;
    }
    _follow();
  }

  /// Reads the breakpoint and moves the navigations towards it - at once
  /// the first time, animated afterwards.
  void _follow() {
    final current = Breakpoint.current(context, behaviour: widget.behaviour);
    final showSide = current >= widget.sideFrom;
    if (showSide == _showSide) return;

    final first = _showSide == null;
    _showSide = showSide;
    if (first) {
      _side.value = showSide ? 1 : 0;
      _bottom.value = showSide ? 0 : 1;
    } else if (showSide) {
      _side.forward();
      _bottom.reverse();
    } else {
      _side.reverse();
      _bottom.forward();
    }
  }

  @override
  void dispose() {
    _sideCurve.dispose();
    _bottomCurve.dispose();
    _side.dispose();
    _bottom.dispose();
    super.dispose();
  }

  /// The [navigation] while its [controller] has it at least partly in,
  /// otherwise nothing.
  Widget _slot({
    required AnimationController controller,
    required Animation<double> animation,
    required Axis axis,
    required AlignmentGeometry alignment,
    required Widget? navigation,
  }) {
    final mounted = navigation != null && !controller.isDismissed;
    return HydraSlide(
      animation: animation,
      axis: axis,
      alignment: alignment,
      child: mounted ? navigation : const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final side = widget.side;
    final bottom = widget.bottom;

    return ClipRect(
      child: CustomMultiChildLayout(
        delegate: _NavigationDelegate(
          showSide: _showSide!,
          textDirection: Directionality.of(context),
        ),
        children: [
          LayoutId(
            id: _Slot.side,
            // Coming in from the start edge, its end side shows first.
            child: _slot(
              controller: _side,
              animation: _sideCurve,
              axis: Axis.horizontal,
              alignment: AlignmentDirectional.centerEnd,
              navigation: side == null
                  ? null
                  : SizedBox(height: double.infinity, child: side),
            ),
          ),
          LayoutId(id: _Slot.body, child: widget.body),
          LayoutId(
            id: _Slot.bottom,
            child: _slot(
              controller: _bottom,
              animation: _bottomCurve,
              axis: Axis.vertical,
              alignment: Alignment.topCenter,
              navigation: bottom == null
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
  Size getSize(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      throw FlutterError.fromParts([
        ErrorSummary('HydraNavigationLayout needs a bounded size.'),
        ErrorDescription('It was given $constraints.'),
        ErrorHint(
          'Use it where the space is known, like the body of a Scaffold or '
          'the home of an app. Inside a Column or Row, wrap it in an '
          'Expanded.',
        ),
      ]);
    }
    return constraints.biggest;
  }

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
