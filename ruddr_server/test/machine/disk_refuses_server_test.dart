@TestOn('linux')
library;

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/answering_disk.dart';
import 'support/disk_world.dart';

/// Your PC's disk takes no writes (S749; loading.md, *A disk that takes no
/// writes*), as WSL's did on 24 December 2026: the compiled server on a disk
/// that answers its writes with what a broken, a read-only or a full one
/// answers ([AnsweringDisk]), your app and an agent calling it.
void main() {
  group(
    'Given a disk that begins to answer each write with an input/output error,',
    () {
      late DiskWorld world;

      setUpAll(() async {
        world = await DiskWorld.start();
        world.disk.answers(DiskError.inputOutput);
      });

      group('when you send a message,', () {
        late DateTime sent;
        late String answer;
        late List<ChatItem> thread;

        setUpAll(() async {
          sent = DateTime.now().toUtc();
          answer = await world.sends('Is it full, or broken?');
          await world.untilTold(DiskTroubleKind.refuses);
          thread = await world.thread();
        });

        test('then it\'s refused as your PC\'s disk takes no writes.', () {
          expect(answer, 'failed: your PC\'s disk takes no writes');
        });

        test('then your app is told since when.', () {
          expect(
            world.told.last?.since?.difference(sent).abs(),
            lessThan(const Duration(minutes: 1)),
          );
        });

        test('then the chat still shows what it held.', () {
          expect(
            [for (final item in thread) item.text],
            ['Find why it does not start on a Mac'],
          );
        });
      });
    },
  );

  group('Given a disk that begins to answer each write that it\'s full,', () {
    late DiskWorld world;

    setUpAll(() async {
      world = await DiskWorld.start();
      world.disk.answers(DiskError.noSpace);
    });

    group('when you send a message,', () {
      late String answer;

      setUpAll(() async {
        answer = await world.sends('What takes the most room?');
        await world.untilTold(DiskTroubleKind.full);
      });

      test('then it\'s refused as your PC\'s disk is full.', () {
        expect(answer, 'failed: your PC\'s disk is full');
      });
    });
  });

  group(
    'Given a disk that takes no writes since before an agent\'s turn ends, nothing of the server\'s written since,',
    () {
      const words = 'I can\'t go on: each command ends with an error.';
      late DiskWorld world;

      setUp(() async {
        world = await DiskWorld.start();
        world.disk.answers(DiskError.inputOutput);
      });

      test(
        'when the turn ends with words its record can\'t take, '
        'then the chat shows them, marked as from memory.',
        () async {
          await world.endsItsTurn(words);
          await until(
            () async => (await world.thread()).last.text == words,
            what: 'its words in the chat',
          );

          expect((await world.thread()).last.fromMemory, isTrue);
        },
      );

      test(
        'when the turn ends with words its record takes a while after, '
        'then the chat shows them once, from its record.',
        () async {
          await world.endsItsTurn(words);
          await until(
            () async => (await world.thread()).last.text == words,
            what: 'its words in the chat',
          );
          await world.recordTakes(words);
          await until(
            () async => (await world.thread()).last.fromMemory == null,
            what: 'its record\'s words in their place',
          );

          expect(
            [for (final item in await world.thread()) item.text],
            [
              'Find why it does not start on a Mac',
              words,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a disk that takes no writes, and two agents whose last words no hook brings at work,',
    () {
      late DiskWorld world;
      late DiskChat other;

      setUpAll(() async {
        world = await DiskWorld.start(kind: AgentKind.codex);
        other = await world.launches(kind: AgentKind.codex);
        world.disk.answers(DiskError.readOnly);
        await world.sends('Is it full, or broken?');
        await world.untilTold(DiskTroubleKind.refuses);
      });

      group(
        'when one waits on your Allow?, then the other rests, its record saying nothing more,',
        () {
          late List<ChatItem> waiting;
          late List<ChatItem> rested;

          setUpAll(() async {
            world.chat.waitsOnYou();
            other.rests();
            await until(
              () async => (await other.outages()).isNotEmpty,
              what: 'the line that it stopped',
            );
            rested = await other.thread();
            waiting = await world.chat.outages();
          });

          test(
            'then the chat of the one that rests says last that it stopped as the disk did.',
            () {
              expect(
                rested.last.text,
                'Stopped as your PC\'s disk took no writes',
              );
            },
          );

          test(
            'then the chat of the one that waits doesn\'t say that it stopped.',
            () {
              expect(waiting, isEmpty);
            },
          );

          group('and the one that rested works again,', () {
            late List<ChatItem> again;

            setUpAll(() async {
              other.works();
              await until(
                () async => (await other.outages()).isEmpty,
                what: 'the line that it stopped gone',
              );
              again = await other.thread();
            });

            test('then its chat says no more that it stopped.', () {
              expect(
                [for (final item in again) item.text],
                ['Find why it does not start on a Mac'],
              );
            });
          });
        },
      );
    },
  );

  group(
    'Given a disk that takes no writes, a message of yours refused and an agent\'s last words held in memory,',
    () {
      const words = 'What I changed before is whole.';
      late DiskWorld world;

      setUpAll(() async {
        world = await DiskWorld.start();
        world.disk.answers(DiskError.readOnly);
        await world.sends('Is it full, or broken?');
        await world.untilTold(DiskTroubleKind.refuses);
        await world.endsItsTurn(words);
        await until(
          () async => (await world.thread()).last.text == words,
          what: 'its words in the chat',
        );
      });

      group(
        'when the server restarts with the disk as it was, then the disk takes writes again, and the service starts the server once it ended for that,',
        () {
          late DateTime since;
          late DiskTrouble? toldMeanwhile;
          late int endedWith;
          late Map<String, String> endedMeanwhile;
          late List<ChatItem> meanwhile;
          late List<ChatItem> after;
          late String answer;

          setUpAll(() async {
            since = world.told.last!.since!;
            await world.serverRestarts();
            await world.untilTold(DiskTroubleKind.refuses);
            toldMeanwhile = world.told.last;
            meanwhile = await world.thread();
            endedMeanwhile = {...world.streamsEnded};
            world.disk.takesWrites();
            endedWith = await world.serverEnds();
            await world.serverRestarts();
            await world.untilTold(null);
            await until(
              () async =>
                  (await world.thread()).last.kind == ChatItemKind.diskOutage,
              what: 'the line of when it was',
            );
            answer = await world.sends('Go on');
            await world.serverRestarts();
            after = await world.thread();
          });

          test('then the server says the same time since when.', () {
            expect(toldMeanwhile?.since, since);
          });

          test(
            'then the server ended as one that its service starts again.',
            () {
              expect(endedWith, isNot(0));
            },
          );

          test('then your app\'s streams all open and stay.', () {
            expect(endedMeanwhile, isEmpty);
          });

          test('then the words stay in the chat, from memory.', () {
            expect(
              [
                for (final item in meanwhile)
                  if (item.fromMemory ?? false) item.text,
              ],
              [words],
            );
          });

          test('then your next message goes.', () {
            expect(answer, 'sent');
          });

          test(
            'then the chat keeps the words once, no more from memory.',
            () {
              expect(
                [
                  for (final item in after)
                    if (item.text == words) item.fromMemory,
                ],
                [null],
              );
            },
          );

          test('then the chat says once from when it was.', () {
            expect(
              [
                for (final item in after)
                  if (item.kind == ChatItemKind.diskOutage) item.disk?.since,
              ],
              [since],
            );
          });
        },
      );
    },
  );
}
