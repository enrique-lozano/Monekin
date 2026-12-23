import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/database/services/user-setting/enum/app-fonts.enum.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/extensions/color.extensions.dart';
import 'package:monekin/core/presentation/styles/borders.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/utils/app_utils.dart';

import 'app_colors.dart';

bool isAppUsingDynamicColors = false;

bool isAppInDarkBrightness(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;
bool isAppInLightBrightness(BuildContext context) =>
    !isAppInDarkBrightness(context);

double getCardBorderRadius() {
  return AppUtils.isApple ? 16.0 : 12.0;
}

extension TextThemeExtension on TextTheme {
  /// Returns a new [TextTheme] where selected body and label text styles have their
  /// color updated to the specified [color].
  ///
  /// The styles affected by this change are:
  /// - [bodyLarge]
  /// - [bodyMedium]
  /// - [bodySmall]
  /// - [labelMedium]
  /// - [labelSmall]
  TextTheme withDifferentBodyColors(Color color) {
    TextStyle? applyColor(TextStyle? style) => style?.copyWith(color: color);

    return copyWith(
      bodyLarge: applyColor(bodyLarge),
      bodyMedium: applyColor(bodyMedium),
      bodySmall: applyColor(bodySmall),
      labelMedium: applyColor(labelMedium),
      labelSmall: applyColor(labelSmall),
    );
  }
}

/// Color scheme used when the dynamic colors are not applied: the one generated
/// from the accent color of the user (or the brand color if it is `auto`)
ColorScheme getFallbackColorScheme({
  required String accentColor,
  required bool isDark,
  required bool amoledMode,
}) {
  final accentColorValue = accentColor == 'auto'
      ? brandBlue
      : ColorHex.get(accentColor);

  return ColorScheme.fromSeed(
    seedColor: accentColorValue,
    brightness: isDark ? Brightness.dark : Brightness.light,
    surface: isDark
        ? (amoledMode
              ? Colors.black
              : accentColorValue.darkenPastel(amount: 0.92))
        : accentColorValue.lightenPastel(amount: 0.91),
  );
}

ThemeData getThemeData(
  BuildContext context, {
  required bool isDark,
  required bool amoledMode,
  required ColorScheme? lightDynamic,
  required ColorScheme? darkDynamic,
  required String accentColor,
}) {
  ThemeData theme;

  ColorScheme lightColorScheme;
  ColorScheme darkColorScheme;

  if (lightDynamic != null && darkDynamic != null && accentColor == 'auto') {
    // On Android S+ devices, use the provided dynamic color scheme.
    // (Recommended) Harmonize the dynamic color scheme' built-in semantic colors.
    lightColorScheme = ColorScheme.fromSeed(
      seedColor: lightDynamic.primary,
      brightness: Brightness.light,
      surface: lightDynamic.primary.lightenPastel(amount: 0.91),
    ).harmonized();

    // Repeat for the dark color scheme.
    darkColorScheme = ColorScheme.fromSeed(
      seedColor: darkDynamic.primary,
      brightness: Brightness.dark,
      surface: amoledMode
          ? Colors.black
          : darkDynamic.primary.darkenPastel(amount: 0.92),
    );

    // TODO: We can directly use the dynamic palette here, in the following way

    // lightColorScheme = lightDynamic.harmonized();
    // darkColorScheme = darkDynamic.harmonized();

    // if (amoledMode) {
    //   darkColorScheme = darkColorScheme.copyWith(surface: Colors.black);
    // }

    // However, the colorSchemes provided by the `dynamic_color` package do not generate the
    // new surface colors of Flutter 3.22. See https://github.com/material-foundation/flutter-packages/issues/582#issuecomment-2209591668
    // for more info

    isAppUsingDynamicColors = true; // ignore, only for demo purposes
  } else {
    // Otherwise, use fallback schemes:

    final fallbackScheme = getFallbackColorScheme(
      accentColor: accentColor,
      isDark: isDark,
      amoledMode: amoledMode,
    );

    lightColorScheme = fallbackScheme;
    darkColorScheme = fallbackScheme;
  }

  AppColors customAppColors = AppColors.fromColorScheme(
    isDark ? darkColorScheme : lightColorScheme,
  );

  final fontFamily = AppFonts.fromDB(appStateSettings[SettingKey.font])
      ?.fontFamilyName;

  theme = ThemeData(
    colorScheme: isDark ? darkColorScheme : lightColorScheme,
    brightness: isDark ? Brightness.dark : Brightness.light,
    useMaterial3: true,
    fontFamily: fontFamily,
    //materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    extensions: [customAppColors],
  );

  final textTheme = theme.textTheme.withDifferentBodyColors(
    customAppColors.textBody,
  );

  final cardColor = isDark
      ? theme.colorScheme.primary.darkenPastel(amount: .85)
      : theme.colorScheme.primary.lightenPastel(amount: .96);

  final defaultButtons = defaultButtonStyle(isDark: isDark);

  return theme.copyWith(
    textTheme: textTheme,
    scaffoldBackgroundColor: theme.colorScheme.surface,
    filledButtonTheme: FilledButtonThemeData(style: defaultButtons),
    elevatedButtonTheme: ElevatedButtonThemeData(style: defaultButtons),
    outlinedButtonTheme: OutlinedButtonThemeData(style: defaultButtons),
    textButtonTheme: TextButtonThemeData(style: defaultButtons),
    dividerTheme: const DividerThemeData(space: 0),
    cardColor: cardColor,
    cardTheme: CardThemeData(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(getCardBorderRadius()),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: theme.colorScheme.surfaceContainerHighest,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      hintStyle: TextStyle(color: customAppColors.textHint),
      helperStyle: TextStyle(color: customAppColors.textHint),
      border: appInputBorder,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: theme.colorScheme.primary,
      foregroundColor: theme.colorScheme.onPrimary,
    ),
    bottomSheetTheme: theme.bottomSheetTheme.copyWith(
      elevation: 0,
      dragHandleSize: const Size(25, 4),
      modalBackgroundColor: customAppColors.modalBackground,
      dragHandleColor: Colors.grey[300],
      clipBehavior: Clip.hardEdge,
    ),
    listTileTheme: ListTileThemeData(minVerticalPadding: 12),
    scrollbarTheme: AppUtils.isDesktop
        ? ScrollbarThemeData(
            thumbVisibility: const WidgetStatePropertyAll(true),
            thickness: const WidgetStatePropertyAll(7),
            radius: const Radius.circular(4),
            thumbColor: WidgetStateProperty.resolveWith(
              (states) => theme.colorScheme.onSurfaceVariant.withValues(
                alpha: states.contains(WidgetState.hovered) ? 0.7 : 0.45,
              ),
            ),
          )
        : null,
    // On desktop, icon buttons feel more native as compact, slightly-rounded
    // squares instead of the large fully-circular touch targets.
    iconButtonTheme: AppUtils.isDesktop
        ? IconButtonThemeData(
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(6),
              minimumSize: const Size(34, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          )
        : null,
    // On desktop, app bars read as flat toolbars separated from the content by
    // a subtle bottom hairline (instead of the mobile elevation/tint).
    appBarTheme: AppUtils.isDesktop
        ? AppBarTheme(
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            // Desktop icon buttons are compact; keep them off the window edge.
            actionsPadding: const EdgeInsetsDirectional.only(end: 12),
            shape: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          )
        : null,
  );
}
