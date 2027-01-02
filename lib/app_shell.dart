part of 'main.dart';

class LedgerShell extends StatefulWidget {
  final LedgerStore store;
  final Future<bool> Function(bool) onSecurity;
  final VoidCallback onLockNow;
  const LedgerShell({
    super.key,
    required this.store,
    required this.onSecurity,
    required this.onLockNow,
  });
  @override
  State<LedgerShell> createState() => _LedgerShellState();
}

class _LedgerShellState extends State<LedgerShell> {
  int tab = 0;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String filter = 'All', query = '';
  bool busy = false;
  List<Entry>? _cachedSource;
  DateTime? _cachedMonth;
  List<Entry> _cachedRows = [];
  List<Entry> get rows {
    final source = widget.store.entries;
    if (!identical(_cachedSource, source) || _cachedMonth != month) {
      _cachedSource = source;
      _cachedMonth = month;
      _cachedRows = forMonth(source, month);
    }
    return _cachedRows;
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> guarded(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      notice(
        'Could not complete the action. ${e is FormatException ? e.message : 'Please try again.'}',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openVoice() async {
    if (busy) return;
    final draft = await Navigator.of(context)
        .push<VoiceDraft>(MaterialPageRoute(builder: (_) => const VoicePage()));
    if (draft != null && mounted) await edit(null, draft);
  }

  Future<void> edit([Entry? existing, VoiceDraft? draft]) async {
    if (busy) return;
    final result = await showModalBottomSheet<Entry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EntryEditor(
        existing: existing,
        voiceDraft: draft,
        accounts: widget.store.accounts,
        custom: widget.store.custom,
      ),
    );
    if (result != null && mounted) {
      await guarded(() async {
        if (![
          ...categories,
          ...incomeCategories,
          ...widget.store.custom,
        ].contains(result.category)) {
          await widget.store.addCategory(result.category);
        }
        await widget.store.save(result);
        notice(
          existing == null ? 'Entry saved on this device.' : 'Entry updated.',
        );
      });
    }
  }

  Future<void> delete(Entry e) async {
    if (busy) return;
    final ok = await confirm(
      'Delete entry?',
      'This removes ${e.title} from your local ledger.',
    );
    if (ok && mounted) {
      await guarded(() async {
        await widget.store.remove(e.id!);
        notice('Entry deleted.');
      });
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
      ) ??
      false;
  Future<void> export() async {
    final mode = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(context, 'Excel report')),
        content: const Text(
          'Excel files are unencrypted. Select a transaction period. Account balances and savings goals are always current all-time snapshots.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'range'),
            child: const Text('Custom dates'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'month'),
            child: const Text('Selected month'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'all'),
            child: const Text('All records'),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) {
      return;
    }
    DateTimeRange? range;
    if (mode == 'range') {
      range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: DateTime(2100, 12, 31),
      );
      if (range == null || !mounted) {
        return;
      }
    }
    final start = mode == 'month'
        ? dateKey(DateTime(month.year, month.month))
        : range == null
        ? null
        : dateKey(range.start);
    final end = mode == 'month'
        ? dateKey(DateTime(month.year, month.month + 1, 0))
        : range == null
        ? null
        : dateKey(range.end);
    bool included(String d) =>
        (start == null || d.compareTo(start) >= 0) &&
        (end == null || d.compareTo(end) <= 0);
    final selected = widget.store.entries
        .where((e) => included(e.date))
        .toList();
    await guarded(() async {
      final ok = await saveDocument(
        'LifeLedger-${dateKey(DateTime.now())}.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        buildWorkbook(
          selected,
          snapshot: widget.store.snapshot,
          period: start == null ? 'All records' : '$start to $end',
          start: start,
          end: end,
        ),
      );
      if (ok) {
        notice('Excel report saved.');
      }
    });
  }

  Future<String?> passphrase({required bool creating}) async {
    return showDialog<String>(
      context: context,
      builder: (_) => BackupPasswordDialog(creating: creating),
    );
  }

