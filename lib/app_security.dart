import 'package:material_ui/material_ui.dart';
import 'package:local_auth/local_auth.dart';

const securityDelay = Duration(minutes: 1);
bool shouldRelock(DateTime? backgrounded, DateTime now) =>
    backgrounded != null && now.difference(backgrounded) >= securityDelay;

Future<bool> authenticateDevice() async {
  final auth = LocalAuthentication();
  try {
    if (!await auth.isDeviceSupported() && !await auth.canCheckBiometrics) {
      return false;
    }
    return await auth.authenticate(
      localizedReason: 'Unlock your private LifeLedger records',
      biometricOnly: false,
    );
  } catch (_) {
    return false;
  }
}

class LockedLedger extends StatelessWidget {
  final VoidCallback unlock;
  final bool busy;
  final String? error;
  const LockedLedger({
    super.key,
    required this.unlock,
    required this.busy,
    this.error,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF202D3A),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 64,
                color: Color(0xFFC8E8D8),
              ),
              const SizedBox(height: 20),
              const Text(
                'Your life. Private.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF6F2E9),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Unlock with your Android screen lock or enrolled biometrics.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFF6F2E9)),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: busy ? null : unlock,
                icon: const Icon(Icons.fingerprint),
                label: Text(busy ? 'Authenticating…' : 'Unlock LifeLedger'),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFF8D5C7)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
