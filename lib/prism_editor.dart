import 'package:material_ui/material_ui.dart';

import 'prism_style.dart';

class PrismEditor extends StatefulWidget {
  const PrismEditor({super.key});
  @override
  State<PrismEditor> createState() => _PrismEditorState();
}

class _PrismEditorState extends State<PrismEditor> {
  late PrismStyle draft = PrismAppearance.style.value;
  bool busy = false;
  Future<void> save() async {
    setState(() => busy = true);
    try {
      await PrismAppearance.save(draft);
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to save preferences. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Widget options(
    String label,
    List<String> values,
    String value,
    ValueChanged<String> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text(v),
                selected: value == v,
                onSelected: busy ? null : (_) => setState(() => change(v)),
              ),
          ],
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalise'),
        actions: [
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() => draft = const PrismStyle()),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  'Home screen',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text('Drag to reorder. Switch off cards to hide them.'),
                const SizedBox(height: 8),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: draft.order.length,
                  onReorderItem: busy
                      ? (_, _) {}
                      : (a, b) => setState(() => draft = draft.moveItem(a, b)),
                  itemBuilder: (context, i) {
                    final id = draft.order[i],
                        visible = !draft.hidden.contains(id);
                    return Card(
                      key: ValueKey(id),
                      child: Row(
                        children: [
                          Expanded(
                            child: SwitchListTile(
                              title: Text(PrismStyle.labels[id]!),
                              value: visible,
                              onChanged: busy
                                  ? null
                                  : (v) => setState(() {
                                      final hidden = {...draft.hidden};
                                      if (v) {
                                        hidden.remove(id);
                                      } else {
                                        hidden.add(id);
                                      }
                                      draft = draft.copyWith(hidden: hidden);
                                    }),
                            ),
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            enabled: !busy,
                            child: const Padding(
                              padding: EdgeInsets.all(14),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                options(
                  'Layout',
                  PrismStyle.layouts,
                  draft.layout,
                  (v) => draft = draft.copyWith(layout: v),
                ),
                options(
                  'Glass finish',
                  PrismStyle.materials,
                  draft.material,
                  (v) => draft = draft.copyWith(material: v),
                ),
                options(
                  'Typeface',
                  PrismStyle.fonts,
                  draft.font,
                  (v) => draft = draft.copyWith(font: v),
                ),
                options(
                  'Icons',
                  PrismStyle.iconSets,
                  draft.icons,
                  (v) => draft = draft.copyWith(icons: v),
                ),
                Text(
                  'Text size · ${(draft.textScale * 100).round()}%',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Slider(
                  min: .9,
                  max: 1.2,
                  divisions: 6,
                  value: draft.textScale,
                  onChanged: busy
                      ? null
                      : (v) => setState(
                          () => draft = draft.copyWith(textScale: v),
                        ),
                ),
                SwitchListTile(
                  title: const Text('Smooth transitions'),
                  value: draft.motion,
                  onChanged: busy
                      ? null
                      : (v) =>
                            setState(() => draft = draft.copyWith(motion: v)),
                ),
                SwitchListTile(
                  title: const Text('Haptic feedback'),
                  value: draft.haptics,
                  onChanged: busy
                      ? null
                      : (v) =>
                            setState(() => draft = draft.copyWith(haptics: v)),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : save,
                  child: Text(busy ? 'Saving…' : 'Apply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
