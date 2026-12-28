import 'package:material_ui/material_ui.dart';

import 'app_release.dart';
import 'chronos_adaptive_surface.dart';
import 'personalisation.dart';

class AboutPage extends StatefulWidget {
  final Personalisation preferences;
  const AboutPage({super.key, this.preferences = const Personalisation()});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  AssetBundle? _bundle;
  Future<AppRelease>? _release;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(bundle, _bundle)) {
      _bundle = bundle;
      _release = bundle.loadString('pubspec.yaml').then(AppRelease.fromPubspec);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = widget.preferences.t;
    return Scaffold(
      appBar: AppBar(title: Text(t('About'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
              children: [
                ChronoSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(
                          Icons.account_balance_wallet_outlined,
                          color: theme.colorScheme.onPrimaryContainer,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('LifeLedger', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      FutureBuilder<AppRelease>(
                        future: _release,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Text(t('Release information unavailable.'));
                          }
                          final release = snapshot.data;
                          if (release == null) {
                            return Text(t('Loading release information…'));
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                release.displayVersion,
                                key: const ValueKey('app-version'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const Divider(height: 32),
                              Text(
                                t("What's new"),
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(release.note),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
