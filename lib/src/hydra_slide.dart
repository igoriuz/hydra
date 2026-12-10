import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Takes the animation's share of the [child]'s size along [axis] and
/// shows the part of the child at [alignment], so the child appears to move
/// in from the opposite edge.
///
/// Built from [ClipRect] and [Align] instead of [SizeTransition], whose
/// alignment parameter changed between Flutter versions Hydra supports.
///
/// Internal to Hydra, used by `HydraTransition.slide` and
/// `HydraNavigationLayout`; not exported.
class HydraSlide extends AnimatedWidget {
  /// Creates a [HydraSlide] driven by [animation].
  const HydraSlide({
    required Animation<double> animation,
    required this.axis,
    required this.alignment,
    required this.child,
    super.key,
  }) : super(listenable: animation);

  /// The axis along which the child takes its share of room.
  final Axis axis;

  /// The part of the child that stays visible.
  final AlignmentGeometry alignment;

  /// The widget that slides.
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
