import 'package:material_ui/material_ui.dart';

/// Aperture: true black and neutral elevated surfaces; retains saved palette identifiers.
abstract final class Nocturne {
  static bool dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
  static const canvasDark = Color(0xFF000000);
  static const surfaceDark = Color(0xFF121212);
  static const raisedDark = Color(0xFF1C1C1E);
  static const inkDark = Color(0xFFF5F5F7);
  static const mutedDark = Color(0xFFB0B0B5);
  static const canvasLight = Color(0xFFF5F5F7);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const inkLight = Color(0xFF1D1D1F);
  static const mutedLight = Color(0xFF56565B);
  static const violetDark = Color(0xFFA8C7FF);
  static const violetLight = Color(0xFF0058B8);
  static const tealDark = Color(0xFF6EDDC1);
  static const tealLight = Color(0xFF126B57);
  static const coralDark = Color(0xFFFFA69C);
  static const coralLight = Color(0xFFAA4339);
  static const goldDark = Color(0xFFF4CF87);
  static const goldLight = Color(0xFF80590F);
  static const blueDark = Color(0xFF70D7E8);
  static const blueLight = Color(0xFF006478);
  static Color accent(bool dark, String palette) => switch (palette) {
    'ocean' => dark ? blueDark : blueLight,
    'plum' => dark ? const Color(0xFFE0AAED) : const Color(0xFF864497),
    'terracotta' => dark ? const Color(0xFFFFB79B) : const Color(0xFF984B30),
    _ => dark ? violetDark : violetLight,
  };
  static Color tone(bool dark, String role) => switch (role) {
    'income' => dark ? tealDark : tealLight,
    'expense' => dark ? coralDark : coralLight,
    'plan' => dark ? goldDark : goldLight,
    'receipt' => dark ? blueDark : blueLight,
    _ => dark ? violetDark : violetLight,
  };
  static Color tint(bool dark, String role) => switch (role) {
    'income' => dark ? const Color(0xFF19362F) : const Color(0xFFE0F5EE),
    'expense' => dark ? const Color(0xFF3B272D) : const Color(0xFFFBE9E7),
    'plan' => dark ? const Color(0xFF382F25) : const Color(0xFFFFF1D6),
    'receipt' => dark ? const Color(0xFF132D34) : const Color(0xFFE0F3F6),
    _ => dark ? const Color(0xFF1B2C46) : const Color(0xFFE7F0FF),
  };
  static Color foreground(BuildContext context, String role) =>
      tone(dark(context), role);
  static Color background(BuildContext context, String role) =>
      tint(dark(context), role);
  static String legacyRole(Color color) {
    if (color == const Color(0xFFC8E8D8)) return 'income';
    if (color == const Color(0xFFF8D5C7)) return 'expense';
    if (color == const Color(0xFFF0D48C)) return 'plan';
    return 'focus';
  }

  static Color legacyBackground(BuildContext context, Color color) =>
      background(context, legacyRole(color));
  static Color legacyForeground(BuildContext context, Color color) =>
      foreground(context, legacyRole(color));
  static Color legibleText(Color color) =>
      color.computeLuminance() >= .179 ? Colors.black : Colors.white;
  static Color panel(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainer;
  static Color hero(BuildContext context) =>
      dark(context) ? const Color(0xFF1C1C1E) : const Color(0xFF1D1D1F);
  static const heroText = Color(0xFFF5F5F7);
  static const heroMuted = Color(0xFFD1D1D6);
  static List<Color> chart(bool dark) => dark
      ? const [
          tealDark,
          coralDark,
          violetDark,
          goldDark,
          blueDark,
          Color(0xFFF0A5D2),
          Color(0xFFAFD49C),
          Color(0xFFC1C8DC),
        ]
      : const [
          tealLight,
          coralLight,
          violetLight,
          goldLight,
          blueLight,
          Color(0xFF983E77),
          Color(0xFF4C702F),
          Color(0xFF58637C),
        ];
  static final Map<(bool, String), ThemeData> _themes = {};
  static ThemeData theme(bool dark, String palette) {
    final key = (
      dark,
      const ['ocean', 'plum', 'terracotta'].contains(palette)
          ? palette
          : 'field',
    );
    return _themes.putIfAbsent(key, () => _buildTheme(key.$1, key.$2));
  }

  static ThemeData _buildTheme(bool dark, String palette) {
    final primary = accent(dark, palette);
    final surface = dark ? surfaceDark : surfaceLight;
    final canvas = dark ? canvasDark : canvasLight;
    final on = dark ? inkDark : inkLight;
    final muted = dark ? mutedDark : mutedLight;
    final border = dark ? const Color(0xFF333336) : const Color(0xFFE0E0E4);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: primary,
          onPrimary: dark ? canvasDark : Colors.white,
          primaryContainer: tint(dark, 'focus'),
          onPrimaryContainer: on,
          secondary: tone(dark, 'income'),
          onSecondary: dark ? canvasDark : Colors.white,
          secondaryContainer: tint(dark, 'income'),
          onSecondaryContainer: on,
          tertiary: tone(dark, 'plan'),
          onTertiary: dark ? canvasDark : Colors.white,
          tertiaryContainer: tint(dark, 'plan'),
          onTertiaryContainer: on,
          surface: surface,
          onSurface: on,
          onSurfaceVariant: muted,
          surfaceDim: canvas,
          surfaceBright: dark ? raisedDark : Colors.white,
          surfaceContainerLowest: canvas,
          surfaceContainerLow: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: dark ? raisedDark : const Color(0xFFECECEF),
          surfaceContainerHighest: dark
              ? const Color(0xFF2C2C2E)
              : const Color(0xFFE5E5EA),
          outline: muted,
          outlineVariant: border,
          surfaceTint: Colors.transparent,
          error: tone(dark, 'expense'),
          onError: dark ? canvasDark : Colors.white,
          errorContainer: tint(dark, 'expense'),
          onErrorContainer: on,
        );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      dividerColor: border,
      textTheme: base.textTheme.apply(bodyColor: on, displayColor: on),
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: on,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: tint(dark, 'focus'),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : muted,
            size: 24,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? on : muted,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: scheme.onPrimary,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 9),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}

class NocturneLink extends StatelessWidget {
  final String title, subtitle, role;
  final IconData icon;
  final VoidCallback? onTap;
  const NocturneLink({
    super.key,
    required this.title,
    required this.subtitle,
    required this.role,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: s.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Nocturne.background(context, role),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Nocturne.foreground(context, role)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: s.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, color: s.onSurfaceVariant, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
