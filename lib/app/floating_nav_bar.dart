import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';

/// Descriptor for a single item inside [FloatingNavBar].
class FloatingNavItem {
  const FloatingNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Spring-driven floating pill bottom navigation bar matching Lebar Book UX.
class FloatingNavBar extends StatefulWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.compact,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final ValueListenable<bool> compact;

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar>
    with TickerProviderStateMixin {
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 32,
  );

  late final AnimationController _lens;
  late final AnimationController _fold;

  @override
  void initState() {
    super.initState();
    _lens = AnimationController.unbounded(
      vsync: this,
      value: widget.selectedIndex.toDouble(),
    );
    _fold = AnimationController(
      vsync: this,
      duration: Express.quick,
      value: widget.compact.value ? 1 : 0,
    );
    widget.compact.addListener(_onCompact);
  }

  void _onCompact() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _fold.value = widget.compact.value ? 1 : 0;
    } else {
      widget.compact.value ? _fold.forward() : _fold.reverse();
    }
  }

  @override
  void didUpdateWidget(FloatingNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.compact != oldWidget.compact) {
      oldWidget.compact.removeListener(_onCompact);
      widget.compact.addListener(_onCompact);
    }
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _lens.value = widget.selectedIndex.toDouble();
      } else {
        _lens.animateWith(
          SpringSimulation(
            _spring,
            _lens.value,
            widget.selectedIndex.toDouble(),
            _lens.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    widget.compact.removeListener(_onCompact);
    _lens.dispose();
    _fold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.items.length;
    final screenW = MediaQuery.sizeOf(context).width;
    final maxBarWidth = (screenW - (count >= 4 ? 16 : 24)).clamp(260.0, 460.0);
    const pad = 5.0;

    return AnimatedBuilder(
      animation: Listenable.merge([_lens, _fold]),
      builder: (context, _) {
        final fold = Express.settle.transform(_fold.value);
        final height = (count >= 4 ? 60.0 : 58.0) - (10.0 * fold);
        final slotWidth = ((maxBarWidth - pad * 2 - 2) / count).clamp(
          72.0,
          140.0,
        );
        final barWidth = slotWidth * count + pad * 2 + 2;
        final lensPos = _lens.value.clamp(0.0, (count - 1).toDouble());

        return Container(
          width: barWidth,
          height: height,
          padding: const EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF1E1E22).withValues(alpha: 0.96)
                : Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.07),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.42 : 0.12),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final cellW = box.maxWidth / count;
              final lensLeft = lensPos * cellW;
              return Stack(
                children: [
                  Positioned(
                    left: lensLeft,
                    top: 0,
                    bottom: 0,
                    width: cellW,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(
                          (height - pad * 2) / 2,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: SizedBox(
                            height: box.maxHeight,
                            child: _NavPill(
                              item: widget.items[i],
                              selected: i == widget.selectedIndex,
                              near: (1 - (lensPos - i).abs()).clamp(0.0, 1.0),
                              fold: fold,
                              stacked: count >= 4,
                              activeFg: scheme.onPrimary,
                              inactiveColor: context.tokens.muted,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                widget.onSelect(i);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({
    required this.item,
    required this.selected,
    required this.near,
    required this.fold,
    required this.stacked,
    required this.activeFg,
    required this.inactiveColor,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool selected;
  final double near;
  final double fold;
  final bool stacked;
  final Color activeFg;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = Color.lerp(inactiveColor, activeFg, near)!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: stacked ? 4 : 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: stacked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 19 - (fold * 1.5), color: tint),
                      SizedBox(height: 2 - (fold * 1.0)),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5 - (fold * 0.5),
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: tint,
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 20 - (fold * 1.5), color: tint),
                      const SizedBox(width: 6),
                      Text(
                        item.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.0 - (fold * 0.8),
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: tint,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
