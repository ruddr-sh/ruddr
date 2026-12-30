import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';

/// A file of a diff between two commits, as git's raw record and its patch
/// give it (S115).
final class DiffFile {
  DiffFile({
    required this.status,
    required this.path,
    required this.from,
    required this.oldBlob,
    required this.newBlob,
    required this.binary,
    required this.hunks,
    this.cut = false,
  });

  /// git's letter for what happened to it: `A`, `M`, `D`, `R`, `C` or `T`.
  final String status;

  /// Its path at the second commit; a removed file's at the first.
  final String path;

  /// A renamed or copied file's path at the first commit.
  final String? from;

  /// Its blobs at each end, the zeros for none.
  final String oldBlob;
  final String newBlob;

  /// Whether git read it as binary, so its patch shows no lines.
  final bool binary;

  final List<DiffHunk> hunks;

  /// Whether its patch ran past what a read holds of one file
  /// ([PatchBlocks]; S202), so none of its lines was kept: it has no
  /// hunks.
  final bool cut;
}

/// A hunk of a [DiffFile]'s patch.
final class DiffHunk {
  DiffHunk({
    required this.oldStart,
    required this.oldCount,
    required this.newStart,
    required this.newCount,
    required this.lines,
  });

  final int oldStart;
  final int oldCount;
  final int newStart;
  final int newCount;
  final List<DiffLine> lines;
}

/// A line of a [DiffHunk], with its numbers at each end it's at.
final class DiffLine {
  DiffLine(this.kind, this.text, {this.oldLine, this.newLine});

  final ReviewLineKind kind;
  final String text;
  final int? oldLine;
  final int? newLine;
}

/// The arguments that make git's list of a diff's files read the same
/// whatever its configuration says: no colour, external diff or text
/// conversion, the prefixes git ships with, renames found. None of them
/// says how a patch reads: one that does, as `--unified`, has git write the
/// patch after the list, and read every file for it (S690).
const listArguments = [
  '--no-color',
  '--no-ext-diff',
  '--no-textconv',
  '--no-relative',
  '--src-prefix=a/',
  '--dst-prefix=b/',
  '--find-renames',
];

/// The arguments that make git's patch of a diff read the same whatever its
/// configuration says: its list's ([listArguments]), and [context] lines
/// around each change, as git ships with, its hunks never joined past them.
List<String> patchArguments({int context = 3}) => [
  ...listArguments,
  '--unified=$context',
  '--inter-hunk-context=0',
];

/// The files of a diff, from [raw], git's `--raw -z --no-abbrev` records,
/// and [patch], its patch of the same diff, whose blocks come in the same
/// order: one per record, or two for a type change (`T`), a removal and an
/// addition.
List<DiffFile> parseDiff(String raw, String patch) =>
    parseDiffBlocks(raw, patchBlocksOf(patch));

/// The files of a diff, as [parseDiff] reads them, from [raw] and the lines
/// of each of its patch's [blocks], in order; a block null for one cut
/// ([PatchBlocks]), whose file comes [DiffFile.cut], with no hunks.
List<DiffFile> parseDiffBlocks(String raw, List<List<String>?> blocks) =>
    _filesOf(_rawRecordsOf(raw), blocks);

/// The files of [records], each with its blocks from [blocks], in order,
/// as [parseDiffBlocks] reads them.
List<DiffFile> _filesOf(
  List<_RawRecord> records,
  List<List<String>?> blocks,
) {
  final files = <DiffFile>[];
  var next = 0;
  for (final record in records) {
    final taken = <List<String>?>[];
    final count = record.status == 'T' ? 2 : 1;
    for (var i = 0; i < count && next < blocks.length; i++) {
      taken.add(blocks[next++]);
    }
    final whole = [for (final block in taken) ?block];
    final cut = whole.length < taken.length;
    files.add(
      DiffFile(
        status: record.status,
        path: record.path,
        from: record.from,
        oldBlob: record.oldBlob,
        newBlob: record.newBlob,
        binary: !cut && whole.any(_isBinary),
        hunks: cut ? const [] : [for (final block in whole) ..._hunksOf(block)],
        cut: cut,
      ),
    );
  }
  return files;
}

