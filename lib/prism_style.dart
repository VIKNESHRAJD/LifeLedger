import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

class PrismStyle {
  static const cards = ['actions', 'agenda', 'progress', 'tools'];
  static const labels = {
    'actions': 'Quick actions',
    'agenda': 'Agenda',
    'progress': 'Progress',
    'tools': 'Personal tools',
  };
  static const layouts = ['Adaptive', 'Stacked', 'Compact'];
  static const materials = ['Frosted', 'Crystal', 'Satin', 'Gradient'];
  static const fonts = ['System', 'Serif', 'Monospace'];
  static const iconSets = ['Outline', 'Filled', 'Rounded'];
  final List<String> order;
  final Set<String> hidden;
  final String layout, material, font, icons;
  final double textScale;
  final bool motion, haptics;
  const PrismStyle({
    this.order = cards,
    this.hidden = const {},
    this.layout = 'Adaptive',
    this.material = 'Frosted',
    this.font = 'System',
    this.icons = 'Outline',
    this.textScale = 1,
    this.motion = true,
    this.haptics = true,
  });

  PrismStyle copyWith({
    List<String>? order,
    Set<String>? hidden,
    String? layout,
    String? material,
    String? font,
    String? icons,
    double? textScale,
    bool? motion,
    bool? haptics,
  }) => PrismStyle(
    order: List.unmodifiable(order ?? this.order),
    hidden: Set.unmodifiable(hidden ?? this.hidden),
    layout: layout ?? this.layout,
    material: material ?? this.material,
    font: font ?? this.font,
    icons: icons ?? this.icons,
    textScale: textScale ?? this.textScale,
    motion: motion ?? this.motion,
    haptics: haptics ?? this.haptics,
  );
  PrismStyle move(int from, int to) {
    final next = [...order];
    if (to > from) {
      to--;
    }
    if (from < 0 || from >= next.length || to < 0 || to >= next.length) {
      return this;
    }
    next.insert(to, next.removeAt(from));
    return copyWith(order: next);
  }

  /// Flutter onReorderItem already adjusts the destination index.
  PrismStyle moveItem(int from, int to) => move(from, to > from ? to + 1 : to);

  List<String> visible({required bool reminders}) => order
      .where((id) => !hidden.contains(id) && (id != 'agenda' || reminders))
      .toList();
  String encode() => jsonEncode({
    'version': 1,
    'order': order,
    'hidden': hidden.toList(),
    'layout': layout,
    'material': material,
    'font': font,
    'icons': icons,
    'textScale': textScale,
    'motion': motion,
    'haptics': haptics,
  });
  factory PrismStyle.decode(String raw) {
    final map = jsonDecode(raw);
    if (map is! Map<String, dynamic> || map['version'] != 1) {
      throw const FormatException('Invalid PRISM preferences');
    }
    String pick(String key, List<String> choices, String fallback) =>
        choices.contains(map[key]) ? map[key] as String : fallback;
    final order = <String>[];
    if (map['order'] is List) {
      for (final id in map['order'] as List) {
        if (id is String && cards.contains(id) && !order.contains(id)) {
          order.add(id);
        }
      }
    }
    order.addAll(cards.where((id) => !order.contains(id)));
    final hidden = map['hidden'] is List
        ? (map['hidden'] as List)
              .whereType<String>()
              .where(cards.contains)
              .toSet()
        : <String>{};
    final scale = map['textScale'];
    return PrismStyle(
      order: List.unmodifiable(order),
      hidden: Set.unmodifiable(hidden),
      layout: pick('layout', layouts, 'Adaptive'),
      material: pick('material', materials, 'Frosted'),
      font: pick('font', fonts, 'System'),
      icons: pick('icons', iconSets, 'Outline'),
      textScale: scale is num && scale.isFinite
          ? scale.toDouble().clamp(.9, 1.2).toDouble()
          : 1,
      motion: map['motion'] != false,
      haptics: map['haptics'] != false,
    );
  }
}

abstract final class PrismAppearance {
  static final style = ValueNotifier<PrismStyle>(const PrismStyle());
  static Future<void>? _loading;
  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/prism-appearance-v1.json');
  }

  static Future<void> load() => _loading ??= _read();
  static Future<void> _read() async {
    try {
      final file = await _file();
      if (await file.exists() && await file.length() < 8192) {
        style.value = PrismStyle.decode(await file.readAsString());
      }
    } catch (_) {
      /* A missing or invalid local preference must not prevent startup. */
    }
  }

  static Future<void> save(PrismStyle next) async {
    await load();
    final file = await _file();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(next.encode(), flush: true);
    await tmp.rename(file.path);
    style.value = next;
  }

  static void tap(BuildContext context) {
    if (style.value.haptics) {
      HapticFeedback.selectionClick();
    }
  }

  static Duration duration(BuildContext context, int milliseconds) =>
      !style.value.motion || MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
  static IconData icon(IconData outline, IconData filled, IconData rounded) =>
      switch (style.value.icons) {
        'Filled' => filled,
        'Rounded' => rounded,
        _ => outline,
      };
  static ThemeData theme(ThemeData base) {
    final p = style.value;
    final family = switch (p.font) {
      'Serif' => 'serif',
      'Monospace' => 'monospace',
      _ => null,
    };
    final regular = base.textTheme.apply(
      fontFamily: family,
      fontSizeFactor: p.textScale,
    );
    final primary = base.primaryTextTheme.apply(
      fontFamily: family,
      fontSizeFactor: p.textScale,
    );
    return base.copyWith(
      textTheme: regular,
      primaryTextTheme: primary,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const PrismTransition(),
        },
      ),
    );
  }

  static Color cardSurface(Color surface, Color accent, bool dark) {
    final amount = switch (style.value.material) {
      'Crystal' => dark ? 0.065 : .045,
      'Satin' => .015,
      'Gradient' => dark ? 0.12 : .075,
      _ => dark ? 0.035 : .02,
    };
    return Color.alphaBlend(accent.withValues(alpha: amount), surface);
  }

  static Gradient glass(ColorScheme s, bool dark) {
    final material = style.value.material;
    final tint = switch (material) {
      'Crystal' => .12,
      'Satin' => .035,
      'Gradient' => .23,
      _ => .08,
    };
    final a = Color.alphaBlend(
      s.primary.withValues(alpha: dark ? tint + .06 : tint),
      s.surface,
    );
    final b = Color.alphaBlend(
      s.tertiary.withValues(alpha: material == 'Gradient' ? 0.15 : .035),
      s.surfaceContainerHigh,
    );
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        a.withValues(alpha: material == 'Crystal' ? 0.80 : .96),
        b.withValues(alpha: material == 'Satin' ? 1 : .85),
      ],
    );
  }
}

class PrismTransition extends PageTransitionsBuilder {
  const PrismTransition();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!PrismAppearance.style.value.motion ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
      child: SlideTransition(
        position: animation.drive(
          Tween(
            begin: const Offset(.035, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: child,
      ),
    );
  }
}
