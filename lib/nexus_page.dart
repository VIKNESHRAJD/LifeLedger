import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'atlas_appearance.dart';
import 'ledger_data.dart';
import 'organiser_page.dart';
import 'scholar_store.dart';
import 'scholar_page.dart';
import 'moments_store.dart';
import 'moments_page.dart';
import 'horizon_store.dart';
import 'horizon_page.dart';
import 'nexus_model.dart';

class NexusPage extends StatefulWidget {
  final LedgerStore store;
  final NexusStore? repository;
  const NexusPage({super.key, required this.store, this.repository});
  @override
  State<NexusPage> createState() => _NexusPageState();
}

class _NexusPageState extends State<NexusPage> {
  final query = TextEditingController();
  NexusData data = const NexusData();
  ScholarData scholar = const ScholarData();
  MomentsData moments = const MomentsData();
  HorizonData horizon = const HorizonData();
  NexusStore? repo;
  bool loading = true,
      busy = false,
      failed = false,
      includeJournal = false,
      favorites = false;
  String source = 'All';
  List<String> unavailable = [];
  @override
  void initState() {
    super.initState();
    widget.store.addListener(refresh);
    load();
  }

  @override
  void dispose() {
    widget.store.removeListener(refresh);
    query.dispose();
    super.dispose();
  }

  void refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> load() async {
    final errors = <String>[];
    try {
      final r = widget.repository ?? await NexusStore.open();
      final value = await r.read();
      repo = r;
      data = value;
      failed = false;
    } catch (_) {
      failed = true;
    }
    try {
      scholar = await (await ScholarStore.open()).read();
    } catch (_) {
      scholar = const ScholarData();
      errors.add('Scholar');
    }
    try {
      horizon = await (await HorizonStore.open()).read();
    } catch (_) {
      horizon = const HorizonData();
      errors.add('Horizon');
    }
    if (includeJournal) {
      try {
        moments = await (await MomentsStore.open()).read();
      } catch (_) {
        moments = const MomentsData();
        errors.add('Moments');
      }
    } else {
      moments = const MomentsData();
    }
    if (mounted) {
      setState(() {
        unavailable = errors;
        loading = false;
      });
    }
  }

