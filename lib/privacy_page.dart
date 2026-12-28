import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ledger_data.dart';
import 'aegis_page.dart';

class PrivacyPage extends StatefulWidget {
  final LedgerStore store;
  const PrivacyPage({super.key, required this.store});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  static const channel = MethodChannel('lifeledger/privacy');
  Map<String, Object?>? status;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
      status = null;
    });
    try {
      final result = await channel.invokeMapMethod<String, Object?>('status');
      if (mounted) {
        setState(() {
          status = result;
        });
      }
    } on PlatformException catch (_) {
      if (mounted) {
        setState(() {
          error = 'Android privacy status unavailable.';
        });
      }
    } on MissingPluginException catch (_) {
      if (mounted) {
        setState(() {
          error = 'Privacy diagnostics require the updated Android APK.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Widget check(String title, bool? enabled, String explanation) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      enabled == true ? Icons.check_circle_outline : Icons.info_outline,
    ),
    title: Text(title),
    subtitle: Text(
      '${enabled == null
          ? 'Unknown'
          : enabled
          ? 'Enabled'
          : 'Not enabled'} — $explanation',
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Life / Privacy')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('AEGIS'),
              subtitle: const Text('Recovery and privacy controls'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AegisPage()),
              ),
            ),
          ),
          Text(
            'Your data, your control.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'Review actual Android protection settings. These checks do not certify database encryption or device integrity.',
          ),
          const Divider(height: 32),
          check(
            'Optional LifeLedger lock',
            widget.store.appLock,
            'Manage device authentication in Data settings.',
          ),
          check(
            'Android screen lock',
            status?['deviceSecure'] as bool?,
            'Device PIN, pattern or password is configured.',
          ),
          check(
            'Screenshot protection',
            status?['secureWindow'] as bool?,
            'Android secure-window flag on the current activity.',
          ),
          check(
            'OS backup disabled',
            status?['backupDisabled'] as bool?,
            'Application manifest flag; not a guarantee against every vendor transfer mechanism.',
          ),
          check(
            'Cleartext network policy blocked',
            status?['cleartextBlocked'] as bool?,
            'Android platform policy; not a full network audit.',
          ),
          const Divider(height: 32),
          const Text(
            'Storage and recovery',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Text(
            'Finance and receipt databases remain app-private but are not separately encrypted. Complete backups use passphrase encryption. Ordinary Excel exports are readable files. No document vault is required.',
          ),
          const SizedBox(height: 12),
          const Text(
            'Keep a verified encrypted backup outside your phone before changing its signing key or clearing app data.',
          ),
          const SizedBox(height: 12),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          OutlinedButton.icon(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh privacy checks'),
          ),
        ],
      ),
    ),
  );
}
