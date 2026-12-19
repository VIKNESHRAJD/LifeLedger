import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'finance_studio_model.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';

const _pdf = MethodChannel('lifeledger/meridian_pdf');

List<String> meridianStatementLines(
  List<Entry> rows,
  Map<String, String> names,
) {
  final totals = Totals.of(rows);
  String money(int n) => 'INR ${studioDecimal(n)}';
  return [
    'SUMMARY',
    'Transactions: ${rows.length}',
    'Income: ${money(totals.income)}',
    'Expenses: ${money(totals.expense)}',
    'Net cash flow: ${money(totals.net)}',
    'Transfers excluded; not a bank-issued statement.',
    'CATEGORY BREAKDOWN',
    for (final item in categoryTotals(rows).entries)
      '${item.key}: ${money(item.value)}',
    'TRANSACTIONS',
    for (final item in rows)
      '${item.date} | ${item.income ? "Income" : "Expense"} | ${money(item.paise)}\n${item.title} | ${item.category} | ${names[item.accountId] ?? "Unassigned"}',
  ];
}

class MeridianExportButtons extends StatefulWidget {
  final List<Entry> rows;
  final StudioRange range;
  final Map<String, String> names;
  final String account, search;
  final bool disabled;
  const MeridianExportButtons({
    super.key,
    required this.rows,
    required this.range,
    required this.names,
    required this.account,
    required this.search,
    required this.disabled,
  });
  @override
  State<MeridianExportButtons> createState() => _MeridianExportButtonsState();
}

class _MeridianExportButtonsState extends State<MeridianExportButtons> {
  bool busy = false;
  Future<void> export(bool asPdf) async {
    if (busy || widget.disabled || widget.rows.isEmpty) {
      return;
    }
    final rows = List<Entry>.of(widget.rows);
    final range = widget.range;
    final names = Map<String, String>.of(widget.names);
    final account = widget.account, search = widget.search;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          asPdf ? 'Export PDF statement?' : 'Export Excel statement?',
        ),
        content: const Text(
          'Exports visible filtered transactions in an unencrypted file. Choose a trusted destination.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || widget.disabled || busy) {
      return;
    }
    setState(() => busy = true);
    try {
      final period = '${dateKey(range.start)} to ${dateKey(range.end)}';
      final scope =
          '$period | $account${search.trim().isEmpty ? "" : " | Filter: $search"}';
      final Uint8List bytes;
      if (asPdf) {
        bytes =
            await _pdf.invokeMethod<Uint8List>('build', {
              'period': scope,
              'lines': meridianStatementLines(rows, names),
            }) ??
            (throw StateError('PDF unavailable'));
      } else {
        bytes = buildWorkbook([
          for (final e in rows)
            Entry(
              id: e.id,
              title: e.title,
              category: e.category,
              date: e.date,
              paise: e.paise,
              income: e.income,
              accountId: names[e.accountId] ?? 'Unassigned',
            ),
        ], period: scope);
      }
      final ok = await saveDocument(
        'LifeLedger-Meridian-${dateKey(range.start)}-${dateKey(range.end)}.${asPdf ? "pdf" : "xlsx"}',
        asPdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        bytes,
      );
      if (mounted && ok) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Statement saved.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not export this statement. PDF requires Android.',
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

  @override
  Widget build(BuildContext context) {
    final disabled = busy || widget.disabled || widget.rows.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          OutlinedButton.icon(
            onPressed: disabled ? null : () => export(true),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('PDF'),
          ),
          OutlinedButton.icon(
            onPressed: disabled ? null : () => export(false),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Excel'),
          ),
        ],
      ),
    );
  }
}