  Future<void> backup() async {
    final password = await passphrase(creating: true);
    if (password == null || !mounted) {
      return;
    }
    await guarded(() async {
      final encoded = await encryptBackup(widget.store.backup(), password);
      final ok = await saveDocument(
        'LifeLedger-backup-${dateKey(DateTime.now())}.json',
        'application/json',
        Uint8List.fromList(utf8.encode(encoded)),
      );
      if (ok) {
        notice('Encrypted backup saved to the selected provider.');
      }
    });
  }

  Future<void> restore() async {
    await guarded(() async {
      var raw = await readBackup();
      if (raw == null || !mounted) {
        return;
      }
      if (isEncryptedBackup(raw)) {
        final password = await passphrase(creating: false);
        if (password == null || !mounted) {
          return;
        }
        raw = await decryptBackup(raw, password);
      }
      final snapshot = LedgerSnapshot.decode(raw);
      if (!mounted) {
        return;
      }
      if (!await confirm(
        'Replace local data?',
        'Restore ${snapshot.entries.length} entries and replace ALL current financial and organiser records (including notes and habits)? Older backups contain no organiser records. Back up first if needed.',
      )) {
        return;
      }
      await widget.store.restoreSnapshot(snapshot);
      notice('Backup restored.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final titles = [
      'Home',
      'Money',
      'Library',
      'Plan',
      'You',
    ].map((label) => tr(context, label)).toList();
    return PopScope<Object?>(
      canPop: tab == 0,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && tab != 0) {
          setState(() => tab = 0);
        }
      },
      child: Scaffold(
        extendBody: true,
        appBar: AppBar(
          toolbarHeight: 56,
          backgroundColor: Colors.transparent,
          flexibleSpace: const AtlasGlass(
            radius: 0,
            blur: true,
            child: SizedBox.expand(),
          ),
          title: InkWell(
            onTap: () => setState(() => tab = 0),
            child: Row(
              children: [
                BrandMark(size: 25, color: s.primary),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'LifeLedger',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Find a feature',
              icon: const Icon(Icons.search),
              onPressed: busy
                  ? null
                  : () => openLumenFinder(context, widget.store),
            ),
            if (tab == 1)
              IconButton(
                tooltip: 'Accounts',
                icon: const Icon(Icons.account_balance_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AccountBook()),
                ),
              ),
            if (tab == 1)
              IconButton(
                tooltip: 'Finance studio',
                icon: const Icon(Icons.receipt_long_outlined),
                onPressed: busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              FinanceStudioPage(store: widget.store),
                        ),
                      ),
              ),
            if (tab == 1)
              IconButton(
                tooltip: tr(context, 'Reports'),
                icon: const Icon(Icons.bar_chart_rounded),
                onPressed: busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NexusDetailPage(
                            title: tr(context, 'Reports'),
                            children: insights(),
                          ),
                        ),
                      ),
              ),
          ],
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient:
                widget.store.dark &&
                    AtlasAppearance.style.value.palette == 'Midnight glass'
                ? const RadialGradient(
                    center: Alignment.topRight,
                    radius: 1.12,
                    colors: [
                      Color(0xff17375f),
                      Color(0xff080f20),
                      Colors.black,
                    ],
                  )
                : null,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                if (busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: tab == 1
                      ? ledgerScroll(titles[tab])
                      : ListView(
                          key: PageStorageKey(tab),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          children: [
                            if (tab != 0) OpenHeading(titles[tab]),
                            const SizedBox(height: 16),
                            if (tab == 0) ...home(),
                            if (tab == 2) NexusLibraryHub(store: widget.store),
                            if (tab == 3) ...[
                              NexusPlanHub(store: widget.store),
                              for (final travel in [true, false])
                                Card(
                                  child: ListTile(
                                    leading: Icon(
                                      travel
                                          ? Icons.directions_bus
                                          : Icons.subscriptions,
                                    ),
                                    title: Text(
                                      travel ? "Transport" : "Subscriptions",
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => travel
                                            ? PlansPage(
                                                store: widget.store,
                                                travel: true,
                                              )
                                            : SubscriptionsPage(
                                                store: widget.store,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              organiserLink(),
                              NexusFold(
                                title: 'Budgets & financial plans',
                                subtitle: 'Financial goals, accounts and recurring items',
                                icon: Icons.savings_outlined,
                                children: [
                                  MonthStrip(
                                    month: month,
                                    onChange: (delta) => setState(
                                      () => month = DateTime(
                                        month.year,
                                        month.month + delta,
                                      ),
                                    ),
                                  ),
                                  FinancePage(
                                    store: widget.store,
                                    month: month,
                                    guarded: guarded,
                                    busy: busy,
                                  ),
                                ],
                              ),
                            ],
                            if (tab == 4) ...settings(),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: tab < 2
            ? FloatingActionButton.extended(
                onPressed: busy ? null : () => edit(),
                icon: const Icon(Icons.add),
                label: Text(tr(context, 'Add entry')),
              )
            : null,
        bottomNavigationBar: LumenDock(
          child: NavigationBar(
            animationDuration: PrismAppearance.duration(context, 180),
            labelBehavior:
                compactNavigation(
                  MediaQuery.sizeOf(context).width - 24,
                  MediaQuery.textScalerOf(context).scale(14) / 14,
                )
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            selectedIndex: tab,
            onDestinationSelected: (i) {
              PrismAppearance.tap(context);
              setState(() => tab = i);
            },
            destinations: [
              NavigationDestination(
                icon: Icon(
                  PrismAppearance.icon(
                    Icons.space_dashboard_outlined,
                    Icons.space_dashboard,
                    Icons.space_dashboard_rounded,
                  ),
                ),
                selectedIcon: const Icon(Icons.space_dashboard),
                label: titles[0],
              ),
              NavigationDestination(
                icon: Icon(
                  PrismAppearance.icon(
                    Icons.account_balance_wallet_outlined,
                    Icons.account_balance_wallet,
                    Icons.account_balance_wallet_rounded,
                  ),
                ),
                selectedIcon: const Icon(Icons.account_balance_wallet),
                label: titles[1],
              ),
              NavigationDestination(
                icon: Icon(
                  PrismAppearance.icon(
                    Icons.auto_stories_outlined,
                    Icons.auto_stories,
                    Icons.auto_stories_rounded,
                  ),
                ),
                selectedIcon: const Icon(Icons.auto_stories),
                label: titles[2],
              ),
              NavigationDestination(
                icon: Icon(
                  PrismAppearance.icon(
                    Icons.calendar_month_outlined,
                    Icons.calendar_month,
                    Icons.calendar_month_rounded,
                  ),
                ),
                selectedIcon: const Icon(Icons.calendar_month),
                label: titles[3],
              ),
              NavigationDestination(
                icon: Icon(
                  PrismAppearance.icon(
                    Icons.person_outline,
                    Icons.person,
                    Icons.person_rounded,
                  ),
                ),
                selectedIcon: const Icon(Icons.person),
                label: titles[4],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void openOrganiser() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrganiserPage(store: widget.store),
      ),
    );
  }

  Widget receiptLink() => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.receipt_long_outlined),
    title: Text(tr(context, 'Receipts / Scan & history')),
    subtitle: const Text('Camera, gallery and local receipt collection'),
    trailing: const Icon(Icons.chevron_right),
    onTap: busy
        ? null
        : () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReceiptPage(store: widget.store),
            ),
          ),
  );
  Widget organiserLink() => NocturneLink(
    title: tr(context, 'Life / Organiser'),
    subtitle:
        '${widget.store.organiser.where((i) => i.dueBy(dateKey(DateTime.now()))).length} due or overdue · Tasks, bills & notes',
    role: 'plan',
    icon: Icons.calendar_today_outlined,
    onTap: busy ? null : openOrganiser,
  );

  Widget reminderCard() {
    final now = DateTime.now();
    final today = dateKey(now);
    final limit = dateKey(DateTime(now.year, now.month, now.day + 7));
    final items = widget.store.organiser.where((i) => i.dueBy(limit)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final due = items.where((i) => i.dueBy(today)).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(context, 'Reminders'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            Text(
              '${tr(context, 'Due or overdue')}: $due · ${tr(context, 'Next 7 days')}: ${items.length - due}',
            ),
            if (items.isEmpty) Text(tr(context, 'Nothing due soon.')),
            for (final item in items.take(3))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(item.title),
                subtitle: Text(
                  '${tr(context, item.kind)} · ${displayDate(context, item.date)}',
                ),
              ),
            TextButton(
              onPressed: busy ? null : openOrganiser,
              child: Text(tr(context, 'Open organiser')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> home() => [
    NexusToday(
      store: widget.store,
      onPlan: () => setState(() => tab = 3),
      onLibrary: () => setState(() => tab = 2),
      onMoney: () => setState(() => tab = 1),
    ),
    ListTile(
      leading: const Icon(Icons.mic_outlined),
      title: const Text('Voice Intelligence'),
      subtitle: const Text('Dictate and review a ledger entry'),
      onTap: busy ? null : openVoice,
    ),
    if (rows.isEmpty) EmptyLedger(onAdd: () => edit()),
    Card(
      child: ListTile(
        title: const Text('Monthly money & tools'),
        subtitle: const Text('Overview, assistant and receipt tools'),
        leading: const Icon(Icons.account_balance_wallet_outlined),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, refresh) => Scaffold(
                appBar: AppBar(title: const Text('Money & tools')),
                body: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      MonthStrip(
                        month: month,
                        onChange: (delta) {
                          setState(
                            () => month = DateTime(
                              month.year,
                              month.month + delta,
                            ),
                          );
                          refresh(() {});
                        },
                      ),
                      ...legacyHome(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ];
  List<Widget> legacyHome() {
    final t = Totals.of(rows);
    return [
      const SizedBox(height: 16),
      SummaryPanel(totals: t),
      const SizedBox(height: 22),
      const SectionLabel('Your workspace', 'Manage the essentials'),
      NocturneLink(
        title: 'Life / Studio',
        subtitle: 'Cash flow · Reports · Excel & PDF',
        role: 'focus',
        icon: Icons.bar_chart_rounded,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                reportRoute(
                  ReportingPage(store: widget.store, initialMonth: month),
                ),
              ),
      ),

      NocturneLink(
        title: tr(context, 'Life / Outlook'),
        subtitle: 'Forecasts, spending trends and savings scenarios',
        role: 'income',
        icon: Icons.show_chart,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PredictivePage(store: widget.store),
                ),
              ),
      ),
      NocturneLink(
        title: tr(context, 'Life / Assistant'),
        subtitle: 'Daily briefing and quick expense entry',
        role: 'focus',
        icon: Icons.lightbulb_outline,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AssistantPage(store: widget.store),
                ),
              ),
      ),
      NocturneLink(
        title: tr(context, 'Receipts / Scan & history'),
        subtitle: 'Camera, gallery and local receipt collection',
        role: 'receipt',
        icon: Icons.receipt_long_outlined,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReceiptPage(store: widget.store),
                ),
              ),
      ),
      const SizedBox(height: 12),
      if (widget.store.personalisation.showReminders) reminderCard(),
      if (widget.store.personalisation.showMix) ...[
        const SectionLabel('Spending mix', 'Selected month'),
        CategoryMix(rows: rows),
      ],
      const SizedBox(height: 22),
      if (widget.store.personalisation.showRecent) ...[
        Row(
          children: [
            const Expanded(
              child: SectionLabel('Recent entries', 'Selected month'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                setState(() => tab = 1);
              },
              child: Text(tr(context, 'See all')),
            ),
          ],
        ),
        if (rows.isEmpty)
          EmptyLedger(onAdd: () => edit())
        else
          ...rows
              .take(5)
              .map(
                (e) => EntryTile(
                  entry: e,
                  onEdit: () => edit(e),
                  onDelete: () => delete(e),
                ),
              ),
      ],
    ];
  }

  Widget ledgerScroll(String title) {
    final filtered = filterLedgerEntries(rows, filter: filter, query: query);
    return ListView.builder(
      key: const PageStorageKey<int>(1),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: filtered.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OpenHeading(title),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.mic_outlined),
                title: const Text('Voice Intelligence'),
                subtitle: const Text('Dictate and review a ledger entry'),
                onTap: busy ? null : openVoice,
              ),
              MonthStrip(
                month: month,
                onChange: (delta) => setState(
                  () => month = DateTime(month.year, month.month + delta),
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: query,
                onChanged: (s) => setState(() => query = s),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr(context, 'Find an entry'),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ['All', 'Expense', 'Income']
                    .map(
                      (s) => ChoiceChip(
                        label: Text(tr(context, s)),
                        selected: filter == s,
                        onSelected: (_) => setState(() => filter = s),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              Text('${filtered.length} entries'),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 35),
                  child: Text('No matching entries.'),
                ),
            ],
          );
        }
        final e = filtered[index - 1];
        return EntryTile(
          key: ValueKey(e.id ?? e),
          entry: e,
          onEdit: () => edit(e),
          onDelete: () => delete(e),
        );
      },
    );
  }

