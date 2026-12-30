import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show Teammate, gitRepository;
import 'support/box_world.dart';

/// The message a box's words go in empties the box on every device (S748;
/// chat.md, *Your draft follows you*), as a chat's own does its draft: once,
/// however often the message is sent, and not when it's refused.
void main() {
  withServerpod(
    'A box whose words are sent',
    (builder, endpoints) {
      /// Your [box]'s words, sent to thread [threadId] as [sendId].
      Future<ChatThread> writes(
        int threadId,
        String text, {
        required DraftPlace box,
        String? sendId,
      }) => endpoints.threads.write(
        asOwner(builder),
        threadId,
        text,
        box: box,
        sendId: sendId,
      );

      group(
        'Given "Fit a new one" in the box of your thread "Drive", and your phone showing it,',
        () {
          late BoxWorld boxes;
          late DraftPlace box;
          late int threadId;
          late BoxDevice phone;

          setUp(() async {
            boxes = await BoxWorld.start(builder);
            final chat = await boxes.world.coordinatorOf('sends');
            final thread = await boxes.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            threadId = thread.id!;
            box = threadBox(threadId);
            await boxes.drafts.set(box, 'Fit a new one');
            phone = await boxes.device();
          });

          test(
            'when you send it from your desktop, '
            'then your phone shows the box empty.',
            () async {
              await writes(threadId, 'Fit a new one', box: box, sendId: 's-1');

              final told = await phone.tells(box, (draft) => draft.version > 1);

              expect(told.text, '');
            },
          );

          test(
            'when you send it from your desktop, and write "And the pulley" on your phone, '
            'then the box holds "And the pulley".',
            () async {
              await writes(threadId, 'Fit a new one', box: box, sendId: 's-2');
              final written = await boxes.drafts.set(box, 'And the pulley');

              final told = await phone.tells(
                box,
                (draft) => draft.version == written.version,
              );
              expect(told.text, 'And the pulley');
            },
          );

          group(
            'when its message is sent again, its answer lost, after you wrote "And the pulley",',
            () {
              late String held;

              setUp(() async {
                await writes(
                  threadId,
                  'Fit a new one',
                  box: box,
                  sendId: 's-3',
                );
                await boxes.drafts.set(box, 'And the pulley');
                await writes(
                  threadId,
                  'Fit a new one',
                  box: box,
                  sendId: 's-3',
                );
                // The next write waits for every one before it.
                await boxes.drafts.set(decisionBox(1), 'Prefer B');
                held = (await boxes.device()).boxAt(box)!.text;
              });

              test('then the box holds "And the pulley" still.', () {
                expect(held, 'And the pulley');
              });
            },
          );

          test(
            'when its message is sent again after you wrote "And the pulley", and the server restarts, '
            'then the box holds "And the pulley" still (S802).',
            () async {
              await writes(threadId, 'Fit a new one', box: box, sendId: 's-9');
              await boxes.drafts.set(box, 'And the pulley');
              await writes(threadId, 'Fit a new one', box: box, sendId: 's-9');

              await boxes.restart();

              expect((await boxes.device()).boxAt(box)?.text, 'And the pulley');
            },
          );

          group(
            'when you send it, then "And the pulley", and the first is sent again, its answer lost, after you wrote "And the axle",',
            () {
              late String held;

              setUp(() async {
                await writes(
                  threadId,
                  'Fit a new one',
                  box: box,
                  sendId: 's-7',
                );
                await writes(
                  threadId,
                  'And the pulley',
                  box: box,
                  sendId: 's-8',
                );
                await boxes.drafts.set(box, 'And the axle');
                await writes(
                  threadId,
                  'Fit a new one',
                  box: box,
                  sendId: 's-7',
                );
                // The next write waits for every one before it.
                await boxes.drafts.set(decisionBox(4), 'Prefer B');
                held = (await boxes.device()).boxAt(box)!.text;
              });

              test('then the box holds "And the axle" still.', () {
                expect(held, 'And the axle');
              });
            },
          );

          group('when you send it to a thread that\'s gone,', () {
            late Object refused;
            late String held;

            setUp(() async {
              refused = await writes(
                999999,
                'Fit a new one',
                box: box,
              ).then<Object>((thread) => thread, onError: (Object it) => it);
              await boxes.drafts.set(decisionBox(2), 'Prefer B');
              held = (await boxes.device()).boxAt(box)!.text;
            });

            test('then it\'s refused, and the box keeps it.', () {
              expect(
                [refused, held],
                [isA<AgentException>(), 'Fit a new one'],
              );
            });
          });

          test(
            'when an older app, which names no box, sends it, '
            'then the box keeps it.',
            () async {
              await endpoints.threads.write(
                asOwner(builder),
                threadId,
                'Fit a new one',
              );
              await boxes.drafts.set(decisionBox(3), 'Prefer B');

              expect((await boxes.device()).boxAt(box)?.text, 'Fit a new one');
            },
          );
        },
      );

      test(
        'Given a new thread\'s box with its title and words, '
        'when you start the thread from it, '
        'then your phone shows the box empty, its title gone.',
        () async {
          final boxes = await BoxWorld.start(builder);
          final chat = await boxes.world.coordinatorOf('starts');
          final box = newThreadBox(chat.chatId);
          final written = await boxes.drafts.set(
            box,
            'Which belt fits?',
            title: 'Belts',
          );
          final phone = await boxes.device();

          await endpoints.threads.start(
            asOwner(builder),
            chat.chatId,
            'Which belt fits?',
            topic: 'Belts',
            box: box,
            sendId: 's-4',
          );
          final told = await phone.tells(
            box,
            (draft) => draft.version > written.version,
          );

          expect((told.text, told.title), ('', null));
        },
      );

      group('Given a question and a page of a coordinator\'s,', () {
        late BoxWorld boxes;
        late Teammate coordinator;
        late BoxDevice phone;

        setUp(() async {
          await clearBoxes(builder);
          boxes = await BoxWorld.start(builder);
          final repository = await gitRepository(name: 'app');
          coordinator = await boxes.world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          phone = await boxes.device();
        });

        test(
          'when you send the note you wrote on the question, '
          'then its box is empty on your phone.',
          () async {
            await boxes.world.decisions.open(
              coordinator.token,
              topic: 'layout',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact',
            );
            final id = (await boxes.world.rowsOf(coordinator)).single.id!;
            final written = await boxes.drafts.set(decisionBox(id), 'Wider');

            await endpoints.decisions.note(
              asOwner(builder),
              id,
              1,
              'A',
              'Wider',
              box: decisionBox(id),
              sendId: 's-5',
            );
            final told = await phone.tells(
              decisionBox(id),
              (draft) => draft.version > written.version,
            );

            expect(told.text, '');
          },
        );

        test(
          'when you send a note on the question before its words are first saved, its app naming draft 0, '
          'then your phone is told its box is empty.',
          () async {
            await boxes.world.decisions.open(
              coordinator.token,
              topic: 'layout',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact',
            );
            final id = (await boxes.world.rowsOf(coordinator)).single.id!;

            await endpoints.decisions.note(
              asOwner(builder),
              id,
              1,
              'A',
              'Wider',
              box: decisionBox(id).copyWith(draft: 0),
              sendId: 's-10',
            );
            final told = await phone.tells(
              decisionBox(id),
              (draft) => draft.version > 0,
            );

            expect(told.text, '');
          },
        );

        test(
          'when you send the note you wrote on the page, '
          'then its box is empty on your phone.',
          () async {
            await boxes.world.pages.open(
              coordinator.token,
              file:
                  '${boxes.world.chats.agents.chat(coordinator.chatId)!.cwd}/design/index.html',
              topic: 'design',
            );
            final id = (await boxes.world.pageRowsOf(coordinator)).single.id!;
            final written = await boxes.drafts.set(pageBox(id), 'Wider');

            await endpoints.pages.note(
              asOwner(builder),
              id,
              1,
              '#rules',
              'Rules',
              null,
              'Wider',
              box: pageBox(id),
              sendId: 's-6',
            );
            final told = await phone.tells(
              pageBox(id),
              (draft) => draft.version > written.version,
            );

            expect(told.text, '');
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
