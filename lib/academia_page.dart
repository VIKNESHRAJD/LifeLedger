import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'academia_model.dart';
import 'academia_store.dart';
import 'app_security.dart';
import 'atlas_appearance.dart';
import 'chronos_page.dart';
import 'chronos_adaptive_page.dart';
import 'chronos_adaptive_model.dart';
import 'ledger_data.dart' show LedgerStore, newId;
import 'ledger_export.dart';

class AcademiaPage extends StatefulWidget {
  final LedgerStore store;
  const AcademiaPage({super.key, required this.store});
  @override
  State<AcademiaPage> createState() => _AcademiaPageState();
}

class _AcademiaPageState extends State<AcademiaPage>
    with WidgetsBindingObserver {
  AcademiaRepository? repo;
  AcademiaData? data;
  String? envelope, secret, error;
  bool ready = false, busy = false, obscured = false;
  DateTime? backgrounded;
  int generation = 0, tab = 0;
  String filter = 'All', semester = 'All', subjectFilter = 'All';
  final search = TextEditingController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    search.dispose();
    generation++;
    secret = null;
    data = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) {
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      backgrounded ??= DateTime.now();
      setState(() => obscured = true);
    } else if (state == AppLifecycleState.resumed) {
      final elapsed = backgrounded == null
          ? Duration.zero
          : DateTime.now().difference(backgrounded!);
      backgrounded = null;
      if (elapsed >= const Duration(minutes: 1) && data != null) {
        final route = ModalRoute.of(context);
        if (route != null && !route.isCurrent) {
          Navigator.of(context).popUntil((r) => r == route);
        }
        lock();
      }
      if (mounted) {
        setState(() => obscured = false);
      }
    } else if (state == AppLifecycleState.inactive) {
      setState(() => obscured = true);
    }
  }

  void lock() {
    setState(() {
      generation++;
      secret = null;
      data = null;
      tab = 0;
      filter = 'All';
      semester = 'All';
      subjectFilter = 'All';
      search.clear();
    });
  }

  bool active(int token) => mounted && token == generation;
  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> load() async {
    try {
      final r = await AcademiaRepository.open();
      final raw = await r.read();
      if (mounted) {
        setState(() {
          repo = r;
          envelope = raw;
          ready = true;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          ready = false;
          error =
              'Cannot read academic storage. Existing data was not changed.';
        });
      }
    }
  }

  Future<void> run(Future<void> Function(int) operation) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    final token = generation;
    try {
      await operation(token);
    } catch (_) {
      if (active(token)) {
        notice('Operation failed. Check your passphrase, file and storage.');
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> unlock({bool biometricOnly = false}) => run((token) async {
    if (!ready ||
        !await authenticateDevice(biometricOnly: biometricOnly) ||
        !active(token)) {
      notice(
        biometricOnly
            ? 'Biometric authentication required. Check enrollment or choose the device authentication option.'
            : 'Device authentication required.',
      );
      return;
    }
    if (!mounted) {
      return;
    }
    final creating = envelope == null;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _AcademicPassword(creating: creating),
    );
    if (password == null || !active(token)) {
      return;
    }
    final r = repo!;
    // Never replace an existing unreadable archive with an empty one.
    final current = await r.read();
    if (current != envelope) {
      await load();
      return;
    }
    final opened = current == null
        ? const AcademiaData()
        : await r.unlock(current, password);
    final next = opened.event('Workspace unlocked');
    final sealed = await r.seal(next, password);
    if (!active(token) || obscured) {
      return;
    }
    await r.write(sealed);
    if (mounted) {
      setState(() {
        envelope = sealed;
        if (active(token) && !obscured) {
          secret = password;
          data = next;
        }
      });
    }
  });
  Future<void> persist(AcademiaData next, int token) async {
    final pw = secret;
    if (pw == null || !active(token)) {
      return;
    }
    final sealed = await repo!.seal(next, pw);
    if (!active(token) || obscured) {
      return;
    }
    await repo!.write(sealed);
    if (mounted) {
      setState(() {
        envelope = sealed;
        if (active(token)) {
          data = next;
          if (!next.records.any(
            (r) =>
                r.semester == semester ||
                r.kind == 'Semester' && r.title == semester,
          )) {
            semester = 'All';
          }
          if (!next.records.any((r) => r.subject == subjectFilter)) {
            subjectFilter = 'All';
          }
        }
      });
    }
  }

  Future<void> edit(String kind, [AcademicRecord? item]) => run((token) async {
    if (data == null) {
      return;
    }
    final row = await showDialog<AcademicRecord>(
      context: context,
      builder: (_) => _AcademicEditor(
        kind: kind,
        item: item,
        initialSemester: semester == 'All' ? '' : semester,
      ),
    );
    if (row != null && active(token) && data != null) {
      await persist(data!.put(row), token);
    }
  });
  Future<void> remove(AcademicRecord row) => run((token) async {
    if (await confirm(
          'Delete record?',
          'This removes it from this workspace, not previous archives.',
        ) &&
        active(token) &&
        data != null) {
      await persist(data!.remove(row.id), token);
    }
  });
  Future<void> review(AcademicRecord row) => run((token) async {
    final quality = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(row.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Recall your answer before rating.'),
              const SizedBox(height: 12),
              Text(row.body),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final q in [1, 3, 4, 5])
                    OutlinedButton(
                      onPressed: () => Navigator.pop(c, q),
                      child: Text(
                        q == 1
                            ? 'Again'
                            : q == 3
                            ? 'Hard'
                            : q == 4
                            ? 'Good'
                            : 'Easy',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (quality != null && active(token) && data != null) {
      await persist(data!.put(row.review(quality, DateTime.now())), token);
    }
  });
  Future<void> importPdf() => run((token) async {
    final picked = await const MethodChannel('lifeledger/documents')
        .invokeMapMethod<String, dynamic>('openVault');
    if (picked == null || !active(token) || data == null) {
      return;
    }
    final bytes = picked['bytes'];
    if (bytes is! Uint8List || bytes.length > academiaPdfLimit) {
      throw const FormatException('PDF too large');
    }
    final rawName = (picked['name'] as String? ?? 'Study material.pdf')
        .replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_');
    final row = AcademicRecord.fromMap(
      AcademicRecord(
        id: newId(),
        kind: 'PDF',
        title: rawName.substring(0, rawName.length.clamp(0, 180).toInt()),
        semester: semester == 'All' ? '' : semester,
        file: base64Encode(bytes),
      ).toMap(),
    );
    if (active(token) && data != null) {
      await persist(data!.put(row), token);
    }
  });
  Future<void> exportPdf(AcademicRecord row) => run((token) async {
    if (!await confirm(
          'Export readable PDF?',
          'The exported copy will no longer be encrypted by LifeLedger.',
        ) ||
        !active(token)) {
      return;
    }
    final name = row.title.replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_');
    await saveDocument(
      name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf',
      'application/pdf',
      base64Decode(row.file),
    );
  });
  Future<void> backup() => run((token) async {
    final raw = envelope, pw = secret;
    if (raw == null || pw == null) {
      return;
    }
    await repo!.unlock(raw, pw);
    if (!active(token)) {
      return;
    }
    final ok = await saveDocument(
      'LifeLedger-Academia-${academicDay(DateTime.now())}.json',
      'application/json',
      Uint8List.fromList(utf8.encode(raw)),
    );
    if (ok && active(token)) {
      notice('Verified encrypted archive saved. Keep your passphrase safe.');
    }
  });
  Future<void> restore() => run((token) async {
    final raw = await readBackup();
    if (raw == null || !active(token) || secret == null) {
      return;
    }
    if (raw.length > 14 * 1024 * 1024) {
      throw const FormatException('Archive too large');
    }
    final incoming = await repo!.unlock(raw, secret!);
    if (!active(token)) {
      return;
    }
    if (!await confirm(
          'Replace academic records?',
          'The verified archive has ${incoming.records.length} records. Export your current archive first if needed.',
        ) ||
        !active(token)) {
      return;
    }
    await persist(incoming.event('Verified archive restored'), token);
  });
  Widget card(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AtlasGlass(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
  Widget record(AcademicRecord r) {
    final now = DateTime.now();
    final days = r.date.isEmpty
        ? null
        : academicDate(r.date)
              .difference(academicDate(academicDay(now)))
              .inDays;
    return card(r.title, [
      Text(
        [
          r.kind,
          if (r.semester.isNotEmpty) r.semester,
          if (r.subject.isNotEmpty) r.subject,
        ].join(' · '),
      ),
      if (days != null)
        Text(
          '${r.date} · ${days == 0
              ? 'Today'
              : days < 0
              ? '${-days} days ago'
              : '$days days left'}',
        ),
      if (r.kind == 'Grade')
        Text('${r.marks}/${r.maximum} • ${r.credits} credits • GP ${r.grade}'),
      if (r.kind != 'Flashcard' && r.body.isNotEmpty)
        Text(r.body, maxLines: 5, overflow: TextOverflow.ellipsis),
      if (r.done) const Text('Completed'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (r.kind == 'Flashcard')
            FilledButton(
              onPressed: busy ? null : () => review(r),
              child: const Text('Review'),
            ),
          if (r.kind == 'PDF')
            OutlinedButton(
              onPressed: busy ? null : () => exportPdf(r),
              child: const Text('Export PDF'),
            ),
          OutlinedButton(
            onPressed: busy ? null : () => edit(r.kind, r),
            child: const Text('Edit'),
          ),
          TextButton(
            onPressed: busy ? null : () => remove(r),
            child: const Text('Delete'),
          ),
        ],
      ),
    ]);
  }

  List<Widget> overview(AcademiaData d) {
    final due = d.revision(DateTime.now());
    final rows = d.records.where(
      (r) => semester == 'All' || r.semester == semester,
    );
    final gpa = d.gpa(rows),
        cgpa = d.gpa(d.records),
        percent = d.percentage(rows);
    return [
      card('Academic overview', [
        Text(
          '${d.of('Subject').length} subjects · ${d.of('Exam').where((r) => !r.done).length} open exams',
        ),
        Text('${d.due(DateTime.now()).length} due today or overdue'),
        Text('Weighted GPA: ${gpa?.toStringAsFixed(2) ?? '—'} / 10'),
        Text('Overall CGPA: ${cgpa?.toStringAsFixed(2) ?? '—'} / 10'),
        Text('Marks: ${percent?.toStringAsFixed(1) ?? '—'}%'),
        const Text(
          'Use your university’s actual grade points and credits; no assumed grade conversion.',
        ),
      ]),
      card('Next seven days', [
        if (due.isEmpty) const Text('No dated work due.'),
        for (final r in due.take(20))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.title),
            subtitle: Text('${r.kind} · ${r.date}'),
            onTap: busy
                ? null
                : () => r.kind == 'Flashcard' ? review(r) : edit(r.kind, r),
          ),
        if (due.length > 20) Text('${due.length - 20} more in Library'),
      ]),
      card('Adaptive study', [
        FilledButton.icon(
          onPressed: busy
              ? null
              : () {
                  final rows = d.records
                      .where(
                        (r) =>
                            !r.done &&
                            (r.kind == 'Exam' || r.kind == 'Assignment') &&
                            r.date.isNotEmpty,
                      )
                      .toList();
                  final seeds = <ChronoWork>[
                    for (var i = 0; i < rows.length; i++)
                      ChronoWork(
                        'academic-${rows[i].id}',
                        '${rows[i].kind} preparation ${i + 1}',
                        rows[i].kind,
                        rows[i].date,
                        120,
                      ),
                  ];
                  lock();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChronosAdaptivePage(
                        store: widget.store,
                        academicSeeds: seeds,
                      ),
                    ),
                  );
                },
          icon: const Icon(Icons.schedule),
          label: const Text('Plan exam & assignment deadlines'),
        ),
      ]),
      card('Focus Studio', [
        FilledButton.icon(
          onPressed: busy
              ? null
              : () async {
                  lock();
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChronosPage(store: widget.store),
                    ),
                  );
                },
          icon: const Icon(Icons.timer_outlined),
          label: const Text('Open focus timer'),
        ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final semesters = <String>{
      'All',
      if (d != null)
        ...d.records.where((r) => r.semester.isNotEmpty).map((r) => r.semester),
      if (d != null) ...d.of('Semester').map((r) => r.title),
    };
    final subjects = <String>{
      'All',
      if (d != null)
        ...d.records.where((r) => r.subject.isNotEmpty).map((r) => r.subject),
    };
    final q = search.text.trim().toLowerCase();
    final shown =
        d?.records
            .where(
              (r) =>
                  (filter == 'All' || r.kind == filter) &&
                  (semester == 'All' || r.semester == semester) &&
                  (subjectFilter == 'All' || r.subject == subjectFilter) &&
                  (q.isEmpty ||
                      r.title.toLowerCase().contains(q) ||
                      r.subject.toLowerCase().contains(q) ||
                      r.body.toLowerCase().contains(q)),
            )
            .toList() ??
        [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Academia'),
        actions: [
          IconButton(
            tooltip: 'Security settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: busy || obscured
                ? null
                : () {
                    if (d != null) {
                      setState(() => tab = 2);
                    } else {
                      showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Academia security'),
                          content: const Text(
                            'Unlock or create with device authentication and your separate academic passphrase. Biometrics require enrollment in system settings. No passphrase reset or biometric-only bypass is available.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      );
                    }
                  },
          ),
          if (d != null)
            IconButton(
              tooltip: 'Lock workspace',
              onPressed: busy ? null : lock,
              icon: const Icon(Icons.lock_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: obscured
            ? const Center(child: Icon(Icons.lock_outline, size: 48))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (d == null)
                    card('Study workspace', [
                      const Icon(Icons.school_outlined, size: 40),
                      const Text('Private academic workspace'),
                      const Text(
                        'Device authentication and a separate passphrase. Records and imported PDFs are encrypted.',
                      ),
                      if (error != null) Text(error!),
                      if (ready)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.fingerprint),
                          label: Text(
                            envelope == null
                                ? 'Create with biometrics + passphrase'
                                : 'Biometrics + passphrase',
                          ),
                          onPressed: busy
                              ? null
                              : () => unlock(biometricOnly: true),
                        ),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : ready
                            ? () => unlock()
                            : load,
                        child: Text(
                          ready
                              ? (envelope == null
                                    ? 'Create workspace'
                                    : 'Unlock workspace')
                              : 'Retry storage',
                        ),
                      ),
                    ])
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final entry in [
                          'Today',
                          'Library',
                          'Security',
                        ].asMap().entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: tab == entry.key,
                            onSelected: busy
                                ? null
                                : (_) => setState(() => tab = entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (tab != 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: semesters.contains(semester)
                              ? semester
                              : 'All',
                          items: semesters
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    s,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: busy
                              ? null
                              : (v) => setState(() => semester = v ?? 'All'),
                        ),
                      ),
                    if (tab == 0)
                      ...overview(d)
                    else if (tab == 1) ...[
                      TextField(
                        controller: search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search academic records',
                        ),
                      ),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: subjects.contains(subjectFilter)
                            ? subjectFilter
                            : 'All',
                        items: subjects
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s == 'All' ? 'All subjects' : s,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: busy
                            ? null
                            : (v) => setState(() => subjectFilter = v ?? 'All'),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final kind in ['All', ...academicKinds])
                            ChoiceChip(
                              label: Text(kind),
                              selected: filter == kind,
                              onSelected: busy
                                  ? null
                                  : (_) => setState(() => filter = kind),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                if (filter == 'PDF') {
                                  await importPdf();
                                  return;
                                }
                                if (filter != 'All') {
                                  await edit(filter);
                                  return;
                                }
                                final kind = await showDialog<String>(
                                  context: context,
                                  builder: (c) => SimpleDialog(
                                    title: const Text('New record'),
                                    children: [
                                      for (final k in academicKinds)
                                        SimpleDialogOption(
                                          onPressed: () => Navigator.pop(c, k),
                                          child: Text(k),
                                        ),
                                    ],
                                  ),
                                );
                                if (!mounted || kind == null) {
                                  return;
                                }
                                if (kind == 'PDF') {
                                  await importPdf();
                                } else {
                                  await edit(kind);
                                }
                              },
                        icon: const Icon(Icons.add),
                        label: const Text('Add record'),
                      ),
                      const SizedBox(height: 12),
                      if (shown.isEmpty) const Text('No records yet.'),
                      for (final r in shown) record(r),
                    ] else ...[
                      card('Privacy', [
                        const Text(
                          'Encrypted archive · device authentication + passphrase · background relock after 1 minute. Choose biometric authentication on the lock screen; it never replaces the passphrase.',
                        ),
                        const Text(
                          'No academic content is sent to the weekly planner or Drive automatically.',
                        ),
                        FilledButton(
                          onPressed: busy ? null : backup,
                          child: const Text('Verify & export encrypted backup'),
                        ),
                        OutlinedButton(
                          onPressed: busy ? null : restore,
                          child: const Text('Restore encrypted backup'),
                        ),
                        OutlinedButton(
                          onPressed: busy ? null : lock,
                          child: const Text('Lock now'),
                        ),
                      ]),
                      card('Recent saved activity', [
                        if (d.activity.isEmpty) const Text('No activity yet.'),
                        for (final line in d.activity.take(20)) Text(line),
                      ]),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

class _AcademicPassword extends StatefulWidget {
  final bool creating;
  const _AcademicPassword({required this.creating});
  @override
  State<_AcademicPassword> createState() => _AcademicPasswordState();
}

class _AcademicPasswordState extends State<_AcademicPassword> {
  final password = TextEditingController(), repeat = TextEditingController();
  String? error;
  @override
  void dispose() {
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.creating ? 'Set academic passphrase' : 'Academic passphrase',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'At least 12 characters. Keep a separate copy; forgotten passphrases cannot be reset.',
          ),
          TextField(
            controller: password,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Passphrase',
              errorText: error,
            ),
          ),
          if (widget.creating)
            TextField(
              controller: repeat,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Repeat passphrase'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (password.text.length < 12 ||
              (widget.creating && password.text != repeat.text)) {
            setState(() => error = 'Use 12+ characters and matching passwords');
            return;
          }
          Navigator.pop(context, password.text);
        },
        child: const Text('Continue'),
      ),
    ],
  );
}