  List<Widget> insights() {
    final t = Totals.of(rows);
    final previous = Totals.of(
      forMonth(widget.store.entries, DateTime(month.year, month.month - 1)),
    );
    return [
      NocturneLink(
        title: 'Life / Studio',
        subtitle: 'Interactive reports · Excel · PDF',
        role: 'focus',
        icon: Icons.bar_chart_rounded,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                reportRoute(
                  ReportingPage(store: widget.store, initialMonth: month),
                ),
              ),
      ),
      SummaryPanel(totals: t),
      const SizedBox(height: 18),
      organiserLink(),
      MonthComparison(current: t, previous: previous),
      const SizedBox(height: 22),
      const SectionLabel('Daily outflow', 'Expenses by calendar day'),
      DailyBars(rows: rows, month: month),
      const SizedBox(height: 22),
      const SectionLabel('Where it went', 'Expense categories'),
      CategoryMix(rows: rows),
      const SizedBox(height: 22),
      OutlinedButton.icon(
        onPressed: busy ? null : export,
        icon: const Icon(Icons.download_outlined),
        label: Text(tr(context, 'Export Excel report')),
      ),
    ];
  }

  List<Widget> settings() => [
    ListTile(
      leading: const Icon(Icons.mic_outlined),
      title: const Text('Voice Intelligence'),
      subtitle: const Text('Offline English and Tamil dictation'),
      onTap: busy ? null : openVoice,
    ),
    ListTile(
      leading: const Icon(Icons.account_balance_outlined),
      title: const Text('Private account backup'),
      subtitle: const Text(
        'Authenticate to export or restore encrypted records',
      ),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AccountBook())),
    ),
    ListTile(
      leading: const Icon(Icons.subscriptions_outlined),
      title: const Text('Subscriptions'),
      subtitle: const Text('Manage renewals or export CSV'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SubscriptionsPage(store: widget.store),
        ),
      ),
    ),
    BloomProfileCard(fallbackName: widget.store.personalisation.name),
    const BloomProfileCard(fallbackName: '', second: true),
    Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ListTile(
            leading: Icon(Icons.file_download_outlined),
            title: Text('Export shortcuts'),
          ),
          ListTile(
            leading: const Icon(Icons.table_view_outlined),
            title: const Text('CSV statement — debit and credit'),
            subtitle: const Text('Choose accounts and dates in Finance Studio'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => FinanceStudioPage(store: widget.store),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('PDF & Excel analytics'),
            subtitle: const Text('Select a period for PDF or Excel'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ReportingPage(store: widget.store, initialMonth: month),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.grid_on_outlined),
            title: const Text('Full ledger Excel'),
            subtitle: const Text(
              'Choose dates and review privacy before saving',
            ),
            onTap: busy ? null : export,
          ),
        ],
      ),
    ),
    AtlasAppearanceShortcut(store: widget.store),
    Card(
      child: ListTile(
        leading: const Icon(Icons.tune),
        title: Text(tr(context, 'Personalisation')),

        trailing: const Icon(Icons.chevron_right),
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PersonalisationPage(
                    initial: widget.store.personalisation,
                    onSave: widget.store.savePersonalisation,
                  ),
                ),
              ),
      ),
    ),
    const LunaShortcut(),
    NexusFold(
      title: 'Privacy, backups & data',
      subtitle: 'Security, sync, exports and recovery',
      icon: Icons.shield_outlined,
      children: legacySettings(),
    ),
    const SizedBox(height: 8),
    Card(
      child: ListTile(
        key: const ValueKey('settings-about'),
        leading: const Icon(Icons.info_outline),
        title: Text(tr(context, 'About')),
        trailing: const Icon(Icons.chevron_right),
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AboutPage(preferences: widget.store.personalisation),
                ),
              ),
      ),
    ),
  ];
  List<Widget> legacySettings() => [
    const SizedBox(height: 16),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.sync),
      title: const Text('Life / Continuum'),
      subtitle: const Text('Encrypted device exchange'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SyncPage(
                  store: widget.store,
                  desktop: false,
                  authorize: () async {
                    if (!widget.store.appLock) return true;
                    return authenticateDevice();
                  },
                ),
              ),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.schedule),
      title: const Text('Background automation'),
      subtitle: const Text('Due reviews and backup reminders'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AutomationPage()),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.shield_outlined),
      title: const Text('Privacy & security checks'),
      subtitle: const Text('Device protection and recovery status'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PrivacyPage(store: widget.store),
              ),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.shield_outlined),
      title: const Text('Recovery & reminders'),
      subtitle: const Text('Complete encrypted backup and daily review'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CompletePage(store: widget.store),
              ),
            ),
    ),
    const Divider(),
    const Text(
      'Your records stay in the app on this device unless you choose to export or back them up.',
    ),
    const SizedBox(height: 12),
    const Divider(),
    const SectionLabel('Privacy', 'Optional device protection'),
    receiptLink(),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(tr(context, 'Device authentication')),
      subtitle: const Text(
        'Fingerprint or Android PIN; locks on launch and after 1 minute away',
      ),
      value: widget.store.appLock,
      onChanged: busy
          ? null
          : (value) => guarded(() async {
              if (!await widget.onSecurity(value)) {
                notice(
                  'Authentication cancelled or unavailable. Configure an Android screen lock first.',
                );
              }
            }),
    ),
    if (widget.store.appLock)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.lock_clock),
        title: const Text('Lock LifeLedger now'),
        onTap: busy ? null : widget.onLockNow,
      ),
    const Divider(),
    const SectionLabel('Files & Google Drive', 'Private backup and recovery'),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.cloud_outlined),
      title: Text(tr(context, 'Google Drive backup centre')),
      subtitle: const Text(
        'Encrypted history, recovery and foreground schedules',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DrivePage(store: widget.store),
              ),
            ),
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.table_chart_outlined),
      title: Text(tr(context, 'Excel report')),
      subtitle: const Text('Dashboard, transactions and summaries'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : export,
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.cloud_upload_outlined),
      title: Text(tr(context, 'Encrypted backup')),
      subtitle: const Text('Save to Google Drive or device storage'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : backup,
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.settings_backup_restore),
      title: Text(tr(context, 'Restore a backup')),
      subtitle: const Text(
        'Replaces financial and organiser records only (not receipt images)',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : restore,
    ),
    const Divider(),
    const SizedBox(height: 8),
    const Text(
      'Receipts are stored locally without a vault. Financial records and receipt images are not app-encrypted; exports can be encrypted. Back up receipt images separately from financial data.',
    ),
  ];
}
