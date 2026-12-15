import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'personalisation.dart';

class PersonalisationScope extends InheritedWidget {
  final Personalisation preferences;
  const PersonalisationScope({
    super.key,
    required this.preferences,
    required super.child,
  });
  static Personalisation of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PersonalisationScope>()
          ?.preferences ??
      const Personalisation();
  @override
  bool updateShouldNotify(PersonalisationScope oldWidget) =>
      oldWidget.preferences != preferences;
}

String tr(BuildContext context, String text) =>
    PersonalisationScope.of(context).t(text);
String displayDate(BuildContext context, String iso) {
  final p = PersonalisationScope.of(context);
  final pattern = p.dateStyle == 'iso'
      ? 'yyyy-MM-dd'
      : p.dateStyle == 'numeric'
      ? 'dd/MM/yyyy'
      : 'dd MMM yyyy';
  return DateFormat(pattern, 'en_US').format(DateTime.parse(iso));
}

Color paletteSeed(String id) => switch (id) {
  'ocean' => const Color(0xFF326E83),
  'plum' => const Color(0xFF765488),
  'terracotta' => const Color(0xFF9B513B),
  _ => const Color(0xFF526B5A),
};

class PersonalisationPage extends StatefulWidget {
  final Personalisation initial;
  final Future<void> Function(Personalisation) onSave;
  const PersonalisationPage({
    super.key,
    required this.initial,
    required this.onSave,
  });
  @override
  State<PersonalisationPage> createState() => _PersonalisationPageState();
}

class _PersonalisationPageState extends State<PersonalisationPage> {
  late Personalisation draft;
  late final TextEditingController name;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    draft = widget.initial;
    name = TextEditingController(text: draft.name);
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String t(String key) => draft.t(key);
  Future<void> save() async {
    setState(() => saving = true);
    try {
      await widget.onSave(draft.copyWith(name: name.text.trim()));
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Could not save preferences.'))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget heading(String key) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      t(key),
      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Personalisation'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            t('Make LifeLedger yours.'),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: name,
            maxLength: 40,
            enabled: !saving,
            decoration: InputDecoration(labelText: t('Display name')),
          ),
          heading('Language'),
          Wrap(
            spacing: 8,
            children: [
              for (final v in ['en', 'ta'])
                ChoiceChip(
                  label: Text(v == 'en' ? 'English' : 'தமிழ்'),
                  selected: draft.language == v,
                  onSelected: saving
                      ? null
                      : (_) =>
                            setState(() => draft = draft.copyWith(language: v)),
                ),
            ],
          ),
          Text(
            draft.language == 'ta'
                ? 'முகப்பு மற்றும் முக்கிய கட்டுப்பாடுகள் தமிழில். சில விரிவான திரைகள் ஆங்கிலத்தில் இருக்கும்.'
                : 'Tamil translates the main interface; some detailed screens remain in English.',
          ),
          heading('Appearance'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in Personalisation.palettes)
                ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: paletteSeed(v)),
                  label: Text(switch (v) {
                    'ocean' => 'Ocean',
                    'plum' => 'Plum',
                    'terracotta' => 'Terracotta',
                    _ => 'Field Notes',
                  }),
                  selected: draft.palette == v,
                  onSelected: saving
                      ? null
                      : (_) =>
                            setState(() => draft = draft.copyWith(palette: v)),
                ),
            ],
          ),
          heading('Text size'),
          Wrap(
            spacing: 8,
            children: [
              for (final v in Personalisation.scales)
                ChoiceChip(
                  label: Text('${(v * 100).round()}%'),
                  selected: draft.textScale == v,
                  onSelected: saving
                      ? null
                      : (_) => setState(
                          () => draft = draft.copyWith(textScale: v),
                        ),
                ),
            ],
          ),
          Text(
            t('Make LifeLedger yours.'),
            style: TextStyle(fontSize: 18 * draft.textScale),
          ),
          heading('Date format'),
          Wrap(
            spacing: 8,
            children: [
              for (final v in Personalisation.dateStyles)
                ChoiceChip(
                  label: Text(switch (v) {
                    'numeric' => '16/12/2026',
                    'iso' => '2026-12-16',
                    _ => '16 Dec 2026',
                  }),
                  selected: draft.dateStyle == v,
                  onSelected: saving
                      ? null
                      : (_) => setState(
                          () => draft = draft.copyWith(dateStyle: v),
                        ),
                ),
            ],
          ),
          heading('Home dashboard'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Spending mix')),
            value: draft.showMix,
            onChanged: saving
                ? null
                : (v) => setState(() => draft = draft.copyWith(showMix: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Recent entries')),
            value: draft.showRecent,
            onChanged: saving
                ? null
                : (v) => setState(() => draft = draft.copyWith(showRecent: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Reminders')),
            value: draft.showReminders,
            onChanged: saving
                ? null
                : (v) =>
                      setState(() => draft = draft.copyWith(showReminders: v)),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(t('Save preferences')),
          ),
          TextButton(
            onPressed: saving
                ? null
                : () => setState(() {
                    draft = const Personalisation();
                    name.clear();
                  }),
            child: Text(t('Reset to defaults')),
          ),
          const Text(
            'Preferences are stored on this device. Currency remains INR. No cloud account is required.',
          ),
        ],
      ),
    ),
  );
}
