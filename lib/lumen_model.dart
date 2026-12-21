/// Stable module metadata. Search only these public labels, not user records.
enum LumenId {
  organiser,
  atlas,
  scholar,
  moments,
  horizon,
  rhythm,
  finance,
  nexus,
  aura,
  synapse,
  selene,
  appearance,
}

class LumenModule {
  final LumenId id;
  final String title, description, group, keywords;
  const LumenModule(
    this.id,
    this.title,
    this.description,
    this.group,
    this.keywords,
  );
}

const lumenModules = [
  LumenModule(
    LumenId.organiser,
    'Organiser',
    'Tasks, events & reminders',
    'Plan',
    'schedule calendar planner checklist appointment bill subscription',
  ),
  LumenModule(
    LumenId.atlas,
    'Atlas',
    'Calendar & upcoming events',
    'Plan',
    'dates planner schedule week month agenda',
  ),
  LumenModule(
    LumenId.scholar,
    'Scholar',
    'Study notes, drawings & folders',
    'Library',
    'notebook class notes study revision academic checklist',
  ),
  LumenModule(
    LumenId.moments,
    'Moments',
    'Journal & memories',
    'Library',
    'diary reflections mood writing daily journal',
  ),
  LumenModule(
    LumenId.horizon,
    'Horizon',
    'Goals, habits & vision board',
    'Plan',
    'routine streak progress habit target',
  ),
  LumenModule(
    LumenId.rhythm,
    'Rhythm',
    'Focus sessions & patterns',
    'Plan',
    'study timer productivity concentration time chronos pomodoro focus heatmap timetable adaptive routine study plan procrastination exam planner aeon life analytics review year timeline oracle adaptive planning workload schedule routine academia sovereign semester student flashcards gpa research pdf',
  ),
  LumenModule(
    LumenId.finance,
    'Finance studio',
    'Accounts, statements & categories',
    'Money',
    'expense income rupees balance report export csv',
  ),
  LumenModule(
    LumenId.nexus,
    'Nexus',
    'People, projects & collections',
    'Library',
    'contacts projects connections knowledge',
  ),
  LumenModule(
    LumenId.aura,
    'Aura',
    'Local personal assistant',
    'Library',
    'ask assistant search records',
  ),
  LumenModule(
    LumenId.synapse,
    'Synapse',
    'Suggested next steps',
    'Plan',
    'recommendation priority planning focus',
  ),
  LumenModule(
    LumenId.selene,
    'S E L E N E',
    'Optional cycle & wellness tracker',
    'Personal',
    'selene luna period menstrual symptoms health cycle',
  ),
  LumenModule(
    LumenId.appearance,
    'Appearance',
    'Themes, colours & glass',
    'Personal',
    'dark light palette theme customize customise settings',
  ),
];

LumenModule lumenModule(LumenId id) =>
    lumenModules.firstWhere((m) => m.id == id);

/// All words must match. Exact titles and title prefixes rank above aliases.
List<LumenModule> lumenSearch(
  String query, [
  Iterable<LumenModule> modules = lumenModules,
]) {
  final q = query.toLowerCase().trim();
  final words = q.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (words.isEmpty) {
    return modules.toList();
  }
  int rank(LumenModule m) {
    final name = m.title.toLowerCase();
    final plain = name.replaceAll(' ', '');
    if (name == q || plain == q) {
      return 0;
    }
    if (name.startsWith(q)) {
      return 1;
    }
    if (name.contains(q)) {
      return 2;
    }
    return 3;
  }

  final results = modules.where((m) {
    final haystack = '${m.title} ${m.description} ${m.group} ${m.keywords}'
        .toLowerCase();
    return words.every(haystack.contains);
  }).toList();
  results.sort((a, b) {
    final order = rank(a).compareTo(rank(b));
    return order != 0
        ? order
        : lumenModules.indexOf(a).compareTo(lumenModules.indexOf(b));
  });
  return results;
}

/// Responsive content, not device-name detection. Large text stays single-column.
int lumenColumns(double width, double textScale, {double minWidth = 260}) {
  return width >= minWidth * 2 + 12 && textScale <= 1.3 ? 2 : 1;
}
