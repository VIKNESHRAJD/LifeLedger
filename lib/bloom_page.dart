import 'package:material_ui/material_ui.dart';

import 'bloom_profile.dart';
import 'atlas_appearance.dart';
import 'luna_page.dart';

/// One clipped frosted dock; no full-screen live blur.
class BloomDock extends StatelessWidget {
  final Widget child;
  const BloomDock({super.key, required this.child});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: AtlasGlass(radius: 28, child: child),
  );
}

class BloomProfileCard extends StatefulWidget {
  final String fallbackName;
  final bool second;
  const BloomProfileCard({
    this.second = false,
    super.key,
    required this.fallbackName,
  });
  @override
  State<BloomProfileCard> createState() => _BloomProfileCardState();
}

class _BloomProfileCardState extends State<BloomProfileCard> {
  late Future<BloomProfile> profile;
  Future<BloomProfile> load() async =>
      (await BloomProfileStore.open(second: widget.second)).read();
  @override
  void initState() {
    super.initState();
    profile = load();
  }

  Future<void> open() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BloomProfilePage(
          second: widget.second,
          fallbackName: widget.fallbackName,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        profile = load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BloomProfile>(
    future: profile,
    builder: (context, snapshot) {
      final p = snapshot.data;
      final name = p != null && p.greetingName.isNotEmpty
          ? p.greetingName
          : widget.fallbackName;
      final s = Theme.of(context).colorScheme;
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: open,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [s.surfaceContainerHigh, s.surface],
              ),
              border: Border.all(color: s.outlineVariant, width: 1.2),
              borderRadius: BorderRadius.circular(26),
            ),
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: s.primaryContainer,
                  foregroundColor: s.primary,
                  child: const Icon(Icons.person_outline, size: 27),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.trim().isEmpty
                            ? (widget.second
                                  ? 'Add second profile'
                                  : 'Add primary profile')
                            : name,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: s.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        snapshot.hasError
                            ? 'Profile unavailable · tap to retry'
                            : widget.second
                            ? 'Second profile · same device ledger'
                            : 'Primary profile · optional details',
                        style: TextStyle(color: s.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: s.primary),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class BloomProfilePage extends StatefulWidget {
  final String fallbackName;
  final bool second;
  const BloomProfilePage({
    this.second = false,
    super.key,
    this.fallbackName = '',
  });
  @override
  State<BloomProfilePage> createState() => _BloomProfilePageState();
}

class _BloomProfilePageState extends State<BloomProfilePage> {
  final name = TextEditingController(),
      nickname = TextEditingController(),
      occupation = TextEditingController(),
      interests = TextEditingController();
  String gender = '', birthDate = '';
  bool cycleInterest = false,
      loading = true,
      saving = false,
      readFailed = false;
  String? error;
  BloomProfileStore? store;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    nickname.dispose();
    occupation.dispose();
    interests.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final repo = await BloomProfileStore.open(second: widget.second);
      if (!mounted) return;
      store = repo;
      final p = await repo.read();
      if (!mounted) return;
      setState(() {
        store = repo;
        name.text = p.name.isEmpty ? widget.fallbackName : p.name;
        nickname.text = p.nickname;
        occupation.text = p.occupation;
        interests.text = p.interests;
        gender = p.gender;
        birthDate = p.birthDate;
        cycleInterest = p.cycleInterest;
        loading = false;
        error = null;
        readFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          readFailed = true;
          error = 'Could not read the saved profile. No data was overwritten.';
        });
      }
    }
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate:
          BloomProfile.date(birthDate, now) ??
          DateTime(now.year - 20, now.month, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (d != null && mounted) {
      setState(() => birthDate = BloomProfile.dateKey(d));
    }
  }

  Future<void> save() async {
    if (store == null || saving) return;
    setState(() => saving = true);
    try {
      await store!.save(
        BloomProfile(
          name: name.text,
          nickname: nickname.text,
          gender: gender,
          birthDate: birthDate,
          occupation: occupation.text,
          interests: interests.text,
          cycleInterest: cycleInterest,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not save the profile. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear personal profile?'),
        content: const Text(
          'This removes the optional BLOOM profile, not your financial records or existing display name.',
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
    if (yes != true || !mounted || store == null) return;
    setState(() => saving = true);
    try {
      await store!.clear();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not clear the profile.');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Widget field(
    TextEditingController c,
    String label,
    int limit, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      maxLength: limit,
      maxLines: lines,
      enabled: !saving,
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final age = BloomProfile(birthDate: birthDate).age(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.second ? 'Second profile' : 'Primary profile'),
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'A space for you.',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'All fields are optional. Saved on this device only.',
                  ),
                  const SizedBox(height: 20),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (store == null || readFailed) ...[
                    OutlinedButton(
                      onPressed: saving
                          ? null
                          : () {
                              setState(() => loading = true);
                              load();
                            },
                      child: const Text('Retry'),
                    ),
                    if (store != null)
                      TextButton(
                        onPressed: saving ? null : clear,
                        child: const Text('Clear unreadable profile'),
                      ),
                  ] else ...[
                    field(name, 'Full name', 80),
                    field(nickname, 'Nickname', 40),
                    const Text('Gender'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final g in BloomProfile.genders)
                          ChoiceChip(
                            label: Text(g.isEmpty ? 'Not set' : g),
                            selected: gender == g,
                            onSelected: saving
                                ? null
                                : (_) => setState(() => gender = g),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: saving ? null : pickDate,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              birthDate.isEmpty ? 'Date of birth' : birthDate,
                            ),
                          ),
                        ),
                        if (birthDate.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear date of birth',
                            onPressed: saving
                                ? null
                                : () => setState(() => birthDate = ''),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                    if (age != null) Text('Age: $age years'),
                    const SizedBox(height: 18),
                    field(occupation, 'Occupation / education', 80),
                    field(interests, 'Interests and goals', 300, lines: 3),
                    if (gender == 'Female')
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Interested in period tracking? You can open Selene below.',
                        ),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Show Selene in my profile'),
                      subtitle: const Text(
                        'Selene requires separate opt-in. This preference alone does not record health data.',
                      ),
                      value: cycleInterest,
                      onChanged: saving
                          ? null
                          : (v) => setState(() => cycleInterest = v),
                    ),
                    if (gender == 'Female' || cycleInterest)
                      const LunaShortcut(),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: saving ? null : save,
                      child: Text(saving ? 'Saving…' : 'Save profile'),
                    ),
                    TextButton(
                      onPressed: saving ? null : clear,
                      child: const Text('Clear personal profile'),
                    ),
                    const Text(
                      'Profile details are stored in app-private storage, not separately encrypted. They are not included in finance exports, Relay or recovery archives. The existing device lock remains available.',
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
