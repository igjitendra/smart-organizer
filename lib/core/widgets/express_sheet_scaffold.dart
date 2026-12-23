import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';

/// Shared docked bottom-sheet container with a sticky header, scrollable body,
/// and keyboard-aware pinned primary/secondary footer actions.
class ExpressSheetScaffold extends StatelessWidget {
  const ExpressSheetScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    required this.primaryLabel,
    this.onPrimaryPressed,
    this.primaryIcon = LucideIcons.check,
    this.primaryBusy = false,
    this.secondaryLabel,
    this.onSecondaryPressed,
    this.errorText,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final IconData primaryIcon;
  final bool primaryBusy;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryPressed;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final tokens = context.tokens;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    final hasError = errorText != null && errorText!.trim().isNotEmpty;
    final hasSecondary =
        secondaryLabel != null && secondaryLabel!.trim().isNotEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.muted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(width: 38, height: 4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: tokens.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: trailing!,
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(LucideIcons.x, size: 19),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: tokens.cardBorder),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: child,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(top: BorderSide(color: tokens.cardBorder)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  viewInsets.bottom + 14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (hasError) ...<Widget>[
                      Text(
                        errorText!,
                        style: TextStyle(
                          color: tokens.outOfStock,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: <Widget>[
                        if (hasSecondary) ...<Widget>[
                          OutlinedButton(
                            onPressed: primaryBusy ? null : onSecondaryPressed,
                            child: Text(secondaryLabel!),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: primaryBusy ? null : onPrimaryPressed,
                            icon: primaryBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : Icon(primaryIcon, size: 18),
                            label: Text(primaryLabel),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
