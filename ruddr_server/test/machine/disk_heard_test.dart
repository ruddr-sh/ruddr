@TestOn('linux')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/hour_files.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart' show ThreadFold;
import 'package:ruddr_server/src/whole_file.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart' show newScratch;
import '../transcripts/support/fixtures.dart' show writeLines;
import 'support/disk_heard.dart';

/// What the server keeps in files with no call waiting for them (S749;
/// loading.md, *A disk that takes no writes*): each writer logs what it
/// couldn't keep and goes on, and has the disk tried at once, so Ruddr knows
/// from the first write that fails, whichever it is. Each file here stands on
/// `/dev/full`, which ends every write as a full disk does.
void main() {
  late Completer<void> tried;

  setUp(() async => tried = await diskTried());

  test(
    'Given the calls\' times on a full disk, '
    'when a stall of the server\'s is kept, '
    'then the disk is tried.',
    () async {
      final folder = await newScratch('call-times');
      final now = DateTime.utc(2026, 12, 24, 21, 39);
      await _full('$folder/${HourFiles.hourOf(now)}.jsonl');
      final times = CallTimes(folder: folder, now: () => now);
      addTearDown(times.close);
      times.recordStall(const Duration(seconds: 5));
      await times.flush();

      await expectLater(tried.future, completes);
    },
  );

  test(
    'Given what a chat\'s transcripts tell of its links, kept on a full disk, '
    'when they\'re read, '
    'then the disk is tried.',
    () async {
      final folder = await newScratch('links');
      final path = '${await newScratch('talk')}/talk.jsonl';
      await writeLines(path, [
        jsonEncode({
          'type': 'user',
          'uuid': 'u1',
          'timestamp': '2026-12-24T21:39:00.000Z',
          'message': {'content': 'See https://dart.dev/guides'},
        }),
      ]);
      await _full('$folder/1.json.new');
      await ChatLinkReader(
        directory: folder,
      ).read(1, AgentKind.claude, [path]);

      await expectLater(tried.future, completes);
    },
  );

  test(
    'Given a chat\'s map kept on a full disk, '
    'when it\'s kept, '
    'then the disk is tried.',
    () async {
      final folder = await newScratch('maps');
      await _full('$folder/1.json.new');
      await MapKeeper(directory: folder).keep(1, KeptMap(fold: ThreadFold()));

      await expectLater(tried.future, completes);
    },
  );

  test(
    'Given the devices\' views kept on a full disk, '
    'when a device connects, '
    'then the disk is tried.',
    () async {
      final folder = await newScratch('views');
      await _full('$folder/views.json.new');
      final views = ChatViews(path: '$folder/views.json');
      addTearDown(views.close);
      views.heard(
        ChatView(
          form: 'desktop',
          height: 1080,
          textWidth: 700,
          lineHeight: 20,
          glyphWidth: 7,
          bubbleExtra: 40,
          rowHeight: 25,
          cardHeight: 50,
        ),
      );

      await expectLater(tried.future, completes);
    },
  );

  test(
    'Given a file the server writes whole on a full disk, '
    'when it\'s written, '
    'then its writer is told that it failed, and the disk is tried.',
    () async {
      final folder = await newScratch('whole');
      await _full('$folder/answers.json.part');
      final writing = writeFileWhole('$folder/answers.json', '[]');

      await expectLater(writing, throwsA(isA<FileSystemException>()));
      await expectLater(tried.future, completes);
    },
  );
}

/// Puts [path] on a disk that's full.
Future<void> _full(String path) => Link(path).create('/dev/full');
