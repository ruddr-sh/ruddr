import 'dart:convert';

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

/// The arguments that make git's diffs read the same whatever its
/// configuration says: no colour, external diff or text conversion, the
/// prefixes and the context git ships with, renames found, whole blob ids.
const diffArguments = [
  '--no-color',
  '--no-ext-diff',
  '--no-textconv',
  '--no-relative',
  '--src-prefix=a/',
  '--dst-prefix=b/',
  '--find-renames',
  '--unified=3',
  '--inter-hunk-context=0',
];

/// The files of a diff, from [raw], git's `--raw -z --no-abbrev` records,
/// and [patch], its patch of the same diff, whose blocks come in the same
/// order: one per record, or two for a type change (`T`), a removal and an
/// addition.
List<DiffFile> parseDiff(String raw, String patch) {
  final records = _rawRecordsOf(raw);
  final blocks = _blocksOf(patch);
  final files = <DiffFile>[];
  var next = 0;
  for (final record in records) {
    final taken = <List<String>>[];
    final count = record.status == 'T' ? 2 : 1;
    for (var i = 0; i < count && next < blocks.length; i++) {
      taken.add(blocks[next++]);
    }
    final hunks = [for (final block in taken) ..._hunksOf(block)];
    files.add(
      DiffFile(
        status: record.status,
        path: record.path,
        from: record.from,
        oldBlob: record.oldBlob,
        newBlob: record.newBlob,
        binary: taken.any(_isBinary),
        hunks: hunks,
      ),
    );
  }
  return files;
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
List<_RawRecord> _rawRecordsOf(String raw) {
  final fields = raw.split('\x00');
  final records = <_RawRecord>[];
  var at = 0;
  while (at < fields.length) {
    final head = fields[at++];
    if (!head.startsWith(':')) continue;
    final parts = head.substring(1).split(' ');
    if (parts.length < 5 || at >= fields.length) break;
    final status = parts[4].substring(0, 1);
    final first = fields[at++];
    String? second;
    if ((status == 'R' || status == 'C') && at < fields.length) {
      second = fields[at++];
    }
    records.add((
      status: status,
      path: second ?? first,
      from: second == null ? null : first,
      oldBlob: parts[2],
      newBlob: parts[3],
    ));
  }
  return records;
}

/// [patch]'s blocks, a file's each, from its `diff --git` line: split at
/// newlines alone, so a line's own carriage return stays its text's.
List<List<String>> _blocksOf(String patch) {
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

/// Whether [path] is a generated file, which a review keeps apart, folded:
/// one in a `generated/` folder, or a `*.g.dart` or `*.freezed.dart`.
bool isGenerated(String path) {
  final parts = path.split('/');
  return parts.take(parts.length - 1).contains('generated') ||
      path.endsWith('.g.dart') ||
      path.endsWith('.freezed.dart');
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
