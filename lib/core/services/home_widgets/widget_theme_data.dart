import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/theme.dart';

/// Colors of the home screen widgets when the user has chosen an accent color.
///
/// With the `auto` accent the widgets don't get any color from the app: they
/// use the Material You colors of the system (Android 12+).
class WidgetThemeData {
  const WidgetThemeData._();

  /// Entries to store in the widget shared preferences. A `null` value removes
  /// the entry. Colors are stored as signed 32 bits ARGB integers, as expected
  /// by the Android side.
  static Map<String, int?> toPrefs({
    required String accentColor,
    required String themeMode,
    required bool amoledMode,
  }) {
    final isCustom = accentColor != 'auto';

    // When the app forces a brightness, the widgets always use it
    final light = themeMode == 'dark' ? Brightness.dark : Brightness.light;
    final dark = themeMode == 'light' ? Brightness.light : Brightness.dark;

    return {
      ..._brightnessPrefs('light', accentColor, light, amoledMode, isCustom),
      ..._brightnessPrefs('dark', accentColor, dark, amoledMode, isCustom),
    };
  }

  static Map<String, int?> _brightnessPrefs(
    String key,
    String accentColor,
    Brightness brightness,
    bool amoledMode,
    bool isCustom,
  ) {
    if (!isCustom) {
      return {for (final name in _names) 'theme_${key}_$name': null};
    }

    // The same scheme that the app uses with a custom accent color
    final scheme = getFallbackColorScheme(
      accentColor: accentColor,
      isDark: brightness == Brightness.dark,
      amoledMode: amoledMode,
    );

    int argb(Color c) => c.toARGB32().toSigned(32);

    return {
      'theme_${key}_bg': argb(scheme.surface),
      'theme_${key}_fg': argb(scheme.onSurface),
      'theme_${key}_secondary': argb(scheme.onSurfaceVariant),
      'theme_${key}_accent': argb(scheme.primary),
      'theme_${key}_on_accent': argb(scheme.onPrimary),
    };
  }

  static const _names = ['bg', 'fg', 'secondary', 'accent', 'on_accent'];
}
