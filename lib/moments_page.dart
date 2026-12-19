import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'moments_store.dart';

const moodIcons = ['😣', '😔', '😐', '🙂', '😄'];
const moodColors = [
  Color(0xFF8996B7),
  Color(0xFF789AB9),
  Color(0xFFB6A16D),
  Color(0xFF65A79A),
  Color(0xFF71AE74),
];

class MomentsShortcut extends StatelessWidget {
  const MomentsShortcut({super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.auto_awesome_outlined),
      title: const Text('Moments'),
      subtitle: const Text('Your journal, mood and memories'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const MomentsPage())),
    ),
  );
}

class MomentsPage extends StatefulWidget {
  final MomentsStore? repository;
  const MomentsPage({super.key, this.repository});
  @override
  State<MomentsPage> createState() => _MomentsPageState();
}

class _MomentsPageState extends State<MomentsPage> {
  MomentsData data = const MomentsData();
  MomentsStore? repo;
  bool loading = true, failed = false, saving = false, favorites = false;
  String query = '', month = '';
  final search = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = widget.repository ?? await MomentsStore.open();
      final value = await r.read();
      if (mounted) {
        setState(() {
          repo = r;
          data = value;
          failed = false;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          loading = false;
        });
      }
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<bool> commit(MomentsData next) async {
    if (saving || failed || repo == null) {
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
            : 'Could not save. Your previous journal is unchanged.',
      );
      return false;
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> edit(String day) async {
    if (saving || failed || loading) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MomentEditor(
          initial: data.onDay(day) ?? MomentEntry(day: day),
          onSave: (entry) => commit(data.upsert(entry)),
        ),
      ),
    );
  }

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (day != null && mounted) {
      await edit(momentDay(day));
    }
  }

  Future<void> erase(MomentEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this memory?'),
        content: Text(
          'Your journal for ${entry.day} will be removed from this device.',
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
    if (ok == true && mounted) {
      await commit(data.remove(entry.day));
    }
  }

  Widget overview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = data.onDay(momentDay(now));
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primaryContainer, scheme.surfaceContainerHigh],
        ),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            MaterialLocalizations.of(context).formatFullDate(now),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'How was your day?',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            today == null
                ? 'A little space for what mattered today.'
                : 'Your entry for today is saved.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: saving ? null : () => edit(momentDay(now)),
            icon: Icon(
              today == null ? Icons.edit_outlined : Icons.check_circle_outline,
            ),
            label: Text(
              today == null ? 'Reflect on today' : 'Open today’s journal',
            ),
          ),
        ],
      ),
    );
  }

  Widget moodWeek(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final moods = data.recentMoods(now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The past seven days',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            Row(
              children: List.generate(7, (i) {
                final date = DateTime(now.year, now.month, now.day - (6 - i));
                final mood = moods[i];
                return Expanded(
                  child: Semantics(
                    label:
                        '${momentDay(date)}: ${mood < 0 ? 'Not logged' : momentMoods[mood]}',
                    child: Column(
                      children: [
                        Container(
                          height: 34,
                          width: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: mood < 0
                                ? scheme.surfaceContainerHighest
                                : moodColors[mood].withValues(alpha: .26),
                          ),
                          child: Text(
                            mood < 0 ? '–' : moodIcons[mood],
                            style: const TextStyle(fontSize: 19),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${date.day}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            Text(
              '${data.entries.length} days recorded  ·  ${data.streak(now)} day streak',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget memory(MomentEntry entry) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: saving ? null : () => edit(entry.day),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  entry.mood < 0 ? '📖' : moodIcons[entry.mood],
                  style: const TextStyle(fontSize: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.day,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                IconButton(
                  tooltip: entry.favorite ? 'Remove favorite' : 'Favorite',
                  onPressed: saving
                      ? null
                      : () => commit(
                          data.upsert(entry.withFavorite(!entry.favorite)),
                        ),
                  icon: Icon(entry.favorite ? Icons.star : Icons.star_border),
                ),
                IconButton(
                  tooltip: 'Delete entry',
                  onPressed: saving ? null : () => erase(entry),
                  icon: const Icon(Icons.more_horiz),
                ),
              ],
            ),
            if (entry.title.isNotEmpty)
              Text(entry.title, style: Theme.of(context).textTheme.titleLarge),
            if (entry.highlight.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  entry.highlight,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            if (entry.journal.isNotEmpty)
              Text(entry.journal, maxLines: 3, overflow: TextOverflow.ellipsis),
            if (entry.image.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    base64Decode(entry.image),
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, _, _) => const Text('Image unavailable'),
                  ),
                ),
              ),
            if (entry.tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 6,
                  children: entry.tags
                      .map((tag) => Chip(label: Text(tag)))
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final entries = data.visible(
      query: query,
      month: month,
      favorites: favorites,
    );
    final months =
        data.entries.map((e) => e.day.substring(0, 7)).toSet().toList()
          ..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moments'),
        actions: [
          IconButton(
            tooltip: 'Daily check-in settings',
            icon: const Icon(Icons.notifications_none),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MomentsReminderPage(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: loading || failed || saving
          ? null
          : FloatingActionButton(
              tooltip: 'Write for a date',
              onPressed: chooseDate,
              child: const Icon(Icons.add),
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not read your journal. Nothing was overwritten.',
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
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
              itemCount: entries.length + 1,
              itemBuilder: (context, index) {
                if (index > 0) {
                  return memory(entries[index - 1]);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    overview(context),
                    const SizedBox(height: 14),
                    moodWeek(context),
                    const SizedBox(height: 18),
                    Text(
                      'Memory timeline',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: search,
                      onChanged: (v) => setState(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'Search memories',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  search.clear();
                                  setState(() => query = '');
                                },
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilterChip(
                          label: const Text('Favorites'),
                          selected: favorites,
                          onSelected: (v) => setState(() => favorites = v),
                        ),
                        DropdownButton<String>(
                          value: months.contains(month) ? month : '',
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('All months'),
                            ),
                            for (final value in months)
                              DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                          ],
                          onChanged: (v) => setState(() => month = v ?? ''),
                        ),
                      ],
                    ),
                    if (entries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 30),
                        child: Center(child: Text('No memories in this view.')),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class MomentEditor extends StatefulWidget {
  final MomentEntry initial;
  final Future<bool> Function(MomentEntry) onSave;
  const MomentEditor({super.key, required this.initial, required this.onSave});
  @override
  State<MomentEditor> createState() => _MomentEditorState();
}

class _MomentEditorState extends State<MomentEditor> {
  late final title = TextEditingController(text: widget.initial.title);
  late final journal = TextEditingController(text: widget.initial.journal);
  late final highlight = TextEditingController(text: widget.initial.highlight);
  late final gratitude = TextEditingController(text: widget.initial.gratitude);
  late final tags = TextEditingController(text: widget.initial.tags.join(', '));
  late int mood = widget.initial.mood;
  late String photo = widget.initial.image;
  bool saving = false, picking = false, saved = false;
  @override
  void dispose() {
    title.dispose();
    journal.dispose();
    highlight.dispose();
    gratitude.dispose();
    tags.dispose();
    super.dispose();
  }

  MomentEntry value() => MomentEntry(
    day: widget.initial.day,
    title: title.text.trim(),
    journal: journal.text.trim(),
    highlight: highlight.text.trim(),
    gratitude: gratitude.text.trim(),
    mood: mood,
    image: photo,
    favorite: widget.initial.favorite,
    tags: tags.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList(),
  );
  bool get changed =>
      jsonEncode(value().toJson()) != jsonEncode(widget.initial.toJson());
  void refresh(String _) => setState(() {});
  Future<void> save() async {
    if (saving || picking) {
      return;
    }
    final entry = value();
    if (!entry.hasContent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a mood, a thought or a photo first.'),
        ),
      );
      return;
    }
    setState(() => saving = true);
    final okay = await widget.onSave(entry);
    if (!mounted) {
      return;
    }
    setState(() {
      saving = false;
      saved = okay;
    });
    if (okay) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save failed. Your draft is still here.')),
      );
    }
  }

  Future<void> leave() async {
    if (saving || picking) {
      return;
    }
    if (!changed) {
      Navigator.pop(context);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keep this memory?'),
        content: const Text('Your edits have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, 'cancel'),
            child: const Text('Continue editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted) {
      return;
    }
    if (choice == 'discard') {
      setState(() => saved = true);
      Navigator.pop(context);
    }
    if (choice == 'save') {
      await save();
    }
  }

  Future<void> pickPhoto() async {
    setState(() => picking = true);
    try {
      final selected = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 75,
      );
      if (selected == null || !mounted) {
        return;
      }
      if (await selected.length() > 2 * 1024 * 1024) {
        throw const FormatException('Choose a photo under 2 MiB');
      }
      final bytes = await selected.readAsBytes();
      if (mounted) {
        setState(() => photo = base64Encode(bytes));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException ? e.message : 'Could not open photo',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => picking = false);
      }
    }
  }

  Widget field(
    TextEditingController controller,
    String label,
    int max, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: controller,
      enabled: !saving && !picking,
      onChanged: refresh,
      maxLength: max,
      minLines: lines,
      maxLines: lines == 1 ? 1 : null,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: lines > 1,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: !saving && !picking && (saved || !changed),
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) {
        leave();
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.initial.day),
        actions: [
          TextButton(
            onPressed: saving || picking ? null : save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 45),
        children: [
          Text(
            'How did you feel?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              momentMoods.length,
              (i) => ChoiceChip(
                label: Text('${moodIcons[i]}  ${momentMoods[i]}'),
                selected: mood == i,
                onSelected: saving
                    ? null
                    : (selected) => setState(() => mood = selected ? i : -1),
              ),
            ),
          ),
          const SizedBox(height: 22),
          field(title, 'Give today a title', 100),
          field(highlight, 'A moment worth remembering', 300, lines: 2),
          field(journal, 'What happened today?', 20000, lines: 6),
          field(gratitude, 'Something I am grateful for', 500, lines: 2),
          field(tags, 'Tags (comma separated)', 180),
          if (photo.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.memory(
                base64Decode(photo),
                height: 240,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Text('Image unavailable'),
              ),
            ),
            TextButton(
              onPressed: saving || picking
                  ? null
                  : () => setState(() => photo = ''),
              child: const Text('Remove photo'),
            ),
          ],
          OutlinedButton.icon(
            onPressed: saving || picking ? null : pickPhoto,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(photo.isEmpty ? 'Add a photo' : 'Replace photo'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: saving || picking ? null : save,
            child: Text(saving ? 'Saving…' : 'Save memory'),
          ),
          const SizedBox(height: 14),
          const Text(
            'Private to this app’s local storage. Not included in Google Drive or existing ledger backups.',
          ),
        ],
      ),
    ),
  );
}

class MomentsReminderPage extends StatefulWidget {
  const MomentsReminderPage({super.key});
  @override
  State<MomentsReminderPage> createState() => _MomentsReminderPageState();
}

class _MomentsReminderPageState extends State<MomentsReminderPage>
    with WidgetsBindingObserver {
  static const channel = MethodChannel('lifeledger/moments');
  bool enabled = false, allowed = false, busy = true, available = true;
  int hour = 20, minute = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) {
      read();
    }
  }

  void apply(Map<dynamic, dynamic>? response) {
    if (response == null) {
      throw const FormatException('No reminder response');
    }
    if (mounted) {
      setState(() {
        enabled = response['enabled'] == true;
        allowed = response['allowed'] == true;
        hour = (response['hour'] as num).toInt();
        minute = (response['minute'] as num).toInt();
        available = true;
        busy = false;
      });
    }
  }

  Future<void> read() async {
    try {
      apply(await channel.invokeMapMethod<String, dynamic>('status'));
    } catch (_) {
      if (mounted) {
        setState(() {
          available = false;
          busy = false;
        });
      }
    }
  }

  Future<void> update(bool active, int h, int m) async {
    setState(() => busy = true);
    try {
      apply(
        await channel.invokeMapMethod<String, dynamic>('update', {
          'enabled': active,
          'hour': h,
          'minute': m,
        }),
      );
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update reminder.')),
        );
      }
    }
  }

  Future<void> chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
    if (time != null && mounted) {
      await update(enabled, time.hour, time.minute);
    }
  }

  Future<void> permission() async {
    try {
      await channel.invokeMethod<void>('permission');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Open Android notification settings to grant access.',
            ),
          ),
        );
      }
    }
    await read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Daily check-in')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.nights_stay_outlined, size: 54),
        const SizedBox(height: 14),
        Text(
          'A moment to pause',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        const Text(
          'Choose when you want a gentle reminder to write about your day.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 22),
        if (!available)
          const Text(
            'Notifications are available only in the supported Android build.',
          ),
        SwitchListTile(
          title: const Text('Daily journal reminder'),
          subtitle: const Text('Off until you enable it'),
          value: enabled,
          onChanged: busy || !available ? null : (v) => update(v, hour, minute),
        ),
        ListTile(
          title: const Text('Reminder time'),
          trailing: Text(TimeOfDay(hour: hour, minute: minute).format(context)),
          onTap: busy || !available ? null : chooseTime,
        ),
        if (enabled && !allowed && available) ...[
          const Text('Android notification access is currently disabled.'),
          OutlinedButton(
            onPressed: busy ? null : permission,
            child: const Text('Allow notifications'),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          'Uses a local, inexact Android alarm. Battery settings, force-stop and notification permissions can delay or prevent delivery. No journal text is included in notifications.',
        ),
      ],
    ),
  );
}
