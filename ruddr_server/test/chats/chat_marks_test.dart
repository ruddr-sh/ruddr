import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate, gitRepository;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/held_records.dart';
import 'support/holding_app.dart';
import 'support/model_world.dart';

/// An app that comes back names the chats it holds, each by the mark it
/// came with, and gets what isn't as it holds it (S643; phone-open/p1): the
/// server alone compares, each part with the chat as it's read then. What
/// changed while the app followed it has no mark. The chats and their words
/// are made up.
void main() {
  /// How long a when waits for what comes while a record's read is held:
  /// less than a test's bound, so what waits for the read fails in it.
  const whileHeld = Duration(seconds: 30);

  /// Your message "Draw it." at 09:00 and its reply "Drawn." a minute
  /// later.
  final drawn = [
    claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 23, 9)),
    claudeReply(
      'r1',
      'Drawn.',
      DateTime.utc(2026, 12, 23, 9, 1),
      tokens: 1000,
    ),
  ];

  /// A decision asking "Which way?", its options A, the recommendation, and
  /// B.
  const whichWay = '# Which way?\n## A. Left {rec}\n## B. Right';

  /// Appends [chat]'s agent's reply [text] to its record, now, and waits for
  /// its row to read it.
  Future<void> replies(
    ModelWorld world,
    Teammate chat,
    String text,
  ) async {
    final path = (await world.chats.transcripts.transcriptsOf(
      chat.chatId,
    )).last.path;
    await appendLines(path, [
      claudeReply('r2', text, DateTime.now().toUtc(), tokens: 1000),
    ]);
    await until(
      () => world.chats.list.rowOf(chat.chatId)?.latestMessage == text,
      what: 'the row to read "$text"',
    );
  }

  /// Opens [chat]'s decision "Which way?" on [topic], waiting on you, and
  /// returns its row's id.
  Future<int> opensWhichWay(
    ModelWorld world,
    Teammate chat, {
    required String topic,
  }) async {
    await world.world.decisions.open(
      chat.token,
      topic: topic,
      kind: DecisionKind.one,
      waits: true,
      markdown: whichWay,
    );
    return (await world.world.rowsOf(
      chat,
    )).singleWhere((row) => row.topic == topic).id!;
  }

  withServerpod(
    'What an app that comes back is sent',
    (sessionBuilder, _) {
      group(
        'Given an app that went away holding atlas, with its decision shell/p1 and its state\'s plan "Planned", and harbor,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late Teammate harbor;
          late int decision;
          late HoldingApp app;

          /// What a chat's tail waits for as it opens; nothing while null.
          Completer<void>? tailOpens;

          setUp(() async {
            tailOpens = null;
            world = await ModelWorld.start(
              sessionBuilder,
              tailPace: (_) => tailOpens?.future,
            );
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            harbor = await world.chatWith('harbor', drawn, last: 'Drawn.');
            decision = await opensWhichWay(world, atlas, topic: 'shell');
            await world.state.set(
              atlas.token,
              'plan',
              title: 'The plan',
              markdown: 'Planned',
            );
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
          });

          test(
            'when it comes back and nothing changed, '
            'then each chat is as it holds it, every part of it, with no model sent.',
            () async {
              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [app.kindsOf(chat.chatId), app.asHeldOf(chat.chatId)],
                ],
                everyElement([
                  everyElement(
                    isIn([ChatModelEventKind.held, ChatModelEventKind.follows]),
                  ),
                  {
                    ChatModelPart.map,
                    ChatModelPart.state,
                    ChatModelPart.threads,
                  },
                ]),
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when atlas\'s agent replies "Built." meanwhile, and it comes back, '
            'then atlas comes whole but its state and threads, and harbor is as it holds it.',
            () async {
              await replies(world, atlas, 'Built.');

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  app.answerFor(atlas.chatId).model?.turn.items.last.text,
                  app.asHeldOf(atlas.chatId),
                  app.answerFor(harbor.chatId).kind,
                ],
                [
                  'Built.',
                  {ChatModelPart.state, ChatModelPart.threads},
                  ChatModelEventKind.held,
                ],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when you see shell/p1 meanwhile, which draws no line, and it comes back, '
            'then atlas comes whole, shell/p1 seen.',
            () async {
              await world.world.decisions.seen(decision, version: 1);

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  app.answerFor(atlas.chatId).kind,
                  app
                      .chats[atlas.chatId]!
                      .decisions
                      .single
                      .decision
                      .seenVersion,
                ],
                [ChatModelEventKind.model, 1],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when its plan becomes "Designed" meanwhile, and it comes back, '
            'then atlas is as it holds it, and its state alone comes, whole.',
            () async {
              await world.state.set(atlas.token, 'plan', markdown: 'Designed');

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  app.answerFor(atlas.chatId).kind,
                  [
                    for (final event in app.told)
                      if (event.chatId == atlas.chatId)
                        ?event.stateChange?.kind,
                  ],
                  app.asHeldOf(atlas.chatId),
                ],
                [
                  ChatModelEventKind.held,
                  [StateEventKind.snapshot],
                  {ChatModelPart.map, ChatModelPart.threads},
                ],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when you write the draft "Docked." meanwhile, and it comes back, '
            'then atlas is as it holds it, with its draft.',
            () async {
              await world.chats.agents.setDraft(atlas.chatId, 'Docked.');

              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  app.answerFor(atlas.chatId).kind,
                  app.chats[atlas.chatId]!.draft.text,
                ],
                [ChatModelEventKind.held, 'Docked.'],
              );
            },
          );

          test(
            'when harbor is archived meanwhile, and it comes back, '
            'then it holds atlas and not harbor, and hears nothing of harbor.',
            () async {
              await world.rests(harbor);
              await world.chats.agents.ask(harbor.chatId, const m.Archive());
              await until(
                () => world.chats.list.rowOf(harbor.chatId)?.archivedAt != null,
                what: 'harbor to be archived',
              );

              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  app.chats.containsKey(atlas.chatId),
                  app.chats.containsKey(harbor.chatId),
                  app.kindsOf(harbor.chatId),
                ],
                [true, false, <ChatModelEventKind>[]],
              );
            },
          );

          test(
            'when harbor is archived and taken out of the archive meanwhile, and it comes back, '
            'then it holds harbor as an app that opens for the first time does.',
            () async {
              await world.rests(harbor);
              await world.chats.agents.ask(harbor.chatId, const m.Archive());
              await until(
                () => world.chats.list.rowOf(harbor.chatId)?.archivedAt != null,
                what: 'harbor to be archived',
              );
              await world.chats.agents.ask(harbor.chatId, const m.Reopen());
              await until(
                () =>
                    world.chats.list.rowOf(harbor.chatId)?.archivedAt == null &&
                    world.chats.agents.agentOf(harbor.chatId) != null,
                what: 'harbor to be back',
              );

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(app.everything, anew);
            },
          );

          test(
            'when harbor is archived and taken out of the archive meanwhile, its tail still opening, and it comes back, '
            'then nothing is said of harbor, which it holds as it was, until its tail opens.',
            () async {
              await world.rests(harbor);
              await world.chats.agents.ask(harbor.chatId, const m.Archive());
              await until(
                () => world.chats.list.rowOf(harbor.chatId)?.archivedAt != null,
                what: 'harbor to be archived',
              );
              final opens = tailOpens = Completer<void>();
              addTearDown(() {
                if (!opens.isCompleted) opens.complete();
              });
              await world.chats.agents.ask(harbor.chatId, const m.Reopen());
              await until(
                () => world.chats.list.opening(harbor.chatId),
                what: 'harbor\'s tail to be opening',
              );

              app.opens(world);
              await app.until(
                () => app.onWayOf(atlas.chatId)?.isEmpty ?? false,
                what: 'atlas to come',
              );
              final meanwhile = [...app.kindsOf(harbor.chatId)];
              final held = app.chats.containsKey(harbor.chatId);
              opens.complete();
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [meanwhile, held, app.kindsOf(harbor.chatId).isEmpty],
                [<ChatModelEventKind>[], true, false],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when it comes back, and harbor is archived and taken out of the archive as it follows them, '
            'then harbor goes, then comes whole, none of it as it held it.',
            () async {
              await world.rests(harbor);

              app.opens(world);
              await app.caughtUp();
              await world.chats.agents.ask(harbor.chatId, const m.Archive());
              await app.until(
                () => !app.chats.containsKey(harbor.chatId),
                what: 'harbor to go',
              );
              await world.chats.agents.ask(harbor.chatId, const m.Reopen());
              await app.until(
                () => app.chats.containsKey(harbor.chatId),
                what: 'harbor to come back',
              );
              await app.caughtUp();

              final told = [
                for (final event in app.told)
                  if (event.chatId == harbor.chatId) event,
              ];
              final went = told.indexWhere(
                (event) => event.kind == ChatModelEventKind.gone,
              );
              expect(
                [
                  told.first.kind,
                  told[went + 1].kind,
                  [
                    for (final event in told.skip(went)) ...?event.asHeld,
                  ],
                ],
                [
                  ChatModelEventKind.held,
                  ChatModelEventKind.model,
                  <ChatModelPart>[],
                ],
              );
            },
          );

          test(
            'when it comes back with marks no server made, '
            'then every chat comes whole.',
            () async {
              app.opens(
                world,
                naming: {atlas.chatId: 'nonsense', harbor.chatId: '.......'},
              );
              await app.caughtUp();

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [
                      app.answerFor(chat.chatId).kind,
                      app.asHeldOf(chat.chatId),
                    ],
                ],
                everyElement([ChatModelEventKind.model, <ChatModelPart>{}]),
              );
            },
          );

          test(
            'when the server starts anew, and it comes back with its marks, '
            'then each chat is as it holds it, every part of it, with no model sent (S819).',
            () async {
              await world.close();
              final again = await ModelWorld.start(
                sessionBuilder,
                after: world,
              );

              app.opens(again);
              await app.caughtUp();
              final anew = await app.heldAnew(again);

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [
                      app.answerFor(chat.chatId).kind,
                      app.asHeldOf(chat.chatId),
                    ],
                ],
                everyElement([
                  ChatModelEventKind.held,
                  {
                    ChatModelPart.map,
                    ChatModelPart.state,
                    ChatModelPart.threads,
                  },
                ]),
              );
              expect(app.everything, anew);
            },
          );
        },
      );

      group(
        'Given an app that holds atlas and follows it, and atlas\'s agent\'s reply "Built.", which it took,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp app;

          setUp(() async {
            world = await ModelWorld.start(sessionBuilder);
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await replies(world, atlas, 'Built.');
            await app.until(
              () =>
                  app.chats[atlas.chatId]!.turn.items.last.text == 'Built.' &&
                  app.kindsOf(atlas.chatId).last == ChatModelEventKind.map,
              what: 'the app to take "Built." and the map with it',
            );
          });

          test(
            'when it goes away and comes back, '
            'then atlas\'s turn and map come whole, though it holds both right.',
            () async {
              final before = app.everything;

              await app.leaves();
              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  app.answerFor(atlas.chatId).kind,
                  app.asHeldOf(atlas.chatId),
                  [
                    for (final event in app.told) ?event.map?.first,
                  ],
                ],
                [
                  ChatModelEventKind.model,
                  {ChatModelPart.state, ChatModelPart.threads},
                  [0],
                ],
              );
              expect(app.everything, before);
            },
          );
        },
      );

      group(
        'Given an app that followed atlas as your thread "Next week" showed there, hc holding its message, and went away,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp app;
          late Completer<void> answer;
          late Future<Object?> starting;

          setUp(() async {
            world = await ModelWorld.start(sessionBuilder);
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            await world.rests(atlas);
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            answer = Completer();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            final reached = Completer<void>();
            world.chats.terminals.answeringSend = (_, _) {
              if (!reached.isCompleted) reached.complete();
              return answer.future;
            };
            starting = world.threads
                .begin(atlas.chatId, 'What goes in?', topic: 'Next week')
                .then<Object?>((thread) => thread, onError: (Object e) => e);
            await untilDone(reached.future, 'hc asked to type it');
            await app.until(
              () => app.chats[atlas.chatId]!.threads.isNotEmpty,
              what: 'the thread to show in the app',
            );
            await app.leaves();
          });

          test(
            'when hc refuses it meanwhile, so that atlas stands as the app first took it, and the app comes back, '
            'then it holds no thread there.',
            () async {
              answer.completeError(FakeHcError('finished', 't1 has finished'));
              await starting;

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(app.chats[atlas.chatId]!.threads, isEmpty);
              expect(app.everything, anew);
            },
          );
        },
      );

      group(
        'Given an app that went away holding atlas, with its decision shell/p1, whose read then waits,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HeldRecords held;
          late HoldingApp app;
          var holds = false;

          setUp(() async {
            holds = false;
            held = HeldRecords(({required page, required id}) => holds);
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
            );
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            await opensWhichWay(world, atlas, topic: 'shell');
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
            holds = true;
          });

          test(
            'when it comes back, and atlas\'s agent replies "Built." before shell/p1 is read, '
            'then atlas comes whole at once, then "Built.", and shell/p1 once it is.',
            () async {
              app.opens(world);
              await untilDone(held.reached, 'the read of shell/p1');
              await replies(world, atlas, 'Built.');
              await untilDone(
                app.until(
                  () => app
                      .kindsOf(atlas.chatId)
                      .contains(
                        ChatModelEventKind.items,
                      ),
                  what: '"Built." on the stream',
                ),
                'atlas to come with shell/p1 unread',
                within: whileHeld,
              );
              final meanwhile = [...app.kindsOf(atlas.chatId)];
              held.open();
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  meanwhile.first,
                  meanwhile.contains(ChatModelEventKind.decision),
                  app
                      .kindsOf(atlas.chatId)
                      .contains(
                        ChatModelEventKind.decision,
                      ),
                ],
                [ChatModelEventKind.model, false, true],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when it comes back, and atlas is archived before shell/p1 is read, '
            'then atlas goes, and nothing else is said of it.',
            () async {
              await world.rests(atlas);
              app.opens(world);
              await untilDone(held.reached, 'the read of shell/p1');
              await world.chats.agents.ask(atlas.chatId, const m.Archive());
              await app.until(
                () => app.kindsOf(atlas.chatId).isNotEmpty,
                what: 'a word on atlas',
              );
              held.open();
              await app.caughtUp();

              expect(
                [
                  app.kindsOf(atlas.chatId),
                  app.chats.containsKey(atlas.chatId),
                ],
                [
                  [ChatModelEventKind.gone],
                  false,
                ],
              );
            },
          );
        },
      );

      group(
        'Given an app that went away holding atlas, with its decisions shell/p1 and picker/p1, and picker/p1\'s read then waits,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late int shell;
          late int picker;
          late HeldRecords held;
          late HoldingApp app;

          setUp(() async {
            int? waits;
            held = HeldRecords(({required page, required id}) => id == waits);
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
            );
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            shell = await opensWhichWay(world, atlas, topic: 'shell');
            picker = await opensWhichWay(world, atlas, topic: 'picker');
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
            waits = picker;
          });

          test(
            'when you see shell/p1 meanwhile, and it comes back, '
            'then atlas comes whole, and shell/p1 seen, before picker/p1 is read.',
            () async {
              await world.world.decisions.seen(shell, version: 1);

              app.opens(world);
              await untilDone(
                app.until(
                  () => app
                      .kindsOf(atlas.chatId)
                      .contains(ChatModelEventKind.decision),
                  what: 'a decision of atlas',
                ),
                'atlas to come with picker/p1 unread',
                within: whileHeld,
              );
              final meanwhile = [
                app.answerFor(atlas.chatId).kind,
                for (final event in app.told) ?event.decision?.decision.id,
              ];
              held.open();
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(meanwhile, [ChatModelEventKind.model, shell]);
              expect(app.everything, anew);
            },
          );
        },
      );

      group(
        'Given an app that went away holding atlas, with its decision shell/p1 and its page plan, whose read then waits,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late int shell;
          late HeldRecords held;
          late HoldingApp app;

          setUp(() async {
            var waits = false;
            held = HeldRecords(({required page, required id}) => page && waits);
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
            );
            final repository = await gitRepository(name: 'reef');
            atlas = await world.chatWith(
              'atlas',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            shell = await opensWhichWay(world, atlas, topic: 'shell');
            await writeIn(repository, 'plan/index.html', '<p>Plan</p>');
            await world.world.pages.open(
              atlas.token,
              file: '$repository/plan/index.html',
              topic: 'plan',
            );
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
            waits = true;
          });

          test(
            'when you see shell/p1 meanwhile, and it comes back, '
            'then atlas comes whole before its page is read.',
            () async {
              await world.world.decisions.seen(shell, version: 1);

              app.opens(world);
              await untilDone(
                app.until(
                  () => app.kindsOf(atlas.chatId).isNotEmpty,
                  what: 'a word on atlas',
                ),
                'atlas to come with its page unread',
                within: whileHeld,
              );
              final meanwhile = [...app.kindsOf(atlas.chatId)];
              held.open();
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  meanwhile.first,
                  meanwhile.contains(ChatModelEventKind.page),
                ],
                [ChatModelEventKind.model, false],
              );
              expect(app.everything, anew);
            },
          );

          test(
            'when its agent drops the page meanwhile, and it comes back, '
            'then atlas is as an app that opens for the first time holds it, its page dropped.',
            () async {
              await world.world.pages.drop(atlas.token, topic: 'plan');
              held.open();

              app.opens(world);
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                app.chats[atlas.chatId]!.pages.single.page.droppedAt,
                isNotNull,
              );
              expect(app.everything, anew);
            },
          );
        },
      );

      test(
        'Given an app that went away holding atlas, its page plan opened three messages of yours above its turn, its history\'s pages two items each, '
        'when its agent drops the page meanwhile, and it comes back, '
        'then atlas is as an app that opens for the first time holds it, with no page.',
        () async {
          final world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 12, 23, 9, 2),
            pager: (adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 2,
              window: 400,
              firstWindow: 400,
            ),
          );
          final repository = await gitRepository(name: 'reef');
          final atlas = await world.chatWith(
            'atlas',
            drawn,
            last: 'Drawn.',
            repository: repository,
          );
          await writeIn(repository, 'plan/index.html', '<p>Plan</p>');
          await world.world.pages.open(
            atlas.token,
            file: '$repository/plan/index.html',
            topic: 'plan',
          );
          final path = (await world.chats.transcripts.transcriptsOf(
            atlas.chatId,
          )).last.path;
          await appendLines(path, [
            for (final (step, minute) in [(2, 10), (3, 20), (4, 30)]) ...[
              claudePrompt(
                'p$step',
                'Step $step.',
                DateTime.utc(2026, 12, 23, 9, minute),
              ),
              claudeReply(
                'r$step',
                'Done $step.',
                DateTime.utc(2026, 12, 23, 9, minute + 1),
                tokens: 1000,
              ),
            ],
          ]);
          await until(
            () =>
                world.chats.list.rowOf(atlas.chatId)?.latestMessage ==
                'Done 4.',
            what: 'the row to read "Done 4."',
          );
          final app = HoldingApp()..opens(world);
          await app.caughtUp();
          final before = [...app.chats[atlas.chatId]!.pages];
          await app.leaves();

          await world.world.pages.drop(atlas.token, topic: 'plan');
          app.opens(world);
          await app.caughtUp();
          final anew = await app.heldAnew(world);

          expect(
            [
              [for (final page in before) page.page.topic],
              app.chats[atlas.chatId]!.pages,
            ],
            [
              ['plan'],
              isEmpty,
            ],
          );
          expect(app.everything, anew);
        },
      );

      group(
        'Given an app that went away holding atlas, with its decision shell/p1, whose read then waits, and harbor, last active before it, on a server that builds one chat\'s answer at a time,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late Teammate harbor;
          late HeldRecords held;
          late HoldingApp app;

          setUp(() async {
            var waits = false;
            held = HeldRecords(({required page, required id}) => waits);
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
              buildsAtOnce: 1,
            );
            harbor = await world.chatWith('harbor', drawn, last: 'Drawn.');
            await world.rests(harbor);
            atlas = await world.chatWith('atlas', [
              claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 23, 10)),
              claudeReply(
                'r1',
                'Drawn.',
                DateTime.utc(2026, 12, 23, 10, 1),
                tokens: 1000,
              ),
            ], last: 'Drawn.');
            await opensWhichWay(world, atlas, topic: 'shell');
            await world.rests(atlas);
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
            waits = true;
          });

          test(
            'when it comes back, nothing changed, '
            'then harbor is told as it holds it while shell/p1 waits, and atlas once it\'s read.',
            () async {
              app.opens(world);
              await untilDone(held.reached, 'the read of shell/p1');
              await untilDone(
                app.until(
                  () => app.onWayOf(harbor.chatId)?.isEmpty ?? false,
                  what: 'harbor to be in',
                ),
                'harbor to come with shell/p1 unread',
                within: whileHeld,
              );
              final meanwhile = [...app.kindsOf(atlas.chatId)];
              held.open();
              await app.caughtUp();

              expect(
                [
                  app.answerFor(harbor.chatId).kind,
                  meanwhile,
                  app.answerFor(atlas.chatId).kind,
                ],
                [
                  ChatModelEventKind.held,
                  <ChatModelEventKind>[],
                  ChatModelEventKind.held,
                ],
              );
            },
          );

          test(
            'when harbor\'s agent replies "Built." meanwhile, and it comes back, '
            'then harbor comes whole, its map too, while shell/p1 waits.',
            () async {
              await replies(world, harbor, 'Built.');

              app.opens(world);
              await untilDone(held.reached, 'the read of shell/p1');
              await untilDone(
                app.until(
                  () => app.onWayOf(harbor.chatId)?.isEmpty ?? false,
                  what: 'harbor to be in',
                ),
                'harbor to come with shell/p1 unread',
                within: whileHeld,
              );
              final meanwhile = [...app.kindsOf(atlas.chatId)];
              held.open();
              await app.caughtUp();
              final anew = await app.heldAnew(world);

              expect(
                [
                  app.answerFor(harbor.chatId).kind,
                  app.kindsOf(harbor.chatId).contains(ChatModelEventKind.map),
                  meanwhile,
                ],
                [
                  ChatModelEventKind.model,
                  true,
                  <ChatModelEventKind>[],
                ],
              );
              expect(app.everything, anew);
            },
          );
        },
      );

      group(
        'Given an app that went away holding atlas, with its decision shell/p1, which can\'t be read since,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp app;

          setUp(() async {
            var fails = false;
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: ({required page, required id}) => fails && !page
                  ? Future.error(StateError('no reading decision $id'))
                  : null,
            );
            atlas = await world.chatWith('atlas', drawn, last: 'Drawn.');
            await opensWhichWay(world, atlas, topic: 'shell');
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
            fails = true;
          });

          test(
            'when it comes back, '
            'then atlas goes, as a chat whose model can\'t be read does.',
            () async {
              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  app.kindsOf(atlas.chatId),
                  app.chats.containsKey(atlas.chatId),
                ],
                [
                  [ChatModelEventKind.gone],
                  false,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
