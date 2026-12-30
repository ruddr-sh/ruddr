import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// What a command printed so far, as a view of it has it (S976): the end of it,
/// and the byte it begins at.
typedef PrintedEnd = ({String text, int from});

/// How much of what a command printed goes to a view of it, in bytes.
const printedCut = 64 * 1024;

/// The file [named], as an agent's record names what a command prints to, where
/// it's under [root], the folder that agent's program writes these in, and stays
/// there once every link is followed (S976): a file a link leads to anywhere
/// else is never read. Null for that one, and for one that isn't there.
Future<File?> outputFileIn(String root, String named) async {
  if (!named.startsWith('$root/')) return null;
  try {
    final real = await File(named).resolveSymbolicLinks();
    final base = await Directory(root).resolveSymbolicLinks();
    // As it's named, under the folder's own place: no link on the way.
    return real == '$base${named.substring(root.length)}' ? File(real) : null;
  } on FileSystemException {
    return null;
  }
}

/// The end of what [file] holds, [length] bytes of it ([printedEndOf]).
Future<PrintedEnd> printedEndIn(File file, int length) async {
  final start = max(0, length - printedCut);
  // With the byte before, which says whether a line starts there.
  final before = start == 0 ? 0 : 1;
  final raf = await file.open();
  try {
    await raf.setPosition(start - before);
    final bytes = await raf.read(length - start + before);
    return _cut(bytes, start: start - before, isAll: start == 0);
  } finally {
    await raf.close();
  }
}

/// The end of [printed], what a command printed in all, at most [printedCut]
/// bytes of it: from the start of a line, or of a character where one line is
/// longer than that.
PrintedEnd printedEndOf(String printed) {
  final bytes = utf8.encode(printed);
  final start = max(0, bytes.length - printedCut);
  final before = start == 0 ? 0 : 1;
  return _cut(
    Uint8List.sublistView(bytes, start - before),
    start: start - before,
    isAll: start == 0,
  );
}

/// [bytes], which begin at the byte [start]: all of them where that [isAll] it
/// printed, else from the first line that starts after their first byte, or the
/// first character.
PrintedEnd _cut(Uint8List bytes, {required int start, required bool isAll}) {
  var from = 0;
  if (!isAll) {
    final line = bytes.indexOf(0x0a) + 1;
    if (line > 0 && line < bytes.length) {
      from = line;
    } else {
      from = 1;
      // Past what's left of a character cut in two.
      while (from < bytes.length && bytes[from] & 0xc0 == 0x80) {
        from++;
      }
    }
  }
  return (
    text: utf8.decode(
      Uint8List.sublistView(bytes, from),
      allowMalformed: true,
    ),
    from: start + from,
  );
}
