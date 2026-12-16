import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'assistant_context.dart';

// Opt-in only. Kept outside ledger and recovery archives; not application-encrypted.
class AssistantMemory {
  final File file;
  AssistantMemory(this.file);
  static Future<AssistantMemory> open() async {
    final dir = await getApplicationSupportDirectory();
    return AssistantMemory(File('${dir.path}/assistant-history-v1.json'));
  }

  File get temporary => File('${file.path}.tmp');
  Future<bool> enabled() => file.exists();
  Future<List<AssistantTurn>> read() async {
    if (!await file.exists()) return [];
    if (await file.length() > 2 * 1024 * 1024) {
      throw const FormatException('History exceeds limit');
    }
    final data = jsonDecode(await file.readAsString());
    if (data is! Map ||
        data['version'] != 1 ||
        data['turns'] is! List ||
        (data['turns'] as List).length > assistantHistoryLimit) {
      throw const FormatException('Invalid conversation history');
    }
    return (data['turns'] as List).map(AssistantTurn.fromJson).toList();
  }

  Future<void> write(List<AssistantTurn> turns) async {
    final recent = turns.length > assistantHistoryLimit
        ? turns.sublist(turns.length - assistantHistoryLimit)
        : turns;
    await file.parent.create(recursive: true);
    await temporary.writeAsString(
      jsonEncode({
        'version': 1,
        'turns': recent.map((e) => e.toJson()).toList(),
      }),
      flush: true,
    );
    await temporary.rename(file.path);
  }

  Future<void> disable() async {
    if (await temporary.exists()) await temporary.delete();
    if (await file.exists()) await file.delete();
  }
}
