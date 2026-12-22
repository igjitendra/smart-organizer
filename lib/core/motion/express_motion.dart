import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Lebar-matched motion timings, springs, and shape radii.
abstract final class Express {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration quick = Duration(milliseconds: 280);
  static const Duration normal = Duration(milliseconds: 420);
  static const Duration slow = Duration(milliseconds: 680);

  static const ExpressSpring bouncy = ExpressSpring(
    ratio: 0.56,
    stiffness: 380,
    seconds: 0.55,
  );
  static const ExpressSpring springy = ExpressSpring(
    ratio: 0.68,
    stiffness: 460,
    seconds: 0.42,
  );

  static const Curve emphasized = Cubic(0.2, 0, 0, 1);
  static const Curve settle = Curves.easeOutCubic;

  static const double heroRadius = 28.0;
  static const double cardRadius = 24.0;
  static const double groupEdge = 22.0;
  static const double groupJoint = 8.0;
  static const double groupGap = 4.0;
}

/// Physics-based spring [Curve] parameterized by damping ratio and stiffness.
class ExpressSpring extends Curve {
  const ExpressSpring({
    this.ratio = 0.68,
    this.stiffness = 460,
    this.seconds = 0.42,
  });

  final double ratio;
  final double stiffness;
  final double seconds;

  @override
  double transformInternal(double t) {
    final damping = 2.0 * ratio * math.sqrt(stiffness);
    final sim = SpringSimulation(
      SpringDescription(mass: 1.0, stiffness: stiffness, damping: damping),
      0.0,
      1.0,
      0.0,
    );
    return sim.x(t * seconds);
  }
}

/// Tactile press-down squish feedback matching Lebar cards and action pills.
class ExpressSquish extends StatefulWidget {
  const ExpressSquish({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale,
    this.scaleDown = 0.96,
    this.haptic = false,
    this.borderRadius,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double? scale;
  final double scaleDown;
  final bool haptic;
  final BorderRadius? borderRadius;
  final bool enabled;

  @override
  State<ExpressSquish> createState() => _ExpressSquishState();
}

class _ExpressSquishState extends State<ExpressSquish> {
  bool _pressed = false;

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (!_isInteractive) return;
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interactive = _isInteractive;
    final targetScale = widget.scale ?? widget.scaleDown;
    final noAnim = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: interactive ? (_) => _setPressed(true) : null,
      onTapUp: interactive ? (_) => _setPressed(false) : null,
      onTapCancel: interactive ? () => _setPressed(false) : null,
      onTap: interactive && widget.onTap != null
          ? () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            }
          : null,
      onLongPress: interactive ? widget.onLongPress : null,
      child: AnimatedScale(
        scale: (_pressed && !noAnim) ? targetScale : 1.0,
        duration: Express.fast,
        curve: Express.settle,
        child: widget.borderRadius == null
            ? widget.child
            : ClipRRect(
                borderRadius: widget.borderRadius!,
                child: widget.child,
              ),
      ),
    );
  }
}

/// Staggered fade + subtle upward slide entrance animation.
class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = Express.normal,
    this.offsetY = 12.0,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(parent: _controller, curve: Express.settle);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Express.emphasized));

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(offset: _slide.value, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Smoothly tweens numeric readouts with tabular figures for zero layout jitter.
class AnimatedNumberText extends StatelessWidget {
  const AnimatedNumberText({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.duration = Express.quick,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  final double value;
  final String Function(double value) formatter;
  final TextStyle? style;
  final Duration duration;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final baseStyle = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: duration,
      curve: Express.settle,
      builder: (context, animatedValue, _) {
        return Text(
          formatter(animatedValue),
          style: baseStyle,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }
}
