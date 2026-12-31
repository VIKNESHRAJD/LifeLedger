import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/bloom_profile.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

void main() {
  final today = DateTime(2026, 12, 16);
  test('Age accounts for upcoming birthday', () {
    expect(const BloomProfile(birthDate: '2004-12-17').age(today), 21);
    expect(const BloomProfile(birthDate: '2004-12-16').age(today), 22);
  });
  test('Invalid calendar days and future dates are rejected', () {
    expect(BloomProfile.date('2026-02-30', today), isNull);
    expect(BloomProfile.date('2027-01-01', today), isNull);
    expect(BloomProfile.date('2004-02-29', today), isNotNull);
  });
  test('Gender does not enable cycle interest automatically', () {
    final p = BloomProfile.fromMap({'version': 1, 'gender': 'Female'}, today);
    expect(p.cycleInterest, isFalse);
  });
  test('Cycle interest is independent of gender', () {
    final p = BloomProfile.fromMap({
      'version': 1,
      'gender': 'Male',
      'cycleInterest': true,
    }, today);
    expect(p.cycleInterest, isTrue);
  });
  test('Profile data is bounded and nickname preferred', () {
    final p = BloomProfile.fromMap({
      'version': 1,
      'name': List.filled(100, 'a').join(),
      'nickname': ' Vikki ',
      'gender': 'invalid',
    }, today);
    expect(p.name.length, 80);
    expect(p.greetingName, 'Vikki');
    expect(p.gender, '');
  });
  test('Optional profile round trip and delete', () async {
    final dir = await Directory.systemTemp.createTemp('bloom-test-');
    try {
      final r = BloomProfileStore(File('${dir.path}/profile.json'));
      expect((await r.read()).name, '');
      await r.save(
        const BloomProfile(
          name: 'Test',
          gender: 'Female',
          birthDate: '2000-02-29',
        ),
      );
      expect((await r.read()).birthDate, '2000-02-29');
      expect((await r.read()).name, 'Test');
      await r.clear();
      expect((await r.read()).name, '');
    } finally {
      await dir.delete(recursive: true);
    }
  });
  test('Neutral light canvas and four distinct accents', () {
    expect(
      Nocturne.theme(false, 'field').scaffoldBackgroundColor,
      const Color(0xFFF5F5F7),
    );
    expect(
      [
        'field',
        'ocean',
        'plum',
        'terracotta',
      ].map((p) => Nocturne.theme(false, p).colorScheme.primary).toSet().length,
      4,
    );
  });
  test('Light foreground contrast', () {
    final t = Nocturne.theme(false, 'field');
    final a = t.colorScheme.onSurface.computeLuminance(),
        b = t.scaffoldBackgroundColor.computeLuminance();
    expect((b + .05) / (a + .05), greaterThanOrEqualTo(4.5));
  });
  test('Clearing secondary profile does not modify primary profile', () async {
    final dir = await Directory.systemTemp.createTemp('two-profiles-');
    try {
      final primary = BloomProfileStore(
        File('${dir.path}/bloom-profile-v1.json'),
      );
      final secondary = BloomProfileStore(
        File('${dir.path}/bloom-profile-v1-secondary.json'),
      );
      await primary.save(
        const BloomProfile(name: 'Primary', nickname: 'First'),
      );
      await secondary.save(const BloomProfile(name: 'Secondary'));
      expect((await secondary.read()).greetingName, 'Secondary');
      await secondary.clear();
      expect((await secondary.read()).name, isEmpty);
      expect((await primary.read()).greetingName, 'First');
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
