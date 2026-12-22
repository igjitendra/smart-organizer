import 'package:flutter/material.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';

/// Rounded Lebar-style surface card with optional squish tap feedback.
class ExpressCard extends StatelessWidget {
  const ExpressCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.borderRadius,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final radius = borderRadius ?? BorderRadius.circular(Express.cardRadius);
    final surfaceColor = color ?? theme.colorScheme.surface;
    final outlineColor = borderColor ?? tokens.cardBorder;

    final cardContent = Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: radius,
        border: Border.all(color: outlineColor),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    final isInteractive = onTap != null || onLongPress != null;
    final wrapped = isInteractive
        ? ExpressSquish(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: radius,
            child: cardContent,
          )
        : cardContent;

    if (margin == EdgeInsets.zero) return wrapped;
    return Padding(
      padding: margin,
      child: wrapped,
    );
  }
}

/// Groups multiple tiles with outer [Express.groupEdge] and inner [Express.groupJoint] radii.
class ExpressGroup extends StatelessWidget {
  const ExpressGroup({
    super.key,
    required this.children,
    this.color,
    this.borderColor,
  });

  final List<Widget> children;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final surfaceColor = color ?? theme.colorScheme.surface;
    final outlineColor = borderColor ?? tokens.cardBorder;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: Express.groupGap),
          Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: _radiusForIndex(i, children.length),
              border: Border.all(color: outlineColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: children[i],
          ),
        ],
      ],
    );
  }

  static BorderRadius _radiusForIndex(int index, int total) {
    if (total == 1) {
      return BorderRadius.circular(Express.groupEdge);
    }
    if (index == 0) {
      return const BorderRadius.vertical(
        top: Radius.circular(Express.groupEdge),
        bottom: Radius.circular(Express.groupJoint),
      );
    }
    if (index == total - 1) {
      return const BorderRadius.vertical(
        top: Radius.circular(Express.groupJoint),
        bottom: Radius.circular(Express.groupEdge),
      );
    }
    return BorderRadius.circular(Express.groupJoint);
  }
}

/// Standard row tile used inside [ExpressGroup] or standalone cards.
class ExpressGroupTile extends StatelessWidget {
  const ExpressGroupTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: padding,
          child: Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      child: title,
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      DefaultTextStyle.merge(
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: context.tokens.muted,
                            ),
                        child: subtitle!,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 10),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact KPI tile with tabular figures.
class MiniStatTile extends StatelessWidget {
  const MiniStatTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final radius = BorderRadius.circular(18);

    return ExpressSquish(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: radius,
          border: Border.all(color: tokens.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(
                    icon,
                    size: 13,
                    color: valueColor ?? tokens.muted,
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal row of equal-width [MiniStatTile] widgets.
class MiniStatRow extends StatelessWidget {
  const MiniStatRow({
    super.key,
    required this.tiles,
    this.spacing = 8,
  });

  final List<MiniStatTile> tiles;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Row(
      children: <Widget>[
        for (var i = 0; i < tiles.length; i++) ...<Widget>[
          if (i > 0) SizedBox(width: spacing),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

/// Floating snackbar helper styled for Industrial Clarity.
abstract final class AppToast {
  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final bg = isError ? tokens.outOfStock : theme.colorScheme.inverseSurface;
    final fg = isError ? Colors.white : theme.colorScheme.onInverseSurface;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: duration,
          backgroundColor: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, color: fg, size: 18),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
