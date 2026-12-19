import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'bloom_page.dart';
import 'scholar_glitter.dart';
import 'scholar_store.dart';

TextStyle scholarStyle(
  ScholarPrefs p, {
  double? size,
  FontWeight? weight,
  Color? color,
}) => TextStyle(
  fontSize: size ?? p.size,
  fontWeight: weight,
  color: color,
  fontFamily: switch (p.font) {
    'Serif' => 'serif',
    'Monospace' => 'monospace',
    'Handwritten' => 'ScholarCaveat',
    _ => null,
  },
  height: 1.4,
);
String scholarDate(BuildContext c, int stamp) {
  final d = DateTime.fromMillisecondsSinceEpoch(stamp);
  final l = MaterialLocalizations.of(c);
  return '${l.formatShortDate(d)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
}

Color paperColor(BuildContext context, String paper) {
  return switch (paper) {
    'Sand' => const Color(0xFFFFF1CE),
    'Sage' => const Color(0xFFDDEDE0),
    'Sky' => const Color(0xFFDDEEFF),
    'Lavender' => const Color(0xFFEDE6FF),
    'Butter' => const Color(0xFFFFE999),
    'Apricot' => const Color(0xFFFFCFB4),
    'Mint' => const Color(0xFFBDEBD5),
    'Lagoon' => const Color(0xFFBDEFF6),
    'Rose' => const Color(0xFFFFC4DA),
    'Lilac' => const Color(0xFFE6C6FF),
    'Plum' => const Color(0xFF482044),
    'Midnight' => const Color(0xFF111B34),
    'Ocean' => const Color(0xFF143F65),
    _ => Theme.of(context).colorScheme.surfaceContainerHigh,
  };
}

Color paperInk(BuildContext context, String paper) => paper == 'Auto'
    ? Theme.of(context).colorScheme.onSurface
    : const ['Ocean', 'Plum', 'Midnight'].contains(paper)
    ? const Color(0xFFF4FAFF)
    : const Color(0xFF24282C);

class ScholarShortcut extends StatelessWidget {
  const ScholarShortcut({super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.auto_stories_outlined),
      title: const Text('Study & notes'),
      subtitle: const Text('Notebooks, ideas and tasks'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ScholarPage())),
    ),
  );
}

class ScholarPage extends StatefulWidget {
  final ScholarStore? repository;
  const ScholarPage({super.key, this.repository});
  @override
  State<ScholarPage> createState() => _ScholarPageState();
}

