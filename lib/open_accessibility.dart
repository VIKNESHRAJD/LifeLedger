import 'package:material_ui/material_ui.dart';

/// Keep destination icons and the selected label when the dock is constrained.
bool compactNavigation(double width, double scale) => width / scale < 340;

/// Avoid clipped quick-action labels in narrow layouts or with larger text.
bool stackQuickActions(
  double width,
  double scale,
  String layout,
  double prismScale,
) =>
    width / scale < 280 ||
    scale > 1.35 ||
    layout == 'Stacked' ||
    prismScale > 1.1;

class OpenHeading extends StatelessWidget {
  final String label;
  const OpenHeading(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
      ),
    ),
  );
}
