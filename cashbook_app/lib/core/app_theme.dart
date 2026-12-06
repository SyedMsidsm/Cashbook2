import 'package:material_ui/material_ui.dart';

/// The colours of the owner's current cash-book app (spec §4).
abstract final class CbColors {
  static const blue = Color(0xFF2196F3);

  /// The logo: the ledger and its flap.
  static const cream = Color(0xFFFFF3DC);
  static const gold = Color(0xFFF2B01E);
  static const green = Color(0xFF43A047);
  static const red = Color(0xFFEF5350);

  /// The line written under his name in the intro.
  static const nameLine = Color(0xFFFFC107);
  static const list = Color(0xFFEEEEEE);
  static const dayRow = Color(0xFFF5F5F5);
  static const chosenChip = Color(0xFFE3F2FD);
  static const greenText = Color(0xFF1B5E20);
  static const redText = Color(0xFFC62828);
  static const zeroText = Color(0xFF1976D2);
}

/// A balance is green above 0, red below and blue at 0 (spec §4); lighter
/// shades in dark mode so it can still be read.
Color balanceColor(BuildContext context, int paise) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (paise > 0) return dark ? const Color(0xFF81C784) : CbColors.greenText;
  if (paise < 0) return dark ? const Color(0xFFEF9A9A) : CbColors.redText;
  return dark ? const Color(0xFF90CAF9) : CbColors.zeroText;
}

/// Text so large (the app's "Extra large", or the phone's own setting) that
/// things side by side no longer fit and are laid out one under another.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 12;

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return ThemeData(
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: CbColors.blue,
      brightness: brightness,
    ),
    scaffoldBackgroundColor: dark ? const Color(0xFF101211) : CbColors.list,
    fontFamily: 'PlusJakartaSans',
    // Urdu that he types shows in Noto Naskh.
    fontFamilyFallback: const ['NotoNaskhArabic'],
    // White cards on the grey list (spec §4).
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF1B1E1D) : Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: CbColors.blue,
      foregroundColor: Colors.white,
    ),
  );
}