class _ScholarPageState extends State<ScholarPage>
    with SingleTickerProviderStateMixin {
  ScholarData data = const ScholarData();
  ScholarStore? repo;
  bool loading = true, failed = false, saving = false, trash = false;
  int tab = 0, limit = 40;
  String query = '', folder = '';
  final search = TextEditingController();
  final stage = GlobalKey();
  late final AnimationController burst;
  Offset origin = Offset.zero;
  @override
  void initState() {
    super.initState();
    burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    load();
  }

  @override
  void dispose() {
    burst.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = widget.repository ?? await ScholarStore.open();
      final d = await r.read();
      if (mounted) {
        setState(() {
          repo = r;
          data = d;
          loading = false;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<bool> commit(ScholarData next) async {
    if (saving || repo == null || failed) {
      return false;
    }
    setState(() => saving = true);
    try {
      await repo!.save(next);
      if (mounted) {
        setState(() => data = next);
      }
      return true;
    } catch (e) {
      notice(
        e is FormatException
            ? e.message
            : 'Could not save. Your previous data has been preserved.',
      );
      return false;
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<bool> saveNote(ScholarNote n) async {
    return commit(
      data.copyWith(
        notes: [
          for (final old in data.notes)
            if (old.id != n.id) old,
          n,
        ],
      ),
    );
  }

  Future<void> noteEditor([ScholarNote? note]) async {
    if (saving) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScholarEditor(
          note: note ?? ScholarNote.fresh(),
          prefs: data.prefs,
          onSave: saveNote,
        ),
      ),
    );
  }

  Future<void> settings() async {
    final p = await Navigator.of(context).push<ScholarPrefs>(
      MaterialPageRoute(builder: (_) => ScholarSettings(prefs: data.prefs)),
    );
    if (p != null && mounted) {
      await commit(data.copyWith(prefs: p));
    }
  }

  Future<void> folders() async {
    final names = {
      for (final n in data.notes)
        if (n.folder.isNotEmpty && !n.trashed) n.folder,
    }.toList()..sort();
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All notebooks'),
              leading: const Icon(Icons.folder_open),
              onTap: () {
                Navigator.pop(c);
                setState(() {
                  trash = false;
                  folder = '';
                  limit = 40;
                  tab = 0;
                });
              },
            ),
            for (final name in names)
              ListTile(
                title: Text(name),
                leading: const Icon(Icons.folder_outlined),
                onTap: () {
                  Navigator.pop(c);
                  setState(() {
                    trash = false;
                    folder = name;
                    limit = 40;
                    tab = 0;
                  });
                },
              ),
            ListTile(
              title: const Text('Recently deleted'),
              leading: const Icon(Icons.delete_outline),
              onTap: () {
                Navigator.pop(c);
                setState(() {
                  trash = true;
                  folder = '';
                  limit = 40;
                  tab = 0;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> noteMenu(ScholarNote n) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!n.trashed) ...[
              ListTile(
                leading: const Icon(Icons.push_pin_outlined),
                title: Text(n.pinned ? 'Unpin' : 'Pin note'),
                onTap: () => Navigator.pop(c, 'pin'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Move to recently deleted'),
                onTap: () => Navigator.pop(c, 'trash'),
              ),
            ] else ...[
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Restore note'),
                onTap: () => Navigator.pop(c, 'restore'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined),
                title: const Text('Delete permanently'),
                onTap: () => Navigator.pop(c, 'delete'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    if (action == 'pin') {
      await saveNote(n.copyWith(pinned: !n.pinned));
    }
    if (action == 'trash' || action == 'restore') {
      await saveNote(n.copyWith(trashed: action == 'trash'));
    }
    if (action == 'delete') {
      if (!mounted) {
        return;
      }
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete permanently?'),
          content: const Text('This note cannot be restored.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (yes == true && mounted) {
        await commit(
          data.copyWith(notes: data.notes.where((v) => v.id != n.id).toList()),
        );
      }
    }
  }

  Future<void> syncReminder(ScholarTask task) async {
    try {
      if (!Platform.isAndroid) {
        return;
      }
      const channel = MethodChannel('lifeledger/scholar_reminders');
      final result = await channel.invokeMethod<String>(
        'update',
        task.toJson(),
      );
      if (result != null && result.isNotEmpty) {
        notice(result);
      }
    } catch (_) {
      notice('Task saved locally. Android reminder could not be updated.');
    }
  }

  Future<void> saveTask(ScholarTask task) async {
    if (await commit(
      data.copyWith(
        tasks: [
          for (final t in data.tasks)
            if (t.id != task.id) t,
          task,
        ],
      ),
    )) {
      await syncReminder(task);
    }
  }

  Future<void> taskEditor([ScholarTask? t]) async {
    if (saving) {
      return;
    }
    final result = await showModalBottomSheet<ScholarTask>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ScholarTaskEditor(task: t),
    );
    if (result != null && mounted) {
      await saveTask(result);
    }
  }

  Future<void> toggleTask(ScholarTask task, BuildContext anchor) async {
    if (saving) {
      return;
    }
    final box = anchor.findRenderObject(),
        surface = stage.currentContext?.findRenderObject();
    if (box is RenderBox && surface is RenderBox) {
      origin = surface.globalToLocal(
        box.localToGlobal(box.size.center(Offset.zero)),
      );
    }
    final next = task.copyWith(done: !task.done);
    if (await commit(
      data.copyWith(
        tasks: [for (final t in data.tasks) t.id == task.id ? next : t],
      ),
    )) {
      if (mounted &&
          next.done &&
          data.prefs.glitter &&
          !MediaQuery.of(context).disableAnimations) {
        setState(() {});
        burst.forward(from: 0);
      }
      await syncReminder(next);
    }
  }

  Future<void> removeTask(ScholarTask task) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete task?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true &&
        mounted &&
        await commit(
          data.copyWith(
            tasks: data.tasks.where((t) => t.id != task.id).toList(),
          ),
        )) {
      await syncReminder(task.copyWith(done: true));
    }
  }

  Widget noteCard(ScholarNote n) {
    final bg = paperColor(context, n.paper), ink = paperInk(context, n.paper);
    final s = data.prefs;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => n.trashed ? noteMenu(n) : noteEditor(n),
          onLongPress: () => noteMenu(n),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        n.title.trim().isEmpty ? 'Untitled' : n.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: scholarStyle(
                          s,
                          size: s.size + 3,
                          weight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                    if (n.encrypted)
                      Icon(Icons.lock_outline, size: 16, color: ink),
                    if (n.pinned) Icon(Icons.push_pin, size: 16, color: ink),
                    InkWell(
                      onTap: () => noteMenu(n),
                      child: Icon(Icons.more_horiz, size: 23, color: ink),
                    ),
                  ],
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    n.body,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: scholarStyle(
                      s,
                      size: s.size - 1,
                      color: ink.withValues(alpha: .78),
                    ),
                  ),
                ],
                if (n.image.isNotEmpty || n.strokes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Icon(
                    n.image.isNotEmpty
                        ? Icons.image_outlined
                        : Icons.draw_outlined,
                    color: ink,
                    size: 22,
                  ),
                ],
                if (n.folder.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    n.folder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  scholarDate(context, n.modified),
                  style: TextStyle(
                    color: ink.withValues(alpha: .72),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget notes() {
    final rows = data.visible(query: query, folder: folder, trash: trash);
    final shown = rows.take(limit).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 100),
      children: [
        TextField(
          controller: search,
          onChanged: (v) => setState(() {
            query = v;
            limit = 40;
          }),
          decoration: InputDecoration(
            hintText: 'Search notes',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      search.clear();
                      setState(() => query = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        if (folder.isNotEmpty || trash) ...[
          const SizedBox(height: 10),
          ActionChip(
            label: Text(trash ? 'Recently deleted' : folder),
            avatar: const Icon(Icons.close, size: 16),
            onPressed: () => setState(() {
              trash = false;
              folder = '';
            }),
          ),
        ],
        const SizedBox(height: 16),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 70, horizontal: 24),
            child: Center(
              child: Text(
                query.isNotEmpty
                    ? 'No matching notes'
                    : trash
                    ? 'No deleted notes'
                    : 'Your next idea starts here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        if (data.prefs.layout == 'List')
          ...shown.map(noteCard)
        else
          LayoutBuilder(
            builder: (context, box) {
              final count = box.maxWidth < 320
                  ? 1
                  : box.maxWidth > 760
                  ? 3
                  : 2;
              final columns = List.generate(count, (_) => <ScholarNote>[]);
              final heights = List.filled(count, 0);
              for (final n in shown) {
                var index = 0;
                for (var i = 1; i < count; i++) {
                  if (heights[i] < heights[index]) {
                    index = i;
                  }
                }
                columns[index].add(n);
                heights[index] +=
                    7 +
                    (n.body.length ~/ 32).clamp(0, 6).toInt() +
                    (n.folder.isEmpty ? 0 : 1);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < count; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: columns[i].map(noteCard).toList(),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        if (rows.length > limit)
          OutlinedButton(
            onPressed: () => setState(() => limit += 40),
            child: const Text('Show more notes'),
          ),
      ],
    );
  }

  Widget tasks() {
    final tasks = [...data.tasks]
      ..sort((a, b) {
        if (a.done != b.done) {
          return a.done ? 1 : -1;
        }
        return a.due.compareTo(b.due);
      });
    if (tasks.isEmpty) {
      return const Center(child: Text('Nothing on your list yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 100),
      itemCount: tasks.length,
      itemBuilder: (context, i) {
        final task = tasks[i];
        final repeatLabel = task.repeat == 'Never' ? '' : ' · ${task.repeat}';
        return Card(
          child: ListTile(
            leading: Builder(
              builder: (c) => Checkbox(
                value: task.done,
                onChanged: saving ? null : (_) => toggleTask(task, c),
              ),
            ),
            title: Text(
              task.title,
              style: scholarStyle(data.prefs, weight: FontWeight.w600).copyWith(
                decoration: task.done ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: task.due == 0
                ? null
                : Text('${scholarDate(context, task.due)}$repeatLabel'),
            onTap: () => taskEditor(task),
            trailing: IconButton(
              tooltip: 'Delete task',
              icon: const Icon(Icons.delete_outline),
              onPressed: saving ? null : () => removeTask(task),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        tab == 0 ? 'Notes' : 'Tasks',
        style: const TextStyle(
          fontSize: 31,
          fontWeight: FontWeight.w600,
          letterSpacing: -1,
        ),
      ),
      actions: [
        if (tab == 0)
          IconButton(
            tooltip: 'Notebooks and trash',
            onPressed: loading || failed || saving ? null : folders,
            icon: const Icon(Icons.folder_outlined),
          ),
        IconButton(
          tooltip: 'Notes settings',
          onPressed: loading || failed || saving ? null : settings,
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    body: Stack(
      key: stage,
      children: [
        Positioned.fill(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Could not read your notes. Nothing was overwritten.',
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => loading = true);
                          load();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : tab == 0
              ? notes()
              : tasks(),
        ),
        if (saving)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(minHeight: 2),
          ),
        Positioned.fill(
          child: ScholarGlitter(animation: burst, origin: origin),
        ),
      ],
    ),
    floatingActionButton: loading || failed || trash && tab == 0
        ? null
        : FloatingActionButton(
            onPressed: saving
                ? null
                : () => tab == 0 ? noteEditor() : taskEditor(),
            tooltip: tab == 0 ? 'New note' : 'New task',
            child: const Icon(Icons.add),
          ),
    bottomNavigationBar: BloomDock(
      child: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt),
            label: 'Tasks',
          ),
        ],
      ),
    ),
  );
}

class ScholarSettings extends StatefulWidget {
  final ScholarPrefs prefs;
  const ScholarSettings({super.key, required this.prefs});
  @override
  State<ScholarSettings> createState() => _ScholarSettingsState();
}

class _ScholarSettingsState extends State<ScholarSettings> {
  late ScholarPrefs p = widget.prefs;
  Widget choice(
    String title,
    String value,
    List<String> values,
    ValueChanged<String> update,
  ) => ListTile(
    title: Text(title),
    trailing: DropdownButton<String>(
      value: value,
      items: values
          .map((v) => DropdownMenuItem(value: v, child: Text(v)))
          .toList(),
      onChanged: (v) {
        if (v != null) {
          setState(() => update(v));
        }
      },
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notes settings'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, p),
          child: const Text('Save'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your writing space',
                  style: scholarStyle(
                    p,
                    size: p.size + 6,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ideas, lectures and little things worth remembering. தமிழ்',
                  style: scholarStyle(p),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Appearance'),
        choice(
          'Font',
          p.font,
          ScholarPrefs.fonts,
          (v) => p = p.copyWith(font: v),
        ),
        ListTile(
          title: const Text('Font size'),
          trailing: Text('${p.size.round()}'),
        ),
        Slider(
          min: 13,
          max: 25,
          divisions: 12,
          value: p.size,
          onChanged: (v) => setState(() => p = p.copyWith(size: v)),
        ),
        choice(
          'Layout',
          p.layout,
          ScholarPrefs.layouts,
          (v) => p = p.copyWith(layout: v),
        ),
        choice(
          'Sort',
          p.sort,
          ScholarPrefs.sorts,
          (v) => p = p.copyWith(sort: v),
        ),
        const Divider(),
        SwitchListTile(
          title: const Text('Completion glitter'),
          subtitle: const Text(
            'A short celebration when you check off a task.',
          ),
          value: p.glitter,
          onChanged: (v) => setState(() => p = p.copyWith(glitter: v)),
        ),
        const Divider(),
        const Text(
          'Notes and tasks are saved locally. They are not yet included in finance or Drive backups.',
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => Navigator.pop(context, p),
          child: const Text('Save settings'),
        ),
      ],
    ),
  );
}

class ScholarTaskEditor extends StatefulWidget {
  final ScholarTask? task;
  const ScholarTaskEditor({super.key, this.task});
  @override
  State<ScholarTaskEditor> createState() => _ScholarTaskEditorState();
}

class _ScholarTaskEditorState extends State<ScholarTaskEditor> {
  late final TextEditingController title = TextEditingController(
    text: widget.task?.title ?? '',
  );
  late int due = widget.task?.due ?? 0;
  late String repeat = widget.task?.repeat ?? 'Never';
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> date() async {
    final now = DateTime.now();
    final initial = due > now.millisecondsSinceEpoch
        ? DateTime.fromMillisecondsSinceEpoch(due)
        : now.add(const Duration(minutes: 5));
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
    );
    if (d == null || !mounted) {
      return;
    }
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null || !mounted) {
      return;
    }
    final value = DateTime(
      d.year,
      d.month,
      d.day,
      t.hour,
      t.minute,
    ).millisecondsSinceEpoch;
    if (value <= DateTime.now().millisecondsSinceEpoch) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a future reminder time.')),
      );
      return;
    }
    setState(() => due = value);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      5,
      20,
      20 + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.task == null ? 'New task' : 'Edit task',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: title,
            autofocus: true,
            maxLength: 200,
            decoration: const InputDecoration(hintText: 'What needs doing?'),
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: date,
                  icon: const Icon(Icons.alarm),
                  label: Text(
                    due == 0 ? 'Set reminder' : scholarDate(context, due),
                  ),
                ),
              ),
              if (due != 0)
                IconButton(
                  tooltip: 'Remove reminder',
                  onPressed: () => setState(() {
                    due = 0;
                    repeat = 'Never';
                  }),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          if (due != 0)
            ListTile(
              title: const Text('Repeat reminder'),
              trailing: DropdownButton<String>(
                value: repeat,
                items: ['Never', 'Daily', 'Weekly']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => repeat = v ?? 'Never'),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: title.text.trim().isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    ScholarTask(
                      id: widget.task?.id ?? scholarId(),
                      title: title.text.trim(),
                      due: due,
                      repeat: repeat,
                      done: widget.task?.done ?? false,
                    ),
                  ),
            child: const Text('Save task'),
          ),
        ],
      ),
    ),
  );
}

class ScholarEditor extends StatefulWidget {
  final ScholarNote note;
  final ScholarPrefs prefs;
  final Future<bool> Function(ScholarNote) onSave;
  const ScholarEditor({
    super.key,
    required this.note,
    required this.prefs,
    required this.onSave,
  });
  @override
  State<ScholarEditor> createState() => _ScholarEditorState();
}

class _ScholarEditorState extends State<ScholarEditor> {
  late final title = TextEditingController(text: widget.note.title);
  late final body = TextEditingController(text: widget.note.body);
  late final folder = TextEditingController(text: widget.note.folder);
  late String paper = widget.note.paper, image = widget.note.image;
  late List<List<double>> strokes = widget.note.strokes
      .map((s) => [...s])
      .toList();
  late final List<String> undo = [body.text];
  final List<String> redo = [];
  bool preview = false, saving = false, closing = false;
  late bool protectedNote = widget.note.encrypted;
  bool get changed =>
      protectedNote != widget.note.encrypted ||
      title.text != widget.note.title ||
      body.text != widget.note.body ||
      folder.text != widget.note.folder ||
      paper != widget.note.paper ||
      image != widget.note.image ||
      jsonEncode(strokes) != jsonEncode(widget.note.strokes);
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    folder.dispose();
    super.dispose();
  }

  void modified(String text) {
    if (undo.last != text) {
      undo.add(text);
      if (undo.length > 100) {
        undo.removeAt(0);
      }
      redo.clear();
    }
    setState(() {});
  }

  void history(bool backwards) {
    if (backwards && undo.length > 1) {
      redo.add(undo.removeLast());
      body.text = undo.last;
    } else if (!backwards && redo.isNotEmpty) {
      undo.add(redo.removeLast());
      body.text = undo.last;
    }
    body.selection = TextSelection.collapsed(offset: body.text.length);
    setState(() {});
  }

  void format(String prefix, [String suffix = '']) {
    final sel = body.selection;
    final start = sel.isValid ? sel.start : body.text.length,
        end = sel.isValid ? sel.end : body.text.length;
    final text = body.text.replaceRange(
      start,
      end,
      '$prefix${body.text.substring(start, end)}$suffix',
    );
    body.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: end + prefix.length),
    );
    modified(text);
  }

  Future<void> save() async {
    if (saving || closing) {
      return;
    }
    if (!changed) {
      Navigator.pop(context);
      return;
    }
    setState(() => saving = true);
    final result = await widget.onSave(
      widget.note.copyWith(
        encrypted: protectedNote,
        title: title.text.trim(),
        body: body.text,
        folder: folder.text.trim(),
        paper: paper,
        image: image,
        strokes: strokes,
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      saving = false;
      closing = result;
    });
    if (result) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Note was not saved. Your edits are still here.'),
        ),
      );
    }
  }

  Future<void> back() async {
    if (saving || closing) {
      return;
    }
    if (!changed) {
      Navigator.pop(context);
      return;
    }
    // Keep the current editor open if saving fails.
    await save();
  }

  Future<void> discard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> photo() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 75,
      );
      if (picked == null || !mounted) {
        return;
      }
      if (await picked.length() > 2 * 1024 * 1024) {
        throw const FormatException('Choose an image under 2 MiB');
      }
      final bytes = await picked.readAsBytes();
      if (mounted) {
        setState(() => image = base64Encode(bytes));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException ? e.message : 'Image could not be opened.',
            ),
          ),
        );
      }
    }
  }

  Future<void> draw() async {
    final value = await Navigator.of(context).push<List<List<double>>>(
      MaterialPageRoute(builder: (_) => ScholarDrawing(strokes: strokes)),
    );
    if (value != null && mounted) {
      setState(() => strokes = value);
    }
  }

  Future<void> theme() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final p in ScholarNote.papers)
                  InkWell(
                    onTap: () => Navigator.pop(c, p),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 100,
                      height: 76,
                      decoration: BoxDecoration(
                        color: paperColor(c, p),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Theme.of(c).colorScheme.outlineVariant,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        p,
                        style: TextStyle(
                          color: paperInk(c, p),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => paper = chosen);
    }
  }

  List<InlineSpan> formattedLine(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'\*\*([^*]+)\*\*|\*([^*]+)\*');
    var i = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > i) {
        spans.add(TextSpan(text: text.substring(i, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1) ?? match.group(2),
          style: base.copyWith(
            fontWeight: match.group(1) != null ? FontWeight.w700 : null,
            fontStyle: match.group(2) != null ? FontStyle.italic : null,
          ),
        ),
      );
      i = match.end;
    }
    spans.add(TextSpan(text: text.substring(i)));
    return spans;
  }

  Widget richPreview(Color ink) {
    final lines = body.text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(lines.length, (i) {
        final line = lines[i];
        final checkbox = RegExp(r'^- \[([ xX])\] (.*)$').firstMatch(line);
        if (checkbox != null) {
          final checked = checkbox.group(1) != ' ';
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: checked,
                onChanged: (v) {
                  lines[i] =
                      '- [${v == true ? 'x' : ' '}] ${checkbox.group(2)}';
                  body.text = lines.join('\n');
                  modified(body.text);
                },
              ),
              Expanded(
                child: Text(
                  checkbox.group(2)!,
                  style: scholarStyle(widget.prefs, color: ink).copyWith(
                    decoration: checked ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ],
          );
        }
        final marker = RegExp(r'^(#{1,3})\s').firstMatch(line);
        final base = scholarStyle(
          widget.prefs,
          size:
              widget.prefs.size +
              (marker == null ? 0 : 12 - 3 * marker.group(1)!.length),
          weight: marker == null ? null : FontWeight.w700,
          color: ink,
        );
        final value = marker == null ? line : line.substring(marker.end);
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text.rich(
            TextSpan(
              style: base,
              children: formattedLine(
                value.replaceFirst(RegExp(r'^- '), '• '),
                base,
              ),
            ),
          ),
        );
      }),
    );
  }

  void mindMap() {
    FocusScope.of(context).unfocus();
    final branches = body.text
        .split('\n')
        .map(
          (line) => line
              .replaceFirst(RegExp(r'^(#{1,3} |- (\[[ xX]\] )?)'), '')
              .trim(),
        )
        .where((line) => line.isNotEmpty)
        .take(30)
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          appBar: AppBar(title: const Text('Outline mind map')),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Card(
                color: Theme.of(c).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    title.text.trim().isEmpty ? 'Main idea' : title.text,
                    style: Theme.of(c).textTheme.titleLarge,
                  ),
                ),
              ),
              if (branches.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('Write one idea per line to create branches.'),
                ),
              for (final branch in branches)
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.subdirectory_arrow_right, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(branch),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget action(String label, IconData icon, VoidCallback callback) =>
      IconButton(
        tooltip: label,
        onPressed: saving ? null : callback,
        icon: Icon(icon),
      );
  @override
  Widget build(BuildContext context) {
    final bg = paper == 'Auto'
            ? Theme.of(context).scaffoldBackgroundColor
            : paperColor(context, paper),
        ink = paperInk(context, paper);
    final p = widget.prefs;
    InputDecoration field(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: ink.withValues(alpha: .62)),
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
    );
    return PopScope<void>(
      canPop: !changed || closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          back();
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          foregroundColor: ink,
          leading: IconButton(
            tooltip: 'Save and go back',
            onPressed: saving ? null : back,
            icon: const Icon(Icons.arrow_back),
          ),
          actions: [
            action('Undo', Icons.undo, () => history(true)),
            action('Redo', Icons.redo, () => history(false)),
            action('Paper theme', Icons.palette_outlined, theme),
            PopupMenuButton<String>(
              tooltip: 'More note actions',
              onSelected: (v) {
                if (v == 'discard') {
                  discard();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'discard',
                  child: Text('Discard unsaved edits'),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Save',
              onPressed: saving ? null : save,
              icon: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 30),
                  children: [
                    TextField(
                      controller: title,
                      onChanged: (_) => setState(() {}),
                      style: scholarStyle(
                        p,
                        size: 30,
                        weight: FontWeight.w700,
                        color: ink,
                      ),
                      maxLength: 200,
                      decoration: field('Title').copyWith(counterText: ''),
                    ),
                    Text(
                      '${scholarDate(context, widget.note.modified)} · ${body.text.runes.length} characters',
                      style: TextStyle(
                        fontSize: 12,
                        color: ink.withValues(alpha: .74),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (Platform.isAndroid)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Encrypt this note',
                          style: TextStyle(color: ink),
                        ),
                        subtitle: Text(
                          'Opens in this app. Device key is lost on uninstall.',
                          style: TextStyle(color: ink),
                        ),
                        value: protectedNote,
                        onChanged: saving
                            ? null
                            : (v) => setState(() => protectedNote = v),
                      ),
                    TextField(
                      controller: folder,
                      maxLength: 80,
                      onChanged: (_) => setState(() {}),
                      style: scholarStyle(p, size: 14, color: ink),
                      decoration: field('Notebook / subject (optional)')
                          .copyWith(
                            counterText: '',
                            prefixIcon: Icon(
                              Icons.folder_outlined,
                              color: ink,
                              size: 18,
                            ),
                          ),
                    ),
                    const SizedBox(height: 16),
                    if (image.isNotEmpty)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.memory(
                              base64Decode(image),
                              width: double.infinity,
                              height: 220,
                              fit: BoxFit.contain,
                              cacheWidth: 900,
                              errorBuilder: (_, _, _) =>
                                  const Text('Image preview unavailable'),
                            ),
                          ),
                          Align(
                            alignment: Alignment.topRight,
                            child: IconButton(
                              tooltip: 'Remove image',
                              style: IconButton.styleFrom(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .surface,
                              ),
                              onPressed: () => setState(() => image = ''),
                              icon: const Icon(Icons.close),
                            ),
                          ),
                        ],
                      ),
                    if (strokes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: draw,
                        child: Container(
                          height: 180,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: CustomPaint(painter: ScholarInk(strokes)),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => strokes = []),
                        child: const Text('Remove drawing'),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (preview)
                      richPreview(ink)
                    else
                      TextField(
                        controller: body,
                        onChanged: modified,
                        maxLines: null,
                        minLines: 8,
                        maxLength: 60000,
                        keyboardType: TextInputType.multiline,
                        style: scholarStyle(p, color: ink),
                        decoration: field('Start writing…')
                            .copyWith(counterText: ''),
                      ),
                  ],
                ),
              ),
              Material(
                color: bg,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      action(
                        preview ? 'Edit text' : 'Formatted preview',
                        preview
                            ? Icons.edit_outlined
                            : Icons.visibility_outlined,
                        () {
                          FocusScope.of(context).unfocus();
                          setState(() => preview = !preview);
                        },
                      ),
                      action('Heading', Icons.title, () => format('# ')),
                      action(
                        'Bold',
                        Icons.format_bold,
                        () => format('**', '**'),
                      ),
                      action(
                        'Italic',
                        Icons.format_italic,
                        () => format('*', '*'),
                      ),
                      action(
                        'Bullet list',
                        Icons.format_list_bulleted,
                        () => format('- '),
                      ),
                      action(
                        'Checklist text',
                        Icons.checklist,
                        () => format('- [ ] '),
                      ),
                      action(
                        'Outline mind map',
                        Icons.account_tree_outlined,
                        mindMap,
                      ),
                      action('Attach photo', Icons.image_outlined, photo),
                      action('Handwriting / sketch', Icons.draw_outlined, draw),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Normalized stroke coordinates keep drawings independent of screen dimensions.
/// Each stroke begins with color and width, followed by x/y point pairs.
class ScholarInk extends CustomPainter {
  final List<List<double>> strokes;
  ScholarInk(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.length < 4) {
        continue;
      }
      final p = Paint()
        ..color = Color(s[0].toInt())
        ..strokeWidth = s[1]
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final start = Offset(s[2] * size.width, s[3] * size.height);
      if (s.length == 4) {
        canvas.drawCircle(start, s[1] / 2, p..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(start.dx, start.dy);
      for (var i = 4; i + 1 < s.length; i += 2) {
        path.lineTo(s[i] * size.width, s[i + 1] * size.height);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant ScholarInk oldDelegate) => true;
}

class ScholarDrawing extends StatefulWidget {
  final List<List<double>> strokes;
  const ScholarDrawing({super.key, required this.strokes});
  @override
  State<ScholarDrawing> createState() => _ScholarDrawingState();
}

class _ScholarDrawingState extends State<ScholarDrawing> {
  late List<List<double>> strokes = widget.strokes.map((s) => [...s]).toList();
  final redo = <List<double>>[];
  int color = 0xFF202124;
  double width = 3;
  void point(Offset point, Size size, bool start) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final x = (point.dx / size.width).clamp(0.0, 1.0).toDouble(),
        y = (point.dy / size.height).clamp(0.0, 1.0).toDouble();
    setState(() {
      if (start) {
        strokes.add([color.toDouble(), width, x, y]);
        redo.clear();
      } else if (strokes.isNotEmpty) {
        strokes.last.addAll([x, y]);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      title: const Text('Sketch'),
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      actions: [
        IconButton(
          tooltip: 'Undo',
          onPressed: strokes.isEmpty
              ? null
              : () => setState(() => redo.add(strokes.removeLast())),
          icon: const Icon(Icons.undo),
        ),
        IconButton(
          tooltip: 'Redo',
          onPressed: redo.isEmpty
              ? null
              : () => setState(() => strokes.add(redo.removeLast())),
          icon: const Icon(Icons.redo),
        ),
        IconButton(
          tooltip: 'Insert drawing',
          onPressed: () => Navigator.pop(context, strokes),
          icon: const Icon(Icons.check),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => point(d.localPosition, box.biggest, true),
                onPanUpdate: (d) => point(d.localPosition, box.biggest, false),
                child: SizedBox.expand(
                  child: CustomPaint(painter: ScholarInk(strokes)),
                ),
              ),
            ),
          ),
          Material(
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final c in [
                      0xFF202124,
                      0xFF145CBB,
                      0xFFB8323C,
                      0xFF25835B,
                      0xFFE3A51A,
                    ])
                      IconButton(
                        tooltip: 'Ink color',
                        onPressed: () => setState(() => color = c),
                        icon: Icon(
                          color == c
                              ? Icons.radio_button_checked
                              : Icons.circle,
                          color: Color(c),
                        ),
                      ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final w in [1.5, 3.0, 7.0, 14.0])
                      TextButton(
                        onPressed: () => setState(() => width = w),
                        child: Text(
                          w == 1.5
                              ? 'Pencil'
                              : w == 3
                              ? 'Pen'
                              : w == 7
                              ? 'Marker'
                              : 'Brush',
                          style: TextStyle(
                            color: width == w
                                ? const Color(0xFF0058B8)
                                : Colors.black54,
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Clear canvas',
                      onPressed: () => setState(() {
                        redo.clear();
                        strokes = [];
                      }),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