  List<NexusItem> get items => nexusItems(
    data: data,
    scholar: scholar,
    moments: moments,
    horizon: horizon,
    organiser: widget.store.organiser,
    includeJournal: includeJournal,
  );
  Future<bool> commit(NexusData next) async {
    if (busy || failed || repo == null) {
      return false;
    }
    setState(() => busy = true);
    try {
      await repo!.save(next);
      if (mounted) {
        setState(() => data = next);
      }
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save Nexus records.')),
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> edit([NexusRecord? record]) async {
    final result = await showDialog<NexusRecord>(
      context: context,
      builder: (_) => _NexusEditor(initial: record),
    );
    if (result != null && mounted) {
      await commit(data.upsert(result));
    }
  }

  Future<void> openSource(NexusItem item) async {
    final page = switch (item.source) {
      'Scholar' => const ScholarPage(),
      'Moments' => const MomentsPage(),
      'Horizon' => const HorizonPage(),
      'Organiser' => OrganiserPage(store: widget.store),
      _ => null,
    };
    if (page == null) {
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      setState(() => loading = true);
      await load();
    }
  }

  IconData iconFor(String kind) => switch (kind) {
    'Person' => Icons.person_outline,
    'Project' => Icons.folder_open_outlined,
    'Note' => Icons.description_outlined,
    'Task' => Icons.check_circle_outline,
    'Goal' => Icons.flag_outlined,
    'Memory' => Icons.book_outlined,
    'Event' => Icons.event_outlined,
    _ => Icons.link,
  };
  Future<void> details(NexusItem item) async {
    if (busy) {
      return;
    }
    final own = data.records.where((r) => r.key == item.key);
    final record = own.isEmpty ? null : own.first;
    final lookup = {for (final i in items) i.key: i};
    final links = data.links
        .where((e) => e.a == item.key || e.b == item.key)
        .toList();
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item.source} · ${item.kind}'),
              const SizedBox(height: 8),
              if (item.detail.isNotEmpty)
                Text(
                  item.detail.length > 1800
                      ? '${item.detail.substring(0, 1800)}…'
                      : item.detail,
                ),
              if (item.tags.isNotEmpty)
                Wrap(
                  spacing: 5,
                  children: [
                    for (final tag in item.tags) Chip(label: Text(tag)),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                'Connections (${links.length})',
                style: Theme.of(c).textTheme.titleMedium,
              ),
              if (links.isEmpty) const Text('No connections yet.'),
              for (final link in links)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    lookup[link.other(item.key)]?.title ?? 'Unavailable record',
                  ),
                  subtitle: Text(link.label),
                  onTap: lookup.containsKey(link.other(item.key))
                      ? () => Navigator.pop(c, 'open:${link.other(item.key)}')
                      : null,
                  trailing: IconButton(
                    tooltip: 'Remove connection',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(c, 'unlink:${link.key}'),
                  ),
                ),
              if (record != null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(c, 'edit'),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit record'),
                ),
              if (record != null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(c, 'delete'),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete record'),
                ),
              if (record == null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(c, 'source'),
                  icon: const Icon(Icons.open_in_new),
                  label: Text('Open ${item.source}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(c, 'link'),
            icon: const Icon(Icons.link),
            label: const Text('Connect'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) {
      return;
    }
    if (action == 'edit' && record != null) {
      await edit(record);
    } else if (action == 'delete' && record != null) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete record?'),
          content: const Text(
            'This removes the Nexus record and its connections, not linked notes, tasks or other originals.',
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
        await commit(data.remove(record));
      }
    } else if (action == 'source') {
      await openSource(item);
    } else if (action == 'link') {
      final result = await showDialog<NexusLink>(
        context: context,
        builder: (_) => _NexusLinkEditor(from: item, items: items),
      );
      if (result != null && mounted) {
        await commit(data.connect(result));
      }
    } else if (action.startsWith('unlink:')) {
      await commit(data.disconnect(action.substring(7)));
    } else if (action.startsWith('open:')) {
      final next = lookup[action.substring(5)];
      if (next != null) {
        await details(next);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = nexusSearch(
      items,
      query.text,
      source: source,
      favorites: favorites,
    );
    final connected = data.links.length;
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'N E X U S',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh records',
            onPressed: loading || busy
                ? null
                : () {
                    setState(() => loading = true);
                    load();
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: loading || busy || failed
          ? null
          : FloatingActionButton.extended(
              onPressed: () => edit(),
              icon: const Icon(Icons.add),
              label: const Text('New'),
            ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : failed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Nexus data unavailable. Existing records were not overwritten.',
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                itemCount: matches.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AtlasGlass(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${items.length} records · $connected links',
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: query,
                                onChanged: (_) => refresh(),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search),
                                  hintText: 'Search notes, people, projects…',
                                  suffixIcon: query.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Clear search',
                                          onPressed: () {
                                            query.clear();
                                            refresh();
                                          },
                                          icon: const Icon(Icons.close),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final v in [
                                'All',
                                'Nexus',
                                'Scholar',
                                'Horizon',
                                'Organiser',
                                if (includeJournal) 'Moments',
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(v),
                                    selected: source == v,
                                    onSelected: (_) =>
                                        setState(() => source = v),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Include journal entries'),
                          subtitle: const Text('This visit only'),
                          value: includeJournal,
                          onChanged: busy
                              ? null
                              : (v) {
                                  setState(() {
                                    includeJournal = v;
                                    loading = true;
                                    if (!v && source == 'Moments') {
                                      source = 'All';
                                    }
                                  });
                                  load();
                                },
                        ),
                        FilterChip(
                          label: const Text('Favourites'),
                          selected: favorites,
                          onSelected: (v) => setState(() => favorites = v),
                        ),
                        if (unavailable.isNotEmpty)
                          Text(
                            'Unavailable: ${unavailable.join(', ')}. Refresh to retry.',
                          ),
                        if (busy) const LinearProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          '${matches.length} results',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (matches.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('No matching records.'),
                          ),
                      ],
                    );
                  }
                  final item = matches[index - 1];
                  final count = data.links
                      .where((l) => l.a == item.key || l.b == item.key)
                      .length;
                  return Card(
                    child: ListTile(
                      leading: Icon(iconFor(item.kind), color: s.primary),
                      title: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          item.kind,
                          item.source,
                          if (count > 0) '$count linked',
                          if (item.tags.isNotEmpty)
                            item.tags.take(2).join(', '),
                        ].join(' · '),
                      ),
                      trailing: Icon(
                        item.favorite ? Icons.star : Icons.chevron_right,
                      ),
                      onTap: busy ? null : () => details(item),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _NexusEditor extends StatefulWidget {
  final NexusRecord? initial;
  const _NexusEditor({this.initial});
  @override
  State<_NexusEditor> createState() => _NexusEditorState();
}

class _NexusEditorState extends State<_NexusEditor> {
  late String kind = widget.initial?.kind ?? 'Person',
      birthday = widget.initial?.birthday ?? '';
  late bool fav = widget.initial?.favorite ?? false;
  late final title = TextEditingController(text: widget.initial?.title ?? ''),
      detail = TextEditingController(text: widget.initial?.detail ?? ''),
      contact = TextEditingController(text: widget.initial?.contact ?? ''),
      tags = TextEditingController(text: widget.initial?.tags.join(', ') ?? '');
  @override
  void dispose() {
    title.dispose();
    detail.dispose();
    contact.dispose();
    tags.dispose();
    super.dispose();
  }

  Future<void> date() async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate:
          DateTime.tryParse(birthday) ??
          DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (chosen != null && mounted) {
      setState(() => birthday = nexusDate(chosen));
    }
  }

  List<String> get labels => tags.text
      .split(',')
      .map((v) => v.trim())
      .where((v) => v.isNotEmpty)
      .toSet()
      .toList();
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'New record' : 'Edit record'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final v in ['Person', 'Project'])
                ChoiceChip(
                  label: Text(v),
                  selected: kind == v,
                  onSelected: widget.initial != null
                      ? null
                      : (_) => setState(() => kind = v),
                ),
            ],
          ),
          TextField(
            controller: title,
            maxLength: 120,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: kind == 'Person' ? 'Name' : 'Project name',
            ),
          ),
          if (kind == 'Person') ...[
            TextField(
              controller: contact,
              maxLength: 240,
              decoration: const InputDecoration(
                labelText: 'Contact information (optional)',
              ),
            ),
            Wrap(
              children: [
                OutlinedButton.icon(
                  onPressed: date,
                  icon: const Icon(Icons.cake_outlined),
                  label: Text(
                    birthday.isEmpty
                        ? 'Birthday'
                        : DateFormat('d MMM yyyy')
                              .format(DateTime.parse(birthday)),
                  ),
                ),
                if (birthday.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear birthday',
                    onPressed: () => setState(() => birthday = ''),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ],
          TextField(
            controller: detail,
            maxLines: 3,
            maxLength: 4000,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          TextField(
            controller: tags,
            maxLength: 800,
            decoration: const InputDecoration(
              labelText: 'Tags, separated by commas',
            ),
            onChanged: (_) => setState(() {}),
          ),
          SwitchListTile(
            title: const Text('Favourite'),
            value: fav,
            onChanged: (v) => setState(() => fav = v),
          ),
          if (labels.length > 20 || labels.any((v) => v.length > 40))
            const Text('Use at most 20 tags, 40 characters each.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed:
            title.text.trim().isEmpty ||
                labels.length > 20 ||
                labels.any((v) => v.length > 40)
            ? null
            : () => Navigator.pop(
                context,
                NexusRecord(
                  id: widget.initial?.id ?? nexusId(),
                  kind: kind,
                  title: title.text.trim(),
                  detail: detail.text.trim(),
                  contact: kind == 'Person' ? contact.text.trim() : '',
                  birthday: kind == 'Person' ? birthday : '',
                  tags: labels,
                  favorite: fav,
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}

class _NexusLinkEditor extends StatefulWidget {
  final NexusItem from;
  final List<NexusItem> items;
  const _NexusLinkEditor({required this.from, required this.items});
  @override
  State<_NexusLinkEditor> createState() => _NexusLinkEditorState();
}

class _NexusLinkEditorState extends State<_NexusLinkEditor> {
  final query = TextEditingController(),
      label = TextEditingController(text: 'Related');
  @override
  void dispose() {
    query.dispose();
    label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = nexusSearch(
      widget.items.where((i) => i.key != widget.from.key),
      query.text,
    );
    return AlertDialog(
      title: const Text('Connect to another record'),
      content: SizedBox(
        width: 420,
        height: 350,
        child: Column(
          children: [
            TextField(
              controller: label,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Relationship'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: query,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Find a record',
              ),
              onChanged: (_) => setState(() {}),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: rows.length > 100 ? 100 : rows.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(rows[i].title),
                  subtitle: Text(rows[i].kind),
                  onTap: label.text.trim().isEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          NexusLink(
                            a: widget.from.key,
                            b: rows[i].key,
                            label: label.text.trim(),
                          ),
                        ),
                ),
              ),
            ),
            if (rows.length > 100)
              const Text('First 100 results. Refine your search.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
