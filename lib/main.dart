import 'subscriptions_page.dart';
import 'voice_draft.dart';
import 'voice_page.dart';
import 'account_book.dart';
import 'travel_plans.dart';
import 'prism_style.dart';
import 'open_accessibility.dart';
import 'harmony_ui.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'about_page.dart';
import 'sync_page.dart';
import 'bloom_page.dart';
import 'atlas_appearance.dart';
import 'nexus_shell.dart';
import 'lumen_navigation.dart';
import 'finance_studio_page.dart';
import 'luna_page.dart';
import 'ledger_export.dart';
import 'finance_page.dart';
import 'backup_crypto.dart';
import 'organiser_page.dart';
import 'app_security.dart';
import 'receipt_page.dart';
import 'drive_page.dart';
import 'predictive_page.dart';
import 'personalisation_page.dart';
import 'complete_page.dart';
import 'privacy_page.dart';
import 'automation_page.dart';
import 'report_page.dart';
import 'report_motion.dart';
import 'assistant_page.dart';
import 'nocturne_theme.dart';

part 'ledger_brand.dart';
part 'app_shell.dart';
part 'ledger_widgets.dart';
part 'ledger_dialogs.dart';

const ink = Color(0xFF202D3A);

String money(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(paise / 100);
String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);
String shortDate(String s) => DateFormat('dd MMM').format(DateTime.parse(s));
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LifeLedgerApp(store: LedgerStore()));
}

class LifeLedgerApp extends StatefulWidget {
  final LedgerStore store;
  const LifeLedgerApp({super.key, required this.store});
  @override
  State<LifeLedgerApp> createState() => _LifeLedgerAppState();
}

class _LifeLedgerAppState extends State<LifeLedgerApp>
    with WidgetsBindingObserver {
  bool ready = false, locked = false, authBusy = false;
  Object? error;
  String? authError;
  final _lockGuard = AppLockGuard();
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _lockGuard.background(DateTime.now());
    }
    if (state == AppLifecycleState.resumed &&
        _lockGuard.resume(DateTime.now())) {
      if (ready && widget.store.appLock) {
        lockNow();
      } else {
        _lockGuard.invalidate();
      }
    }
  }

  void lockNow() {
    if (mounted && widget.store.appLock) {
      _lockGuard.invalidate();
      setState(() {
        locked = true;
        authError = null;
      });
    }
  }

  Future<void> unlock() async {
    if (authBusy) {
      return;
    }
    final generation = _lockGuard.generation;
    setState(() => authBusy = true);
    final ok = await authenticateDevice();
    if (mounted) {
      final accepted = ok && _lockGuard.accepts(generation, DateTime.now());
      setState(() {
        authBusy = false;
        locked = !accepted;
        authError = accepted
            ? null
            : ok
            ? 'Authentication expired. Unlock again.'
            : 'Authentication unsuccessful. Check your Android screen lock and try again.';
      });
    }
  }

  Future<bool> changeLock(bool value) async {
    if (authBusy) {
      return false;
    }
    final generation = _lockGuard.generation;
    setState(() => authBusy = true);
    try {
      final ok = await authenticateDevice();
      if (!mounted) return false;
      if (!ok || !_lockGuard.accepts(generation, DateTime.now())) {
        if (widget.store.appLock) {
          lockNow();
        }
        return false;
      }
      await widget.store.setAppLock(value);
      return true;
    } finally {
      if (mounted) {
        setState(() => authBusy = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(refresh);
    load();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> load() async {
    setState(() {
      error = null;
      ready = false;
    });
    try {
      await Future.wait([
        widget.store.open(),
        Future<void>.delayed(
          WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 480),
        ),
      ]);
      if (mounted) {
        setState(() {
          ready = true;
          locked = widget.store.appLock;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(refresh);
    super.dispose();
  }

  ThemeData theme(bool dark, {bool highContrast = false}) =>
      AtlasAppearance.apply(
        Nocturne.theme(dark, widget.store.personalisation.palette),
        dark,
        highContrast
            ? AtlasStyle(
                palette: AtlasAppearance.style.value.palette,
                glass: false,
              )
            : null,
      );
  @override
  Widget build(BuildContext context) => AtlasThemeHost(
    builder: (_) => MaterialApp(
      title: 'LifeLedger',
      debugShowCheckedModeBanner: false,
      theme: theme(false),
      darkTheme: theme(true),
      highContrastTheme: theme(false, highContrast: true),
      highContrastDarkTheme: theme(true, highContrast: true),
      themeMode: widget.store.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final p = widget.store.personalisation;
        final media = MediaQuery.of(context);
        final content = ready && locked
            ? LockedLedger(unlock: unlock, busy: authBusy, error: authError)
            : child!;
        return PersonalisationScope(
          preferences: p,
          child: MediaQuery(
            data: p.textScale == 1
                ? media
                : media.copyWith(
                    textScaler: TextScaler.linear(
                      media.textScaler.scale(14) / 14 * p.textScale,
                    ),
                  ),
            child: content,
          ),
        );
      },
      home: AnimatedSwitcher(
        duration:
            WidgetsBinding
                .instance
                .platformDispatcher
                .accessibilityFeatures
                .disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: ready
            ? LedgerShell(
                key: const ValueKey('ledger'),
                store: widget.store,
                onSecurity: changeLock,
                onLockNow: lockNow,
              )
            : Splash(key: const ValueKey('splash'), error: error, retry: load),
      ),
    ),
  );
}
