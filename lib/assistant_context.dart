import 'assistant_engine.dart';
import 'ledger_data.dart';

const assistantPromptLimit = 240;
const assistantHistoryLimit = 30;

class AssistantTurn {
  final String question, answer, command;
  const AssistantTurn(this.question, this.answer, this.command);
  Map<String, String> toJson() => {'q': question, 'a': answer, 'c': command};
  static AssistantTurn fromJson(Object? value) {
    if (value is! Map ||
        value['q'] is! String ||
        value['a'] is! String ||
        value['c'] is! String) {
      throw const FormatException('Invalid conversation');
    }
    final q = value['q'] as String,
        a = value['a'] as String,
        c = value['c'] as String;
    if (q.isEmpty ||
        q.length > assistantPromptLimit ||
        a.length > 12000 ||
        c.length > assistantPromptLimit) {
      throw const FormatException('Invalid conversation length');
    }
    return AssistantTurn(q, a, c);
  }
}

String normalizeQuestion(String value) => value
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceFirst(RegExp(r'[?.!]+$'), '');
String? _financialCore(String command) {
  final core = command.replaceFirst(RegExp(r' (?:this|last) month$'), '');
  return [
            'expenses',
            'income',
            'net cash flow',
            'top categories',
            'how much did i spend',
            'how much did i earn',
          ].contains(core) ||
          core.startsWith('spending on ') ||
          core.startsWith('how much did i spend on ')
      ? core
      : null;
}

String resolveAssistantCommand(String raw, String previous) {
  final q = normalizeQuestion(raw);
  final follow = RegExp(
    r'^(?:(?:and|what about|how about) )?(this|last) month$',
  ).firstMatch(q);
  if (follow != null) {
    final core = _financialCore(previous);
    return core == null ? '' : '$core ${follow.group(1)} month';
  }
  final category = RegExp(r'^(?:and|what about|how about) (.+)$').firstMatch(q);
  if (category != null) {
    final core = _financialCore(previous);
    if (core == 'expenses' ||
        core == 'how much did i spend' ||
        core == 'top categories' ||
        (core?.startsWith('spending on ') ?? false) ||
        (core?.startsWith('how much did i spend on ') ?? false)) {
      return 'spending on ${category.group(1)} ${previous.endsWith(' last month') ? 'last' : 'this'} month';
    }
    return '';
  }
  const aliases = {
    'how much have i spent': 'expenses this month',
    'how much did i spend today': 'expenses today',
    'what should i do today': 'priorities',
    'what should i pay first': 'priorities',
    'compare my spending': 'compare spending',
    'compare this month with last month': 'compare spending',
    'how are my savings goals': 'savings goals',
    'what is my balance': 'account balances',
  };
  return aliases[q] ?? q;
}

class AssistantRequest {
  final LedgerSnapshot snapshot;
  final DateTime now;
  final String question, previous;
  const AssistantRequest(this.snapshot, this.now, this.question, this.previous);
}

// Pure computation; no storage, platform calls or financial writes.
AssistantTurn answerAssistant(AssistantRequest request) {
  final r = AssistantReport(request.snapshot, request.now);
  final c = resolveAssistantCommand(request.question, request.previous);
  String answer;
  if (c.isEmpty) {
    answer = 'Start with a financial question, such as Expenses this month, before asking a follow-up.';
  } else if (c == 'expenses today') {
    answer =
        '${r.today}: ${assistantMoney(Totals.of(r.monthRows.where((e) => e.date == r.today)).expense)} recorded expenses. Transfers excluded.';
  } else if (c == 'compare spending') {
    final now = request.now;
    final start = DateTime(now.year, now.month - 1);
    final days = DateTime(now.year, now.month, 0).day;
    final end = dateKey(
      DateTime(start.year, start.month, now.day > days ? days : now.day),
    );
    final prior = Totals.of(
      r.previousRows.where((e) => e.date.compareTo(end) <= 0),
    ).expense;
    final current = r.totals.expense;
    final delta = current - prior;
    answer =
        '${dateKey(start)} to $end: ${assistantMoney(prior)}\n${r.month}-01 to ${r.today}: ${assistantMoney(current)}\n${delta == 0 ? 'No difference in recorded spending.' : '${assistantMoney(delta.abs())} ${delta > 0 ? 'more' : 'less'} this month.'}\nCompared through the same calendar day (or the previous month end). Transfers excluded; missing records are not evidence of zero real spending.';
  } else if (c == 'savings goals') {
    final goals = request.snapshot.goals;
    answer = goals.isEmpty
        ? 'No recorded savings goals. Create one in Plan.'
        : 'Recorded savings goals:\n${goals.take(12).map((g) {
            final remaining = g.target - g.saved;
            return '${g.name}: ${assistantMoney(g.saved)} of ${assistantMoney(g.target)}; ${remaining <= 0 ? 'target reached' : '${assistantMoney(remaining)} remaining'}.';
          }).join('\n')}${goals.length > 12 ? '\nMore goals in Plan.' : ''}';
  } else if (c == 'priorities') {
    final due = r.due.toList()
      ..sort((a, b) {
        final date = a.date.compareTo(b.date);
        if (date != 0) return date;
        final payA = a.kind == 'Bill' || a.kind == 'Subscription';
        final payB = b.kind == 'Bill' || b.kind == 'Subscription';
        return (payB ? 1 : 0).compareTo(payA ? 1 : 0);
      });
    answer = due.isEmpty && r.dueRules.isEmpty
        ? 'No due or overdue recorded items or recurring rules.'
        : 'Suggested review order: oldest due date first, payments first on ties.\n${due.take(10).map((e) => '${e.date} · ${e.kind} · ${e.title}').join('\n')}\n${r.dueRules.length} recurring ledger rules require review. Nothing is paid or posted automatically.';
  } else {
    answer = r.answer(c);
  }
  // Bound storage and rendering even for unusually large account/category lists.
  if (answer.length > 12000) {
    answer =
        '${answer.substring(0, 11960)}\n… Open the source screen for more.';
  }
  // Unsupported/nonfinancial replies do not become financial follow-up context.
  final next =
      _financialCore(c) == null ||
          c.length > assistantPromptLimit ||
          answer.startsWith('Unknown category')
      ? ''
      : c;
  return AssistantTurn(request.question, answer, next);
}