/// [listed]'s files, a diff's as [parseRawLeading] lists them, each with
/// the hunks of its blocks of [blocks], the diff's whole patch's in
/// [listed]'s order as [PatchBlocks] cuts them (S606), as [parseDiffBlocks]
/// reads them: decoded one file at a time, so no more than one file's lines
/// are ever held at once. One [read] says no to comes as [listed] gives it,
/// none of its blocks decoded.
Iterable<DiffFile> diffFilesOf(
  List<DiffFile> listed,
  List<Uint8List?> blocks, {
  required bool Function(DiffFile file) read,
}) sync* {
  var next = 0;
  for (final file in listed) {
    final taken = <Uint8List?>[];
    final count = file.status == 'T' ? 2 : 1;
    for (var i = 0; i < count && next < blocks.length; i++) {
      taken.add(blocks[next++]);
    }
    if (!read(file)) {
      yield file;
      continue;
    }
    final whole = [
      for (final block in taken)
        if (block != null) blockLinesOf(_utf8.decode(block)),
    ];
    final cut = whole.length < taken.length;
    yield DiffFile(
      status: file.status,
      path: file.path,
      from: file.from,
      oldBlob: file.oldBlob,
      newBlob: file.newBlob,
      binary: !cut && whole.any(_isBinary),
      hunks: cut ? const [] : [for (final block in whole) ..._hunksOf(block)],
      cut: cut,
    );
  }
}

/// How git's patches are decoded: as ReviewGit reads them, a byte that's
/// no UTF-8's its replacement.
const _utf8 = Utf8Codec(allowMalformed: true);

/// A block's lines, from its text: split at newlines alone, as
/// [patchBlocksOf] splits a patch, its last line's newline ending it.
List<String> blockLinesOf(String text) =>
    (text.endsWith('\n') ? text.substring(0, text.length - 1) : text).split(
      '\n',
    );

/// A patch's blocks, a file's each from its `diff --git` line, read as git
/// prints them (S202): each one's bytes held while the text of its lines
/// is within [most] bytes, each line's with its newline, never its sign,
/// nor a header's nor a hunk's head; one past them is cut, and the rest of
/// its bytes let go as they come, so no more than [most] bytes of one
/// block's text are ever held, with its heads and its lines' signs,
/// however long its lines.
final class PatchBlocks {
  PatchBlocks({required this.most}) : heads = false;

  /// Holds a block's header and its hunks' heads alone, none of their lines, so
  /// that where each hunk stands is known however long its file is (A723).
  PatchBlocks.heads() : most = 0, heads = true;

  /// The most bytes of one block's text held.
  final int most;

  /// Whether it holds none of the hunks' lines ([PatchBlocks.heads]).
  final bool heads;

  /// What starts a block, at a line's start.
  static final _marker = ascii.encode('diff --git ');

  /// The first bytes of a hunk's head, and of its lines: a line around its
  /// changes, one added and one removed.
  static const _hunk = 0x40;
  static const _around = 0x20;
  static const _added = 0x2b;
  static const _removed = 0x2d;

  /// The blocks read, in order: each one's bytes, or null for one cut.
  final _blocks = <Uint8List?>[];

  /// The block being read, its bytes so far; null before the first and
  /// once it's cut.
  BytesBuilder? _block;

  /// How many bytes of text the block being read holds; whether its hunks
  /// began, past its header; and whether the line read now is one of its
  /// hunks' lines, its bytes past its sign text.
  var _text = 0;
  var _inHunks = false;
  var _counts = false;

  /// How many of the marker's bytes the line read now starts with, held
  /// back until it tells whether it starts a block; -1 past them.
  var _matched = 0;

  /// Takes [chunk], the patch's next bytes.
  void add(List<int> chunk) {
    // The first of [chunk]'s bytes not given to a block yet.
    var from = 0;
    for (var at = 0; at < chunk.length; at++) {
      final byte = chunk[at];
      if (_matched >= 0) {
        if (byte == _marker[_matched]) {
          if (++_matched == _marker.length) {
            _begin();
            _matched = -1;
            from = at + 1;
          }
          continue;
        }
        // Not a block's start: the bytes held back are its line's, and
        // its first byte tells what it is, its sign never text.
        final first = _matched == 0;
        _give(_marker, 0, _matched);
        _matched = -1;
        from = at;
        _counts =
            first &&
            _inHunks &&
            (byte == _around || byte == _added || byte == _removed);
        if (first && byte == _hunk) _inHunks = true;
        if (byte != 10) continue;
      } else if (_counts && !heads) {
        _text++;
      }
      if (byte == 10) {
        if (!(heads && _counts)) _give(chunk, from, at + 1);
        from = at + 1;
        _matched = 0;
      }
    }
    if (_matched < 0 && !(heads && _counts)) _give(chunk, from, chunk.length);
  }

