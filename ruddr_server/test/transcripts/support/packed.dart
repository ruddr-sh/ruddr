import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZstdDecoder, ZstdEncoder;

/// Packs the transcript at [path] away, as Codex 0.180.0 does one it hasn't
/// written in a week (S780's probe): one zstd frame beside it that states
/// how long it is, with its date, and then the file goes.
Future<void> packsAway(String path) async {
  final written = File(path);
  await packedAs(
    path,
    ZstdEncoder().encodeBytes(await written.readAsBytes()),
    at: await written.lastModified(),
  );
  await written.delete();
}

/// Leaves [bytes] as the packed file of the transcript at [path], written
/// at [at].
Future<void> packedAs(String path, Uint8List bytes, {DateTime? at}) async {
  final packed = File('$path.zst');
  await packed.writeAsBytes(bytes);
  if (at != null) await packed.setLastModified(at);
}

/// Writes the transcript at [path] again from its packed file, as Codex
/// does as its session is resumed: the same bytes, and then the packed one
/// goes.
void writesAgain(String path) {
  final packed = File('$path.zst');
  final bytes = ZstdDecoder().decodeBytes(packed.readAsBytesSync());
  File('$path.new')
    ..writeAsBytesSync(bytes)
    ..renameSync(path);
  packed.deleteSync();
}
