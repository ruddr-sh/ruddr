import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/pager.dart';
import 'package:command_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('Given a transcript that ends with an 8 MiB line,', () {
    late String path;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/long.jsonl';
      await writeLines(path, [
        prompt('first', 'Before the long line'),
        jsonEncode({'type': 'ignored', 'padding': 'x' * (8 * 1024 * 1024)}),
      ]);
    });

    group('when the rail reads its summary,', () {
      late TranscriptSummary summary;
      late int read;

      setUpAll(() async {
        final counted = _CountedFiles();
        summary = await IOOverrides.runZoned(
          () => summarize([
            TranscriptFile(key: 'long', path: path),
          ], const ClaudeAdapter()),
          createFile: counted.file,
        );
        read = counted.bytes;
      });

      test(
        'then it reads at most 4 MiB of the file, its growing windows '
        'included.',
        () {
          expect(read, lessThanOrEqualTo(4 * 1024 * 1024));
        },
      );

      test(
        'then the line that doesn\'t fit ends it, without the message '
        'before it.',
        () {
          expect(summary.latestMessage, isNull);
        },
      );
    });
  });

  test(
    'Given a message followed by a 1 MiB line, '
    'when the rail reads the summary, '
    'then the long line fits and the message before it is found.',
    () async {
      final path = '${(await scratchFolder()).path}/fits.jsonl';
      await writeLines(path, [
        prompt('first', 'Before the long line'),
        jsonEncode({'type': 'ignored', 'padding': 'x' * (1024 * 1024)}),
      ]);

      final summary = await summarize([
        TranscriptFile(key: 'fits', path: path),
      ], const ClaudeAdapter());

      expect(summary.latestMessage?.text, 'Before the long line');
    },
  );
}

String prompt(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': '2026-11-07T08:00:00Z',
  'message': {'content': text},
});

/// Files whose reads are counted, in bytes.
final class _CountedFiles {
  var bytes = 0;

  File file(String path) => _CountedFile(this, path);
}

final class _CountedFile implements File {
  _CountedFile(this._files, String path) : _file = _real(path);

  final _CountedFiles _files;
  final File _file;

  static File _real(String path) =>
      IOOverrides.runWithIOOverrides(() => File(path), _Plain());

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _file.exists();

  @override
  Future<DateTime> lastModified() => _file.lastModified();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _CountedHandle(_files, await _file.open(mode: mode));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Plain extends IOOverrides {}

final class _CountedHandle implements RandomAccessFile {
  _CountedHandle(this._files, this._handle);

  final _CountedFiles _files;
  final RandomAccessFile _handle;

  @override
  Future<int> length() => _handle.length();

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await _handle.setPosition(position);
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    final bytes = await _handle.read(count);
    _files.bytes += bytes.length;
    return bytes;
  }

  @override
  Future<void> close() => _handle.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
