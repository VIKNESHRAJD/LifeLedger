import 'prism_style.dart';
import 'prism_editor.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'ledger_data.dart';

class AtlasStyle {
  final String palette;
  final bool glass;
  const AtlasStyle({this.palette = 'Original', this.glass = true});
  static const palettes = <String, Color>{
    'Midnight glass': Color(0xFF579CFF),
    'Original': Color(0xFF6475C7),
    'Sapphire': Color(0xFF2768D8),
    'Jade': Color(0xFF087D62),
    'Amethyst': Color(0xFF7946BC),
    'Amber': Color(0xFF936014),
    'Coral': Color(0xFFC54F35),
    'Glacier': Color(0xFF007F91),
    'Graphite': Color(0xFF53616F),
    'Rosewood': Color(0xFFA73F68),
    'Indigo': Color(0xFF4848C5),
    'Forest': Color(0xFF46723A),
    'Lavender': Color(0xFF7761A5),
    'Cobalt': Color(0xFF1648B8),
    'Aqua': Color(0xFF0088A8),
    'Emerald': Color(0xFF00864C),
    'Midnight': Color(0xFF2D426F),
    'Copper': Color(0xFFAC5B36),
    'Gold': Color(0xFFA18424),
    'Ruby': Color(0xFFB82B48),
    'Slate': Color(0xFF65748C),
    'Orchid': Color(0xFFA246B5),
    'Seafoam': Color(0xFF438F80),
    'Espresso': Color(0xFF795548),
    'Onyx': Color(0xFF46464A),
    'Sandstone': Color(0xFF96734C),
    'Periwinkle': Color(0xFF656BD2),
    'Moss': Color(0xFF6A7831),
    'Teal': Color(0xFF00756E),
    'Aurora': Color(0xFF36A1AF),
    'Iris': Color(0xFF6257C4),
    'Champagne': Color(0xFFB28A50),
    'Mulberry': Color(0xFF843E87),
    'Peacock': Color(0xFF126E82),
    'Citrus': Color(0xFF797F22),
    'Terracotta': Color(0xFFB75E43),
    'Steel Blue': Color(0xFF4D77A9),
  };
  String encode() =>
      jsonEncode({'version': 1, 'palette': palette, 'glass': glass});
  factory AtlasStyle.decode(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> ||
        j['version'] != 1 ||
        !palettes.containsKey(j['palette']) ||
        j['glass'] is! bool) {
      throw const FormatException('Invalid appearance preferences');
    }
    return AtlasStyle(
      palette: j['palette'] as String,
      glass: j['glass'] as bool,
    );
  }
}

abstract final class AtlasAppearance {
  static final style = ValueNotifier<AtlasStyle>(const AtlasStyle());
  static Future<void>? _loading;
  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/atlas-appearance-v1.json');
  }

  static Future<void> load() => _loading ??= _read();
  static Future<void> _read() async {
    try {
      final file = await _file();
      if (await file.exists() && await file.length() < 4096) {
        style.value = AtlasStyle.decode(await file.readAsString());
      }
    } catch (_) {
      /* Keep default if preferences or platform are unavailable. */
    }
  }

  static Future<void> save(AtlasStyle next) async {
    await load();
    final file = await _file();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(next.encode(), flush: true);
    await tmp.rename(file.path);
    style.value = next;
  }

  static ThemeData apply(ThemeData base, bool dark, [AtlasStyle? choice]) {
    final p = choice ?? style.value;
    final original = base.colorScheme;
    final seed = p.palette == 'Original'
        ? original.primary
        : AtlasStyle.palettes[p.palette]!;
    final generated = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    final primary = p.palette == 'Original'
        ? original.primary
        : generated.primary;
    final onPrimary = p.palette == 'Original'
        ? original.onPrimary
        : generated.onPrimary;
    final canvas = dark ? Colors.black : const Color(0xFFF5F5F7);
    final midnight = dark && p.palette == 'Midnight glass';
    final surface = midnight
        ? const Color(0xFF080D17)
        : dark
        ? const Color(0xFF141416)
        : Colors.white;
    final high = midnight
        ? const Color(0xFF101E32)
        : dark
        ? const Color(0xFF202024)
        : const Color(0xFFECEEF2);
    final highest = midnight
        ? const Color(0xFF192B46)
        : dark
        ? const Color(0xFF29292E)
        : const Color(0xFFE2E5EB);
    final border = midnight
        ? const Color(0xFF304B72)
        : dark
        ? const Color(0xFF36363D)
        : const Color(0xFFD9DBE1);
    final scheme = original.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: p.palette == 'Original'
          ? original.primaryContainer
          : generated.primaryContainer,
      onPrimaryContainer: p.palette == 'Original'
          ? original.onPrimaryContainer
          : generated.onPrimaryContainer,
      surface: surface,
      surfaceDim: canvas,
      surfaceBright: high,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: high,
      surfaceContainerHighest: highest,
      outlineVariant: border,
      outline: midnight ? const Color(0xFF88A5CD) : original.outline,
      surfaceTint: Colors.transparent,
    );
    return PrismAppearance.theme(
      base.copyWith(
        colorScheme: scheme,
        primaryColor: primary,
        scaffoldBackgroundColor: canvas,
        dividerColor: border,
        listTileTheme: base.listTileTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          horizontalTitleGap: 12,
          minLeadingWidth: 24,
        ),
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: canvas,
          foregroundColor: scheme.onSurface,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: base.cardTheme.copyWith(
          color: p.glass
              ? PrismAppearance.cardSurface(surface, primary, dark)
              : surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: border),
          ),
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          fillColor: p.glass
              ? Color.alphaBlend(primary.withValues(alpha: .035), surface)
              : surface,
        ),
        dialogTheme: base.dialogTheme.copyWith(
          backgroundColor: high,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: base.navigationBarTheme.copyWith(
          backgroundColor: Colors.transparent,
          indicatorColor: scheme.primaryContainer,
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? primary
                  : scheme.onSurfaceVariant,
              size: 24,
            ),
          ),
        ),
        floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
          backgroundColor: primary,
          foregroundColor: onPrimary,
        ),
        progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
          color: primary,
          linearTrackColor: highest,
        ),
        dividerTheme: base.dividerTheme.copyWith(color: border),
        bottomSheetTheme: base.bottomSheetTheme.copyWith(backgroundColor: high),
      ),
    );
  }
}

