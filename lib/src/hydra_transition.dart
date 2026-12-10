import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The edge of its slot a widget slides in from, see
/// [HydraTransition.slide].
enum HydraEdge {
  /// The leading edge: left in left-to-right text, right in right-to-left.
  start,

  /// The trailing edge: right in left-to-right text, left in right-to-left.
  end,

  /// The top edge.
  top,

  /// The bottom edge.
  bottom,
}

/// [HydraTransition] describes how `HydraWidget` and `HydraVisibility`
/// animate from one widget to another when the breakpoint changes.
///
/// ```dart
/// HydraWidget(
///   transition: const HydraTransition.fade(),
///   mini: mobileLayout(),
///   large: desktopLayout(),
/// )
/// ```
@immutable
class HydraTransition {
  /// Creates a transition that animates with a custom [builder].
  const HydraTransition({
    required this.builder,
    this.duration = defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
    this.alignment = Alignment.center,
  });

  /// Cross-fades between the old and the new widget.
  const HydraTransition.fade({
    this.duration = defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
    this.alignment = Alignment.center,
  }) : builder = AnimatedSwitcher.defaultTransitionBuilder;

  /// Fades and scales the new widget in while the old one fades out.
  const HydraTransition.scale({
    this.duration = defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
    this.alignment = Alignment.center,
  }) : builder = _scale;

  /// Collapses the outgoing widget along [axis] while the incoming one
  /// expands, so the surrounding layout makes room gradually. Suited to
  /// widgets that appear and disappear, like a side navigation.
  const HydraTransition.size({
    Axis axis = Axis.horizontal,
    this.duration = defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
    this.alignment = Alignment.center,
  }) : builder = axis == Axis.horizontal ? _sizeHorizontal : _sizeVertical;

  /// Slides the incoming widget in from the edge [from] while it takes its
  /// room, and the outgoing one back out to that edge while it gives the
  /// room up. Suited to navigation that enters from a screen edge: a side
  /// navigation from [HydraEdge.start], a bottom bar from
  /// [HydraEdge.bottom].
  ///
  /// Unlike [HydraTransition.size], which cuts the widget off at its far
  /// side, the whole widget moves.
  const HydraTransition.slide({
    HydraEdge from = HydraEdge.start,
    this.duration = defaultDuration,
    this.reverseDuration,
    this.curve = Curves.easeInOut,
    this.reverseCurve,
    AlignmentGeometry? alignment,
  })  : builder = from == HydraEdge.start
            ? _slideFromStart
            : from == HydraEdge.end
                ? _slideFromEnd
                : from == HydraEdge.top
                    ? _slideFromTop
                    : _slideFromBottom,
        alignment = alignment ??
            (from == HydraEdge.start
                ? AlignmentDirectional.centerStart
                : from == HydraEdge.end
                    ? AlignmentDirectional.centerEnd
                    : from == HydraEdge.top
                        ? Alignment.topCenter
                        : Alignment.bottomCenter);

  /// The duration used when none is given.
  static const Duration defaultDuration = Duration(milliseconds: 300);

  /// How long the transition takes.
  final Duration duration;

  /// How long the outgoing widget takes to animate out. Defaults to
  /// [duration].
  ///
  /// A shorter one makes room faster, e.g. for a navigation that leaves
  /// while the window shrinks.
  final Duration? reverseDuration;

  /// The curve applied to the incoming widget, and to the outgoing one
  /// unless [reverseCurve] is given.
  final Curve curve;

  /// The curve applied to the outgoing widget. Defaults to [curve].
  final Curve? reverseCurve;

  /// How the incoming and the outgoing widget are aligned while both are
  /// visible. Matters when they differ in size, e.g. `Alignment.centerLeft`
  /// for a side navigation that grows to the right.
  final AlignmentGeometry alignment;

  /// Wraps the incoming and the outgoing widget in an animated widget.
  final AnimatedSwitcherTransitionBuilder builder;

  /// Builds the widget that animates from the previously shown [child] to
  /// the given one. A new [state] starts the transition; rebuilding with
  /// the same [state] only updates the [child].
  Widget animate({required Object state, required Widget child}) {
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: reverseDuration,
      switchInCurve: curve,
      switchOutCurve: reverseCurve ?? curve,
      transitionBuilder: builder,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: alignment,
          children: [
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      child: KeyedSubtree(key: ValueKey(state), child: child),
    );
  }

  static Widget _sizeHorizontal(Widget child, Animation<double> animation) {
    return SizeTransition(
      axis: Axis.horizontal,
      sizeFactor: animation,
      child: child,
    );
  }

  static Widget _sizeVertical(Widget child, Animation<double> animation) {
    return SizeTransition(sizeFactor: animation, child: child);
  }

  static Widget _scale(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
        child: child,
      ),
    );
  }

  static Widget _slideFromStart(Widget child, Animation<double> animation) {
    // Coming in from the start edge, its end side is visible first.
    return _Slide(
      animation: animation,
      axis: Axis.horizontal,
      alignment: AlignmentDirectional.centerEnd,
      child: child,
    );
  }

  static Widget _slideFromEnd(Widget child, Animation<double> animation) {
    return _Slide(
      animation: animation,
      axis: Axis.horizontal,
      alignment: AlignmentDirectional.centerStart,
      child: child,
    );
  }

  static Widget _slideFromTop(Widget child, Animation<double> animation) {
    return _Slide(
      animation: animation,
      axis: Axis.vertical,
      alignment: Alignment.bottomCenter,
      child: child,
    );
  }

  static Widget _slideFromBottom(Widget child, Animation<double> animation) {
    return _Slide(
      animation: animation,
      axis: Axis.vertical,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// Takes the animation's share of the [child]'s size along [axis] and
/// shows the part of the child at [alignment], so the child appears to move
/// in from the opposite edge.
///
/// Built from [ClipRect] and [Align] instead of [SizeTransition], whose
/// alignment parameter changed between Flutter versions Hydra supports.
class _Slide extends AnimatedWidget {
  const _Slide({
    required Animation<double> animation,
    required this.axis,
    required this.alignment,
    required this.child,
  }) : super(listenable: animation);

  final Axis axis;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Curves like easeInBack overshoot below zero; a size cannot.
    final factor = math.max<double>((listenable as Animation<double>).value, 0);

    return ClipRect(
      child: Align(
        alignment: alignment,
        // The other axis keeps the child's size instead of expanding.
        widthFactor: axis == Axis.horizontal ? factor : 1,
        heightFactor: axis == Axis.vertical ? factor : 1,
        child: child,
      ),
    );
  }
}
