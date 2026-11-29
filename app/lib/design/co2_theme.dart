import 'package:co2/ui_kit.dart';

import 'co2_colors.dart';
import 'co2_metrics.dart';
import 'co2_type.dart';

ThemeData buildCo2Theme() {
  final dark = C.variant == Co2Variant.dark;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: C.accent,
    onPrimary: C.onAccent,
    primaryContainer: C.accentPressed,
    onPrimaryContainer: C.onAccent,
    secondary: C.accent,
    onSecondary: C.onAccent,
    surface: C.panel,
    onSurface: C.ink,
    surfaceContainerHighest: C.raised,
    onSurfaceVariant: C.muted,
    outline: C.hairline,
    outlineVariant: C.hairlineSoft,
    error: C.danger,
    onError: Color(0xFFFFFFFF),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.ground,
    canvasColor: C.ground,
    // 原文档的系统级反馈是 scale(0.95)，不用水波纹。
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    textTheme: TextTheme(
      displayLarge: T.display,
      headlineSmall: T.title,
      titleMedium: T.label,
      bodyLarge: T.body,
      bodyMedium: T.body,
      bodySmall: T.caption,
      labelLarge: T.label,
      labelMedium: T.label,
      labelSmall: T.micro,
    ),
    iconTheme: IconThemeData(color: C.muted, size: 22),
    dividerTheme: DividerThemeData(
      color: C.hairline,
      thickness: 1,
      space: 1,
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: C.accent,
      inactiveTrackColor: C.field,
      thumbColor: C.ink,
      overlayColor: Colors.transparent,
      overlayShape: RoundSliderOverlayShape(overlayRadius: 0),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 9),
      trackShape: RoundedRectSliderTrackShape(),
      showValueIndicator: ShowValueIndicator.never,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: C.raised,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: C.raised,
      elevation: 0,
      modalElevation: 0,
      dragHandleColor: C.disabled,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(M.rLg)),
        side: BorderSide(color: C.hairline, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.raised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(M.rLg)),
        side: BorderSide(color: C.hairline, width: 1),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.raised,
      contentTextStyle: T.body,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(M.rSm),
        side: BorderSide(color: C.hairline, width: 1),
      ),
    ),
  );
}
