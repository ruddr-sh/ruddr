import 'dart:io';

/// Writes [text] to [path] whole, through a part file beside it, its
/// folder made first: a read finds the text that was there or the new
/// one, never part of it (Roles, S337).
Future<void> writeFileWhole(String path, String text) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final part = File('$path.part');
  await part.writeAsString(text, flush: true);
  await part.rename(path);
}
