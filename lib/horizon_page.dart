import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'horizon_store.dart';

class HorizonShortcut extends StatelessWidget {
  const HorizonShortcut({super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.flag_outlined),
      title: const Text('Horizon'),
      subtitle: const Text('Goals, habits and vision board'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const HorizonPage())),
    ),
  );
}

class HorizonPage extends StatefulWidget {
  final HorizonStore? repository;
  const HorizonPage({super.key, this.repository});
  @override
  State<HorizonPage> createState() => _HorizonPageState();
}

class _HorizonPageState extends State<HorizonPage> {
  HorizonData data = const HorizonData();
  HorizonStore? repo;
  int tab = 0;
  bool loading = true, failed = false, busy = false, showCompleted = true;
  String get today => horizonDay(DateTime.now());
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = widget.repository ?? await HorizonStore.open();
      final value = await r.read();
      if (mounted) {
        setState(() {
          repo = r;
          data = value;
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

  Future<void> commit(HorizonData next) async {
    if (busy || failed || repo == null) {
      return;
    }
    setState(() => busy = true);
    try {
      await repo!.save(next);
      if (mounted) {
        setState(() => data = next);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? e.message
                  : 'Unable to save. Previous records are unchanged.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> editGoal([HorizonGoal? item]) async {
    final result = await showDialog<HorizonGoal>(
      context: context,
      builder: (_) => _GoalEditor(initial: item),
    );
    if (result != null && mounted) {
      await commit(data.goal(result));
    }
  }

  Future<void> editHabit([HorizonHabit? item]) async {
    final result = await showDialog<HorizonHabit>(
      context: context,
      builder: (_) => _HabitEditor(initial: item),
    );
    if (result != null && mounted) {
      await commit(data.habit(result));
    }
  }

  Future<void> editVision([HorizonVision? item]) async {
    final result = await showDialog<HorizonVision>(
      context: context,
      builder: (_) => _VisionEditor(initial: item),
    );
    if (result != null && mounted) {
      await commit(data.vision(result));
    }
  }

  Future<void> remove(String kind, String id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete $kind?'),
        content: const Text(
          'This item and its progress will be removed from Horizon.',
        ),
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
      await commit(data.remove(kind, id));
    }
  }

  Widget hero() {
    final s = Theme.of(context).colorScheme;
    final done = data.goals.where((g) => g.progress == 100).length;
    final habitsDone = data.habits.where((h) => h.days.contains(today)).length;
    final label = tab == 0
        ? '$done of ${data.goals.length} goals complete'
        : tab == 1
        ? '$habitsDone of ${data.habits.length} habits today'
        : '${data.visions.length} personal aspirations';
    return Container(
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [s.primaryContainer, s.surfaceContainerHigh],
        ),
        border: Border.all(color: s.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              'Build your future',
              'Small steps, every day',
              'Picture what matters',
            ][tab],
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(label),
          if (tab == 0 && data.goals.isNotEmpty) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: done / data.goals.length,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
          if (tab == 1 && data.habits.isNotEmpty) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: habitsDone / data.habits.length,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
        ],
      ),
    );
  }

  Widget goalCard(HorizonGoal g) {
    final s = Theme.of(context).colorScheme;
    final overdue =
        g.deadline.isNotEmpty &&
        g.deadline.compareTo(today) < 0 &&
        g.progress < 100;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    g.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit goal',
                  onPressed: busy ? null : () => editGoal(g),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete goal',
                  onPressed: busy ? null : () => remove('goal', g.id),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(label: Text(g.category)),
                if (g.deadline.isNotEmpty)
                  Chip(
                    label: Text(
                      overdue
                          ? 'Past target · ${g.deadline}'
                          : 'Target · ${g.deadline}',
                    ),
                  ),
                if (g.progress == 100)
                  const Chip(
                    label: Text('Completed'),
                    avatar: Icon(Icons.check_circle_outline),
                  ),
              ],
            ),
            if (g.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(g.notes),
              ),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: g.progress / 100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${g.progress}%',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: s.primary,
                  ),
                ),
              ],
            ),
            if (g.steps.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (var i = 0; i < g.steps.length; i++)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    g.steps[i].title,
                    style: TextStyle(
                      decoration: g.steps[i].done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  value: g.steps[i].done,
                  onChanged: busy
                      ? null
                      : (_) => commit(data.goal(g.toggle(i))),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget habitCard(HorizonHabit h) {
    final now = DateTime.now(), s = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    h.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit habit',
                  onPressed: busy ? null : () => editHabit(h),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete habit',
                  onPressed: busy ? null : () => remove('habit', h.id),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Text('${h.streak(now)} day streak · ${h.days.length} check-ins'),
            const SizedBox(height: 13),
            Row(
              children: [
                for (final day in h.week(now))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        children: [
                          Text(
                            '${horizonDate(day).day}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            label:
                                '$day: ${h.days.contains(day) ? 'complete' : 'not complete'}',
                            button: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: busy || day.compareTo(h.start) < 0
                                  ? null
                                  : () => commit(
                                      data.habit(h.toggle(day, today)),
                                    ),
                              child: Container(
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: h.days.contains(day)
                                      ? s.primaryContainer
                                      : s.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: day == today
                                        ? s.primary
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Icon(
                                  h.days.contains(day)
                                      ? Icons.check
                                      : day.compareTo(h.start) < 0
                                      ? Icons.remove
                                      : Icons.circle_outlined,
                                  size: 17,
                                  color: h.days.contains(day)
                                      ? s.onPrimaryContainer
                                      : s.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => commit(data.habit(h.toggle(today, today))),
              icon: Icon(h.days.contains(today) ? Icons.undo : Icons.check),
              label: Text(
                h.days.contains(today) ? 'Undo today' : 'Complete today',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget visionCard(HorizonVision v) => Card(
    child: InkWell(
      onTap: busy ? null : () => editVision(v),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (v.image.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  base64Decode(v.image),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  cacheWidth: 640,
                  errorBuilder: (_, _, _) => const Text('Photo unavailable'),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    v.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete vision',
                  onPressed: busy ? null : () => remove('vision', v.id),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            if (v.note.isNotEmpty) Text(v.note),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final goals = data.goals
        .where((g) => showCompleted || g.progress < 100)
        .toList();
    goals.sort((a, b) {
      final complete = (a.progress == 100 ? 1 : 0).compareTo(
        b.progress == 100 ? 1 : 0,
      );
      if (complete != 0) {
        return complete;
      }
      return (a.deadline.isEmpty ? '9999' : a.deadline).compareTo(
        b.deadline.isEmpty ? '9999' : b.deadline,
      );
    });
    final count = tab == 0
        ? goals.length
        : tab == 1
        ? data.habits.length
        : data.visions.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'H O R I Z O N',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            label: 'Goals',
          ),
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            label: 'Habits',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            label: 'Vision',
          ),
        ],
      ),
      floatingActionButton: loading || failed || busy
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                if (tab == 0) {
                  editGoal();
                } else if (tab == 1) {
                  editHabit();
                } else {
                  editVision();
                }
              },
              icon: const Icon(Icons.add),
              label: Text(['Goal', 'Habit', 'Vision'][tab]),
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not read Horizon. Nothing was overwritten.',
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
          : Column(
              children: [
                hero(),
                if (tab == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilterChip(
                        label: const Text('Show completed'),
                        selected: showCompleted,
                        onSelected: (v) => setState(() => showCompleted = v),
                      ),
                    ),
                  ),
                if (busy) const LinearProgressIndicator(),
                Expanded(
                  child: count == 0
                      ? Center(
                          child: Text(
                            [
                              'No goals in this view',
                              'Add your first daily habit',
                              'Start your vision board',
                            ][tab],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
                          itemCount: count,
                          itemBuilder: (_, i) => tab == 0
                              ? goalCard(goals[i])
                              : tab == 1
                              ? habitCard(data.habits[i])
                              : visionCard(data.visions[i]),
                        ),
                ),
              ],
            ),
    );
  }
}

class _GoalEditor extends StatefulWidget {
  final HorizonGoal? initial;
  const _GoalEditor({this.initial});
  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  late final title = TextEditingController(text: widget.initial?.title ?? '');
  late final notes = TextEditingController(text: widget.initial?.notes ?? '');
  late final milestones = TextEditingController(
    text: widget.initial?.steps.map((s) => s.title).join('\n') ?? '',
  );
  late String category = widget.initial?.category ?? 'Personal';
  late String deadline = widget.initial?.deadline ?? '';
  late int manual = widget.initial?.manual ?? 0;
  List<String> get labels => milestones.text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();
  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    milestones.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final start = DateTime(1900), end = DateTime(2200);
    final old = deadline.isEmpty ? DateTime.now() : horizonDate(deadline);
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(old.year, old.month, old.day),
      firstDate: start,
      lastDate: end,
    );
    if (date != null && mounted) {
      setState(() => deadline = horizonDay(date));
    }
  }

  void save() {
    final done = {
      for (final s in widget.initial?.steps ?? <HorizonStep>[]) s.title: s.done,
    };
    Navigator.pop(
      context,
      HorizonGoal(
        id: widget.initial?.id ?? horizonId(),
        title: title.text.trim(),
        category: category,
        notes: notes.text.trim(),
        deadline: deadline,
        manual: manual,
        steps: [
          for (final label in labels)
            HorizonStep(label, done: done[label] ?? false),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'New goal' : 'Edit goal'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Goal name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          DropdownButton<String>(
            isExpanded: true,
            value: category,
            items: [
              for (final c in horizonCategories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => category = v);
              }
            },
          ),
          TextField(
            controller: notes,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Why it matters'),
          ),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(deadline.isEmpty ? 'Target date' : deadline),
              ),
              if (deadline.isNotEmpty)
                IconButton(
                  tooltip: 'Clear target date',
                  onPressed: () => setState(() => deadline = ''),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          TextField(
            controller: milestones,
            maxLength: 3000,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Milestones (one per line)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (labels.length > 30) const Text('Use at most 30 milestones.'),
          if (labels.isEmpty) ...[
            Text('Progress: $manual%'),
            Slider(
              value: manual.toDouble(),
              max: 100,
              divisions: 20,
              label: '$manual%',
              onChanged: (v) => setState(() => manual = v.round()),
            ),
          ] else
            const Text('Progress is calculated from completed milestones.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: title.text.trim().isEmpty || labels.length > 30
            ? null
            : save,
        child: const Text('Save'),
      ),
    ],
  );
}

class _HabitEditor extends StatefulWidget {
  final HorizonHabit? initial;
  const _HabitEditor({this.initial});
  @override
  State<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<_HabitEditor> {
  late final title = TextEditingController(text: widget.initial?.title ?? '');
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'New daily habit' : 'Edit habit'),
    content: TextField(
      controller: title,
      maxLength: 120,
      decoration: const InputDecoration(
        labelText: 'Habit name',
        hintText: 'Read for 20 minutes',
      ),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: title.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                HorizonHabit(
                  id: widget.initial?.id ?? horizonId(),
                  title: title.text.trim(),
                  start: widget.initial?.start ?? horizonDay(DateTime.now()),
                  days: widget.initial?.days ?? const <String>{},
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}

class _VisionEditor extends StatefulWidget {
  final HorizonVision? initial;
  const _VisionEditor({this.initial});
  @override
  State<_VisionEditor> createState() => _VisionEditorState();
}

class _VisionEditorState extends State<_VisionEditor> {
  late final title = TextEditingController(text: widget.initial?.title ?? '');
  late final notes = TextEditingController(text: widget.initial?.note ?? '');
  late String image = widget.initial?.image ?? '';
  bool picking = false;
  String error = '';
  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    setState(() {
      picking = true;
      error = '';
    });
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 75,
      );
      if (photo != null) {
        if (await photo.length() > 2 * 1024 * 1024) {
          throw const FormatException(
            'Choose an image smaller than 2 MiB after compression.',
          );
        }
        final bytes = await photo.readAsBytes();
        if (bytes.length > 2 * 1024 * 1024) {
          throw const FormatException('Image is too large.');
        }
        if (mounted) {
          setState(() => image = base64Encode(bytes));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Unable to select photo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => picking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'New vision' : 'Edit vision'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Aspiration'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: notes,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Personal intention'),
          ),
          if (image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                base64Decode(image),
                height: 140,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Text('Photo unavailable'),
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: picking ? null : choose,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(picking ? 'Selecting…' : 'Choose photo'),
              ),
              if (image.isNotEmpty)
                TextButton(
                  onPressed: picking ? null : () => setState(() => image = ''),
                  child: const Text('Remove photo'),
                ),
            ],
          ),
          if (error.isNotEmpty) Text(error),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: picking || title.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                HorizonVision(
                  id: widget.initial?.id ?? horizonId(),
                  title: title.text.trim(),
                  note: notes.text.trim(),
                  image: image,
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}
