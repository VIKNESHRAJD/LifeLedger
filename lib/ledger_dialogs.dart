part of 'main.dart';

class EntryEditor extends StatefulWidget {
  final Entry? existing;
  final VoiceDraft? voiceDraft;
  final List<MoneyAccount> accounts;
  final List<String> custom;
  const EntryEditor({
    super.key,
    this.existing,
    this.voiceDraft,
    this.accounts = const [legacyAccount],
    this.custom = const [],
  });
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  String typedCategory = '';
  bool voiceReviewed = false;
  bool get other =>
      const ['other', 'others'].contains(category.trim().toLowerCase());
  String get selectedName {
    final name = typedCategory.trim();
    if (!other || name.isEmpty) {
      return category;
    }
    for (final known in [
      ...categories,
      ...incomeCategories,
      ...widget.custom,
    ]) {
      if (known.toLowerCase() == name.toLowerCase()) {
        return known;
      }
    }
    return name;
  }

  final form = GlobalKey<FormState>();
  late final TextEditingController title, amount;
  late bool income;
  late String category, accountId;
  late DateTime date;
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final voice = widget.voiceDraft;
    title = TextEditingController(text: e?.title ?? voice?.title ?? '');
    amount = TextEditingController(
      text: e == null
          ? voice?.amount ?? ''
          : (e.paise / 100).toStringAsFixed(2),
    );
    income = e?.income ?? voice?.income ?? false;
    accountId = e?.accountId ?? defaultAccount;
    category = e?.category ?? voice?.category ?? categories.first;
    date = e == null ? DateTime.now() : DateTime.parse(e.date);
  }

  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choices = {
      ...(income ? incomeCategories : categories),
      ...widget.custom,
    }.toList();
    if (!choices.contains(category)) choices.add(category);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: form,
          onChanged: () {
            if (voiceReviewed) setState(() => voiceReviewed = false);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(
                  context,
                  widget.existing == null ? 'New entry' : 'Edit entry',
                ),
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.voiceDraft != null) ...[
                const Text(
                  'Voice draft only. Review direction, amount, description, category, account and date before saving.',
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(tr(context, 'Expense')),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(tr(context, 'Income')),
                  ),
                ],
                selected: {income},
                onSelectionChanged: (v) => setState(() {
                  income = v.first;
                  voiceReviewed = false;
                  category = (income ? incomeCategories : categories).first;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  labelText: tr(context, 'Amount'),
                ),
                validator: (s) => parsePaise(s ?? '') == null
                    ? 'Enter a positive amount with up to 2 decimals'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: title,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: tr(context, 'Description'),
                  hintText: 'e.g. Lunch',
                ),
                validator: (s) => s == null || s.trim().isEmpty
                    ? 'Enter a description'
                    : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: category,
                key: ValueKey(income),
                decoration: InputDecoration(labelText: tr(context, 'Category')),
                items: choices
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(tr(context, s)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => category = v!),
              ),
              if (other)
                TextFormField(
                  initialValue: typedCategory,
                  maxLength: 40,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Category name',
                    hintText: 'e.g. Hostel fees',
                    helperText: 'Leave blank to keep Other',
                  ),
                  onChanged: (v) => typedCategory = v,
                  validator: (v) {
                    final name = (v ?? '').trim();
                    return name.toLowerCase() == 'all expenses' ||
                            name.length > 40
                        ? 'Choose another name'
                        : null;
                  },
                ),

              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: accountId,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr(context, 'Account')),
                items: widget.accounts
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => accountId = v!),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100, 12, 31),
                  );
                  if (selected != null && mounted) {
                    setState(() {
                      date = selected;
                      voiceReviewed = false;
                    });
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(DateFormat('dd MMM yyyy').format(date)),
              ),
              const SizedBox(height: 16),
              if (widget.voiceDraft != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: voiceReviewed,
                  title: const Text(
                    'I checked the amount, direction, account and date.',
                  ),
                  onChanged: (value) =>
                      setState(() => voiceReviewed = value ?? false),
                ),
              FilledButton(
                onPressed: widget.voiceDraft != null && !voiceReviewed
                    ? null
                    : () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(
                            context,
                            Entry(
                              id: widget.existing?.id,
                              title: title.text.trim(),
                              category: selectedName,
                              date: dateKey(date),
                              paise: parsePaise(amount.text)!,
                              income: income,
                              accountId: accountId,
                            ),
                          );
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(tr(context, 'Save on device')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BackupPasswordDialog extends StatefulWidget {
  final bool creating;
  const BackupPasswordDialog({super.key, required this.creating});
  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final form = GlobalKey<FormState>();
  final one = TextEditingController(), two = TextEditingController();
  @override
  void dispose() {
    one.dispose();
    two.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.creating ? 'Protect your backup' : 'Unlock backup'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.creating
                  ? 'Choose a strong, unique passphrase (12+ characters). It is not stored. If you forget it, this backup cannot be recovered.'
                  : 'Enter the original backup passphrase.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: one,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Passphrase'),
              validator: (v) =>
                  v == null || v.isEmpty || (widget.creating && v.length < 12)
                  ? 'Enter a valid passphrase'
                  : null,
            ),
            if (widget.creating) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: two,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) =>
                    v != one.text ? 'Passphrases do not match' : null,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, one.text);
          }
        },
        child: Text(widget.creating ? 'Encrypt backup' : 'Unlock'),
      ),
    ],
  );
}
