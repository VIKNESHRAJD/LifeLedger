import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

enum TransportAppearance {
  system('Follow LifeLedger'),
  light('Sky Blue Glass'),
  dark('Starry Night Blue');

  const TransportAppearance(this.label);
  final String label;

  bool isDark(Brightness inherited) =>
      this == dark || (this == system && inherited == Brightness.dark);
}

/// This preference is independent of the ledger, global palette and Selene.
class TransportAppearanceStore {
  const TransportAppearanceStore(this.file);
  final File file;

  static Future<TransportAppearanceStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return TransportAppearanceStore(
      File('${dir.path}/transport-appearance-v1.txt'),
    );
  }

  Future<TransportAppearance> read() async {
    if (!await file.exists() || await file.length() > 128) {
      return TransportAppearance.system;
    }
    final value = (await file.readAsString()).trim();
    return TransportAppearance.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => TransportAppearance.system,
    );
  }

  Future<void> save(TransportAppearance mode) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(mode.name, flush: true);
    await temporary.rename(file.path);
  }
}

abstract final class TransportTheme {
  static ThemeData resolve(ThemeData base, TransportAppearance mode) {
    final dark = mode.isDark(base.brightness);
    final brightness = dark ? Brightness.dark : Brightness.light;
    final surface = dark ? const Color(0xFF10213E) : const Color(0xFFF3F8FF);
    final elevated = dark ? const Color(0xFF19365D) : const Color(0xFFDFEDFC);
    final canvas = dark ? const Color(0xFF050B1C) : const Color(0xFFE7F1FF);
    final border = dark ? const Color(0xFF506B97) : const Color(0xFF9BB9DE);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF2468C6),
          brightness: brightness,
        ).copyWith(
          surface: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: elevated,
          surfaceContainerHighest: elevated,
          surfaceTint: Colors.transparent,
          outlineVariant: border,
          primary: dark ? const Color(0xFFACD2FF) : const Color(0xFF124D9C),
          onPrimary: dark ? const Color(0xFF07192F) : Colors.white,
          onSurface: dark ? const Color(0xFFF1F6FF) : const Color(0xFF122B4C),
          onSurfaceVariant: dark
              ? const Color(0xFFCCDDF5)
              : const Color(0xFF36557B),
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: border),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: canvas,
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      pageTransitionsTheme: base.pageTransitionsTheme,
      visualDensity: base.visualDensity,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: shape,
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: scheme.primary,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
    );
  }
}

/// Static background, with no animation or full-screen blur.
class TransportBackdrop extends StatelessWidget {
  const TransportBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (MediaQuery.highContrastOf(context)) {
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF050B1C), Color(0xFF12356A), Color(0xFF060D21)]
              : const [Color(0xFFF3F9FF), Color(0xFFB9D8FF), Color(0xFFE6F2FF)],
        ),
      ),
      child: Stack(
        children: [
          if (dark)
            const Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: _Stars())),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _Stars extends CustomPainter {
  const _Stars();
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(35);
    final paint = Paint();
    for (var i = 0; i < 64; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      paint.color = const Color(0xFFD7E9FF)
          .withValues(alpha: .15 + random.nextDouble() * .36);
      canvas.drawCircle(Offset(x, y), i % 9 == 0 ? 1.4 : .7, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Stars oldDelegate) => false;
}

/// Frosted-looking gradient panels without expensive repeated backdrop blur.
class TransportGlass extends StatelessWidget {
  const TransportGlass({super.key, required this.child, this.margin});
  final Widget child;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final contrast = MediaQuery.highContrastOf(context);
    return Card(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      color: contrast ? theme.colorScheme.surface : Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: contrast
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: dark
                      ? const [Color(0xF0224070), Color(0xFA0B1935)]
                      : const [Color(0xF9FFFFFF), Color(0xF1DCEBFF)],
                ),
        ),
        child: child,
      ),
    );
  }
}
