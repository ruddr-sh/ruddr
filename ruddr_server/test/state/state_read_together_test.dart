import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/files_read.dart';
import 'support/state_world.dart';

/// A chat's items are read together, off the loop that answers you (S1040): a
/// coordinator's state holds scores of them done, each with a folder of its
/// versions, and the first chat after a start waits for them all.
void main() {
  /// What [state] shows of its items: each one's title and newest line, and the
  /// version you read of what changed since you looked.
  List<(String?, String?, int?)> shownIn(ChatState state) => [
    for (final block in state.blocks)
      (block.title, block.lines.firstOrNull?.text, block.news?.readVersion),
  ];

  withServerpod('A chat\'s items read together', (sessionBuilder, _) {
    group(
      'Given a chat whose "Plan" was drafted, and whose steps 1 to 80 begun, before you looked at 12:00, and each step done at 13:00, its state read by a server that started since,',
      () {
        late StateWorld world;
        late Teammate chat;

        setUpAll(() async {
          final aside = ReadsAside(log: printOnFailure);
          addTearDown(aside.close);
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 30, 11),
            readAside: aside.run,
          );
          chat = await world.coordinatorOf('docs');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Plan',
            markdown: 'Drafted',
          );
          for (var step = 1; step <= 80; step++) {
            await world.state.set(
              chat.token,
              'step-$step',
              title: 'Step $step',
              markdown: 'Begun',
            );
          }
          await world.state.seen(
            chat.chatId,
            DateTime(2026, 12, 30, 12).toUtc(),
          );
          world.clock = DateTime(2026, 12, 30, 13);
          for (var step = 1; step <= 80; step++) {
            await world.state.done(chat.token, 'step-$step', 'Ended $step');
          }
          await world.restart();
        });

        group('when its model reads it,', () {
          late List<(String?, String?, int?)> blocks;
          late int filesReadOnLoop;

          setUpAll(() async {
            final read = FilesRead();
            final (:state, told: _) = await read.run(
              () => world.state.stateOf(chat.chatId),
            );
            blocks = shownIn(state);
            filesReadOnLoop = read.inFolder('${world.directory}/state');
          });

          test(
            'then each step comes at its last line, new since its first, and "Plan" at its own, with nothing new.',
            () {
              expect(
                blocks,
                unorderedEquals([
                  ('Plan', 'Drafted', null),
                  for (var step = 1; step <= 80; step++)
                    ('Step $step', 'Ended $step', 1),
                ]),
              );
            },
          );

          test('then the server\'s loop reads none of their files.', () {
            expect(filesReadOnLoop, 0);
          });
        });
      },
    );

    group(
      'Given a chat whose "Plan" is "Drafted", and whose "Docs" is done, "Published", on a server that started since,',
      () {
        late StateWorld world;
        late Teammate chat;

        setUp(() async {
          final aside = ReadsAside(log: printOnFailure);
          addTearDown(aside.close);
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 30, 19),
            readAside: <R>(read) =>
                ReadsOver.stands ? throw ReadsOver() : aside.run<R>(read),
          );
          chat = await world.coordinatorOf('docs');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Plan',
            markdown: 'Drafted',
          );
          await world.state.set(
            chat.token,
            'docs',
            title: 'Docs',
            markdown: 'Outlined',
          );
          await world.state.done(chat.token, 'docs', 'Published');
          await world.restart();
        });

        test(
          'when a stream of its state opens, '
          'then it begins with both, the server\'s loop reading neither\'s files.',
          () async {
            final read = FilesRead();
            final first = await read.run(
              () => world.state.watch(chat.chatId).first,
            );

            expect(
              [
                for (final block in first.blocks!)
                  '${block.title}: ${block.lines.firstOrNull?.text}',
              ],
              unorderedEquals(['Plan: Drafted', 'Docs: Published']),
            );
            expect(read.inFolder('${world.directory}/state'), 0);
          },
        );

        test(
          'when its model reads it as the server stops, '
          'then the read ends there, none of their files read on the loop.',
          () async {
            final read = FilesRead();
            final ended = await withReadsCut(
              () => read.run(
                () => world.state
                    .stateOf(chat.chatId)
                    .then<Object?>(
                      (read) => read.state,
                      onError: (Object error) => error,
                    ),
              ),
            );

            expect(ended, isA<ReadsOver>());
            expect(read.inFolder('${world.directory}/state'), 0);
          },
        );
      },
    );

    group(
      'Given a chat whose "Plan" is "Drafted", and whose "Docs" went from "Outlined" to done, "Published", its model reading them both, held as they\'re read,',
      () {
        late StateWorld world;
        late Teammate chat;
        late Completer<void> asked;
        late Completer<void> let;
        late Future<({ChatState state, int told})> reading;

        setUp(() async {
          asked = Completer();
          let = Completer();
          Future<R> held<R>(FutureOr<R> Function() read) async {
            final found = await read();
            if (!asked.isCompleted) asked.complete();
            await untilDone(let.future, 'the test to let it go');
            return found;
          }

          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 30, 19),
            readAside: held,
          );
          chat = await world.coordinatorOf('docs');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Plan',
            markdown: 'Drafted',
          );
          await world.state.set(
            chat.token,
            'docs',
            title: 'Docs',
            markdown: 'Outlined',
          );
          await world.state.done(chat.token, 'docs', 'Published');
          addTearDown(() {
            if (!let.isCompleted) let.complete();
          });
          reading = world.state.stateOf(chat.chatId);
          await untilDone(asked.future, 'the items to be read');
        });

        test(
          'when you open "Docs", '
          'then its page shows both its lines, the others still held.',
          () async {
            final docs = await world.state.blockOf(chat.chatId, 'docs');

            expect(
              [for (final line in docs!.lines) line.text],
              ['Published', 'Outlined'],
            );
          },
        );

        test(
          'when the plan goes to "Built" meanwhile, and its model reads them again once they came, '
          'then the first model keeps "Drafted" and the next reads "Built".',
          () async {
            await world.state.set(chat.token, 'plan', markdown: 'Built');
            let.complete();
            final (state: before, told: _) = await reading;
            final (:state, told: _) = await world.state.stateOf(chat.chatId);

            expect(
              before.blocks
                  .singleWhere((block) => block.block == 'plan')
                  .lines
                  .first
                  .text,
              'Drafted',
            );
            expect(
              [
                for (final block in state.blocks)
                  '${block.title}: ${block.lines.firstOrNull?.text}',
              ],
              unorderedEquals(['Plan: Built', 'Docs: Published']),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
