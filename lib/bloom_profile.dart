import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Optional personal details, separate from ledger backups and Relay.
class BloomProfile {
  final String name, nickname, gender, birthDate, occupation, interests;
  final bool cycleInterest;
  const BloomProfile({
    this.name = '',
    this.nickname = '',
    this.gender = '',
    this.birthDate = '',
    this.occupation = '',
    this.interests = '',
    this.cycleInterest = false,
  });
  static const genders = ['', 'Male', 'Female', 'Other', 'Prefer not to say'];
  static DateTime? date(String value, DateTime now) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
    final d = DateTime.tryParse(value);
    if (d == null ||
        d.toIso8601String().substring(0, 10) != value ||
        d.year < 1900 ||
        d.isAfter(DateTime(now.year, now.month, now.day))) {
      return null;
    }
    return d;
  }

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, "0")}-${d.month.toString().padLeft(2, "0")}-${d.day.toString().padLeft(2, "0")}';
  int? age(DateTime now) {
    final d = date(birthDate, now);
    if (d == null) return null;
    return now.year -
        d.year -
        ((now.month < d.month || (now.month == d.month && now.day < d.day))
            ? 1
            : 0);
  }

  String get greetingName => nickname.isNotEmpty ? nickname : name;
  Map<String, Object> toMap() => {
    'version': 1,
    'name': name,
    'nickname': nickname,
    'gender': gender,
    'birthDate': birthDate,
    'occupation': occupation,
    'interests': interests,
    'cycleInterest': cycleInterest,
  };
  factory BloomProfile.fromMap(Object? value, DateTime now) {
    if (value is! Map || value['version'] != 1) {
      throw const FormatException('Unsupported profile');
    }
    String field(String key, int limit) {
      final v = value[key];
      if (v is! String) return '';
      return String.fromCharCodes(v.trim().runes.take(limit));
    }

    final gender = field('gender', 30), dob = field('birthDate', 10);
    return BloomProfile(
      name: field('name', 80),
      nickname: field('nickname', 40),
      gender: genders.contains(gender) ? gender : '',
      birthDate: date(dob, now) == null ? '' : dob,
      occupation: field('occupation', 80),
      interests: field('interests', 300),
      cycleInterest: value['cycleInterest'] == true,
    );
  }
}

class BloomProfileStore {
  final File file;
  BloomProfileStore(this.file);
  static Future<BloomProfileStore> open({bool second = false}) async {
    final dir = await getApplicationSupportDirectory();
    return BloomProfileStore(
      File('${dir.path}/bloom-profile-v${second ? '1-secondary' : '1'}.json'),
    );
  }

  File get temporary => File('${file.path}.tmp');
  Future<BloomProfile> read() async {
    if (!await file.exists()) return const BloomProfile();
    if (await file.length() > 16384) {
      throw const FormatException('Profile exceeds supported size');
    }
    return BloomProfile.fromMap(
      jsonDecode(await file.readAsString()),
      DateTime.now(),
    );
  }

  Future<void> save(BloomProfile value) async {
    final clean = BloomProfile.fromMap(value.toMap(), DateTime.now());
    await file.parent.create(recursive: true);
    await temporary.writeAsString(jsonEncode(clean.toMap()), flush: true);
    await temporary.rename(file.path);
  }

  Future<void> clear() async {
    if (await temporary.exists()) await temporary.delete();
    if (await file.exists()) await file.delete();
  }
}
