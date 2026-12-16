import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'backup_crypto.dart';
import 'drive_backup.dart';
import 'drive_diagnostics.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'vault_data.dart';

class DrivePage extends StatefulWidget {
  final LedgerStore store;
  const DrivePage({super.key, required this.store});
  @override
  State<DrivePage> createState() => _DrivePageState();
}

class _DrivePageState extends State<DrivePage> with WidgetsBindingObserver {
  static Future<void>? _initialization;
  final _google = GoogleSignIn.instance;
  final _vault = VaultRepository();
  GoogleSignInAccount? account;
  List<DriveBackup> history = [];
  bool busy = false, foreground = true, loaded = false, driveReady = false;
  String connectionStage = 'Connect';
  int interval = 0;
  String? _sessionPassword;
  Timer? _timer;
  String status = 'Connect your Google account to begin.';
  bool get armed => _sessionPassword != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInterval();
  }

  Future<void> _loadInterval() async {
    try {
      final value = await widget.store.readDriveInterval();
      if (mounted) {
        setState(() {
          interval = value;
          loaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loaded = true;
          status =
              'Could not read saved schedule. Manual backup remains available.';
        });
      }
    }
  }

  @override
  void dispose() {
    _stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _sessionPassword = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      foreground = false;
      if (armed && mounted) {
        setState(() {
          _stop();
          status = 'Schedule paused because the app left the foreground.';
        });
      }
    } else if (state == AppLifecycleState.resumed) {
      foreground = true;
    }
  }

  bool get active => mounted && foreground;
  void _requireActive() {
    if (!active) {
      throw const DriveFailure('Return to Backup Centre to continue.');
    }
  }

  void message(String text) {
    if (mounted) {
      setState(() => status = text);
    }
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await work();
    } catch (e) {
      if (mounted) {
        setState(() {
          _stop();
          status = driveErrorMessage(e, connectionStage);
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  // Interactive Android account selection and consent can temporarily pause Flutter.
  // Only this connection flow waits for resume; ordinary backup actions still require foreground.
  Future<void> _afterGoogleUi() async {
    for (var i = 0; mounted && !foreground && i < 30; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    _requireActive();
  }

  Future<T> _withToken<T>(
    GoogleSignInAccount user,
    String token,
    Future<T> Function(DriveBackupApi) work,
  ) async {
    _requireActive();
    final client = http.Client();
    try {
      return await work(DriveBackupApi(client, token));
    } on DriveFailure catch (e) {
      if (e.statusCode == 401) {
        // Never retry an upload or a restore automatically.
        try {
          await user.authorizationClient.clearAuthorizationToken(
            accessToken: token,
          );
        } catch (_) {
          /* preserve original failure */
        }
        if (mounted) {
          setState(() {
            driveReady = false;
            history = [];
          });
        }
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<T> _api<T>(Future<T> Function(DriveBackupApi) work) async {
    final user = account;
    if (user == null || !driveReady) {
      throw const DriveFailure('Connect and verify Drive access first.');
    }
    final authorization = await user.authorizationClient.authorizationForScopes(
      const [driveScope],
    );
    if (authorization == null) {
      if (mounted) {
        setState(() {
          driveReady = false;
          history = [];
        });
      }
      throw const DriveFailure(
        'Drive consent is missing or expired. Tap Retry Drive access.',
      );
    }
    return _withToken(user, authorization.accessToken, work);
  }

  Future<void> connect() => run(() async {
    connectionStage = 'Build configuration';
    if (!validDriveClientId(driveClientId)) {
      throw const DriveFailure(
        'LL-OAUTH-01: Web OAuth client ID missing or invalid in this APK. Rebuild with build_drive_apk.sh. Manual backups still work.',
      );
    }
    connectionStage = 'Google initialization';
    message('Initializing Google sign-in…');
    _initialization ??= _google.initialize(serverClientId: driveClientId);
    try {
      await _initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
    _requireActive();
    if (!_google.supportsAuthenticate()) {
      throw const DriveFailure(
        'Google sign-in is unavailable on this device. Check Google Play services.',
      );
    }
    connectionStage = 'Account selection';
    message('Select your Google account…');
    final user = account ?? await _google.authenticate();
    await _afterGoogleUi();
    setState(() {
      account = user;
      driveReady = false;
      history = [];
    });
    connectionStage = 'Drive consent';
    message('Checking Drive permission…');
    final granted =
        await user.authorizationClient.authorizationForScopes(const [
          driveScope,
        ]) ??
        await user.authorizationClient.authorizeScopes(const [driveScope]);
    await _afterGoogleUi();
    connectionStage = 'Drive API connection';
    message('Verifying access to your private Drive folder…');
    // Use the token returned by the actual consent flow, not a second lookup.
    final rows = await _withToken(
      user,
      granted.accessToken,
      (api) => api.list(),
    );
    if (mounted) {
      setState(() {
        driveReady = true;
        history = rows;
        status = 'Connected. ${rows.length} encrypted cloud archive(s).';
      });
    }
    connectionStage = 'Backup operation';
  });
  Future<void> disconnect() => run(() async {
    _stop();
    // Clear local UI even if sign-out fails; remote archives are not deleted.
    setState(() {
      account = null;
      driveReady = false;
      history = [];
    });
    connectionStage = 'Sign out';
    await _google.signOut();
    message(
      'Signed out. Existing Drive archives remain in your Google account.',
    );
  });
  Future<void> _refresh() async {
    final rows = await _api((api) => api.list());
    if (mounted) {
      setState(() {
        history = rows;
        status = '${rows.length} encrypted cloud archive(s).';
      });
    }
  }

  Future<String?> password(String title, {required bool creating}) =>
      showDialog<String>(
        context: context,
        builder: (_) => _DrivePassword(title: title, creating: creating),
      );
  Future<bool> confirm(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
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
      ) ??
      false;
  Future<void> _upload(BackupKind kind, String envelope) async {
    _requireActive();
    final item = await _api((api) => api.upload(kind, envelope));
    if (mounted) {
      setState(() {
        history = [item, ...history.where((e) => e.id != item.id)];
        status =
            '${kind == BackupKind.ledger ? 'Finance & organiser' : 'Legacy document archive'} backup uploaded.';
      });
    }
  }

  Future<void> backupLedger() => run(() async {
    final pass = await password('Encrypt financial backup', creating: true);
    if (pass == null) {
      return;
    }
    _requireActive();
    final envelope = await encryptBackup(widget.store.backup(), pass);
    await _upload(BackupKind.ledger, envelope);
  });

  Future<void> changeInterval(int value) => run(() async {
    _stop();
    await widget.store.setDriveInterval(value);
    if (mounted) {
      setState(() {
        interval = value;
        status = value == 0 ? 'Schedule disabled.' : 'Schedule saved. Connect and start a session to check for due backups.';
      });
    }
  });
  Future<void> _checkDue() async {
    final pass = _sessionPassword;
    if (pass == null || !active || interval == 0) {
      return;
    }
    final rows = await _api((api) => api.list());
    if (!active || _sessionPassword != pass) {
      return;
    }
    setState(() => history = rows);
    final now = DateTime.now().toUtc();
    var uploaded = false;
    if (backupDue(latestOf(rows, BackupKind.ledger), now, interval)) {
      final envelope = await encryptBackup(widget.store.backup(), pass);
      if (!active || _sessionPassword != pass) {
        return;
      }
      await _upload(BackupKind.ledger, envelope);
      uploaded = true;
    }
    if (!active || _sessionPassword != pass) {
      return;
    }
    if (active && armed) {
      message(
        uploaded
            ? 'Scheduled backup completed.'
            : 'No backups due. Schedule session active.',
      );
    }
  }

  Future<void> arm() => run(() async {
    if (interval == 0) {
      return;
    }
    if (!await confirm(
      'Start backup session?',
      'LifeLedger will check Drive now and every 15 minutes while this screen is open and the app is in the foreground. Due financial and organiser records only will be uploaded. Backups are separate and never automatically restored. The session stops when you leave the screen or background the app.',
    )) {
      return;
    }
    if (!active) {
      return;
    }
    final pass = await password('Backup session passphrase', creating: true);
    if (pass == null || !active) {
      return;
    }
    setState(() => _sessionPassword = pass);
    await _checkDue();
    if (active && armed) {
      _timer = Timer.periodic(const Duration(minutes: 15), (_) {
        if (armed && active && !busy) {
          unawaited(run(_checkDue));
        }
      });
    }
  });
  Future<void> downloadCopy(DriveBackup row) => run(() async {
    final envelope = await _api((api) => api.download(row));
    _requireActive();
    final ok = await saveDocument(
      row.filename,
      'application/json',
      utf8.encode(envelope),
    );
    if (ok) {
      message('Encrypted recovery copy exported.');
    }
  });
  Future<void> restore(DriveBackup row) => run(() async {
    // Do not keep an armed session while replacing local records.
    setState(_stop);
    final envelope = await _api((api) => api.download(row));
    _requireActive();
    final pass = await password('Original archive passphrase', creating: false);
    if (pass == null || !active) {
      return;
    }
    if (row.kind == BackupKind.ledger) {
      final clear = await decryptBackup(envelope, pass);
      final snapshot = LedgerSnapshot.decode(clear);
      _requireActive();
      if (!await confirm(
        'Replace financial & organiser data?',
        'This archive contains ${snapshot.entries.length} ledger entries and ${snapshot.organiser.length} organiser items. Restoring replaces all current finance and organiser records, not receipt images or legacy documents. Make a separate backup of current data first.',
      )) {
        return;
      }
      _requireActive();
      await widget.store.restoreSnapshot(snapshot);
    } else {
      final docs = await unsealVault(envelope, pass);
      _requireActive();
      final existing = await _vault.read();
      if (existing != null) {
        _requireActive();
        final current = await password(
          'Current legacy archive passphrase',
          creating: false,
        );
        if (current == null || !active) {
          return;
        }
        await unsealVault(existing, current);
      }
      _requireActive();
      if (!await confirm(
        'Restore legacy document archive?',
        'Restore ${docs.length} documents and replace the stored legacy archive? The restored legacy archive will use the archive’s original passphrase. Finance and organiser records are unchanged. Back up your current legacy archive first.',
      )) {
        return;
      }
      _requireActive();
      if (await _vault.read() != existing) {
        throw const DriveFailure('Legacy archive changed; restore cancelled.');
      }
      _requireActive();
      await _vault.write(envelope);
    }
    message(
      'Archive restored. Local data was replaced only after validation and confirmation.',
    );
  });
  String when(DateTime date) => date.toLocal().toString().substring(0, 16);
  @override
  Widget build(BuildContext context) {
    final linked = driveReady && account != null;
    final signedIn = account != null;
    final latest = latestOf(history, BackupKind.ledger);
    final vaultLatest = latestOf(history, BackupKind.vault);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Data / Backup centre')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Keep a second copy.',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your phone remains the primary record. Only encrypted archives are sent to your personal Google Drive.',
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF202D3A),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'GOOGLE DRIVE / PRIVATE',
                      style: TextStyle(
                        color: Color(0xFFC8E8D8),
                        letterSpacing: 1.5,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      signedIn ? account!.email : 'Not connected',
                      style: const TextStyle(
                        color: Color(0xFFF6F2E9),
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      latest == null
                          ? 'Finance backup: none'
                          : 'Finance backup: ${when(latest)}',
                      style: const TextStyle(color: Color(0xFFC8E8D8)),
                    ),
                    Text(
                      vaultLatest == null
                          ? 'Legacy archive: none'
                          : 'Legacy archive: ${when(vaultLatest)}',
                      style: const TextStyle(color: Color(0xFFC8E8D8)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                linked
                    ? 'Drive API verified'
                    : signedIn
                    ? 'Account selected; Drive access not verified'
                    : 'Google account not selected',
              ),
              Text(
                validDriveClientId(driveClientId)
                    ? 'Web client ID present in this build (not proof of valid registration).'
                    : 'Web client ID missing or malformed. Rebuild with build_drive_apk.sh.',
              ),
              if (!linked)
                FilledButton.icon(
                  onPressed: busy ? null : connect,
                  icon: const Icon(Icons.cloud_outlined),
                  label: Text(
                    signedIn ? 'Retry Drive access' : 'Connect Google account',
                  ),
                ),
              if (signedIn)
                OutlinedButton(
                  onPressed: busy ? null : disconnect,
                  child: const Text('Disconnect account'),
                ),
              const Text(
                'If sign-in fails: check Android package and signing SHA-1, Web client ID, Drive API and test-user access. No client secret is needed.',
              ),
              if (busy) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(status),
              const Divider(height: 32),
              const Text(
                'Backup now',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Finance & organiser'),
                subtitle: const Text('New encrypted snapshot'),
                onTap: busy || !linked ? null : backupLedger,
              ),
              const Divider(height: 32),
              const Text(
                'Backup schedule',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              DropdownButton<int>(
                value: interval,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Off')),
                  DropdownMenuItem(value: 1, child: Text('Daily')),
                  DropdownMenuItem(value: 7, child: Text('Weekly')),
                ],
                onChanged: busy || !loaded
                    ? null
                    : (value) {
                        if (value != null) {
                          unawaited(changeInterval(value));
                        }
                      },
              ),
              const Text(
                'Checks while this screen is open. No unattended background backup; passphrase is held only for this session.',
              ),
              const SizedBox(height: 8),
              if (armed)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          _stop();
                          status = 'Schedule session stopped.';
                        }),
                  child: const Text('Stop backup session'),
                )
              else
                FilledButton.icon(
                  onPressed: busy || !linked || interval == 0 ? null : arm,
                  icon: const Icon(Icons.schedule),
                  label: const Text('Start scheduled session'),
                ),
              const Divider(height: 32),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recovery history',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh history',
                    onPressed: busy || !linked ? null : () => run(_refresh),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              if (history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No archives loaded.'),
                ),
              for (final row in history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    row.kind == BackupKind.vault
                        ? Icons.lock_outline
                        : Icons.description_outlined,
                  ),
                  title: Text(
                    row.kind == BackupKind.vault
                        ? 'Legacy document archive'
                        : 'Finance & organiser',
                  ),
                  subtitle: Text(
                    '${when(row.created)} · ${(row.size / 1024).toStringAsFixed(1)} KiB',
                  ),
                  trailing: PopupMenuButton<String>(
                    enabled: !busy && linked,
                    onSelected: (action) {
                      if (action == 'restore') {
                        unawaited(restore(row));
                      } else {
                        unawaited(downloadCopy(row));
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'restore',
                        child: Text('Restore to phone'),
                      ),
                      PopupMenuItem(
                        value: 'download',
                        child: Text('Export encrypted copy'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              const Text(
                'Archives use Drive application data (hidden in My Drive). They do not sync edits between devices. Disconnecting does not remove stored backups. Manual export to visible Google Drive files remains in Data.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrivePassword extends StatefulWidget {
  final String title;
  final bool creating;
  const _DrivePassword({required this.title, required this.creating});
  @override
  State<_DrivePassword> createState() => _DrivePasswordState();
}

class _DrivePasswordState extends State<_DrivePassword> {
  final form = GlobalKey<FormState>(),
      first = TextEditingController(),
      second = TextEditingController();
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.creating
                  ? 'Use a strong passphrase (12+ characters). Keep it somewhere safe; LifeLedger cannot recover it.'
                  : 'Enter the passphrase originally used for this archive.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: first,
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
                controller: second,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) =>
                    v != first.text ? 'Passphrases do not match' : null,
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
            Navigator.pop(context, first.text);
          }
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
