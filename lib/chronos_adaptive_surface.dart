import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';

class ChronoSurface extends StatelessWidget {
  final Widget child;
  const ChronoSurface({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      AtlasGlass(padding: const EdgeInsets.all(16), child: child);
}
