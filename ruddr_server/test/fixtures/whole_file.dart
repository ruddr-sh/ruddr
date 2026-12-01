import 'dart:io';

/// Writes [contents] to [path] whole: to a hidden name of its own beside
/// it, then renamed into place, as the server writes its port
/// (`_writePort`), so a test that waits for [path] to exist reads all of
/// it, never a file made but not yet written (L291). A rename within a
/// folder is one step: the file is either not there or all there.
Future<void> writeWhole(String path, String contents) async {
  final file = File(path);
  final part = File('${file.parent.path}/.${file.uri.pathSegments.last}.part');
  await part.writeAsString(contents, flush: true);
  await part.rename(path);
}
