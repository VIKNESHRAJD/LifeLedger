import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'chronos_adaptive_model.dart';

class ChronoRepository {
  final File file;
  const ChronoRepository(this.file);
  static Future<ChronoRepository> open() async {
    final dir = await getApplicationSupportDirectory();
    return ChronoRepository(File('${dir.path}/chronos-adaptive-v1.json'));
  }

  Future<ChronoData> read() async {
    if (!await file.exists()) {
      return const ChronoData();
    }
    if (await file.length() > 4 * 1024 * 1024) {
      throw const FormatException('Planner file too large');
    }
    return ChronoData.decode(await file.readAsString());
  }

  Future<void> save(ChronoData next, String expected) async {
    final raw = next.encode();
    ChronoData.decode(raw);
    await file.parent.create(recursive: true);
    final lock = await File('${file.path}.lock').open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      if ((await read()).encode() != expected) {
        throw const FormatException('Planner changed; refresh and retry');
      }
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(raw, flush: true);
      await temp.rename(file.path);
    } finally {
      await lock.close();
    }
  }
}
