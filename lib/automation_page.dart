import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'automation_settings.dart';

class AutomationPage extends StatefulWidget {
  const AutomationPage({super.key});
  @override
  State<AutomationPage> createState() => _AutomationPageState();
}

class _AutomationPageState extends State<AutomationPage> {
  static const channel = MethodChannel('lifeledger/automation');
  AutomationSettings settings = const AutomationSettings();
  Map<Object?, Object?>? status;
  bool busy = false;
  String message = '';
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await action();
    } on PlatformException catch (e) {
      if (mounted) {
        setState(
          () => message = e.message ?? 'Android automation unavailable.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => message =
              'Install the updated Android APK to use background automation.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Automation operation unsuccessful.');
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  void accept(Map<Object?, Object?>? value) {
    if (value == null) {
      throw const FormatException('No status');
    }
    if (mounted) {
      setState(() {
        status = value;
        settings = AutomationSettings.fromMap(value);
      });
    }
  }

  Future<void> refresh() => run(() async {
    accept(await channel.invokeMapMethod<Object?, Object?>('status'));
  });
  Future<void> save() => run(() async {
    accept(
      await channel.invokeMapMethod<Object?, Object?>(
        'configure',
        settings.toMap(),
      ),
    );
    if (mounted) {
      setState(() => message = 'Schedule saved. Android may delay delivery.');
    }
  });
  Future<void> permission() => run(() async {
    await channel.invokeMethod<void>('permission');
    if (mounted) {
      setState(
        () => message = 'After allowing notifications, return and tap Refresh.',
      );
    }
  });

  String timestamp(String key) {
    final date = automationTimestamp(status?[key]);
    return date == null
        ? 'Not recorded'
        : DateFormat('dd MMM yyyy, HH:mm').format(date);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Life / Automation')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Let your day flow.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'A scheduled local review of due tasks, events, bills, subscriptions and recurring entries. No expense is posted automatically.',
          ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Due-record review'),
            subtitle: const Text(
              'One private reminder per day when unfinished records are due.',
            ),
            value: settings.due,
            onChanged: busy || status == null
                ? null
                : (v) => setState(
                    () => settings = AutomationSettings(
                      due: v,
                      frequency: settings.frequency,
                      hour: settings.hour,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            'Encrypted backup reminder',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final f in backupFrequencies)
                ChoiceChip(
                  label: Text(f[0].toUpperCase() + f.substring(1)),
                  selected: settings.frequency == f,
                  onSelected: busy || status == null
                      ? null
                      : (_) => setState(
                          () => settings = AutomationSettings(
                            due: settings.due,
                            frequency: f,
                            hour: settings.hour,
                          ),
                        ),
                ),
            ],
          ),
          const Text(
            'Prompts you to open Recovery or Google Drive backup. Does not upload data or store a backup passphrase.',
          ),
          const SizedBox(height: 16),
          Text('Review hour: ${automationHour(settings.hour)}'),
          Slider(
            value: settings.hour.toDouble(),
            min: 0,
            max: 23,
            divisions: 23,
            label: automationHour(settings.hour),
            onChanged: busy || status == null
                ? null
                : (v) => setState(
                    () => settings = AutomationSettings(
                      due: settings.due,
                      frequency: settings.frequency,
                      hour: v.round(),
                    ),
                  ),
          ),
          FilledButton.icon(
            onPressed: busy || status == null ? null : save,
            icon: const Icon(Icons.schedule),
            label: const Text('Save automation schedule'),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : permission,
            icon: const Icon(Icons.notifications_outlined),
            label: const Text('Notification permission'),
          ),
          const Divider(height: 32),
          Text(
            'Automation status',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notifications allowed'),
            subtitle: Text(
              status == null
                  ? 'Unknown'
                  : status!['allowed'] == true
                  ? 'Yes'
                  : 'No',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Next requested check'),
            subtitle: Text(timestamp('next')),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Last background check'),
            subtitle: Text(timestamp('last')),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Last outcome'),
            subtitle: Text('${status?['outcome'] ?? 'Unknown'}'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Last backup reminder (not upload)'),
            subtitle: Text(
              '${status?['lastBackupNotice'] == null || status?['lastBackupNotice'] == '' ? 'Not recorded' : status!['lastBackupNotice']}',
            ),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh status'),
          ),
          if (busy) const LinearProgressIndicator(),
          if (message.isNotEmpty) Text(message),
          const Divider(height: 32),
          const Text(
            'Android may delay or suppress alarms, especially after force-stop or battery restrictions. Reopen the app and save the schedule if needed. The older generic daily review is independent; disable it in Recovery & reminders if you want only this review. No notification contains amounts, merchant names, notes or task titles.',
          ),
        ],
      ),
    ),
  );
}
