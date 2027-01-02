import 'dart:convert';

/// Local display preferences only; never modifies ledger amounts or keys.
class Personalisation {
  final String name, language, palette, dateStyle;
  final double textScale;
  final bool showMix, showRecent, showReminders;
  const Personalisation({
    this.name = '',
    this.language = 'en',
    this.palette = 'field',
    this.dateStyle = 'readable',
    this.textScale = 1,
    this.showMix = true,
    this.showRecent = true,
    this.showReminders = true,
  });
  static const palettes = ['field', 'ocean', 'plum', 'terracotta'];
  static const scales = [1.0, 1.1, 1.2];
  static const dateStyles = ['readable', 'numeric', 'iso'];
  Personalisation copyWith({
    String? name,
    String? language,
    String? palette,
    String? dateStyle,
    double? textScale,
    bool? showMix,
    bool? showRecent,
    bool? showReminders,
  }) => Personalisation(
    name: name ?? this.name,
    language: language ?? this.language,
    palette: palette ?? this.palette,
    dateStyle: dateStyle ?? this.dateStyle,
    textScale: textScale ?? this.textScale,
    showMix: showMix ?? this.showMix,
    showRecent: showRecent ?? this.showRecent,
    showReminders: showReminders ?? this.showReminders,
  );
  Map<String, Object> toMap() => {
    'name': name,
    'language': language,
    'palette': palette,
    'dateStyle': dateStyle,
    'textScale': textScale,
    'showMix': showMix,
    'showRecent': showRecent,
    'showReminders': showReminders,
  };
  String encode() => jsonEncode(toMap());
  factory Personalisation.decode(String? raw) {
    try {
      if (raw == null) return const Personalisation();
      final m = jsonDecode(raw);
      if (m is! Map) return const Personalisation();
      final n = m['name'];
      final l = m['language'];
      final p = m['palette'];
      final d = m['dateStyle'];
      final s = m['textScale'];
      return Personalisation(
        name: n is String && n.trim().runes.length <= 40 ? n.trim() : '',
        language: l == 'ta' ? 'ta' : 'en',
        palette: palettes.contains(p) ? p as String : 'field',
        dateStyle: dateStyles.contains(d) ? d as String : 'readable',
        textScale: scales.contains(s) ? (s as num).toDouble() : 1,
        showMix: m['showMix'] != false,
        showRecent: m['showRecent'] != false,
        showReminders: m['showReminders'] != false,
      );
    } catch (_) {
      return const Personalisation();
    }
  }
  String t(String key) => language == 'ta' ? (_ta[key] ?? key) : key;
  static const _ta = <String, String>{
    'Profiles': 'சுயவிவரங்கள்',
    'Preferences': 'விருப்பங்கள்',
    'Voice Intelligence': 'குரல் நுண்ணறிவு',
    'Money & services': 'பணம் மற்றும் சேவைகள்',
    'Private accounts': 'தனிப்பட்ட கணக்குகள்',
    'Subscriptions': 'சந்தாக்கள்',
    'Exports & reports': 'ஏற்றுமதி மற்றும் அறிக்கைகள்',
    'Privacy & security': 'தனியுரிமை மற்றும் பாதுகாப்பு',
    'Privacy & security checks': 'தனியுரிமை மற்றும் பாதுகாப்புச் சரிபார்ப்பு',
    'Backup & recovery': 'காப்புப்பிரதி மற்றும் மீட்பு',
    'Recovery & reminders': 'மீட்பு மற்றும் நினைவூட்டல்கள்',
    'Background automation': 'பின்னணி தானியக்கம்',
    'Information': 'தகவல்',
    'Money & tools': 'பணம் மற்றும் கருவிகள்',
    'Accounts & reports': 'கணக்குகள் மற்றும் அறிக்கைகள்',
    'Transactions': 'பரிவர்த்தனைகள்',
    'Travel & services': 'பயணம் மற்றும் சேவைகள்',
    'Lock LifeLedger now': 'LifeLedger ஐ இப்போது பூட்டு',
    'Today': 'இன்று',
    'Money': 'பணம்',
    'Library': 'நூலகம்',
    'You': 'நீங்கள்',
    'Personalise home': 'முகப்பைத் தனிப்பயனாக்கு',
    'Calendar': 'நாட்காட்டி',
    'Explore': 'ஆராய்க',
    'Finances': 'நிதி',
    'Reports': 'அறிக்கைகள்',
    'Personal tools': 'தனிப்பட்ட கருவிகள்',
    'Create & reflect': 'உருவாக்கமும் சிந்தனையும்',
    'Connect & discover': 'இணைத்தலும் கண்டறிதலும்',
    'Schedule': 'அட்டவணை',
    'Build momentum': 'முன்னேற்றம்',
    'All dashboard cards hidden. Use Personalise home to restore them.': 'முகப்புப் பலகைகள் மறைக்கப்பட்டுள்ளன. அவற்றை மீண்டும் காட்ட முகப்பைத் தனிப்பயனாக்கவும்.',
    'Overview': 'முகப்பு',
    'Home': 'முகப்பு',
    'Ledger': 'வரவு செலவு',
    'Insights': 'பகுப்பாய்வு',
    'Plan': 'திட்டம்',
    'Data': 'தரவு',
    'Data & settings': 'தரவு மற்றும் அமைப்புகள்',
    'Add entry': 'பதிவு சேர்',
    'Personalisation': 'தனிப்பயனாக்கம்',
    'Make LifeLedger yours.': 'லைஃப்லெட்ஜரை உங்களுக்கேற்றதாக மாற்றுங்கள்.',
    'Display name': 'காட்சிப் பெயர்',
    'Language': 'மொழி',
    'Appearance': 'தோற்றம்',
    'Text size': 'எழுத்து அளவு',
    'Date format': 'தேதி வடிவம்',
    'Home dashboard': 'முகப்புப் பலகை',
    'Spending mix': 'செலவுப் பகிர்வு',
    'Recent entries': 'சமீபத்திய பதிவுகள்',
    'Reminders': 'நினைவூட்டல்கள்',
    'Save preferences': 'விருப்பங்களைச் சேமி',
    'Reset to defaults': 'இயல்புநிலைக்கு மாற்று',
    'Cancel': 'ரத்து செய்',
    'Preferences saved': 'விருப்பங்கள் சேமிக்கப்பட்டன',
    'Could not save preferences.': 'விருப்பங்களைச் சேமிக்க முடியவில்லை.',
    'Dark appearance': 'இருண்ட தோற்றம்',
    'Selected month': 'தேர்ந்தெடுத்த மாதம்',
    'See all': 'அனைத்தையும் காண்க',
    'NET CASH FLOW / MONTH': 'மாத நிகர பணப்புழக்கம்',
    'Recorded income minus expenses': 'பதிவு செய்த வரவு கழித்த செலவு',
    'Money in': 'வரவு',
    'Money out': 'செலவு',
    'Life / Organiser': 'வாழ்க்கை / திட்டமிடல்',
    'Receipts / Scan & history': 'ரசீதுகள் / ஸ்கேன் மற்றும் வரலாறு',
    'Life / Assistant': 'வாழ்க்கை / உதவியாளர்',
    'Life / Outlook': 'வாழ்க்கை / முன்னறிவிப்பு',
    'Privacy': 'தனியுரிமை',
    'Optional device protection': 'விருப்பத் தேர்வு சாதனப் பாதுகாப்பு',
    'Device authentication': 'சாதன அங்கீகாரம்',
    'Files & Google Drive': 'கோப்புகள் மற்றும் Google Drive',
    'Private backup and recovery': 'தனிப்பட்ட காப்பு மற்றும் மீட்டெடுப்பு',
    'Google Drive backup centre': 'Google Drive காப்பு மையம்',
    'Excel report': 'Excel அறிக்கை',
    'Encrypted backup': 'மறையாக்கப்பட்ட காப்பு',
    'Restore a backup': 'காப்பை மீட்டெடு',
    'All': 'அனைத்தும்',
    'Expense': 'செலவு',
    'Income': 'வரவு',
    'New entry': 'புதிய பதிவு',
    'Edit entry': 'பதிவைத் திருத்து',
    'Amount': 'தொகை',
    'Description': 'விளக்கம்',
    'Category': 'வகை',
    'Account': 'கணக்கு',
    'Save on device': 'சாதனத்தில் சேமி',
    'Find an entry': 'பதிவைத் தேடு',
    'Due or overdue': 'நிலுவையில் உள்ளவை',
    'Next 7 days': 'அடுத்த 7 நாட்கள்',
    'Nothing due soon.': 'விரைவில் செய்ய வேண்டியவை இல்லை.',
    'Open organiser': 'திட்டமிடலைத் திற',
    'Good morning': 'காலை வணக்கம்',
    'Good afternoon': 'மதிய வணக்கம்',
    'Good evening': 'மாலை வணக்கம்',
    'Good night': 'இரவு வணக்கம்',
    'About': 'செயலியைப் பற்றி',
    "What's new": 'புதியவை',
    'Release information unavailable.': 'பதிப்பு தகவல் கிடைக்கவில்லை.',
    'Loading release information…': 'பதிப்பு தகவல் ஏற்றப்படுகிறது…',
    'Welcome': 'வரவேற்கிறோம்',
    'Previous month': 'முந்தைய மாதம்',
    'Next month': 'அடுத்த மாதம்',
    'Daily outflow': 'தினசரி செலவு',
    'Expenses by calendar day': 'நாள்வாரியான செலவு',
    'Where it went': 'செலவிட்ட வகைகள்',
    'Expense categories': 'செலவு வகைகள்',
    'Export Excel report': 'Excel அறிக்கையை ஏற்றுமதி செய்',
    'Food': 'உணவு',
    'Transport': 'போக்குவரத்து',
    'Shopping': 'வாங்குதல்',
    'Bills': 'கட்டணங்கள்',
    'Health': 'உடல்நலம்',
    'Education': 'கல்வி',
    'Leisure': 'பொழுதுபோக்கு',
    'Other': 'மற்றவை',
    'Salary': 'சம்பளம்',
    'Freelance': 'தனிப்பணி',
    'Gift': 'பரிசு',
    'Task': 'பணி',
    'Event': 'நிகழ்வு',
    'Bill': 'கட்டணம்',
    'Subscription': 'சந்தா',
  };
  String greeting(DateTime now) {
    final h = now.toLocal().hour;
    final g = t(
      h < 5 || h >= 21
          ? 'Good night'
          : h < 12
          ? 'Good morning'
          : h < 17
          ? 'Good afternoon'
          : 'Good evening',
    );
    return name.isEmpty ? g : '$g, $name';
  }
}
