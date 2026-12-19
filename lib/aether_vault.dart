import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class AetherVault {
  static const channel = MethodChannel('lifeledger/aether');
  static const prefix = 'LLG1.';
  static Future<String> crypt(
    String method,
    String domain,
    String value,
  ) async => (await channel.invokeMethod<String>(method, {
    'domain': domain,
    'value': value,
  }))!;
  static Future<String> journal(String raw) async {
    if (!Platform.isAndroid) {
      return raw;
    }
    final encoded = await crypt('seal', 'journal.v1', raw);
    if (await crypt('open', 'journal.v1', encoded) != raw) {
      throw const FormatException('Cannot verify journal');
    }
    return '$prefix$encoded';
  }

  static Future<String> unseal(String raw) async {
    if (!raw.startsWith(prefix)) {
      return raw;
    }
    return crypt('open', 'journal.v1', raw.substring(prefix.length));
  }

  static Future<String> notes(String raw, {required bool writing}) async {
    final book = jsonDecode(raw) as Map<String, dynamic>;
    final rows = book['notes'] as List;
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i] as Map<String, dynamic>;
      final id = row['id'] as String;
      if (writing && row['encrypted'] == true) {
        rows[i] = {
          'id': id,
          'sealedV1': await crypt('seal', 'note.v1.$id', jsonEncode(row)),
        };
      } else if (!writing && row.containsKey('sealedV1')) {
        final clear = jsonDecode(
          await crypt('open', 'note.v1.$id', row['sealedV1'] as String),
        ) as Map<String, dynamic>;
        if (clear['id'] != id || clear['encrypted'] != true) {
          throw const FormatException('Invalid protected note');
        }
        rows[i] = clear;
      } else if (!writing && row['encrypted'] == true) {
        throw const FormatException('Missing note protection');
      }
    }
    return jsonEncode(book);
  }
}