  /// The blocks that ended since the last taken (S606), in order, each
  /// one's bytes or null for one cut, let go here: what a read that takes
  /// a patch's blocks as they come holds of them. The one being read
  /// isn't, until the next begins or the patch ends ([close]).
  List<Uint8List?> takeEnded() {
    if (_blocks.length < 2) return const [];
    final ended = _blocks.sublist(0, _blocks.length - 1);
    _blocks.removeRange(0, _blocks.length - 1);
    return ended;
  }

  /// The blocks read, once the patch ended, but those taken already
  /// ([takeEnded]): each one's bytes, or null for one cut.
  List<Uint8List?> close() {
    if (_matched > 0) _give(_marker, 0, _matched);
    _matched = -1;
    _end();
    return _blocks;
  }

  /// A block starts, at its marker: the one before it ends.
  void _begin() {
    _end();
    _block = BytesBuilder(copy: false)..add(_marker);
    _text = 0;
    _inHunks = false;
    _counts = false;
    _blocks.add(null);
  }

  /// The block read ends: kept, unless it was cut.
  void _end() {
    if (_block case final block?) _blocks.last = block.takeBytes();
    _block = null;
  }

  /// Gives [bytes] from [start] to [end] to the block being read; once its
  /// text is past [most], it's cut, and nothing more of it is held.
  void _give(List<int> bytes, int start, int end) {
    final block = _block;
    if (block == null || end <= start) return;
    if (_text > most) {
      _block = null;
      return;
    }
    block.add(bytes.sublist(start, end));
  }
}

typedef _RawRecord = ({
  String status,
  String path,
  String? from,
  String oldBlob,
  String newBlob,
});

/// git's raw records in [raw]: `:<mode> <mode> <blob> <blob> <status>`,
/// then its path, or a rename's or a copy's two, each ended by a NUL.
List<_RawRecord> _rawRecordsOf(String raw) => _rawRecordsAt(raw).records;

/// The files of a diff, as [parseDiff] reads them with no patch, from
/// [out], git's `--raw -z --no-abbrev` records of it first, then what else
/// git gave with them, as `--numstat`'s counts (S205): its files, its
/// records' part of [out], which [parseDiff] takes for their hunks, and
/// what follows it.
({List<DiffFile> files, String raw, String rest}) parseRawLeading(
  String out,
) {
  final (:records, :end) = _rawRecordsAt(out);
  return (
    files: _filesOf(records, const []),
    raw: out.substring(0, end),
    rest: out.substring(end),
  );
}

/// git's raw records at the start of [out], as [_rawRecordsOf] reads
/// them, up to its first field that starts none, and where in [out] they
/// end: past the NUL of the last one's last path.
({List<_RawRecord> records, int end}) _rawRecordsAt(String out) {
  final fields = out.split('\x00');
  final records = <_RawRecord>[];
  var at = 0;
  // Where in [out] the fields read end, past each one's NUL.
  var read = 0;
  var end = 0;
  String next() {
    final field = fields[at++];
    read += field.length + 1;
    return field;
  }

  while (at < fields.length) {
    if (!fields[at].startsWith(':')) break;
    final parts = next().substring(1).split(' ');
    if (parts.length < 5 || at >= fields.length) break;
    final status = parts[4].substring(0, 1);
    final first = next();
    String? second;
    if ((status == 'R' || status == 'C') && at < fields.length) {
      second = next();
    }
    records.add((
      status: status,
      path: second ?? first,
      from: second == null ? null : first,
      oldBlob: parts[2],
      newBlob: parts[3],
    ));
    end = min(read, out.length);
  }
  return (records: records, end: end);
}

/// A file of a patch: its path before and after, null where it has none,
/// the blob its `index` line names before, null for none or for a file
/// the patch adds, and its hunks.
typedef PatchedFile = ({
  String? from,
  String? to,
  String? oldBlob,
  List<DiffHunk> hunks,
});

final _index = RegExp(r'^index ([0-9a-f]+)\.\.([0-9a-f]+)');
final _noBlob = RegExp(r'^0+$');

/// [patch]'s files, each from its `diff --git` line, as git writes them
/// ([patchBlocksOf]): what a land's check of the tests a patch changes
/// reads (S373), and the migrations a patch adds (S496).
List<PatchedFile> patchedFilesOf(String patch) => [
  for (final block in patchBlocksOf(patch)) _fileOf(block),
];

