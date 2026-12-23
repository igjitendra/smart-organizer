import 'package:flutter/material.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';

/// Semantic theme extension tokens matching Lebar's Industrial Clarity system.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.inStock,
    required this.lowStock,
    required this.outOfStock,
    required this.proof,
    required this.transfer,
    required this.muted,
    required this.cardBorder,
  });

  final Color inStock;
  final Color lowStock;
  final Color outOfStock;
  final Color proof;
  final Color transfer;
  final Color muted;
  final Color cardBorder;

  static const AppTokens light = AppTokens(
    inStock: AppPalette.inStockGreen,
    lowStock: AppPalette.lowStockAmber,
    outOfStock: AppPalette.outOfStockRed,
    proof: AppPalette.proofBlue,
    transfer: AppPalette.transferCyan,
    muted: AppPalette.lightMuted,
    cardBorder: AppPalette.lightBorder,
  );

  static const AppTokens dark = AppTokens(
    inStock: AppPalette.inStockGreen,
    lowStock: AppPalette.lowStockAmber,
    outOfStock: AppPalette.outOfStockRed,
    proof: AppPalette.proofBlue,
    transfer: AppPalette.transferCyan,
    muted: AppPalette.darkMuted,
    cardBorder: AppPalette.darkBorder,
  );

  @override
  AppTokens copyWith({
    Color? inStock,
    Color? lowStock,
    Color? outOfStock,
    Color? proof,
    Color? transfer,
    Color? muted,
    Color? cardBorder,
  }) {
    return AppTokens(
      inStock: inStock ?? this.inStock,
      lowStock: lowStock ?? this.lowStock,
      outOfStock: outOfStock ?? this.outOfStock,
      proof: proof ?? this.proof,
      transfer: transfer ?? this.transfer,
      muted: muted ?? this.muted,
      cardBorder: cardBorder ?? this.cardBorder,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      inStock: Color.lerp(inStock, other.inStock, t) ?? inStock,
      lowStock: Color.lerp(lowStock, other.lowStock, t) ?? lowStock,
      outOfStock: Color.lerp(outOfStock, other.outOfStock, t) ?? outOfStock,
      proof: Color.lerp(proof, other.proof, t) ?? proof,
      transfer: Color.lerp(transfer, other.transfer, t) ?? transfer,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
    );
  }
}

/// Convenient BuildContext accessor for [AppTokens] and [ColorScheme].
extension AppTokensContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  AppTokens get tokens {
    final theme = Theme.of(this);
    return theme.extension<AppTokens>() ??
        (theme.brightness == Brightness.dark
            ? AppTokens.dark
            : AppTokens.light);
  }
}
