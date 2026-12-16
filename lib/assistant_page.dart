import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import 'assistant_context.dart';
import 'assistant_engine.dart';
import 'assistant_memory.dart';
import 'ledger_data.dart';
import 'report_page.dart';

class AssistantPage extends StatefulWidget {
  final LedgerStore store;
  const AssistantPage({super.key, required this.store});
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final turns = <AssistantTurn>[];
  AssistantMemory? memory;
  bool remember = false, busy = true;
  ExpenseDraft? draft;
  String? account;
  String category = 'Other';
  String status = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final storage = await AssistantMemory.open();
      final enabled = await storage.enabled();
      final saved = enabled ? await storage.read() : <AssistantTurn>[];
      if (!mounted) return;
      setState(() {
        memory = storage;
        remember = enabled;
        turns.addAll(saved);
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Saved history could not be read. You can still use this session; existing history has not been erased.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  void append(AssistantTurn turn) {
    turns.add(turn);
    if (turns.length > assistantHistoryLimit) turns.removeAt(0);
  }

  Future<void> persist() async {
    if (remember && memory != null) {
      try {
        await memory!.write(List.of(turns));
      } catch (_) {
        if (mounted) {
          setState(
            () => status = 'History could not be saved. Your current conversation is still visible.',
          );
        }
      }
    }
  }

  Future<void> ask(String raw) async {
    final q = raw.trim();
    if (busy || q.isEmpty || q.length > assistantPromptLimit) return;
    final item = parseExpenseCommand(q, DateTime.now());
    final previous = turns.isEmpty ? '' : turns.last.command;
    setState(() {
      busy = true;
      draft = null;
      account = null;
      status = '';
      input.clear();
    });
    try {
      final result = item == null
          ? await compute(
              answerAssistant,
              AssistantRequest(
                widget.store.snapshot,
                DateTime.now(),
                q,
                previous,
              ),
            )
          : AssistantTurn(
              q,
              'Expense draft ready. Choose an account and category and review before saving. Nothing has been written.',
              '',
            );
      if (!mounted) return;
      setState(() {
        append(result);
        draft = item;
        category = item?.category ?? 'Other';
      });
      await persist();
      bottom();
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Could not process this question. No financial records were changed.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changeMemory() async {
    if (busy) return;
    final storage = memory;
    if (storage == null) {
      setState(
        () => status =
            'History storage unavailable. Restart the assistant to retry.',
      );
      return;
    }
    final enable = !remember;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          enable ? 'Remember conversations?' : 'Turn off saved history?',
        ),
        content: Text(
          enable
              ? 'Questions and financial answers from this session and future sessions will be kept in app-private local storage (up to 30 turns). This history is not separately encrypted or included in LifeLedger recovery archives.'
              : 'Delete saved conversations and clear the current chat. This does not change financial records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(enable ? 'Enable' : 'Delete and disable'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => busy = true);
    try {
      if (enable) {
        await storage.write(List.of(turns));
      } else {
        await storage.disable();
      }
      if (mounted) {
        setState(() {
          remember = enable;
          if (!enable) {
            turns.clear();
            draft = null;
            account = null;
          }
          status = '';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Could not change history settings. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clear() async {
    if (busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear conversation?'),
        content: const Text(
          'This removes the conversation and its saved context, not your ledger entries.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => busy = true);
    try {
      if (remember && memory != null) await memory!.write([]);
      if (mounted) {
        setState(() {
          turns.clear();
          draft = null;
          account = null;
          status = '';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => status = 'Could not clear saved history. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveDraft() async {
    final item = draft, chosen = account;
    if (busy || item == null || chosen == null) return;
    setState(() => busy = true);
    try {
      widget.store.requireAccount(chosen);
      final duplicate = possibleExpenseDuplicate(item, widget.store.entries);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            duplicate ? 'Possible duplicate expense' : 'Confirm expense',
          ),
          content: Text(
            '${item.title}\n${assistantMoney(item.paise)} · ${item.date}\n${widget.store.accounts.firstWhere((a) => a.id == chosen).name} · $category\n\n${duplicate ? 'An expense with this date and amount already exists. Only save if this is a separate payment.' : 'Save this expense to your local ledger?'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(duplicate ? 'Save separate expense' : 'Save expense'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
      final entry = item.entry(chosen, category);
      setState(() {
        draft = null;
        account = null;
      });
      await widget.store.save(entry);
      if (mounted) {
        setState(
          () => append(
            AssistantTurn(
              'Confirmed expense',
              'Saved ${assistantMoney(entry.paise)} on ${entry.date}. View the entry in Ledger.',
              '',
            ),
          ),
        );
        await persist();
        bottom();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          draft = null;
          account = null;
          status = 'Could not verify the save. Check Ledger before entering this expense again.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget header(ColorScheme s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: s.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: s.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: s.primary),
                const SizedBox(width: 8),
                Text(
                  'LIFE / SIGNAL',
                  style: TextStyle(
                    color: s.primary,
                    letterSpacing: 1.6,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Make sense of your day.',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Private, rule-based analysis of your recorded finances and plans. No external AI service.',
              style: TextStyle(color: s.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ReportingPage(
                          store: widget.store,
                          initialMonth: DateTime.now(),
                        ),
                      ),
                    ),
              icon: const Icon(Icons.bar_chart),
              label: const Text('Open Reporting Studio'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 7,
        runSpacing: 6,
        children: [
          for (final q in [
            'Daily briefing',
            'Expenses this month',
            'Compare spending',
            'Top categories',
            'Budget status',
            'Priorities',
            'Upcoming bills',
            'Upcoming tasks',
            'Savings goals',
            'Account balances',
            'Unusual spending',
          ])
            ActionChip(label: Text(q), onPressed: busy ? null : () => ask(q)),
        ],
      ),
      const SizedBox(height: 16),
    ],
  );
  Widget message(AssistantTurn t, ColorScheme s) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: s.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              t.question,
              style: TextStyle(
                color: s.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: s.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: s.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SIGNAL · RECORDED DATA',
                style: TextStyle(
                  color: s.primary,
                  fontSize: 11,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(t.answer),
            ],
          ),
        ),
      ],
    ),
  );
  Widget editor(ExpenseDraft item, ColorScheme s) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: s.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('REVIEW EXPENSE · NOT SAVED'),
        const SizedBox(height: 8),
        Text(
          assistantMoney(item.paise),
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
        ),
        Text('${item.title} · ${item.date}'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: account,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Choose account'),
          items: widget.store.accounts
              .map(
                (a) => DropdownMenuItem(
                  value: a.id,
                  child: Text(a.name, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: busy ? null : (v) => setState(() => account = v),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: category,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Category'),
          items: {
            ...categories,
            ...widget.store.custom,
          }.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: busy
              ? null
              : (v) {
                  if (v != null) setState(() => category = v);
                },
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy || account == null ? null : saveDraft,
          child: const Text('Review and save'),
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  draft = null;
                  account = null;
                  status = 'Draft discarded. No expense was saved.';
                }),
          child: const Text('Discard draft'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final item = draft;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Life / Signal'),
        actions: [
          IconButton(
            tooltip: remember
                ? 'Turn off saved chat history'
                : 'Enable saved chat history',
            onPressed: busy ? null : changeMemory,
            icon: Icon(remember ? Icons.history : Icons.history_toggle_off),
          ),
          IconButton(
            tooltip: 'Clear conversation',
            onPressed: busy ? null : clear,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                remember
                    ? 'Saved history on · local, not separately encrypted'
                    : 'Session only · saved history off',
                style: TextStyle(color: s.onSurfaceVariant, fontSize: 12),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                itemCount: 1 + turns.length + (item == null ? 0 : 1),
                itemBuilder: (context, i) {
                  if (i == 0) return header(s);
                  if (i <= turns.length) return message(turns[i - 1], s);
                  return editor(item!, s);
                },
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            if (status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Text(
                  status,
                  style: TextStyle(color: s.onSurfaceVariant),
                ),
              ),
            if (item != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Sending another question discards the unsaved draft.',
                  style: TextStyle(color: s.onSurfaceVariant, fontSize: 12),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: TextField(
                controller: input,
                enabled: !busy,
                maxLength: assistantPromptLimit,
                textInputAction: TextInputAction.send,
                onSubmitted: ask,
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Ask LifeLedger',
                  hintText: 'Spent 250 on lunch yesterday',
                  suffixIcon: IconButton(
                    tooltip: 'Send',
                    onPressed: busy ? null : () => ask(input.text),
                    icon: const Icon(Icons.send),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
