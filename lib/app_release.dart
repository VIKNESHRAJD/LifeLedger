import 'dart:convert';

/// The bundled pubspec is the version source for standard app builds.
/// The Android/desktop build number is deliberately omitted from About.
class AppRelease {
  final String version;
  final String note;
  const AppRelease({required this.version, required this.note});

  String get displayVersion => 'V$version';

  factory AppRelease.fromPubspec(String source) {
    final versions = RegExp(
      r'^version:[ \t]*(\d+\.\d+\.\d+)(?:\+\d+)?[ \t]*\r?$',
      multiLine: true,
    ).allMatches(source).toList();
    final notes = RegExp(
      r'^lifeledger_release_note:[ \t]*("[^\r\n]*")[ \t]*\r?$',
      multiLine: true,
    ).allMatches(source).toList();
    if (versions.length != 1 || notes.length != 1) {
      throw const FormatException('Missing release metadata');
    }
    final note = jsonDecode(notes.single[1]!);
    if (note is! String || note.trim().isEmpty) {
      throw const FormatException('Invalid release note');
    }
    return AppRelease(version: versions.single[1]!, note: note);
  }
}