/// Keeps the existing app navigator and state; rebuilds only its theme configuration.
class AtlasThemeHost extends StatefulWidget {
  final WidgetBuilder builder;
  const AtlasThemeHost({super.key, required this.builder});
  @override
  State<AtlasThemeHost> createState() => _AtlasThemeHostState();
}

class _AtlasThemeHostState extends State<AtlasThemeHost> {
  @override
  void initState() {
    super.initState();
    AtlasAppearance.load();
    PrismAppearance.load();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AtlasStyle>(
    valueListenable: AtlasAppearance.style,
    builder: (context, _, _) => ValueListenableBuilder<PrismStyle>(
      valueListenable: PrismAppearance.style,
      builder: (context, _, _) => widget.builder(context),
    ),
  );
}

/// A single clipped frosted pane. Avoid expensive blur on individual list rows.
class AtlasGlass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  const AtlasGlass({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 26,
    this.blur = false,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), s = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final enabled =
        AtlasAppearance.style.value.glass &&
        !MediaQuery.of(context).highContrast;
    final r = BorderRadius.circular(radius);
    final pane = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: enabled ? null : s.surfaceContainer,
        gradient: enabled ? PrismAppearance.glass(s, dark) : null,
        borderRadius: r,
        border: Border.all(
          color: enabled
              ? (dark ? Colors.white24 : Colors.white)
              : s.outlineVariant,
          width: 1.2,
        ),
      ),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? .30 : .09),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: enabled && blur
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: PrismAppearance.style.value.material == 'Satin'
                      ? 4
                      : 10,
                  sigmaY: PrismAppearance.style.value.material == 'Satin'
                      ? 4
                      : 10,
                ),
                child: pane,
              )
            : pane,
      ),
    );
  }
}

class AtlasAppearanceShortcut extends StatelessWidget {
  final LedgerStore store;
  const AtlasAppearanceShortcut({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.palette_outlined),
      title: const Text('Appearance'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AtlasAppearancePage(store: store),
        ),
      ),
    ),
  );
}

class AtlasAppearancePage extends StatefulWidget {
  final LedgerStore store;
  const AtlasAppearancePage({super.key, required this.store});
  @override
  State<AtlasAppearancePage> createState() => _AtlasAppearancePageState();
}

class _AtlasAppearancePageState extends State<AtlasAppearancePage> {
  bool busy = false;
  Future<void> change(AtlasStyle style) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await AtlasAppearance.save(style);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save appearance.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> changeMode(bool dark) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.store.setDark(dark);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not save mode.')));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: ValueListenableBuilder<AtlasStyle>(
        valueListenable: AtlasAppearance.style,
        builder: (context, p, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Home, typography & motion'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PrismEditor()),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AtlasGlass(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Dark mode'),
                    secondary: const Icon(Icons.dark_mode_outlined),
                    value: widget.store.dark,
                    onChanged: busy ? null : changeMode,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  SwitchListTile(
                    title: const Text('Liquid glass'),
                    secondary: const Icon(Icons.layers_outlined),
                    value: p.glass,
                    onChanged: busy
                        ? null
                        : (v) =>
                              change(AtlasStyle(palette: p.palette, glass: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Colour',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : () => change(const AtlasStyle()),
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, layout) {
                final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
                final columns = (layout.maxWidth / (100 * scale))
                    .floor()
                    .clamp(1, 5)
                    .toInt();
                return GridView.count(
                  crossAxisCount: columns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent:
                      82 + 24 * (scale - 1).clamp(0.0, 3.0).toDouble(),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final item in AtlasStyle.palettes.entries)
                      Semantics(
                        selected: p.palette == item.key,
                        button: true,
                        child: Material(
                          color: s.surface,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: busy
                                ? null
                                : () => change(
                                    AtlasStyle(
                                      palette: item.key,
                                      glass: p.glass,
                                    ),
                                  ),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: p.palette == item.key
                                      ? s.primary
                                      : s.outlineVariant,
                                  width: p.palette == item.key ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundColor: item.value,
                                    child: p.palette == item.key
                                        ? const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                            size: 17,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      item.key,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