PatchedFile _fileOf(List<String> block) {
  String? from;
  String? to;
  String? renamedFrom;
  String? renamedTo;
  String? oldBlob;
  var added = false;
  var deleted = false;
  for (final line in block.skip(1)) {
    if (line.startsWith('@@ ')) break;
    if (line.startsWith('--- ')) {
      from = _pathOf(line.substring(4), 'a/');
    } else if (line.startsWith('+++ ')) {
      to = _pathOf(line.substring(4), 'b/');
    } else if (line.startsWith('rename from ')) {
      renamedFrom = line.substring('rename from '.length);
    } else if (line.startsWith('rename to ')) {
      renamedTo = line.substring('rename to '.length);
    } else if (line.startsWith('new file mode')) {
      added = true;
    } else if (line.startsWith('deleted file mode')) {
      deleted = true;
    } else if (_index.firstMatch(line) case final match?) {
      oldBlob = _noBlob.hasMatch(match[1]!) ? null : match[1];
    }
  }
  // A file whose patch has no lines, renamed or its mode changed, names
  // its paths on its `diff --git` line alone.
  final same = _samePath(block.first.substring('diff --git '.length));
  from ??= added ? null : renamedFrom ?? same;
  to ??= deleted ? null : renamedTo ?? same;
  return (
    from: from,
    to: to,
    oldBlob: added ? null : oldBlob,
    hunks: hunksIn(block.join('\n')),
  );
}

/// The path of a `---` or `+++` line's [text], its [prefix] taken off;
/// null for `/dev/null`.
String? _pathOf(String text, String prefix) {
  final path = text.split('\t').first;
  if (path == '/dev/null') return null;
  return path.startsWith(prefix) ? path.substring(prefix.length) : path;
}

/// The path a `diff --git a/<path> b/<path>` line's [rest] names twice;
/// null when its two paths differ.
String? _samePath(String rest) {
  if (!rest.startsWith('a/') || rest.length.isEven) return null;
  final half = (rest.length - 1) ~/ 2;
  final first = rest.substring(2, half);
  return rest.substring(half) == ' b/$first' ? first : null;
}

/// [patch]'s blocks, a file's each, from its `diff --git` line: split at
/// newlines alone, so a line's own carriage return stays its text's. A
/// land's check of the tests a patch changes reads them too (S373).
List<List<String>> patchBlocksOf(String patch) {
  final blocks = <List<String>>[];
  for (final line in patch.split('\n')) {
    if (line.startsWith('diff --git ')) {
      blocks.add([line]);
    } else if (blocks.isNotEmpty) {
      blocks.last.add(line);
    }
  }
  return blocks;
}

/// Whether [block]'s header says its file is binary.
bool _isBinary(List<String> block) {
  for (final line in block.skip(1)) {
    if (line.startsWith('@@ ')) return false;
    if (line.startsWith('Binary files ') || line == 'GIT binary patch') {
      return true;
    }
  }
  return false;
}

final _hunkHead = RegExp(r'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@');

/// The hunks of [text], a unified diff's with no file's header, each line
/// with its numbers ([_hunksOf]): GitHub's `diff_hunk` of a comment on
/// lines, its hunk as it was written on, which ends on its last line
/// (S323).
List<DiffHunk> hunksIn(String text) => _hunksOf(['', ...text.split('\n')]);

/// [block]'s hunks, each line with its numbers, git's `\ No newline`
/// markers left out.
List<DiffHunk> _hunksOf(List<String> block) {
  final hunks = <DiffHunk>[];
  var at = 1;
  while (at < block.length) {
    final match = _hunkHead.firstMatch(block[at++]);
    if (match == null) continue;
    final oldStart = int.parse(match.group(1)!);
    final oldCount = int.parse(match.group(2) ?? '1');
    final newStart = int.parse(match.group(3)!);
    final newCount = int.parse(match.group(4) ?? '1');
    var oldLine = oldStart;
    var newLine = newStart;
    var oldLeft = oldCount;
    var newLeft = newCount;
    final lines = <DiffLine>[];
    while (at < block.length && (oldLeft > 0 || newLeft > 0)) {
      final line = block[at];
      if (line.startsWith('\\')) {
        at++;
        continue;
      }
      final sign = line.isEmpty ? ' ' : line[0];
      final text = line.isEmpty ? '' : line.substring(1);
      switch (sign) {
        case '-':
          lines.add(
            DiffLine(ReviewLineKind.removed, text, oldLine: oldLine++),
          );
          oldLeft--;
        case '+':
          lines.add(DiffLine(ReviewLineKind.added, text, newLine: newLine++));
          newLeft--;
        case ' ':
          lines.add(
            DiffLine(
              ReviewLineKind.context,
              text,
              oldLine: oldLine++,
              newLine: newLine++,
            ),
          );
          oldLeft--;
          newLeft--;
        default:
          // Not a hunk's line: the hunk ended short.
          oldLeft = 0;
          newLeft = 0;
          continue;
      }
      at++;
    }
    while (at < block.length && block[at].startsWith('\\')) {
      at++;
    }
    hunks.add(
      DiffHunk(
        oldStart: oldStart,
        oldCount: oldCount,
        newStart: newStart,
        newCount: newCount,
        lines: lines,
      ),
    );
  }
  return hunks;
}

