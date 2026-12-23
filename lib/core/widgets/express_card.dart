import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';

/// Rounded Lebar-style surface card with optional squish tap & haptic feedback.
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
    this.haptic = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool haptic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final tokens = context.tokens;
    final radius = borderRadius ?? BorderRadius.circular(Express.cardRadius);
    final surfaceColor = color ?? scheme.surfaceContainer;
    final outlineColor = borderColor ?? tokens.cardBorder;

    final box = Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: outlineColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );

    final isInteractive = onTap != null || onLongPress != null;
    final wrapped = isInteractive
        ? ExpressSquish(
            onTap: onTap,
            onLongPress: onLongPress,
            haptic: haptic,
            child: box,
          )
        : box;

    if (margin == EdgeInsets.zero) return wrapped;
    return Padding(padding: margin, child: wrapped);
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
    final scheme = context.colors;
    final tokens = context.tokens;
    final surfaceColor = color ?? scheme.surfaceContainer;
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

/// Lebar-matched row tile used inside [ExpressGroup] or standalone lists.
class ExpressGroupTile extends StatelessWidget {
  const ExpressGroupTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tint,
    this.trailing,
    this.busy = false,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? tint;
  final Widget? trailing;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final accent = tint ?? context.colors.primary;
    final tokens = context.tokens;

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: accent),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12.5, color: tokens.muted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          else
            trailing ??
                Icon(LucideIcons.chevronRight, size: 20, color: tokens.muted),
        ],
      ),
    );

    if (busy || (onTap == null && onLongPress == null)) {
      return content;
    }
    return ExpressSquish(
      onTap: onTap,
      onLongPress: onLongPress,
      haptic: onTap != null,
      child: content,
    );
  }
}

/// Compact KPI tile with tabular figures matching Lebar's `MiniStatTile`.
class MiniStatTile extends StatelessWidget {
  const MiniStatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 16, color: tint),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: context.colors.onSurface,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: context.tokens.muted,
          ),
        ),
      ],
    );

    if (onTap == null) return col;
    return ExpressSquish(onTap: onTap, haptic: true, child: col);
  }
}

/// Horizontal row of equal-width KPI widgets separated by subtle hairline dividers.
class MiniStatRow extends StatelessWidget {
  const MiniStatRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final dividerColor = context.tokens.cardBorder;
    return Row(
      children: <Widget>[
        for (var i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0)
            Container(
              width: 1,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: dividerColor,
            ),
          Expanded(child: children[i]),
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
    Duration duration = const Duration(seconds: 2),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, keyboardOpen ? 16 : 84),
          backgroundColor: isError ? context.tokens.outOfStock : null,
          duration: duration,
        ),
      );
  }
}
