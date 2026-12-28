import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';

class ContinuumSurface extends StatelessWidget {
  final Widget child;
  const ContinuumSurface({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      AtlasGlass(padding: const EdgeInsets.all(16), child: child);
}
