import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/housekeeping.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A member is renamed as any chat is (S525; agents-cli/p2 A, S358; L232):
/// `ruddr chat rename` on a member, by its coordinator alone, renames it
/// everywhere its name stands, as if it had started under the new name:
/// its name in its team, its rows, its sends, its units neither landed nor
/// dropped, their items, and its line and its reviewer's in team.yaml,
/// whose line for the new name its own replaces (S525's answer, 3). Its
/// session goes on as it was. A name another live member holds is
/// refused; one an ended or a deleted member left is taken, with its
/// units.
void main() {
  withServerpod(
    'A member renamed by its coordinator',
    (sessionBuilder, _) {
      /// team.yaml with grok's own commented line, reviewed by the
      /// server-reviewer, and the light-implementer reviewed by grok.
      const grokTeam = '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer, wake: [pass, third round], repeats: park }
members:
  grok: { lane: standard, reviewer: server-reviewer } # a second hand
  light-implementer: { lane: light, reviewer: grok }
compact:
  reviewer: never
  implementer: never
stall: never
''';

      /// team.yaml with no member's line but the light-implementer's.
      const roleTeam = '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer }
members:
  light-implementer: { lane: light }
compact:
  reviewer: never
  implementer: never
stall: never
''';

      /// team.yaml with harbor-implementer's line naming its lane alone, and
      /// tide-implementer's naming the tide-reviewer.
      const linesTeam = '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer }
members:
  harbor-implementer: { lane: standard }
  tide-implementer: { lane: standard, reviewer: tide-reviewer }
compact:
  reviewer: never
  implementer: never
stall: never
''';

      group(
        'Given a coordinator whose member grok has S1 in review by the server-reviewer, round 1, and S2 queued till S1 lands on the item parser, team.yaml giving grok its own commented line and naming it the light-implementer\'s reviewer, and a device watching the coordinator\'s state and the chat list,',
        () {
          late UnitWorld world;
          late Housekeeping house;
          late Teammate coordinator;
          late Teammate grok;
          late List<StateEvent> watched;
          final listTold = <ChatListEvent>[];

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            house = world.house();
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(coordinator, grok, reviewer, 'S1', round: 1);
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S2', 'The second'),
              afterLand: 'S1',
              item: 'parser',
            );
            watched = await world.watching(coordinator);
            final listing = world.chats.list.watchList().listen(listTold.add);
            addTearDown(listing.cancel);
          });

          group('when the coordinator renames grok app-builder,', () {
            late String printed;
            late (String?, String?) named;
            late (String?, List<(int, String)>) rows;
            late List<String> listed;
            late List<(String, String, String?)> units;
            late List<(String, String, String?)> told;
            late List<(String, String, String?)> drawn;
            late String shown;
            late String? itemLine;
            late String teamYaml;
            late List<(ChatItemKind, String?, int?, String?)> lines;
            late List<(UnitStepKind, String)> steps;
            late List<List<String>> checked;
            late List<String>? chatListed;

            setUpAll(() async {
              printed = await house.renameChat(
                coordinator.token,
                'grok',
                'app-builder',
              );
              // The rows the device watching the list was told last.
              ChatListRow? toldRowOf(int chatId) => listTold
                  .where(
                    (event) =>
                        event.kind == ChatListEventKind.changed &&
                        event.row?.chatId == chatId,
                  )
                  .lastOrNull
                  ?.row;
              await until(
                () =>
                    toldRowOf(grok.chatId)?.memberName == 'app-builder' &&
                    (toldRowOf(coordinator.chatId)?.members?.any(
                          (member) => member.name == 'app-builder',
                        ) ??
                        false),
                what: 'the device told of both rows naming app-builder',
              );
              final row = await Chat.db.findById(
                sessionBuilder.build(),
                grok.chatId,
              );
              named = (
                row?.memberName,
                world.chats.agents.chat(grok.chatId)?.memberName,
              );
              rows = (
                toldRowOf(grok.chatId)?.memberName,
                [
                  for (final member in toldRowOf(coordinator.chatId)!.members!)
                    (member.chatId, member.name),
                ],
              );
              chatListed = [
                for (final line in (await house.chats(
                  coordinator.token,
                )).split('\n'))
                  if (line.startsWith('chat ${grok.chatId} · ')) line,
              ].singleOrNull?.split(' · ');
              listed = [
                for (final view in await world.chats.team.list(
                  coordinator.token,
                ))
                  view.name,
              ];
              units = [
                for (final name in ['S1', 'S2'])
                  switch (await world.unitOf(coordinator, name)) {
                    final unit => (unit.name, unit.member, unit.reviewer),
                  },
              ];
              // What the device watching was told of S1 and S2 last.
              List<(String, String, String?)> toldNow() => [
                for (final name in ['S1', 'S2'])
                  if (watched
                          .where(
                            (event) =>
                                event.kind == StateEventKind.unit &&
                                event.unit?.name == name,
                          )
                          .lastOrNull
                          ?.unit
                      case final unit?)
                    (unit.name, unit.member, unit.reviewer),
              ];
              await until(
                () => toldNow().every((unit) => unit.$2 == 'app-builder'),
                what: 'the device told of S1 and S2 as app-builder\'s',
              );
              told = toldNow();
              checked = [
                for (final line in (await world.units.checkTeam(
                  coordinator.token,
                )).split('\n').skip(1))
                  line.split(RegExp(r'\s{2,}')),
              ];
              final snapshot = await untilDone(
                world.state.watch(coordinator.chatId).first,
                'the coordinator\'s state, opened anew',
              );
              drawn = [
                for (final unit in snapshot.units!)
                  (unit.name, unit.member, unit.reviewer),
              ];
              shown = (await world.units.show(
                coordinator.token,
                'S1',
              )).split('\n').first;
              itemLine = world.itemLineOf(coordinator, 'parser');
              teamYaml = await File(world.teamYaml).readAsString();
              lines = await world.houseLinesOf(coordinator);
              steps = await world.stepsOf(coordinator, 'S1');
            });

            test('then the call prints grok\'s chat renamed.', () {
              expect(printed, 'chat ${grok.chatId} · renamed');
            });

            test(
              'then its chat is app-builder in its team, in the database and the server alike.',
              () {
                expect(named, ('app-builder', 'app-builder'));
              },
            );

            test(
              'then the device watching the chat list is told its row, and its coordinator\'s row among its members, name it app-builder.',
              () {
                expect(rows.$1, 'app-builder');
                expect(rows.$2, contains((grok.chatId, 'app-builder')));
                expect(
                  rows.$2.map((member) => member.$2),
                  isNot(contains('grok')),
                );
              },
            );

            test(
              'then chat ls lists its chat as app-builder, its name in its team (L232).',
              () {
                expect(chatListed?.take(2), [
                  'chat ${grok.chatId}',
                  'app-builder',
                ]);
              },
            );

            test(
              'then agent ls lists app-builder and the server-reviewer, and no grok.',
              () {
                expect(listed, ['app-builder', 'server-reviewer']);
              },
            );

            test(
              'then S1 and S2 are app-builder\'s, reviewed by the server-reviewer.',
              () {
                expect(units, [
                  ('S1', 'app-builder', 'server-reviewer'),
                  ('S2', 'app-builder', 'server-reviewer'),
                ]);
              },
            );

            test(
              'then team check reads app-builder\'s lane and reviewer from team.yaml, as grok\'s were, and reads no grok.',
              () {
                expect(checked, [
                  [
                    'app-builder',
                    'standard · reviewed by server-reviewer',
                    'team.yaml overrides',
                  ],
                  ['server-reviewer', 'standard · no reviewer', 'the fallback'],
                ]);
              },
            );

            test(
              'then the device watching the coordinator\'s state is told S1 and S2 are app-builder\'s.',
              () {
                expect(told, [
                  ('S1', 'app-builder', 'server-reviewer'),
                  ('S2', 'app-builder', 'server-reviewer'),
                ]);
              },
            );

            test(
              'then the coordinator\'s state, opened anew, draws S1 and S2 as app-builder\'s.',
              () {
                expect(drawn, [
                  ('S1', 'app-builder', 'server-reviewer'),
                  ('S2', 'app-builder', 'server-reviewer'),
                ]);
              },
            );

            test('then unit show names S1\'s member app-builder.', () {
              expect(
                shown,
                'unit S1 · Reviewed · in review, round 1 · standard: '
                'app-builder, reviewed by server-reviewer',
              );
            });

            test(
              'then the item parser\'s line has S2 queued for app-builder.',
              () {
                expect(itemLine, 'S2 · queued for app-builder');
              },
            );

            test(
              'then team.yaml gives app-builder grok\'s line, its comment kept, and names it the light-implementer\'s reviewer, the rest as it was.',
              () {
                expect(
                  teamYaml,
                  grokTeam
                      .replaceFirst('  grok: {', '  app-builder: {')
                      .replaceFirst(
                        '{ lane: light, reviewer: grok }',
                        '{ lane: light, reviewer: app-builder }',
                      ),
                );
              },
            );

            test(
              'then S1\'s done is app-builder\'s, as if S1 had started under that name (S525\'s answer, 1).',
              () {
                expect(
                  [
                    for (final (kind, by) in steps)
                      if (kind == UnitStepKind.done) by,
                  ],
                  ['app-builder'],
                );
              },
            );

            test(
              'then the coordinator\'s chat holds one line of it: grok\'s chat renamed app-builder.',
              () {
                expect(lines, [
                  (
                    ChatItemKind.renamedChat,
                    'grok',
                    grok.chatId,
                    'app-builder',
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok, with S1 in review by the server-reviewer and S2 queued till S1 lands, it renamed app-builder,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate grok;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(coordinator, grok, reviewer, 'S1', round: 1);
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S2', 'The second'),
              afterLand: 'S1',
            );
            await world.house().renameChat(
              coordinator.token,
              'grok',
              'app-builder',
            );
          });

          test(
            'when the coordinator sends to grok, then it\'s refused: no one in the team goes by grok.',
            () async {
              await expectLater(
                world.chats.team.send(coordinator.token, 'grok', 'Look'),
                throwsA(
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.notFound,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'no grok in your team',
                      ),
                ),
              );
            },
          );

          test(
            'when the coordinator sends to app-builder, then it goes to grok\'s chat.',
            () async {
              expect(
                await world.chats.team.send(
                  coordinator.token,
                  'app-builder',
                  'Look',
                ),
                grok.chatId,
              );
            },
          );

          test(
            'when the coordinator peeks at app-builder, then its head line names grok\'s chat app-builder.',
            () async {
              final printed = await world.units.peek(
                coordinator.token,
                'app-builder',
              );
              expect(
                printed.split('\n').first.split(' · ').first,
                'app-builder',
              );
            },
          );

          test(
            'when the coordinator peeks at grok, then it\'s refused: no one in the team goes by grok.',
            () async {
              await expectLater(
                world.units.peek(coordinator.token, 'grok'),
                _refused(AgentErrorKind.notFound, 'no grok in your team'),
              );
            },
          );

          test(
            'when its own session asks for its next unit, then it\'s told S2 waits in its queue.',
            () async {
              expect(
                await world.units.next(grok.token),
                'nothing for you now\n'
                'your queue:\n'
                '  S2 · queued, after S1\'s land · The second',
              );
            },
          );

          test(
            'when its own session sends to its coordinator, then it goes to the coordinator\'s chat.',
            () async {
              expect(
                await world.chats.team.send(grok.token, 'coordinator', 'Done'),
                coordinator.chatId,
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-reviewer reviews grok\'s S1, round 1, it renamed app-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            final grok = await world.member(
              coordinator,
              'implementer',
              name: 'grok',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(coordinator, grok, reviewer, 'S1', round: 1);
            await world.house().renameChat(
              coordinator.token,
              'server-reviewer',
              'app-reviewer',
            );
          });

          group('when its own session passes S1,', () {
            late TeamUnit unit;
            late StateUnit drawn;

            setUpAll(() async {
              await world.units.pass(reviewer.token, 'S1');
              unit = await world.unitOf(coordinator, 'S1');
              final snapshot = await untilDone(
                world.state.watch(coordinator.chatId).first,
                'the coordinator\'s state, opened anew',
              );
              drawn = snapshot.units!.singleWhere((each) => each.name == 'S1');
            });

            test('then S1 is passed, reviewed by app-reviewer.', () {
              expect(
                (unit.status, unit.reviewer),
                (UnitStatus.passed, 'app-reviewer'),
              );
            });

            test(
              'then the coordinator\'s state draws S1 passed, reviewed by app-reviewer.',
              () {
                expect(
                  (drawn.status, drawn.reviewer),
                  (UnitStatus.passed, 'app-reviewer'),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok rests, beside its member old-hand, ended, with S7 held, and team.yaml giving grok its line reviewed by the server-reviewer and old-hand its own reviewed by the app-reviewer,',
        () {
          const team = '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer, wake: [pass, third round], repeats: park }
members:
  grok: { lane: standard, reviewer: server-reviewer } # a second hand
  old-hand: { lane: standard, reviewer: app-reviewer } # an ended hand
compact:
  reviewer: never
  implementer: never
stall: never
''';
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate grok;
          late Teammate oldHand;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: team);
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.member(coordinator, 'reviewer', name: 'app-reviewer');
            oldHand = await world.member(
              coordinator,
              'implementer',
              name: 'old-hand',
            );
            await world.units.add(
              coordinator.token,
              member: 'old-hand',
              brief: briefOf('S7', 'The held'),
              hold: true,
            );
            await endIn(world.chats, oldHand);
          });

          group('when the coordinator renames grok old-hand,', () {
            late String printed;
            late List<(String, int)> listed;
            late List<String> queue;
            late ChatListRow? left;
            late String teamYaml;

            setUpAll(() async {
              printed = await world.house().renameChat(
                coordinator.token,
                'grok',
                'old-hand',
              );
              // The ended old-hand leaves the team last.
              await until(
                () =>
                    world.chats.list.rowOf(oldHand.chatId)?.coordinatorChatId ==
                    null,
                what: 'the ended old-hand out of the team',
              );
              left = world.chats.list.rowOf(oldHand.chatId);
              listed = [
                for (final view in await world.chats.team.list(
                  coordinator.token,
                ))
                  (view.name, view.chatId),
              ];
              queue = await world.queueOf(coordinator, 'old-hand');
              teamYaml = await File(world.teamYaml).readAsString();
            });

            test('then the call prints grok\'s chat renamed.', () {
              expect(printed, 'chat ${grok.chatId} · renamed');
            });

            test('then agent ls lists old-hand once, as grok\'s chat.', () {
              expect(
                [
                  for (final (name, chatId) in listed)
                    if (name == 'old-hand') chatId,
                ],
                [grok.chatId],
              );
            });

            test(
              'then S7, held, is in old-hand\'s queue, grok\'s chat\'s.',
              () {
                expect(queue, ['S7']);
              },
            );

            test(
              'then the ended old-hand\'s chat left the team for Archived.',
              () {
                expect(
                  (left?.coordinatorChatId, left?.archivedAt != null),
                  (null, true),
                );
              },
            );

            test(
              'then team.yaml gives old-hand grok\'s line in place of its own, the rest as it was.',
              () {
                expect(
                  teamYaml,
                  team
                      .replaceFirst(
                        '  old-hand: { lane: standard, reviewer: app-reviewer } '
                            '# an ended hand\n',
                        '',
                      )
                      .replaceFirst('  grok: {', '  old-hand: {'),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok, reviewed by the server-reviewer in team.yaml, renamed old-hand, a name team.yaml gave the app-reviewer to review,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: '''
members:
  grok: { lane: standard, reviewer: server-reviewer }
  old-hand: { lane: standard, reviewer: app-reviewer }
compact:
  reviewer: never
  implementer: never
stall: never
''',
            );
            coordinator = await world.coordinator();
            await world.member(coordinator, 'implementer', name: 'grok');
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.member(coordinator, 'reviewer', name: 'app-reviewer');
            await world.house().renameChat(
              coordinator.token,
              'grok',
              'old-hand',
            );
          });

          group('when the coordinator adds S8 for old-hand,', () {
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'old-hand',
                brief: briefOf('S8', 'The next'),
              );
              unit = await world.unitOf(coordinator, 'S8');
            });

            test(
              'then S8 is reviewed by the server-reviewer, grok\'s own (S525\'s answer, 3).',
              () {
                expect(unit.reviewer, 'server-reviewer');
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok rests, its member gone deleted with S9 held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate grok;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            final gone = await world.member(
              coordinator,
              'implementer',
              name: 'gone',
            );
            await world.units.add(
              coordinator.token,
              member: 'gone',
              brief: briefOf('S9', 'The orphan'),
              review: 'server-reviewer',
              hold: true,
            );
            await world.delete(gone);
          });

          group('when the coordinator renames grok gone,', () {
            late List<(String, int)> listed;
            late List<String> queue;

            setUpAll(() async {
              await world.house().renameChat(coordinator.token, 'grok', 'gone');
              listed = [
                for (final view in await world.chats.team.list(
                  coordinator.token,
                ))
                  (view.name, view.chatId),
              ];
              queue = await world.queueOf(coordinator, 'gone');
            });

            test('then agent ls lists gone once, as grok\'s chat.', () {
              expect(
                [
                  for (final (name, chatId) in listed)
                    if (name == 'gone') chatId,
                ],
                [grok.chatId],
              );
            });

            test('then S9, held, is in gone\'s queue, grok\'s chat\'s.', () {
              expect(queue, ['S9']);
            });
          });
        },
      );

      group(
        'Given a coordinator whose member grok built S1, landed, and S3, dropped, and has S2 queued,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: '$grokTeam\nprojects:\n  app:\n    branch: stop\n',
            );
            coordinator = await world.coordinator();
            final grok = await world.member(
              coordinator,
              'implementer',
              name: 'grok',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.git(world.repositoryOf(coordinator), [
              'checkout',
              '-q',
              '-b',
              'stop',
            ]);
            await world.inReview(coordinator, grok, reviewer, 'S1', round: 1);
            await world.units.pass(reviewer.token, 'S1');
            await world.endTurn(reviewer);
            await world.units.land(coordinator.token, [
              'S1',
            ], message: 'feat: Add S1');
            await world.units.lands;
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S3', 'The dropped'),
            );
            await world.units.drop(coordinator.token, 'S3');
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S2', 'The next'),
            );
          });

          group('when the coordinator renames grok app-builder,', () {
            late List<(String, String)> units;
            late List<String> landedDone;

            setUpAll(() async {
              await world.house().renameChat(
                coordinator.token,
                'grok',
                'app-builder',
              );
              units = [
                for (final name in ['S1', 'S2', 'S3'])
                  switch (await world.unitOf(coordinator, name)) {
                    final unit => (unit.name, unit.member),
                  },
              ];
              landedDone = [
                for (final (kind, by) in await world.stepsOf(coordinator, 'S1'))
                  if (kind == UnitStepKind.done) by,
              ];
            });

            test(
              'then S1\'s done, landed, keeps grok (S525\'s answer, 1).',
              () {
                expect(landedDone, ['grok']);
              },
            );

            test(
              'then S1, landed, and S3, dropped, keep grok, the name they were written under, and S2 is app-builder\'s.',
              () {
                expect(units, [
                  ('S1', 'grok'),
                  ('S2', 'app-builder'),
                  ('S3', 'grok'),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok it renamed app-builder, its team compacting members,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate grok;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            world.chats.team.compactor = world.compactor;
            await world.house().renameChat(
              coordinator.token,
              'grok',
              'app-builder',
            );
          });

          test(
            'when the coordinator stops grok, then it\'s refused: no one in the team goes by grok.',
            () async {
              await expectLater(
                world.chats.team.stop(coordinator.token, 'grok'),
                _refused(AgentErrorKind.notFound, 'no grok in your team'),
              );
            },
          );

          test(
            'when the coordinator stops app-builder, then grok\'s chat stops.',
            () async {
              expect(
                await world.chats.team.stop(coordinator.token, 'app-builder'),
                isTrue,
              );
            },
          );

          test(
            'when the coordinator compacts grok, then it\'s refused: no one in the team goes by grok.',
            () async {
              await expectLater(
                world.chats.team.compact(coordinator.token, 'grok', 'Units'),
                _refused(AgentErrorKind.notFound, 'no grok in your team'),
              );
            },
          );

          test(
            'when the coordinator compacts app-builder, then grok\'s chat compacts at its turn\'s end.',
            () async {
              expect(
                await world.chats.team.compact(
                  coordinator.token,
                  'app-builder',
                  'Units',
                ),
                'app-builder compacts at its turn\'s end, chat ${grok.chatId}',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member grok has S1 and then S2 on the item parser, S2 queued till S1 lands and S1 since in review by the server-reviewer, round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            final grok = await world.member(
              coordinator,
              'implementer',
              name: 'grok',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S1', 'The first'),
              item: 'parser',
            );
            await world.watchWith(grok, 'unit S1 is yours');
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S2', 'The second'),
              afterLand: 'S1',
              item: 'parser',
            );
            await world.units.done(
              grok.token,
              'S1',
              await world.patchAdding(coordinator, 'S1 round 1'),
              '',
            );
            await world.endTurn(grok);
            await world.watchWith(reviewer, 'unit S1 to review, round 1');
          });

          group('when the coordinator renames grok app-builder,', () {
            late String? line;
            late List<String> members;

            setUpAll(() async {
              await world.house().renameChat(
                coordinator.token,
                'grok',
                'app-builder',
              );
              line = world.itemLineOf(coordinator, 'parser');
              members = [
                for (final member in (await world.viewOf(
                  coordinator,
                  'parser',
                )).members)
                  member.name,
              ];
            });

            test(
              'then the item parser\'s line is still S1\'s, its latest step\'s, in review (state-r3/p1 A).',
              () {
                expect(line, 'S1 · in review, round 1 · server-reviewer');
              },
            );

            test(
              'then the item parser\'s members are app-builder and the server-reviewer.',
              () {
                expect(members, ['app-builder', 'server-reviewer']);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member grok has S1 queued, held, and its own line in team.yaml, reviewed by the server-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate grok;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'grok',
              brief: briefOf('S1', 'The first'),
              hold: true,
            );
          });

          group(
            'when the coordinator renames grok\'s chat by its number first-hand and second-hand at once,',
            () {
              late List<String> printed;
              late List<String> listed;
              late String? member;
              late String teamYaml;

              setUpAll(() async {
                printed = await Future.wait([
                  world.house().renameChat(
                    coordinator.token,
                    'chat:${grok.chatId}',
                    'first-hand',
                  ),
                  world.house().renameChat(
                    coordinator.token,
                    'chat:${grok.chatId}',
                    'second-hand',
                  ),
                ]);
                listed = [
                  for (final view in await world.chats.team.list(
                    coordinator.token,
                  ))
                    view.name,
                ];
                member = (await world.unitOf(coordinator, 'S1')).member;
                teamYaml = await File(world.teamYaml).readAsString();
              });

              test('then both calls print grok\'s chat renamed.', () {
                expect(printed, [
                  'chat ${grok.chatId} · renamed',
                  'chat ${grok.chatId} · renamed',
                ]);
              });

              test(
                'then agent ls lists it as second-hand, beside the server-reviewer.',
                () {
                  expect(listed, ['second-hand', 'server-reviewer']);
                },
              );

              test('then S1 is second-hand\'s.', () {
                expect(member, 'second-hand');
              });

              test(
                'then team.yaml gives second-hand grok\'s line and names it the light-implementer\'s reviewer.',
                () {
                  expect(
                    teamYaml,
                    grokTeam
                        .replaceFirst('  grok: {', '  second-hand: {')
                        .replaceFirst(
                          '{ lane: light, reviewer: grok }',
                          '{ lane: light, reviewer: second-hand }',
                        ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose S79, after round 1\'s findings by the server-reviewer, was handed in for its second review and moved to server-reviewer-2, which it renamed app-reviewer,',
        () {
          late UnitWorld world;
          late Teammate reviewer2;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: the list forgets its last row.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              '',
            );
            await world.endTurn(implementer);
            await world.units.move(
              coordinator.token,
              'S79',
              review: 'server-reviewer-2',
            );
            await world.house().renameChat(
              coordinator.token,
              'server-reviewer-2',
              'app-reviewer',
            );
          });

          test(
            'when its session takes S79 with unit next, then it\'s given round 1\'s findings, which it missed (S395).',
            () async {
              final next = await world.units.next(reviewer2.token);

              expect(
                next,
                contains(
                  'findings by server-reviewer, round 1:\n'
                  '    blocker: the list forgets its last row.\n',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-reviewer passed S80, then was renamed app-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
            await world.house().renameChat(
              coordinator.token,
              'server-reviewer',
              'app-reviewer',
            );
          });

          test(
            'when the coordinator drops S80, then app-reviewer is asked to remove the trees and copies it made for it (disk/p2 A).',
            () async {
              await world.units.drop(coordinator.token, 'S80');
              final told = await world.watchWith(reviewer, 'S80 was dropped');

              expect(told, [
                'S80 was dropped: remove the trees and copies you made for '
                    'it, keeping what you still need.',
              ]);
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-implementer runs in its implementer role, which names the standard lane and the server-reviewer, with no line in team.yaml,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
              team: roleTeam,
            );
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          group('when the coordinator renames the server-reviewer app-reviewer,', () {
            late String teamYaml;
            late String role;
            late List<List<String>> checked;

            setUpAll(() async {
              await world.house().renameChat(
                coordinator.token,
                'server-reviewer',
                'app-reviewer',
              );
              teamYaml = await File(world.teamYaml).readAsString();
              role = await File('${world.roles}/implementer.md').readAsString();
              checked = [
                for (final line in (await world.units.checkTeam(
                  coordinator.token,
                )).split('\n').skip(1))
                  line.split(RegExp(r'\s{2,}')),
              ];
            });

            test(
              'then team.yaml gives the server-implementer the app-reviewer to review on a line of its own (S525\'s answer, 2).',
              () {
                expect(
                  teamYaml,
                  roleTeam.replaceFirst(
                    '  light-implementer: { lane: light }\n',
                    '  light-implementer: { lane: light }\n'
                        '  server-implementer: {reviewer: app-reviewer}\n',
                  ),
                );
              },
            );

            test(
              'then its role file still names the server-reviewer (S525\'s answer, 2).',
              () {
                expect(role, contains('reviewer: server-reviewer\n'));
              },
            );

            test(
              'then team check reads the server-implementer reviewed by the app-reviewer, as team.yaml overrides.',
              () {
                expect(checked.first, [
                  'server-implementer',
                  'standard · reviewed by app-reviewer',
                  'team.yaml overrides',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose harbor-implementer and tide-implementer run in its implementer role, which names the server-reviewer, team.yaml giving harbor-implementer a line that names its lane alone and tide-implementer one that names the tide-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
              team: linesTeam,
            );
            coordinator = await world.coordinator();
            for (final name in ['harbor-implementer', 'tide-implementer']) {
              await world.member(coordinator, 'implementer', name: name);
            }
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          test(
            'when the coordinator renames the server-reviewer app-reviewer, then team.yaml adds the app-reviewer to harbor-implementer\'s line, its lane kept, and leaves tide-implementer\'s as it was (S525\'s answer, 2).',
            () async {
              await world.house().renameChat(
                coordinator.token,
                'server-reviewer',
                'app-reviewer',
              );

              expect(
                await File(world.teamYaml).readAsString(),
                linesTeam.replaceFirst(
                  '  harbor-implementer: { lane: standard }\n',
                  '  harbor-implementer: { lane: standard, reviewer: app-reviewer }\n',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-implementer runs in its implementer role, which names the standard lane and the server-reviewer, it renamed app-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
              team: roleTeam,
            );
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.house().renameChat(
              coordinator.token,
              'server-reviewer',
              'app-reviewer',
            );
          });

          test(
            'when the coordinator adds S81 for the server-implementer, then S81 is reviewed by the app-reviewer.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S81', 'Reviewed anew'),
              );

              expect(
                (await world.unitOf(coordinator, 'S81')).reviewer,
                'app-reviewer',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose members grok and the server-reviewer rest,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Housekeeping house;
          late Teammate grok;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: grokTeam);
            house = world.house();
            coordinator = await world.coordinator();
            grok = await world.member(coordinator, 'implementer', name: 'grok');
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          test(
            'when the coordinator renames grok grok, then the call prints grok\'s chat unchanged.',
            () async {
              expect(
                await house.renameChat(coordinator.token, 'grok', 'grok'),
                'chat ${grok.chatId} · unchanged',
              );
            },
          );

          test(
            'when the coordinator renames grok server-reviewer, then it\'s refused, naming the server-reviewer\'s chat as the name\'s.',
            () async {
              await expectLater(
                house.renameChat(coordinator.token, 'grok', 'server-reviewer'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'server-reviewer is chat ${reviewer.chatId}\'s in your '
                        'team: name another',
                  ),
                ),
              );
            },
          );

          test(
            'when grok renames itself app-builder, then it\'s refused: only its coordinator renames it.',
            () async {
              await expectLater(
                house.renameChat(grok.token, null, 'app-builder'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'chat ${grok.chatId} is grok in chat '
                        '${coordinator.chatId}\'s team: only its coordinator '
                        'renames it',
                  ),
                ),
              );
            },
          );

          test(
            'when the server-reviewer renames grok app-builder, then it\'s refused: only its coordinator renames it.',
            () async {
              await expectLater(
                house.renameChat(reviewer.token, 'grok', 'app-builder'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'chat ${grok.chatId} is grok in chat '
                        '${coordinator.chatId}\'s team: only its coordinator '
                        'renames it',
                  ),
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A call refused with [kind], saying [message] (mechanics only).
Matcher _refused(AgentErrorKind kind, String message) => throwsA(
  isA<AgentException>()
      .having((error) => error.kind, 'kind', kind)
      .having((error) => error.message, 'message', message),
);