class _AcademicEditor extends StatefulWidget {
  final String kind, initialSemester;
  final AcademicRecord? item;
  const _AcademicEditor({
    required this.kind,
    required this.initialSemester,
    this.item,
  });
  @override
  State<_AcademicEditor> createState() => _AcademicEditorState();
}

class _AcademicEditorState extends State<_AcademicEditor> {
  late final TextEditingController title,
      subject,
      semester,
      body,
      date,
      credits,
      marks,
      maximum,
      grade;
  bool done = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final r = widget.item;
    title = TextEditingController(text: r?.title ?? '');
    subject = TextEditingController(text: r?.subject ?? '');
    semester = TextEditingController(
      text: r?.semester ?? widget.initialSemester,
    );
    body = TextEditingController(text: r?.body ?? '');
    date = TextEditingController(
      text:
          r?.date ??
          (widget.kind == 'Flashcard' ? academicDay(DateTime.now()) : ''),
    );
    credits = TextEditingController(text: r?.credits.toString() ?? '');
    marks = TextEditingController(text: r?.marks.toString() ?? '');
    maximum = TextEditingController(text: r?.maximum.toString() ?? '');
    grade = TextEditingController(text: r?.grade.toString() ?? '');
    done = r?.done ?? false;
  }

  @override
  void dispose() {
    for (final c in [
      title,
      subject,
      semester,
      body,
      date,
      credits,
      marks,
      maximum,
      grade,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(
    TextEditingController c,
    String label, {
    int lines = 1,
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      maxLines: lines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.item == null ? 'New ${widget.kind}' : 'Edit ${widget.kind}',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          field(title, widget.kind == 'Flashcard' ? 'Question' : 'Title'),
          if (widget.kind != 'Semester') field(semester, 'Semester'),
          if (widget.kind != 'Semester') field(subject, 'Subject'),
          if (widget.kind != 'PDF')
            field(
              body,
              widget.kind == 'Flashcard'
                  ? 'Answer'
                  : widget.kind == 'Reference'
                  ? 'Authors, DOI, citation, link'
                  : 'Notes / details',
              lines: 4,
            ),
          if ([
            'Exam',
            'Assignment',
            'Flashcard',
            'Project',
            'Syllabus',
          ].contains(widget.kind))
            field(date, 'Due date (YYYY-MM-DD)'),
          if (widget.kind == 'Grade') ...[
            field(marks, 'Marks obtained', numeric: true),
            field(maximum, 'Maximum marks', numeric: true),
            field(credits, 'Credits', numeric: true),
            field(grade, 'Official grade point (0–10)', numeric: true),
          ],
          if ([
            'Exam',
            'Assignment',
            'Project',
            'Syllabus',
          ].contains(widget.kind))
            SwitchListTile(
              title: const Text('Completed'),
              value: done,
              onChanged: (v) => setState(() => done = v),
            ),
          if (error != null) Text(error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          try {
            final base =
                widget.item ??
                AcademicRecord(
                  id: newId(),
                  kind: widget.kind,
                  title: title.text.trim(),
                );
            final row = base.update({
              'title': title.text.trim(),
              'subject': subject.text.trim(),
              'semester': semester.text.trim(),
              'body': body.text,
              'date': date.text.trim(),
              'done': done,
              if (widget.kind == 'Grade') ...{
                'marks': double.parse(marks.text),
                'maximum': double.parse(maximum.text),
                'credits': double.parse(credits.text),
                'grade': double.parse(grade.text),
              },
            });
            Navigator.pop(context, row);
          } catch (_) {
            setState(() => error = 'Check title, date and numeric values.');
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
