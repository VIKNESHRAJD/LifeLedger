import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'drive_backup.dart';

bool validDriveClientId(String value) =>
    RegExp(r'^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$')
        .hasMatch(value);

// Do not show raw exception descriptions, URLs, tokens, or response bodies.
String driveErrorMessage(Object error, String stage) {
  if (error is DriveFailure) {
    return error.message;
  }
  if (error is FormatException) {
    return 'Archive or response format is unsupported. Check the backup and try again.';
  }
  if (error is GoogleSignInException) {
    final explanation = switch (error.code) {
      GoogleSignInExceptionCode.canceled => 'Cancelled or Android OAuth registration mismatch. Check the package, certificate SHA-1, Web client ID and test user.',
      GoogleSignInExceptionCode.interrupted =>
        'Sign-in was interrupted. Return to LifeLedger and retry.',
      GoogleSignInExceptionCode.clientConfigurationError => 'OAuth client configuration is incorrect. Verify Android and Web clients in the same Cloud project.',
      GoogleSignInExceptionCode.providerConfigurationError => 'Google authentication provider unavailable or misconfigured. Check Google Play services.',
      GoogleSignInExceptionCode.uiUnavailable => 'Google sign-in screen unavailable. Open LifeLedger in the foreground and retry.',
      GoogleSignInExceptionCode.userMismatch =>
        'Google account changed. Disconnect and choose the correct account.',
      _ => 'Google authentication failed. Check OAuth configuration, connectivity and consent.',
    };
    return '$stage [${error.code.name}]: $explanation';
  }
  if (error is TimeoutException || error is http.ClientException) {
    return '$stage: Network unavailable or request timed out. Check internet; refresh history before retrying a backup.';
  }
  return '$stage: Operation failed (${error.runtimeType}). Check network, account setup and passphrase; refresh history before retrying.';
}
