import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/house_world.dart';

/// Your housekeeping of chats, done by an agent on your ask (S358; SPEC
/// §20; design page 46, house a): `ruddr chat rename`, `archive` and
/// `delete` do what the app's Rename, Archive and Delete do, from the
/// agent's token, a chat named as `agent send` reaches one and none its
/// own. A delete of its own chat or its coordinator's stays yours.
void main() {
  withServerpod('Your housekeeping: chats', (builder, _) {
    group('Given a coordinator in project payments, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'payments');
        lead = await world.coordinator('s358-lead');
      });

      group('when it renames its own chat, naming none, to Payments,', () {
        late String printed;
        late Chat kept;
        late List<HouseLineHeld> lines;

        setUpAll(() async {
          printed = await world.house.renameChat(
            world.tokenOf(lead),
            null,
            'Payments',
          );
          kept = (await Chat.db.findById(builder.build(), lead.chatId))!;
          lines = await world.houseLinesOf(lead.chatId);
        });

        test('then the call prints its own chat renamed.', () {
          expect(printed, 'chat ${lead.chatId} · renamed');
        });

        test('then its chat is named Payments.', () {
          expect(kept.name, 'Payments');
        });

        test(
          'then its chat holds one line of it: this chat renamed to Payments, naming none.',
          () {
            expect(lines, [
              (ChatItemKind.renamedChat, null, lead.chatId, 'Payments'),
            ]);
          },
        );
      });
    });

    group(
      'Given a coordinator in project payments and its member implementer, its transcript titled Parser fixes, both idle,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView implementer;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          implementer = await world.member(
            lead,
            role: 'implementer',
            session: 's358-member',
          );
          await world.titled(
            implementer,
            session: 's358-member',
            title: 'Parser fixes',
          );
        });

        group('when the coordinator archives implementer by its name,', () {
          late String printed;
          late AgentColumns state;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.archiveChat(
              world.tokenOf(lead),
              'implementer',
            );
            await until(
              () =>
                  world.rename.chats.stateOf(implementer.chatId).pausedAt !=
                  null,
              what: 'implementer paused',
            );
            state = world.rename.chats.stateOf(implementer.chatId);
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints implementer\'s chat archived.', () {
            expect(printed, 'chat ${implementer.chatId} · archived');
          });

          test('then implementer\'s chat is archived and paused.', () {
            expect(
              (state.archivedAt != null, state.pausedAt != null),
              (
                true,
                true,
              ),
            );
          });

          test(
            'then the coordinator\'s chat holds one line of it: implementer\'s chat archived, by its name in the team as the list shows it, never its title.',
            () {
              expect(lines, [
                (
                  ChatItemKind.archivedChat,
                  'implementer',
                  implementer.chatId,
                  null,
                ),
              ]);
            },
          );
        });
      },
    );

    group('Given a coordinator in project payments, at work in a turn,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'payments');
        lead = await world.coordinator('s358-lead');
        await world.rename.chats.status(lead.id, 'working');
      });

      group(
        'when it archives its own chat, naming none, and then its turn ends,',
        () {
          late String printed;
          late AgentColumns answered;
          late AgentColumns ended;

          setUpAll(() async {
            final chats = world.rename.chats;
            printed = await untilDone(
              world.house.archiveChat(world.tokenOf(lead), null),
              'the archive\'s answer',
            );
            answered = chats.stateOf(lead.chatId);
            chats.terminals.status(lead.id, 'done');
            await until(
              () => chats.stateOf(lead.chatId).pausedAt != null,
              what: 'the coordinator paused',
            );
            ended = chats.stateOf(lead.chatId);
          });

          test('then the call prints its own chat archived.', () {
            expect(printed, 'chat ${lead.chatId} · archived');
          });

          test(
            'then, as the call answers while its turn runs, its chat is archived, not paused yet.',
            () {
              expect(
                (answered.archivedAt != null, answered.pausedAt),
                (
                  true,
                  null,
                ),
              );
            },
          );

          test(
            'then, once its turn ends, its chat is archived and paused.',
            () {
              expect(
                (ended.archivedAt != null, ended.pausedAt != null),
                (
                  true,
                  true,
                ),
              );
            },
          );
        },
      );
    });

    group(
      'Given a coordinator in project payments, and another chat of no team, named Old work, both idle,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView other;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          other = await world.coordinator('s358-other');
          await world.named(other, 'Old work');
        });

        group('when the coordinator deletes the other chat by its number,', () {
          late String printed;
          late (bool, bool) gone;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.deleteChat(
              world.tokenOf(lead),
              'chat:${other.chatId}',
            );
            gone = (
              world.rename.chats.list.rowOf(other.chatId) == null,
              world.rename.chats.list.rowOf(lead.chatId) == null,
            );
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints the other chat deleted.', () {
            expect(printed, 'chat ${other.chatId} · deleted');
          });

          test(
            'then the list holds the coordinator\'s chat, and not the other.',
            () {
              expect(gone, (true, false));
            },
          );

          test(
            'then the coordinator\'s chat holds one line of it: the other chat deleted, named Old work as it was.',
            () {
              expect(lines, [
                (ChatItemKind.deletedChat, 'Old work', other.chatId, null),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in project payments and its member implementer, both idle,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView implementer;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          implementer = await world.member(
            lead,
            role: 'implementer',
            session: 's358-member',
          );
        });

        group(
          'when implementer deletes its own chat, then its coordinator\'s,',
          () {
            late List<Object?> refusals;
            late List<bool> listed;
            late List<HouseLineHeld> lines;

            setUpAll(() async {
              final token = world.tokenOf(implementer);
              refusals = [
                for (final named in [null, 'coordinator'])
                  await world.house
                      .deleteChat(token, named)
                      .then<Object?>((line) => line, onError: (Object e) => e),
              ];
              listed = [
                for (final chat in [implementer, lead])
                  world.rename.chats.list.rowOf(chat.chatId) != null,
              ];
              lines = await world.houseLinesOf(implementer.chatId);
            });

            test('then each is refused as the owner\'s to delete.', () {
              expect(
                [
                  for (final refusal in refusals)
                    switch (refusal) {
                      AgentException(:final kind, :final message) => (
                        kind,
                        message,
                      ),
                      _ => refusal,
                    },
                ],
                [
                  (
                    AgentErrorKind.invalid,
                    'that\'s your own chat: the owner deletes it from the '
                        'chat\'s menu',
                  ),
                  (
                    AgentErrorKind.invalid,
                    'that\'s your coordinator\'s chat, and yours with it: '
                        'the owner deletes it from the chat\'s menu',
                  ),
                ],
              );
            });

            test('then both chats stay on the list.', () {
              expect(listed, [true, true]);
            });

            test('then implementer\'s chat holds no line of either.', () {
              expect(lines, isEmpty);
            });
          },
        );
      },
    );

    group('Given a coordinator in project payments, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'payments');
        lead = await world.coordinator('s358-lead');
      });

      group(
        'when it renames its own chat to "Monthly  Payments", two spaces within,',
        () {
          late Chat kept;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            await world.house.renameChat(
              world.tokenOf(lead),
              null,
              'Monthly  Payments',
            );
            kept = (await Chat.db.findById(builder.build(), lead.chatId))!;
            lines = await world.houseLinesOf(lead.chatId);
          });

          test(
            'then its chat is named Monthly Payments, one space within.',
            () {
              expect(kept.name, 'Monthly Payments');
            },
          );

          test(
            'then its chat\'s line holds the name it took, Monthly Payments.',
            () {
              expect(lines, [
                (
                  ChatItemKind.renamedChat,
                  null,
                  lead.chatId,
                  'Monthly Payments',
                ),
              ]);
            },
          );
        },
      );
    });

    group(
      'Given a coordinator in project payments, and another chat of no team, named Old work, both idle, the other archived already,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView other;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          other = await world.coordinator('s358-other');
          await world.named(other, 'Old work');
          await world.rename.chats.pauses.archive(other.chatId);
        });

        group('when the coordinator archives the other chat by its number,', () {
          late String printed;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.archiveChat(
              world.tokenOf(lead),
              'chat:${other.chatId}',
            );
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints the other chat unchanged.', () {
            expect(printed, 'chat ${other.chatId} · unchanged');
          });

          test(
            'then the coordinator\'s chat holds no line of it: nothing changed.',
            () {
              expect(lines, isEmpty);
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in project payments, idle, its chat named Monthly Payments,',
      () {
        late HouseWorld world;
        late AgentView lead;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          await world.named(lead, 'Monthly Payments');
        });

        group(
          'when it renames its own chat to "Monthly  Payments", the name it has, two spaces within,',
          () {
            late String printed;
            late Chat kept;
            late List<HouseLineHeld> lines;

            setUpAll(() async {
              printed = await world.house.renameChat(
                world.tokenOf(lead),
                null,
                'Monthly  Payments',
              );
              kept = (await Chat.db.findById(builder.build(), lead.chatId))!;
              lines = await world.houseLinesOf(lead.chatId);
            });

            test('then the call prints its own chat unchanged.', () {
              expect(printed, 'chat ${lead.chatId} · unchanged');
            });

            test(
              'then its chat is still named Monthly Payments, and holds no line of it.',
              () {
                expect([kept.name, lines], ['Monthly Payments', isEmpty]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
