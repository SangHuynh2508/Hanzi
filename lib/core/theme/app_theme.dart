import 'package:material_ui/material_ui.dart';

/// Giao diện "Từ điển Hán-Việt" (Figma: Hanzi – luồng chính).
/// Nền giấy, chữ mực, một màu son nhấn; phân cấp bằng cỡ chữ và đường kẻ
/// 1px thay cho thẻ nổi. Phông dùng của hệ thống: 'serif' trên Android là
/// Noto Serif, chữ Hán lấy phông CJK có sẵn của máy.
class AppTheme {
  static const paper = Color(0xFFF6F6F3);
  static const paper2 = Color(0xFFECECE7);
  static const sheet = Color(0xFFFFFFFF);
  static const ink = Color(0xFF121212);
  static const ink2 = Color(0xFF4A4F57);
  static const slate = Color(0xFF3A4A5C);
  static const rule = Color(0xFFD6D6D0);
  static const son = Color(0xFFC62828);
  static const sonContainer = Color(0xFFF8E1DE);

  // Hai màu biểu đồ: thực tế / dự đoán. Phân biệt được khi mù màu đỏ-lục, đủ
  // tương phản với nền sáng và nền tối.
  static Color chartActual(Brightness b) =>
      b == Brightness.light ? son : const Color(0xFFE05A50);
  static Color chartPredicted(Brightness b) =>
      b == Brightness.light ? const Color(0xFF2F6DA8) : const Color(0xFF4F8FCB);

  static const radius = BorderRadius.all(Radius.circular(4));
  static const _serif = 'serif';

  // Kiểu chữ riêng của mục từ; màu lấy từ colorScheme ở chỗ dùng.
  static const hanL = TextStyle(
    fontSize: 64,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const hanM = TextStyle(fontSize: 28, height: 1.3);
  static const hanS = TextStyle(fontSize: 22, height: 1.3);
  static const hanVietL = TextStyle(
    fontFamily: _serif,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
  );
  static const hanVietS = TextStyle(
    fontFamily: _serif,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 1,
  );
  static const pinyinL = TextStyle(fontSize: 20, fontStyle: FontStyle.italic);
  static const pinyinS = TextStyle(fontSize: 14, fontStyle: FontStyle.italic);
  static const meaning = TextStyle(
    fontFamily: _serif,
    fontSize: 16,
    height: 1.5,
  );

  static final light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: son,
      onPrimary: Colors.white,
      primaryContainer: sonContainer,
      onPrimaryContainer: Color(0xFF8E1B1B),
      secondary: slate,
      onSecondary: Colors.white,
      secondaryContainer: paper2,
      onSecondaryContainer: ink,
      error: son,
      onError: Colors.white,
      errorContainer: sonContainer,
      onErrorContainer: Color(0xFF8E1B1B),
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: ink2,
      surfaceContainerLowest: sheet,
      surfaceContainerLow: paper,
      surfaceContainer: paper,
      surfaceContainerHigh: paper2,
      surfaceContainerHighest: paper2,
      outline: ink2,
      outlineVariant: rule,
    ),
  );

  // ponytail: bản tối vẫn sinh từ màu son; làm tay khi thiết kế có bản tối.
  static final dark = _build(
    ColorScheme.fromSeed(seedColor: son, brightness: Brightness.dark),
  );

  static ThemeData _build(ColorScheme s) {
    final base = ThemeData(colorScheme: s);
    final t = base.textTheme;
    const shape = RoundedRectangleBorder(borderRadius: radius);
    return base.copyWith(
      scaffoldBackgroundColor: s.surface,
      textTheme: t.copyWith(
        headlineLarge: t.headlineLarge?.copyWith(
          fontFamily: _serif,
          fontWeight: FontWeight.w700,
        ),
        headlineMedium: t.headlineMedium?.copyWith(
          fontFamily: _serif,
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: t.headlineSmall?.copyWith(
          fontFamily: _serif,
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: s.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.surface,
        indicatorColor: s.primaryContainer,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (st) => IconThemeData(
            color: st.contains(WidgetState.selected)
                ? s.primary
                : s.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: s.surface,
        indicatorColor: s.primaryContainer,
        selectedIconTheme: IconThemeData(color: s.primary),
      ),
      dividerTheme: DividerThemeData(
        color: s.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: s.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: shape,
          minimumSize: const Size(64, 48),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: shape,
          minimumSize: const Size(64, 48),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape),
      ),
      cardTheme: CardThemeData(
        shape: shape,
        elevation: 0,
        color: s.surfaceContainerLowest,
      ),
      chipTheme: base.chipTheme.copyWith(shape: shape),
      dialogTheme: const DialogThemeData(shape: shape),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.surface,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: s.primaryContainer,
        foregroundColor: s.primary,
      ),
    );
  }
}
