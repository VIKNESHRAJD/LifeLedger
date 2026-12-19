import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'elite_analysis.dart';

abstract final class ElitePlatform {
  static const channel = MethodChannel('lifeledger/selene_elite');
  static bool lockEnabled = false;
  static Future<Map<String, dynamic>> status(
    String method, [
    Map<String, Object>? arguments,
  ]) async => Map<String, dynamic>.from(
    (await channel.invokeMapMethod<String, dynamic>(method, arguments))!,
  );
  static Future<bool> auth(String method, [Map<String, Object>? args]) async =>
      await channel.invokeMethod<bool>(method, args) ?? false;
  static Future<void> cancelForecast() async {
    await status('forecast', {'time': 0});
  }

  static Future<void> clearReminders() async {
    await cancelForecast();
    await status('daily', {'enabled': false});
  }
}

/// Separates the entire Selene navigation stack, including editors, from the locked view.
class EliteGate extends StatefulWidget {
  final Widget child;
  const EliteGate({super.key, required this.child});
  @override
  State<EliteGate> createState() => _EliteGateState();
}

class _EliteGateState extends State<EliteGate> with WidgetsBindingObserver {
  final nav = GlobalKey<NavigatorState>();
  bool loading = true, locked = true, failed = false, prompting = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        ElitePlatform.lockEnabled &&
        !prompting &&
        mounted) {
      setState(() => locked = true);
    }
  }

  Future<void> load() async {
    try {
      final status = await ElitePlatform.status('privacy');
      ElitePlatform.lockEnabled = status['locked'] == true;
      if (mounted) {
        setState(() {
          locked = ElitePlatform.lockEnabled;
          loading = false;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
          locked = true;
        });
      }
    }
  }

  Future<void> unlock() async {
    setState(() => prompting = true);
    try {
      final ok = await ElitePlatform.auth('unlock');
      if (ok && mounted) {
        setState(() => locked = false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Device authentication unavailable.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => prompting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading || locked || failed) {
      return Scaffold(
        appBar: AppBar(title: const Text('S E L E N E')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 52),
                const SizedBox(height: 16),
                Text(
                  loading
                      ? 'Opening private space…'
                      : failed
                      ? 'Private space unavailable'
                      : 'Your private space',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (!loading)
                  FilledButton(
                    onPressed: prompting ? null : (failed ? load : unlock),
                    child: Text(failed ? 'Retry' : 'Unlock'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return NavigatorPopHandler<Object?>(
      onPopWithResult: (result) => nav.currentState?.pop(result),
      child: Navigator(
        key: nav,
        onGenerateRoute: (_) =>
            MaterialPageRoute<void>(builder: (_) => widget.child),
      ),
    );
  }
}

class ElitePrivacyPanel extends StatefulWidget {
  final EliteForecast forecast;
  final bool ongoing;
  const ElitePrivacyPanel({
    super.key,
    required this.forecast,
    required this.ongoing,
  });
  @override
  State<ElitePrivacyPanel> createState() => _ElitePrivacyPanelState();
}

class _ElitePrivacyPanelState extends State<ElitePrivacyPanel> {
  Map<String, dynamic>? state, privacy;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = await ElitePlatform.status('status'),
          p = await ElitePlatform.status('privacy');
      ElitePlatform.lockEnabled = p['locked'] == true;
      if (mounted) {
        setState(() {
          state = s;
          privacy = p;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Private controls are unavailable on this build.',
        );
      }
    }
  }

  Future<void> update(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      await load();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Unable to update. Check device settings and try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> daily(bool enabled) async {
    final current = state;
    if (current == null) {
      return;
    }
    final time = enabled
        ? await showTimePicker(
            context: context,
            initialTime: TimeOfDay(
              hour: current['hour'] as int,
              minute: current['minute'] as int,
            ),
          )
        : null;
    if (!mounted || (enabled && time == null)) {
      return;
    }
    await update(() async {
      await ElitePlatform.status('daily', {
        'enabled': enabled,
        'hour': time?.hour ?? 20,
        'minute': time?.minute ?? 0,
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = this.state, privacy = this.privacy;
    final date = widget.ongoing
        ? null
        : widget.forecast.reminderDate(DateTime.now());
    final active =
        state != null &&
        (state['forecast'] as int) > DateTime.now().millisecondsSinceEpoch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
        if (state == null || privacy == null)
          TextButton(
            onPressed: busy ? null : load,
            child: const Text('Refresh private controls'),
          )
        else ...[
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Private-space lock'),
                  subtitle: const Text(
                    'Use biometrics or your device PIN. Locks on return after backgrounding. Unsaved edits may be lost.',
                  ),
                  value: privacy['locked'] == true,
                  onChanged: busy || privacy['available'] != true
                      ? null
                      : (v) => update(() async {
                          final ok = await ElitePlatform.auth('setLock', {
                            'enabled': v,
                          });
                          if (!ok) {
                            throw StateError('Authentication cancelled');
                          }
                          ElitePlatform.lockEnabled = v;
                        }),
                ),
                if (privacy['available'] != true)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Requires Android 11 or later and an enrolled device screen lock.',
                    ),
                  ),
              ],
            ),
          ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Daily check-in'),
                  value: state['daily'] == true,
                  onChanged: busy ? null : daily,
                ),
                if (state['daily'] == true)
                  ListTile(
                    title: const Text('Reminder time'),
                    trailing: Text(
                      TimeOfDay(
                        hour: state['hour'] as int,
                        minute: state['minute'] as int,
                      ).format(context),
                    ),
                    onTap: busy ? null : () => daily(true),
                  ),
                if (state['allowed'] != true)
                  ListTile(
                    title: const Text('Allow notifications'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: busy
                        ? null
                        : () => update(() async {
                            await ElitePlatform.channel.invokeMethod<void>(
                              'permission',
                            );
                          }),
                  ),
                ListTile(
                  title: const Text('Upcoming estimate reminder'),
                  subtitle: Text(
                    active
                        ? 'Scheduled for ${DateTime.fromMillisecondsSinceEpoch(state['forecast'] as int).toLocal().toString().substring(0, 16)}'
                        : date == null
                        ? 'No future reminder date yet'
                        : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} at 9:00 AM',
                  ),
                  trailing: active
                      ? IconButton(
                          tooltip: 'Cancel reminder',
                          icon: const Icon(Icons.close),
                          onPressed: busy
                              ? null
                              : () => update(ElitePlatform.cancelForecast),
                        )
                      : TextButton(
                          onPressed: busy || date == null
                              ? null
                              : () => update(() async {
                                  final local = DateTime(
                                    date.year,
                                    date.month,
                                    date.day,
                                    9,
                                  );
                                  await ElitePlatform.status('forecast', {
                                    'time': local.millisecondsSinceEpoch,
                                  });
                                }),
                          child: const Text('Schedule'),
                        ),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Notifications use generic text and open LifeLedger. Delivery is approximate. A changed period history cancels the one-time reminder.',
                  ),
                ),
              ],
            ),
          ),
        ],
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Health logs remain encrypted on this device. Reminder times and lock preference are separate local settings. No cloud transfers.',
          ),
        ),
      ],
    );
  }
}
