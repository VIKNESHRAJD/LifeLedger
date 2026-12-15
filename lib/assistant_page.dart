import 'package:material_ui/material_ui.dart';

import 'assistant_engine.dart';
import 'ledger_data.dart';

const _ink = Color(0xFF202D3A);
const _paper = Color(0xFFF6F2E9);
const _mint = Color(0xFFC8E8D8);
const _ochre = Color(0xFFF0D48C);
const _lilac = Color(0xFFDCD6F6);

class AssistantPage extends StatefulWidget {
  final LedgerStore store;
  const AssistantPage({super.key, required this.store});
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final input = TextEditingController();
  String question = '', answer = '';
  ExpenseDraft? draft;
  String? account;
  String category = 'Other';
  bool busy = false;
  AssistantReport get report =>
      AssistantReport(widget.store.snapshot, DateTime.now());

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void ask(String text) {
    if (busy || text.trim().isEmpty) {
      return;
    }
    final value = text.trim();
    final parsed = parseExpenseCommand(value, DateTime.now());
    setState(() {
      question = value;
      draft = parsed;
      account = null;
      category = parsed?.category ?? 'Other';
      answer = parsed == null ? report.answer(value) : 'Review this draft. Choose the account and category, then confirm. Nothing has been saved.';
      input.clear();
    });
  }

  Future<void> saveDraft() async {
    final item = draft;
    final chosen = account;
    if (busy || item == null || chosen == null) {
      return;
    }
    setState(() => busy = true);
    try {
      final duplicate = possibleExpenseDuplicate(item, widget.store.entries);
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            duplicate ? 'Possible duplicate expense' : 'Confirm expense',
          ),
          content: Text(
            '${item.title}\n${assistantMoney(item.paise)} • ${item.date}\n${widget.store.accounts.firstWhere((a) => a.id == chosen).name} • $category\n\n${duplicate ? 'An expense with this date and amount already exists. Save another only if it is a separate payment.' : 'Save this expense to your local ledger?'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(duplicate ? 'Save separate expense' : 'Save expense'),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true) {
        return;
      }
      final entry = item.entry(chosen, category);
      // Clear the draft before writing so a failed reload cannot enable an accidental retry.
      setState(() {
        draft = null;
        account = null;
      });
      await widget.store.save(entry);
      if (mounted) {
        setState(
          () => answer =
              'Saved ${assistantMoney(entry.paise)} expense on ${entry.date}. Check Ledger for the new entry.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          draft = null;
          account = null;
          answer = 'Could not verify the save. Check Ledger before entering this expense again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Widget tile(String title, String value, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: _ink, fontSize: 12)),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(
              color: _ink,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = report;
    final item = draft;
    return Scaffold(
      appBar: AppBar(title: const Text('Life / Assistant')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'A clearer day.',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
            ),
            const Text('Private intelligence • runs on this device'),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DAILY BRIEFING / ${r.today}',
                    style: const TextStyle(
                      color: _mint,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    r.answer('daily briefing'),
                    style: const TextStyle(
                      color: _paper,
                      fontSize: 16,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                tile('Due / overdue', '${r.due.length}', _lilac),
                const SizedBox(width: 10),
                tile(
                  'Net cash flow this month',
                  assistantMoney(r.totals.net),
                  _mint,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (r.currentBudgets.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _ochre,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${r.currentBudgets.where((b) => r.budgetUsed(b) > b.limit).length} budgets over their recorded limits',
                  style: const TextStyle(color: _ink),
                ),
              ),
            const SizedBox(height: 22),
            const Text(
              'Ask your ledger',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final q in [
                  'Expenses this month',
                  'Top categories',
                  'Account balances',
                  'Budget status',
                  'Upcoming bills',
                  'Upcoming tasks',
                  'Unusual spending',
                  'What is due',
                ])
                  ActionChip(
                    label: Text(q),
                    onPressed: busy ? null : () => ask(q),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: input,
              enabled: !busy,
              maxLength: 240,
              textInputAction: TextInputAction.send,
              onSubmitted: ask,
              decoration: InputDecoration(
                labelText: 'Question or expense',
                hintText: 'Spent 250 on lunch yesterday',
                suffixIcon: IconButton(
                  tooltip: 'Ask',
                  onPressed: busy ? null : () => ask(input.text),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
            ),
            if (question.isNotEmpty) ...[
              const Divider(),
              Text(
                question,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SelectableText(answer),
            ],
            if (item != null) ...[
              const SizedBox(height: 16),
              Text(
                assistantMoney(item.paise),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text('${item.title} • ${item.date}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('account-$question'),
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
                key: ValueKey('category-$question'),
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: {...categories, ...widget.store.custom}
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: busy
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => category = v);
                        }
                      },
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy || account == null ? null : saveDraft,
                child: Text(busy ? 'Working…' : 'Review and save'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        input.text = question;
                        draft = null;
                        account = null;
                        answer = 'Edit the command and submit again.';
                      }),
                child: const Text('Edit command'),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Answers use recorded data, not bank connections. This is a rule-based assistant, not a language model. Questions and answers are not saved by the assistant. Review every suggested entry.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