/// Whether two of [file]'s changes are alike: the same lines, and the same
/// three lines around them, so their ids need the lines further above
/// them ([changeIdsOf]).
bool hasAlikeChanges(DiffFile file) {
  final ids = [for (final hunk in file.hunks) _idOf(_partsOf(file, hunk))];
  return ids.toSet().length < ids.length;
}

/// The ids of [file]'s changes, in order, from its path and each change's
/// content ([ReviewChange.id]): its removed and added lines and the three
/// lines around them, never their numbers, so a change a later head left
/// as it was keeps its id wherever it moved, and its mark with it.
///
/// Changes alike ([hasAlikeChanges]) take as many of the lines above them
/// too as tell them apart, from [lines], the file's lines at the head, or
/// at the base for a removed file: as the name of the method each is in.
/// The top of a file tells any two apart, so no two changes share an id,
/// and one left when another alike goes takes an id of its own, never
/// the other's. Without [lines], alike ones take `-2`, `-3`… after the
/// first's.
///
/// A file with no hunks has one change, whose id is its status, paths and
/// blobs'.
List<String> changeIdsOf(DiffFile file, {List<String>? lines}) {
  if (file.hunks.isEmpty) {
    return [
      _idOf([
        file.path,
        file.status,
        file.from ?? '',
        file.oldBlob,
        file.newBlob,
      ]),
    ];
  }
  final parts = [for (final hunk in file.hunks) _partsOf(file, hunk)];
  final ids = [for (final one in parts) _idOf(one)];
  final alike = <String, List<int>>{};
  for (final (at, id) in ids.indexed) {
    (alike[id] ??= []).add(at);
  }
  for (final group in alike.values) {
    if (group.length < 2) continue;
    if (lines == null) {
      for (final (nth, at) in group.indexed.skip(1)) {
        ids[at] = '${ids[at]}-${nth + 1}';
      }
      continue;
    }
    final atBase = file.status == 'D';
    // The line [above] a change's first, at the end [lines] are of; the
    // file's top past its first line.
    String lineAbove(int at, int above) {
      final hunk = file.hunks[at];
      final number = (atBase ? hunk.oldStart : hunk.newStart) - above;
      return number >= 1 && number <= lines.length
          ? lines[number - 1]
          : '\x00top';
    }

    var apart = [group];
    var above = 0;
    while (apart.any((same) => same.length > 1) && above <= lines.length) {
      above++;
      final next = <List<int>>[];
      for (final same in apart) {
        final byLine = <String, List<int>>{};
        for (final at in same) {
          (byLine[lineAbove(at, above)] ??= []).add(at);
        }
        next.addAll(byLine.values);
      }
      apart = next;
    }
    for (final same in apart) {
      // Apart by now, unless [lines] aren't the file's: then by their order.
      for (final (nth, at) in same.indexed) {
        ids[at] = _idOf([
          ...parts[at],
          '\x01',
          for (var line = 1; line <= above; line++) lineAbove(at, line),
          if (nth > 0) '${nth + 1}',
        ]);
      }
    }
  }
  return ids;
}

/// The ids of [file]'s changes, as [changeIdsOf] gives them, each hashed
/// once (S606), while no two of them are alike ([hasAlikeChanges]); null
/// when two are, whose ids take the lines above them.
List<String>? changeIdsUnlessAlike(DiffFile file) {
  if (file.hunks.isEmpty) return changeIdsOf(file);
  final ids = [for (final hunk in file.hunks) _idOf(_partsOf(file, hunk))];
  return ids.toSet().length < ids.length ? null : ids;
}

/// What [hunk]'s id is made of: [file]'s path, and each of its lines with
/// its sign.
List<String> _partsOf(DiffFile file, DiffHunk hunk) => [
  file.path,
  for (final line in hunk.lines)
    switch (line.kind) {
      ReviewLineKind.removed => '-${line.text}',
      ReviewLineKind.added => '+${line.text}',
      _ => ' ${line.text}',
    },
];

String _idOf(List<String> parts) =>
    sha256.convert(utf8.encode(parts.join('\x00'))).toString().substring(0, 20);
