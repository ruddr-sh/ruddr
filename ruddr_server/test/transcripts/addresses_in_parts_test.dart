import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/chat_addresses.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../hc/support/waits.dart';
import '../support/cut_reads.dart';
import 'support/fixtures.dart' show scratchFolder, writeLines;
import 'support/look_alikes.dart';

/// A long record is read a part at a time (S1050): between two of them another read
/// gets its place, and what was read is kept, so that a server stopped there goes on
/// from the next. Made-up records.
void main() {
  /// Noon of [day], December 2026.
  DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

  /// Your message with the address of harbor-dev/harbor's issue [number].
  String linking(int number) => claudePrompt(
    'links-$number',
    'See https://github.com/harbor-dev/harbor/issues/$number.',
    december(4),
  );

  /// The numbers you linked in a chat that names [named].
  List<int> linkedIn(ChatAddresses named) => [
    for (final link in named.linked.values) link.thing.number,
  ];

  group(
    'Given a chat whose record links #7 and, over a megabyte on, #9, read a megabyte at a time, and another long read that waits behind it for the one place there is,',
    () {
      late List<String> ended;
      late Future<ChatAddresses> read;
      late Future<void> Function() letIn;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        await writeLines('$folder/record.jsonl', [
          linking(7),
          ...claudeLookAlikes('amid', december(4)),
          linking(9),
          ...claudeLookAlikes('after', december(5)),
        ]);
        ended = [];
        addTearDown(await _held());
        letIn = await _held();
        read = ChatAddressReader(part: 1024 * 1024)
            .read(1, AgentKind.claude, ['$folder/record.jsonl'])
            .whenComplete(() => ended.add('the record'));
        await until(() => longReadsWaiting == 1, what: 'its read to wait');
        unawaited(
          readApart(() {}).whenComplete(() => ended.add('the other read')),
        );
      });

      group('when a place is given back, and both are read,', () {
        late ChatAddresses named;

        setUp(() async {
          await letIn();
          named = await untilDone(read, 'the record to be read');
        });

        test('then the other read ended first.', () {
          expect(ended, ['the other read', 'the record']);
        });

        test('then the chat names both.', () {
          expect(linkedIn(named), [7, 9]);
        });
      });
    },
  );

  group(
    'Given a chat that linked #5 in a record gone since it was read and kept, and whose other record, never read, links #7 and, over a megabyte on, #9,',
    () {
      late String gone;
      late String record;
      late String kept;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        gone = '$folder/gone.jsonl';
        record = '$folder/record.jsonl';
        kept = '$folder/kept';
        await writeLines(gone, [linking(5)]);
        final before = ChatAddressReader(directory: kept);
        await before.read(1, AgentKind.claude, [gone]);
        await before.close();
        await File(gone).delete();
        await writeLines(record, [
          linking(7),
          ...claudeLookAlikes('amid', december(4)),
          linking(9),
          ...claudeLookAlikes('after', december(5)),
        ]);
      });

      group(
        'when the server stops with the first megabyte read, #7\'s line is written over with #8\'s, and the next server reads both,',
        () {
          late Object? stopped;
          late ChatAddresses named;

          setUp(() async {
            final file = File('$kept/1.json');
            final keptBefore = await file.readAsString();
            _never().ignore();
            final letIn = await _held();
            final read = ChatAddressReader(directory: kept, part: 1024 * 1024)
                .read(1, AgentKind.claude, [record, gone])
                .then<Object?>((named) => named, onError: (Object e) => e);
            await until(() => longReadsWaiting == 1, what: 'its read to wait');
            // Takes the place that its first part gives back, for good.
            _never().ignore();
            await letIn();
            await until(
              () async => await file.readAsString() != keptBefore,
              what: 'its first part to be kept',
            );
            stopped = await withReadsCut(() {
              stopReadsApart();
              return untilDone(read, 'its read to end');
            });
            final written = await File(record).open(mode: FileMode.append);
            await written.setPosition(0);
            await written.writeString(linking(8));
            await written.close();
            if (!(await File(record).readAsString()).startsWith(linking(8))) {
              throw StateError('its first line stands as it was');
            }
            named = await ChatAddressReader(
              directory: kept,
            ).read(1, AgentKind.claude, [record, gone]);
          });

          test('then the read under way ended, as no more is read.', () {
            expect(stopped, isA<ReadsOver>());
          });

          test(
            'then the chat names #7, #9 and #5, the first not read again.',
            () {
              expect(linkedIn(named), [7, 9, 5]);
            },
          );
        },
      );
    },
  );
}

/// Takes a place of the long reads ([readsApart]) until the function it gives is
/// called, or the test is over (mechanics only).
Future<Future<void> Function()> _held() async {
  final up = ReceivePort('a place held');
  final held = _until(up.sendPort);
  final end = await untilDone(up.first, 'a place to be held') as SendPort;
  return () {
    end.send(null);
    return held;
  };
}

/// A read apart that tells [up] what ends it.
Future<Object?> _until(SendPort up) => readApart(() {
  final end = ReceivePort('its end');
  up.send(end.sendPort);
  return end.first;
});

/// A read apart whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => readApart(() => ReceivePort('never').first);
