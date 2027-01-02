import 'package:material_ui/material_ui.dart';

import 'nocturne_theme.dart';

/// Shared spacing and content width for the five main destinations.
abstract final class HarmonyLayout {
  static const double maxContentWidth = 840;
  static const double gap = 16;
  static const double sectionGap = 24;
  static const double iconSize = 40;
  static const double minRowHeight = 64;

  static double gutter(double width) => width >= 600 ? 24 : 16;

  /// Extra height protects larger labels without hiding destinations.
  static double dockHeight(double scale) =>
      (64 + (scale - 1) * 20).clamp(64.0, 96.0).toDouble();

  static bool stackLedgerAmount(double width, double scale) =>
      width < 360 || width / scale < 400;
}

/// A single scroll column is centred on tablets; it never sets a fixed height.
class HarmonyContent extends StatelessWidget {
  const HarmonyContent({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: HarmonyLayout.maxContentWidth,
      ),
      child: child,
    ),
  );
}

/// One solid or lightly tinted material per group, not a live blur per row.
class HarmonySurface extends StatelessWidget {
  const HarmonySurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: MediaQuery.of(context).highContrast
          ? scheme.surface
          : theme.cardTheme.color ?? scheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class HarmonyIcon extends StatelessWidget {
  const HarmonyIcon({
    super.key,
    required this.icon,
    this.role = 'focus',
    this.size = HarmonyLayout.iconSize,
    this.circular = false,
  });
  final IconData icon;
  final String role;
  final double size;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final focus = role == 'focus';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: focus
            ? scheme.primaryContainer
            : Nocturne.background(context, role),
        borderRadius: BorderRadius.circular(circular ? size / 2 : 12),
      ),
      child: Icon(
        icon,
        size: size * .54,
        color: focus
            ? scheme.onPrimaryContainer
            : Nocturne.foreground(context, role),
      ),
    );
  }
}

/// All navigation rows share the same icon, text and chevron positions.
/// Text wraps naturally at large font sizes; the tap area can grow vertically.
class HarmonyMenuRow extends StatelessWidget {
  const HarmonyMenuRow({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle = '',
    this.role = 'focus',
    this.leading,
    this.emphasised = false,
  });
  final String title, subtitle, role;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? leading;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: HarmonyLayout.minRowHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                leading ?? HarmonyIcon(icon: icon, role: role),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style:
                            (emphasised
                                    ? theme.textTheme.titleLarge
                                    : theme.textTheme.titleMedium)
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: onTap == null
                                      ? s.onSurfaceVariant
                                      : s.onSurface,
                                ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: s.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: s.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HarmonySection extends StatelessWidget {
  const HarmonySection({
    super.key,
    this.title,
    required this.rows,
    this.footer,
  });
  final String? title, footer;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Semantics(
            header: true,
            child: Text(
              title!,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        HarmonySurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 68,
                    endIndent: 16,
                    color: theme.colorScheme.outlineVariant,
                  ),
                rows[i],
              ],
            ],
          ),
        ),
        if (footer != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              footer!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Value rows keep exact amounts readable and do not imply a tap where none
/// exists. Callers supply already-formatted/masked values.
class HarmonyValueRow extends StatelessWidget {
  const HarmonyValueRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    this.onTap,
  });

  final String title, subtitle, value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueText = Text(
      value,
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
    return InkWell(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final stacked = HarmonyLayout.stackLedgerAmount(box.maxWidth, scale);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                HarmonyIcon(icon: icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (stacked) ...[const SizedBox(height: 6), valueText],
                    ],
                  ),
                ),
                if (!stacked) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: box.maxWidth * .32,
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                if (onTap != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
