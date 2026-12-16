import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'ledger_export.dart';
import 'report_engine.dart';
import 'report_export.dart';
import 'nocturne_theme.dart';

const _mint = Color(0xFFC8E8D8),
    _coral = Color(0xFFF8D5C7),
    _ochre = Color(0xFFF0D48C);

final _currency = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);
String _money(int p) => _currency.format(p / 100);

class ReportingPage extends StatefulWidget {
  final LedgerStore store;
  final DateTime initialMonth;
  const ReportingPage({
    super.key,
    required this.store,
    required this.initialMonth,
  });
  @override
  State<ReportingPage> createState() => _ReportingPageState();
}

class _ReportingPageState extends State<ReportingPage> {
  late ReportPeriod period;
  late AnalyticsReport report;
  late int rememberedMonth;
  late List<Entry> _source;
  int selected = 0;
  bool exporting = false;
  @override
  void initState() {
    super.initState();
    rememberedMonth = widget.initialMonth.month;
    period = ReportPeriod(widget.initialMonth.year, rememberedMonth);
    _source = widget.store.entries;
    report = AnalyticsReport.build(_source, period);
    widget.store.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted && !identical(_source, widget.store.entries)) {
      setState(() {
        _source = widget.store.entries;
        report = AnalyticsReport.build(_source, period);
      });
    }
  }

  void _select(ReportPeriod p) {
    if (p.year < 1900 || p.year > 2100) {
      return;
    }
    setState(() {
      period = p;
      if (p.month != null) {
        rememberedMonth = p.month!;
      }
      report = AnalyticsReport.build(widget.store.entries, p);
      selected = 0;
    });
  }

  Future<void> _export(bool pdf) async {
    if (exporting) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(pdf ? 'Export PDF summary?' : 'Export analytics workbook?'),
        content: const Text(
          'Reports are not encrypted. Choose a private destination for your financial information.',
        ),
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
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final snapshot = report;
    setState(() => exporting = true);
    try {
      if (!pdf && snapshot.rows.length > 20000) {
        throw const FormatException(
          'Choose a smaller period (up to 20,000 entries).',
        );
      }
      final bytes = pdf
          ? await buildAnalyticsPdf(snapshot)
          : await compute(buildAnalyticsWorkbook, snapshot);
      if (!mounted) {
        return;
      }
      final ok = await saveDocument(
        'LifeLedger-analytics-${snapshot.period.label}.${pdf ? 'pdf' : 'xlsx'}',
        pdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        bytes,
      );
      if (ok && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Report saved.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? e.message
                  : 'Could not create or save the report.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => exporting = false);
      }
    }
  }

  void _drill(String category) {
    final rows = report.expenseRows[category] ?? const <Entry>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    '${rows.length} expenses · ${_money(report.categories[category] ?? 0)}',
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final e = rows[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(e.date),
                    trailing: Text(_money(e.paise)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
  Widget _metric(String name, int value, String role) {
    final fg = Nocturne.foreground(context, role);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Nocturne.background(context, role),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: TextStyle(color: fg, fontSize: 12)),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _money(value),
              style: TextStyle(
                color: fg,
                fontSize: 23,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = report, b = r.buckets[selected];
    final categories = r.categories.entries.toList();
    final dateTitle = period.month == null
        ? '${period.year}'
        : DateFormat('MMMM yyyy').format(period.start);
    final peak = r.buckets.fold<int>(0, (p, b) => math.max(p, b.expense));
    return Scaffold(
      appBar: AppBar(title: const Text('Life / Studio')),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              sliver: SliverList.list(
                children: [
                  const Text(
                    'THE FINANCIAL EDITION',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'See the whole picture.',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Explore recorded income and spending. Internal transfers are excluded.',
                  ),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Month')),
                      ButtonSegment(value: true, label: Text('Year')),
                    ],
                    selected: {period.month == null},
                    onSelectionChanged: exporting
                        ? null
                        : (v) => _select(
                            ReportPeriod(
                              period.year,
                              v.first ? null : rememberedMonth,
                            ),
                          ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous period',
                        onPressed:
                            exporting ||
                                period.year == 1900 && period.month == null ||
                                period.year == 1900 && period.month == 1
                            ? null
                            : () => _select(period.shift(-1)),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          dateTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next period',
                        onPressed:
                            exporting ||
                                period.year == 2100 && period.month == null ||
                                period.year == 2100 && period.month == 12
                            ? null
                            : () => _select(period.shift(1)),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Nocturne.hero(context),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NET CASH FLOW',
                          style: TextStyle(
                            color: _mint,
                            fontSize: 12,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _money(r.net),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${r.rows.length} recorded entries · ${r.activeDays} active days',
                          style: const TextStyle(color: _mint),
                        ),
                        const SizedBox(height: 14),
                        if (r.income + r.expense > 0)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: SizedBox(
                              height: 9,
                              child: Row(
                                children: [
                                  if (r.income > 0)
                                    Expanded(
                                      flex: math.max(
                                        1,
                                        (r.income /
                                                (r.income + r.expense) *
                                                1000)
                                            .round(),
                                      ),
                                      child: Container(color: _mint),
                                    ),
                                  if (r.expense > 0)
                                    Expanded(
                                      flex: math.max(
                                        1,
                                        (r.expense /
                                                (r.income + r.expense) *
                                                1000)
                                            .round(),
                                      ),
                                      child: Container(color: _coral),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _metric('Income', r.income, 'income')),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _metric('Expenses', r.expense, 'expense'),
                      ),
                    ],
                  ),
                  _title(
                    'Cash flow rhythm',
                    'Tap a bar or use the arrows to inspect a day or month.',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: Nocturne.foreground(context, 'income'),
                      ),
                      const Text('Income'),
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: Nocturne.foreground(context, 'expense'),
                      ),
                      const Text('Expenses'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  RepaintBoundary(
                    child: LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        onTapUp: (event) {
                          setState(
                            () => selected =
                                (event.localPosition.dx /
                                        box.maxWidth *
                                        r.buckets.length)
                                    .floor()
                                    .clamp(0, r.buckets.length - 1)
                                    .toInt(),
                          );
                        },
                        child: Semantics(
                          label: 'Income and expense chart. Selected ${b.key}',
                          child: SizedBox(
                            height: 145,
                            width: box.maxWidth,
                            child: CustomPaint(
                              painter: _FlowPainter(
                                r.buckets,
                                selected,
                                Theme.of(context).dividerColor,
                                Nocturne.foreground(context, 'income'),
                                Nocturne.foreground(context, 'expense'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous chart interval',
                        onPressed: selected == 0
                            ? null
                            : () => setState(() => selected--),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          b.key,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next chart interval',
                        onPressed: selected == r.buckets.length - 1
                            ? null
                            : () => setState(() => selected++),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  Text(
                    'In ${_money(b.income)} · Out ${_money(b.expense)} · ${b.count} entries',
                  ),
                  _title(
                    'Spending intensity',
                    'More saturated cells represent higher recorded expense. Tap to inspect.',
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(r.buckets.length, (i) {
                      final value = r.buckets[i].expense;
                      final intensity = peak == 0 ? 0.0 : value / peak;
                      final color = Color.lerp(
                        Nocturne.background(context, 'focus'),
                        Nocturne.foreground(context, 'expense'),
                        intensity,
                      )!;
                      return Semantics(
                        button: true,
                        selected: selected == i,
                        label: '${r.buckets[i].key}: ${_money(value)}',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: () => setState(() => selected = i),
                          child: Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(7),
                              border: selected == i
                                  ? Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: Nocturne.legibleText(color),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  Text('${b.key} · ${_money(b.expense)} spent'),
                  _title(
                    'Where it went',
                    'Select a category to review the actual expenses behind it.',
                  ),
                  if (categories.isEmpty)
                    const Text('No recorded expenses for this period.'),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final e = categories[index];
                  final fraction = r.expense == 0 ? 0.0 : e.value / r.expense;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _drill(e.key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 4,
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    e.key,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(_money(e.value)),
                                const SizedBox(width: 6),
                                const Icon(Icons.chevron_right, size: 18),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: fraction,
                              minHeight: 8,
                              color: Nocturne.foreground(context, 'income'),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${(fraction * 100).toStringAsFixed(1)}% of recorded expenses',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }, childCount: categories.length),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverList.list(
                children: [
                  _title(
                    'Take it with you',
                    'Offline exports for the selected calendar period. Reports are unencrypted.',
                  ),
                  if (exporting) const LinearProgressIndicator(),
                  FilledButton.icon(
                    onPressed: exporting ? null : () => _export(false),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Export Excel analytics'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: exporting ? null : () => _export(true),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export PDF summary'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Reports describe recorded entries, including dated entries within the selected period. A zero means no recorded amount, not proof of no activity. The existing full ledger export remains available.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  final List<ReportBucket> data;
  final int selected;
  final Color divider;
  final Color incomeColor, expenseColor;
  _FlowPainter(
    this.data,
    this.selected,
    this.divider,
    this.incomeColor,
    this.expenseColor,
  );
  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }
    final peak = data.fold<int>(
      1,
      (p, b) => math.max(p, math.max(b.income, b.expense)),
    );
    final step = size.width / data.length;
    final h = size.height - 5;
    final paint = Paint();
    for (var i = 0; i < 4; i++) {
      final y = h * i / 3;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint..color = divider,
      );
    }
    for (var i = 0; i < data.length; i++) {
      final b = data[i];
      final x = i * step;
      if (i == selected) {
        canvas.drawRect(
          Rect.fromLTWH(x, 0, step, h),
          paint..color = _ochre.withValues(alpha: .24),
        );
      }
      final width = step * .32;
      final a = b.income / peak * h;
      final z = b.expense / peak * h;
      canvas.drawRect(
        Rect.fromLTWH(x + step * .10, h - a, width, a),
        paint..color = incomeColor,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + step * .50, h - z, width, z),
        paint..color = expenseColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FlowPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.selected != selected ||
      oldDelegate.divider != divider ||
      oldDelegate.incomeColor != incomeColor ||
      oldDelegate.expenseColor != expenseColor;
}
