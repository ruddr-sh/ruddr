import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/box_world.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// What you're writing is the server's in every box (S748; chat.md, *Your
/// draft follows you*): each box's draft is kept by its place, stands on
/// your other devices and through a restart as you left it, and the last
/// write wins.
void main() {
  withServerpod(
    'What you write in a box',
    (builder, endpoints) {
      group('Given a chat with your thread "Drive",', () {
        late BoxWorld boxes;
        late Teammate chat;
        late ChatThread thread;

        setUpAll(() async {
          boxes = await BoxWorld.start(builder);
          chat = await boxes.world.coordinatorOf('boxes');
          thread = await boxes.threads.begin(
            chat.chatId,
            'Is it worn?',
            topic: 'Drive',
          );
        });

        group(
          'when you write in a decision\'s note, a page\'s note, a reply on that page, the thread, a new thread and a new chat, '
          'and the server restarts,',
          () {
            late BoxDevice phone;

            setUpAll(() async {
              final you = asOwner(builder);
              await endpoints.drafts.set(you, decisionBox(41), 'Prefer B');
              await endpoints.drafts.set(you, pageBox(7), 'Wider margins');
              await endpoints.drafts.set(
                you,
                pageBox(7, reply: 'n3'),
                'As before',
              );
              await endpoints.drafts.set(
                you,
                threadBox(thread.id!),
                'Look at #gauge.dart with @reviewer',
                chips: [
                  MessageChip(
                    kind: MessageChipKind.file,
                    start: 8,
                    end: 19,
                    value: 'lib/gauge.dart',
                  ),
                ],
              );
              await endpoints.drafts.set(
                you,
                newThreadBox(chat.chatId),
                'Which belt fits?',
                title: 'Belts',
              );
              await endpoints.drafts.set(
                you,
                newChatBox('new-1'),
                'Fix the parser',
                newChat: NewChatDraft(
                  projectId: 3,
                  cwd: '/work/atlas',
                  kind: AgentKind.codex,
                  model: 'gpt-6-luna',
                  effort: 'high',
                ),
                extra: '{"goal":true}',
              );
              await boxes.restart();
              phone = await boxes.device();
            });

            test('then your phone has the decision\'s note.', () {
              expect(phone.boxAt(decisionBox(41))?.text, 'Prefer B');
            });

            test(
              'then your phone has the page\'s note and the reply apart.',
              () {
                expect(
                  [
                    phone.boxAt(pageBox(7))?.text,
                    phone.boxAt(pageBox(7, reply: 'n3'))?.text,
                  ],
                  ['Wider margins', 'As before'],
                );
              },
            );

            test(
              'then your phone has the thread\'s reply, its file a chip.',
              () {
                final reply = phone.boxAt(threadBox(thread.id!))!;
                final chip = reply.chips!.single;

                expect(
                  [
                    reply.text,
                    chip.kind,
                    reply.text.substring(chip.start, chip.end),
                    chip.value,
                  ],
                  [
                    'Look at #gauge.dart with @reviewer',
                    MessageChipKind.file,
                    '#gauge.dart',
                    'lib/gauge.dart',
                  ],
                );
              },
            );

            test('then your phone has the new thread with its title.', () {
              final started = phone.boxAt(newThreadBox(chat.chatId));

              expect(
                (started?.title, started?.text),
                ('Belts', 'Which belt fits?'),
              );
            });

            test('then your phone has the new chat as you set it.', () {
              final draft = phone.boxAt(newChatBox('new-1'))!;
              final set = draft.newChat!;

              expect(
                [
                  draft.text,
                  set.projectId,
                  set.cwd,
                  set.kind,
                  set.model,
                  set.effort,
                  draft.extra,
                ],
                [
                  'Fix the parser',
                  3,
                  '/work/atlas',
                  AgentKind.codex,
                  'gpt-6-luna',
                  'high',
                  '{"goal":true}',
                ],
              );
            });
          },
        );
      });

      group(
        'Given "Prefer B" in decision 42\'s note, and your desktop and your phone showing it,',
        () {
          late BoxWorld boxes;
          late BoxDevice desktop;
          late BoxDevice phone;

          setUp(() async {
            boxes = await BoxWorld.start(builder);
            await boxes.drafts.set(decisionBox(42), 'Prefer B');
            desktop = await boxes.device();
            phone = await boxes.device();
          });

          group('when both write in it at once, the phone\'s write last,', () {
            late ChatDraft last;

            setUp(() async {
              final written = await Future.wait([
                boxes.drafts.set(decisionBox(42), 'Prefer B, wider'),
                boxes.drafts.set(decisionBox(42), 'Prefer A'),
              ]);
              last = written.last;
              await desktop.tells(
                decisionBox(42),
                (draft) => draft.version == last.version,
              );
              await phone.tells(
                decisionBox(42),
                (draft) => draft.version == last.version,
              );
            });

            test('then both show the phone\'s words.', () {
              expect(
                [
                  desktop.boxAt(decisionBox(42))?.text,
                  phone.boxAt(decisionBox(42))?.text,
                ],
                ['Prefer A', 'Prefer A'],
              );
            });
          });

          group('when you empty it on your phone,', () {
            late ChatDraft emptied;
            late BoxDevice tablet;

            setUp(() async {
              emptied = await boxes.drafts.set(decisionBox(42), '');
              await desktop.tells(
                decisionBox(42),
                (draft) => draft.version == emptied.version,
              );
              tablet = await boxes.device();
            });

            test('then your desktop shows it empty.', () {
              expect(desktop.boxAt(decisionBox(42))?.text, '');
            });

            test(
              'then a device that comes later is told of no words there, as of that write.',
              () {
                expect(
                  [
                    tablet.boxAt(decisionBox(42)),
                    tablet.told.first.version,
                  ],
                  [isNull, emptied.version],
                );
              },
            );
          });

          test(
            'when you empty it, the server restarts, and you write in it again, '
            'then the new words\' number is past every one before.',
            () async {
              final emptied = await boxes.drafts.set(decisionBox(42), '');
              await boxes.restart();

              final again = await boxes.drafts.set(decisionBox(42), 'Both');

              expect(again.version, greaterThan(emptied.version));
            },
          );
        },
      );

      test(
        'Given a new thread\'s box, '
        'when you give the thread a title and no words yet, '
        'then your other device has the title.',
        () async {
          final boxes = await BoxWorld.start(builder);
          final chat = await boxes.world.coordinatorOf('titled');

          await boxes.drafts.set(
            newThreadBox(chat.chatId),
            '',
            title: 'Belts',
          );

          final phone = await boxes.device();
          expect(phone.boxAt(newThreadBox(chat.chatId))?.title, 'Belts');
        },
      );

      group('Given a new chat\'s box with no words,', () {
        late BoxWorld boxes;

        setUp(() async => boxes = await BoxWorld.start(builder));

        group(
          'when you name it "Belts", in the reviewer role on Codex, gpt-6-luna at high effort, in the folder tide, '
          'and the server starts again,',
          () {
            late NewChatDraft? told;

            setUp(() async {
              await boxes.drafts.set(
                newChatBox('new-2'),
                '',
                newChat: NewChatDraft(
                  name: 'Belts',
                  role: 'reviewer',
                  kind: AgentKind.codex,
                  model: 'gpt-6-luna',
                  effort: 'high',
                  cwd: '/work/tide',
                ),
              );
              await boxes.restart();
              final phone = await boxes.device();
              told = phone.boxAt(newChatBox('new-2'))?.newChat;
            });

            test('then your other device is told all of it.', () {
              expect(
                (
                  told?.name,
                  told?.role,
                  told?.kind,
                  told?.model,
                  told?.effort,
                  told?.cwd,
                ),
                (
                  'Belts',
                  'reviewer',
                  AgentKind.codex,
                  'gpt-6-luna',
                  'high',
                  '/work/tide',
                ),
              );
            });
          },
        );

        test(
          'when you pick its agent, and let the new chat go, '
          'then a device that opens then is told of no draft there.',
          () async {
            await boxes.drafts.set(
              newChatBox('new-3'),
              '',
              newChat: NewChatDraft(kind: AgentKind.codex),
            );
            await boxes.drafts.set(newChatBox('new-3'), '');

            final phone = await boxes.device();
            expect(phone.boxAt(newChatBox('new-3')), isNull);
          },
        );
      });

      test(
        'Given a chat with words in its new thread\'s box, '
        'when you archive the chat, '
        'then the words stay.',
        () async {
          final world = await PauseWorld.start(builder);
          final (agent, _) = await idleChat(world, 'boxes-archived');
          final drafts = PlaceDrafts(
            withSession: <T>(action) => action(builder.build()),
            agents: world.agents,
            chatOfThread: (_) => null,
            issuePictures: () async => const {},
          );
          addTearDown(drafts.close);
          await drafts.start();
          final place = newThreadBox(agent.chatId);
          final written = await drafts.set(place, 'Which belt fits?');

          await world.pauses.archive(agent.chatId);

          final first = await untilDone(drafts.watch().first, 'your drafts');
          expect(
            [
              for (final box in first.drafts!)
                if (box.draft.version == written.version) box.draft.text,
            ],
            ['Which belt fits?'],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
