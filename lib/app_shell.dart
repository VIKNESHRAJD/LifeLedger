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
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final dockWidth = math.min(640.0, MediaQuery.sizeOf(context).width - 24);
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
        extendBody: false,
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
            bottom: false,
            child: Column(
              children: [
                if (busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: HarmonyContent(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final gutter = HarmonyLayout.gutter(
                          constraints.maxWidth,
                        );
                        return tab == 1
                            ? ledgerScroll(titles[tab], gutter)
                            : ListView(
                                key: PageStorageKey(tab),
                                padding: EdgeInsets.fromLTRB(
                                  gutter,
                                  12,
                                  gutter,
                                  tab == 0 ? 88 : 24,
                                ),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                children: [
                                  if (tab != 0) ...[
                                    OpenHeading(titles[tab]),
                                    const SizedBox(height: HarmonyLayout.gap),
                                  ],
                                  if (tab == 0) ...home(),
                                  if (tab == 2)
                                    NexusLibraryHub(store: widget.store),
                                  if (tab == 3) ...plan(),
                                  if (tab == 4) ...settings(),
                                ],
                              );
                      },
                    ),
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
            height: HarmonyLayout.dockHeight(scale),
            animationDuration: PrismAppearance.duration(context, 180),
            labelBehavior: dockWidth / scale < 220
                ? NavigationDestinationLabelBehavior.alwaysHide
                : compactNavigation(dockWidth, scale)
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

  Widget receiptLink() => HarmonyMenuRow(
    key: const ValueKey('settings-receipts'),
    icon: Icons.receipt_long_outlined,
    role: 'receipt',
    title: tr(context, 'Receipts / Scan & history'),
    subtitle: 'Camera, gallery and local receipt collection',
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
    const SizedBox(height: HarmonyLayout.gap),
    HarmonySection(
      title: tr(context, 'Money & tools'),
      rows: [
        voiceLink('Dictate and review a ledger entry'),
        HarmonyMenuRow(
          title: 'Monthly money & tools',
          subtitle: 'Overview, assistant and receipt tools',
          icon: Icons.account_balance_wallet_outlined,
          role: 'income',
          onTap: busy ? null : openMonthlyTools,
        ),
      ],
    ),
    if (rows.isEmpty) ...[
      const SizedBox(height: HarmonyLayout.gap),
      EmptyLedger(onAdd: () => edit()),
    ],
  ];

  void openMonthlyTools() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => Scaffold(
            appBar: AppBar(title: const Text('Money & tools')),
            body: SafeArea(
              child: HarmonyContent(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    MonthStrip(
                      month: month,
                      onChange: (delta) {
                        setState(
                          () =>
                              month = DateTime(month.year, month.month + delta),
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
    );
  }

  Widget voiceLink(String subtitle, {Key? key}) => HarmonyMenuRow(
    key: key,
    icon: Icons.mic_outlined,
    title: tr(context, 'Voice Intelligence'),
    subtitle: subtitle,
    role: 'expense',
    onTap: busy ? null : openVoice,
  );

  List<Widget> plan() => [
    NexusPlanHub(store: widget.store),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Travel & services'),
      rows: [
        HarmonyMenuRow(
          title: tr(context, 'Transport'),
          subtitle: 'Bus, train, vehicles, fuel and service',
          icon: Icons.directions_bus_outlined,
          role: 'receipt',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PlansPage(store: widget.store, travel: true),
                  ),
                ),
        ),
        HarmonyMenuRow(
          title: tr(context, 'Subscriptions'),
          subtitle: 'Renewals and recurring services',
          icon: Icons.subscriptions_outlined,
          role: 'plan',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubscriptionsPage(store: widget.store),
                  ),
                ),
        ),
        HarmonyMenuRow(
          title: tr(context, 'Life / Organiser'),
          subtitle:
              '${widget.store.organiser.where((i) => i.dueBy(dateKey(DateTime.now()))).length} due or overdue · Tasks, bills & notes',
          icon: Icons.calendar_today_outlined,
          role: 'plan',
          onTap: busy ? null : openOrganiser,
        ),
      ],
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    NexusFold(
      title: 'Budgets & financial plans',
      subtitle: 'Financial goals, accounts and recurring items',
      icon: Icons.savings_outlined,
      children: [
        MonthStrip(
          month: month,
          onChange: (delta) =>
              setState(() => month = DateTime(month.year, month.month + delta)),
        ),
        FinancePage(
          store: widget.store,
          month: month,
          guarded: guarded,
          busy: busy,
        ),
      ],
    ),
  ];

  void openMoneyTools() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NexusDetailPage(
          title: tr(context, 'Money & tools'),
          children: [
            HarmonySection(
              rows: [
                privateAccountsLink(),
                HarmonyMenuRow(
                  title: 'Finance studio',
                  subtitle: 'Accounts, statements and categories',
                  icon: Icons.receipt_long_outlined,
                  role: 'receipt',
                  onTap: busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FinanceStudioPage(store: widget.store),
                          ),
                        ),
                ),
                HarmonyMenuRow(
                  title: tr(context, 'Reports'),
                  subtitle: 'Monthly analytics and reports',
                  icon: Icons.bar_chart_rounded,
                  role: 'income',
                  onTap: busy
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
                receiptLink(),
              ],
            ),
          ],
        ),
      ),
    );
  }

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

  Widget ledgerScroll(String title, double gutter) {
    final filtered = filterLedgerEntries(rows, filter: filter, query: query);
    return ListView.builder(
      key: const PageStorageKey<int>(1),
      padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 88),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: filtered.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OpenHeading(title),
              const SizedBox(height: HarmonyLayout.gap),
              MonthStrip(
                month: month,
                onChange: (delta) => setState(
                  () => month = DateTime(month.year, month.month + delta),
                ),
              ),
              const SizedBox(height: 12),
              SummaryPanel(totals: Totals.of(rows)),
              const SizedBox(height: HarmonyLayout.gap),
              HarmonySection(
                rows: [
                  voiceLink('Dictate and review a ledger entry'),
                  HarmonyMenuRow(
                    title: tr(context, 'Accounts & reports'),
                    subtitle: 'Finance studio, reports and receipts',
                    icon: Icons.account_balance_outlined,
                    role: 'income',
                    onTap: busy ? null : openMoneyTools,
                  ),
                ],
              ),
              const SizedBox(height: HarmonyLayout.sectionGap),
              Semantics(
                header: true,
                child: Text(
                  tr(context, 'Transactions'),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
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

  Widget privateAccountsLink({Key? key}) => HarmonyMenuRow(
    key: key,
    title: tr(context, 'Private accounts'),
    subtitle: 'Authenticate to export or restore encrypted records',
    icon: Icons.account_balance_outlined,
    role: 'income',
    onTap: busy
        ? null
        : () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AccountBook())),
  );

  void openExportShortcuts() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NexusDetailPage(
          title: tr(context, 'Exports & reports'),
          children: [
            HarmonySection(
              rows: [
                HarmonyMenuRow(
                  title: 'CSV statement — debit and credit',
                  subtitle: 'Choose accounts and dates in Finance Studio',
                  icon: Icons.table_view_outlined,
                  role: 'receipt',
                  onTap: busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FinanceStudioPage(store: widget.store),
                          ),
                        ),
                ),
                HarmonyMenuRow(
                  title: 'PDF & Excel analytics',
                  subtitle: 'Select a period for PDF or Excel',
                  icon: Icons.bar_chart_rounded,
                  role: 'income',
                  onTap: busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportingPage(
                              store: widget.store,
                              initialMonth: month,
                            ),
                          ),
                        ),
                ),
                HarmonyMenuRow(
                  title: 'Full ledger Excel',
                  subtitle: 'Choose dates and review privacy before saving',
                  icon: Icons.grid_on_outlined,
                  role: 'receipt',
                  onTap: busy ? null : export,
                ),
              ],
              footer: 'CSV, PDF and Excel exports may contain private financial data. Choose a trusted destination.',
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> settings() => [
    HarmonySection(
      title: tr(context, 'Profiles'),
      rows: [
        BloomProfileCard(
          key: const ValueKey('settings-primary-profile'),
          fallbackName: widget.store.personalisation.name,
        ),
        const BloomProfileCard(
          key: ValueKey('settings-secondary-profile'),
          fallbackName: '',
          second: true,
        ),
      ],
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Preferences'),
      rows: [
        HarmonyMenuRow(
          key: const ValueKey('settings-appearance'),
          icon: Icons.palette_outlined,
          title: tr(context, 'Appearance'),
          subtitle: 'Light and dark modes, colours and glass',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AtlasAppearancePage(store: widget.store),
                  ),
                ),
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-personalisation'),
          icon: Icons.tune,
          title: tr(context, 'Personalisation'),
          subtitle: 'Display name, language and preferences',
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
        voiceLink(
          'Offline English and Tamil dictation',
          key: const ValueKey('settings-voice'),
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-selene'),
          icon: Icons.nightlight_round,
          role: 'expense',
          title: 'Selene',
          subtitle: 'Optional cycle and wellness tracker',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const LunaPage()),
                ),
        ),
      ],
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Money & services'),
      rows: [
        privateAccountsLink(key: const ValueKey('settings-accounts')),
        HarmonyMenuRow(
          key: const ValueKey('settings-subscriptions'),
          icon: Icons.subscriptions_outlined,
          title: tr(context, 'Subscriptions'),
          subtitle: 'Manage renewals or export CSV',
          role: 'plan',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubscriptionsPage(store: widget.store),
                  ),
                ),
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-exports'),
          icon: Icons.file_download_outlined,
          title: tr(context, 'Exports & reports'),
          subtitle: 'CSV, PDF and Excel',
          role: 'receipt',
          onTap: busy ? null : openExportShortcuts,
        ),
        receiptLink(),
      ],
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Privacy & security'),
      rows: [
        SwitchListTile(
          key: const ValueKey('settings-device-lock'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          secondary: const HarmonyIcon(icon: Icons.fingerprint),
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
          HarmonyMenuRow(
            key: const ValueKey('settings-lock-now'),
            icon: Icons.lock_clock,
            title: tr(context, 'Lock LifeLedger now'),
            onTap: busy ? null : widget.onLockNow,
          ),
        HarmonyMenuRow(
          key: const ValueKey('settings-privacy'),
          icon: Icons.shield_outlined,
          title: tr(context, 'Privacy & security checks'),
          subtitle: 'Device protection and recovery status',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PrivacyPage(store: widget.store),
                  ),
                ),
        ),
      ],
      footer: 'Financial records and receipt images are not app-encrypted at rest. Device authentication is not database encryption.',
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Backup & recovery'),
      rows: [
        HarmonyMenuRow(
          key: const ValueKey('settings-complete'),
          icon: Icons.shield_outlined,
          title: tr(context, 'Recovery & reminders'),
          subtitle: 'Complete encrypted backup and daily review',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompletePage(store: widget.store),
                  ),
                ),
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-drive'),
          icon: Icons.cloud_outlined,
          title: tr(context, 'Google Drive backup centre'),
          subtitle: 'Encrypted history, recovery and foreground schedules',
          role: 'receipt',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DrivePage(store: widget.store),
                  ),
                ),
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-backup'),
          icon: Icons.cloud_upload_outlined,
          title: tr(context, 'Encrypted backup'),
          subtitle: 'Save to Google Drive or device storage',
          role: 'receipt',
          onTap: busy ? null : backup,
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-restore'),
          icon: Icons.settings_backup_restore,
          title: tr(context, 'Restore a backup'),
          subtitle: 'Replaces financial and organiser records only (not receipt images)',
          role: 'plan',
          onTap: busy ? null : restore,
        ),
        HarmonyMenuRow(
          key: const ValueKey('settings-continuum'),
          icon: Icons.sync,
          title: 'Life / Continuum',
          subtitle: 'Encrypted device exchange',
          role: 'receipt',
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
        HarmonyMenuRow(
          key: const ValueKey('settings-automation'),
          icon: Icons.schedule,
          title: tr(context, 'Background automation'),
          subtitle: 'Due reviews and backup reminders',
          role: 'plan',
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AutomationPage(),
                  ),
                ),
        ),
      ],
      footer: 'Records stay on this device unless you export or back them up. Legacy financial backups do not include receipt images.',
    ),
    const SizedBox(height: HarmonyLayout.sectionGap),
    HarmonySection(
      title: tr(context, 'Information'),
      rows: [
        HarmonyMenuRow(
          key: const ValueKey('settings-about'),
          icon: Icons.info_outline,
          title: tr(context, 'About'),
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        AboutPage(preferences: widget.store.personalisation),
                  ),
                ),
        ),
      ],
    ),
  ];
}
