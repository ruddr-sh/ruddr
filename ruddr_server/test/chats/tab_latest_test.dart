import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show sends;
import '../transcripts/support/fixtures.dart';
import 'support/listed_models.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat started from a model's tab follows the tab's latest (S568;
/// picker/p10 A; other-agents.md, *Models from the agent*): a tab named
/// with no version, its card's pick, its role's short name, or its agent's
/// own default as the card showed it. When that latest moves, in the
/// agent's own list or in models.yaml, the chat moves onto it at its next
/// rest, by a relaunch of the same session at the effort nearest its own,
/// nothing typed into its terminal, with Ruddr's line "Now on Opus 5.6".
/// A model picked by its id, a role's that names a version, and a
/// `/model` typed in its terminal stay where they are; a chat mid-turn
/// waits for its rest, and a paused or archived one doesn't move. A chat
/// from before, which kept only an id, follows the tab of its id's family.
void main() {
  withServerpod(
    'A chat follows its tab\'s latest',
    (builder, _) {
      /// A scratch file [name] holding [text]; returns its path (mechanics
      /// only).
      Future<String> fileOf(String name, String text) async {
        final path = '${(await scratchFolder()).path}/$name';
        await File(path).writeAsString(text);
        return path;
      }

      /// The texts typed into [agents], their terminals, in order.
      List<Object?> typedInto(PauseWorld world, List<String> agents) => [
        for (final (terminal, text, _) in sends(world.core))
          if (agents.contains(terminal)) text,
      ];

      /// [chatId]'s lines of a move, as (kind, text).
      Future<List<(ChatItemKind, String?)>> movesIn(
        PauseWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.newVersion) (item.kind, item.text),
      ];

      /// What hc was asked for [agents]' chats after their first launches,
      /// in order: (chat, 'kill') as an old terminal of theirs ends, (chat,
      /// 'run') as a new one starts (mechanics only).
      List<(int, String)> endsAndStarts(
        PauseWorld world,
        List<AgentView> agents,
      ) {
        final terminals = {for (final each in agents) each.id: each.chatId};
        final chats = {for (final each in agents) '${each.chatId}': each};
        final asked = [
          for (final (method, params) in world.core.calls)
            if (method == 'terminal.kill' &&
                terminals.containsKey(params['terminal']))
              (terminals[params['terminal']]!, 'kill')
            else if (method == 'terminal.run' &&
                chats.containsKey((params['labels'] as Map?)?['ruddr.chat']))
              (
                chats[(params['labels'] as Map)['ruddr.chat']]!.chatId,
                'run',
              ),
        ];
        return asked.skipWhile((each) => each.$2 == 'run').toList();
      }

      /// The terminals of [agents] hc was asked to end, in order.
      List<String> endsOf(PauseWorld world, List<AgentView> agents) => [
        for (final (method, params) in world.core.calls)
          if (method == 'terminal.kill' &&
              agents.any((each) => each.id == params['terminal']))
            params['terminal'] as String,
      ];

      /// Watches for [came], which [what] names, for as long as a test
      /// watches for what must not happen ([absentFor]), returning as soon
      /// as it holds (mechanics only).
      Future<void> watchFor(
        bool Function() came, {
        required String what,
      }) async {
        try {
          await until(came, within: absentFor, what: what);
        } on TimeoutException {
          // It never came: what the test reads.
        }
      }

      /// Has hc hold its answer to the next terminal it runs until
      /// [answering] completes; completes with that terminal's chat, by its
      /// label, as it's asked (mechanics only).
      Future<String> holdNextRun(FakeHcCore core, Future<void> answering) {
        final answer = core.onCall;
        final asked = Completer<String>();
        core.onCall = (method, params) async {
          if (method == 'terminal.run' && !asked.isCompleted) {
            asked.complete((params['labels'] as Map)['ruddr.chat'] as String);
            await answering;
          }
          return answer(method, params);
        };
        return asked.future.timeout(hangAfter);
      }

      /// The model [run], a launch's command line, names after `--model`.
      String? modelIn(List<String> run) => switch (run.indexOf('--model')) {
        final at when at >= 0 && at + 1 < run.length => run[at + 1],
        _ => null,
      };

      group(
        'Given a server reading Claude\'s own list, which names Opus 5.6 its latest Opus, models.yaml naming the tab Opus, and Claude\'s own default opus at xhigh, '
        'and the roles opus-coder, naming opus, and pinned, naming claude-opus-5-6, '
        'and resting Claude chats: one from the tab Opus at xhigh, reporting session "s568-tab", one picked on Opus 5 by its id, one from the tab whose /model claude-opus-4-8 was typed in its terminal, one from the tab you then picked on Opus 5 by its id, '
        'and one in opus-coder, one in pinned, one started on Claude\'s own default, one paused and one archived, both from the tab,',
        () {
          late ClaudeListing listing;
          late PauseWorld world;
          late AgentView tab;
          late AgentView byId;
          late AgentView typed;
          late AgentView repicked;
          late AgentView coder;
          late AgentView pinned;
          late AgentView own;
          late AgentView paused;
          late AgentView archived;

          setUpAll(() async {
            listing = await ClaudeListing.start();
            final roles = await scratchFolder();
            await File(
              '${roles.path}/opus-coder.md',
            ).writeAsString(
              '---\nagent: claude\nmodel: opus\n---\nYou code.\n',
            );
            await File('${roles.path}/pinned.md').writeAsString(
              '---\nagent: claude\nmodel: claude-opus-5-6\n---\nYou hold.\n',
            );
            final settings = await fileOf(
              'settings.json',
              '{"model": "opus", "modelSettings": {"claude-opus-5-6": {"effortLevel": "xhigh"}}}',
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              picking: picking,
              roles: Roles(directory: roles.path),
              models: ModelLists(
                path: await fileOf(
                  'models.yaml',
                  'claude:\n  models:\n    Opus: claude-opus-5-6\n',
                ),
                reads: listing.reads,
                own: OwnDefaults(
                  settings: {
                    AgentKind.claude: ClaudeSettings(
                      claudeSettingsFile(settings),
                    ),
                  },
                ),
              ),
            );
            Future<AgentView> resting(
              String session, {
              String? model,
              String? role,
            }) => claudeIn(
              world,
              session: session,
              model: model,
              effort: 'xhigh',
              role: role,
              replyModel: 'claude-opus-5-6',
              state: 'idle',
            );
            tab = await resting('s568-tab', model: 'Opus');
            byId = await resting('s568-id', model: 'claude-opus-5');
            typed = await resting('s568-typed', model: 'Opus');
            await statusLine(
              world,
              typed,
              model: 'claude-opus-4-8',
              effort: 'xhigh',
            );
            repicked = await resting('s568-repicked', model: 'Opus');
            await statusLine(
              world,
              repicked,
              model: 'claude-opus-5-6',
              effort: 'xhigh',
            );
            takesPicks(world, repicked);
            await world.picks!.pick(
              repicked.chatId,
              model: 'claude-opus-5',
              effort: 'xhigh',
            );
            await until(
              () => world.agents.pickLinesOf(repicked.chatId).isNotEmpty,
              what: 'the pick of Opus 5 taken',
            );
            coder = await resting('s568-coder', role: 'opus-coder');
            pinned = await resting('s568-pinned', role: 'pinned');
            own = await resting('s568-own');
            paused = await resting('s568-paused', model: 'Opus');
            await world.pauses.pause(paused.chatId);
            await until(
              () => world.stateOf(paused.chatId).pausedAt != null,
              what: 'the paused chat paused',
            );
            archived = await resting('s568-archived', model: 'Opus');
            await world.pauses.archive(archived.chatId);
          });

          group(
            'when Claude lists Opus 5.7, taking low, medium and high, as its next version does, '
            'and hc holds its answer to the first chat\'s new terminal a while,',
            () {
              late List<List<String>> runs;
              late List<Object?> typedIn;
              late List<(ChatItemKind, String?)> lines;
              late Map<String, int> launches;
              late List<(int, String)> moves;
              late String heldFirst;
              late List<String> endedWhileHeld;

              setUpAll(() async {
                final answering = Completer<void>();
                final held = holdNextRun(world.core, answering.future);
                await listing.names([
                  (
                    id: 'claude-opus-5-7',
                    name: 'Opus 5.7',
                    efforts: ['low', 'medium', 'high'],
                  ),
                ]);
                final first = await held;
                final followers = [tab, coder, own];
                await watchFor(
                  () => endsOf(world, followers).length > 1,
                  what: 'another chat\'s terminal ended',
                );
                endedWhileHeld = endsOf(world, followers);
                heldFirst = followers
                    .firstWhere((each) => '${each.chatId}' == first)
                    .id;
                answering.complete();
                final back = [
                  for (final each in [tab, coder, own])
                    await world.readyResumed(each),
                ];
                runs = [
                  for (final each in [tab, coder, own])
                    world.runsOf(each.chatId).last,
                ];
                moves = endsAndStarts(world, [tab, coder, own]);
                typedIn = typedInto(world, [
                  tab.id,
                  for (final each in back) each.id,
                ]);
                await until(
                  () => world.agents.houseLinesOf(tab.chatId).isNotEmpty,
                  what: 'the tab chat\'s line of its move',
                );
                lines = await movesIn(world, tab.chatId);
                launches = {
                  for (final (name, each) in [
                    ('by id', byId),
                    ('typed', typed),
                    ('picked', repicked),
                    ('pinned', pinned),
                    ('paused', paused),
                    ('archived', archived),
                  ])
                    name: world.runsOf(each.chatId).length,
                };
              });

              test(
                'then the chat from the tab comes back on its session, on claude-opus-5-7 at high, the effort nearest its xhigh that Opus 5.7 takes.',
                () {
                  expect(
                    runs.first,
                    containsAllInOrder([
                      '--model',
                      'claude-opus-5-7',
                      '--effort',
                      'high',
                      '--resume',
                      's568-tab',
                    ]),
                  );
                },
              );

              test(
                'then nothing was typed into its terminal for it, so Claude\'s own default stays as it was.',
                () {
                  expect(typedIn, isEmpty);
                },
              );

              test('then its chat shows Ruddr\'s line "Now on Opus 5.7".', () {
                expect(lines, [(ChatItemKind.newVersion, 'Opus 5.7')]);
              });

              test(
                'then the chat in opus-coder, and the one on Claude\'s own default, come back on claude-opus-5-7 too.',
                () {
                  expect(
                    [for (final run in runs.skip(1)) modelIn(run)],
                    ['claude-opus-5-7', 'claude-opus-5-7'],
                  );
                },
              );

              test(
                'then the three moved one after another, each ending its terminal once the one before was back in its new one.',
                () {
                  expect(
                    [for (final (_, step) in moves) step],
                    [
                      'kill',
                      'run',
                      'kill',
                      'run',
                      'kill',
                      'run',
                    ],
                  );
                  expect(
                    [
                      for (final (chat, step) in moves)
                        if (step == 'run') chat,
                    ],
                    [
                      for (final (chat, step) in moves)
                        if (step == 'kill') chat,
                    ],
                  );
                },
              );

              test(
                'then no other chat\'s terminal ended while hc held the first one\'s new terminal.',
                () {
                  expect(endedWhileHeld, [heldFirst]);
                },
              );

              test(
                'then the chats started by id, typed onto Opus 4.8, picked on Opus 5, in pinned, paused and archived each launched once, before it.',
                () {
                  expect(launches, {
                    'by id': 1,
                    'typed': 1,
                    'picked': 1,
                    'pinned': 1,
                    'paused': 1,
                    'archived': 1,
                  });
                },
              );

              group('when the paused one is resumed,', () {
                late List<String> resumed;
                late List<(ChatItemKind, String?)> pausedLines;

                setUpAll(() async {
                  await world.agents.resume(paused.chatId);
                  resumed = world.runsOf(paused.chatId).last;
                  await until(
                    () => world.agents.houseLinesOf(paused.chatId).isNotEmpty,
                    what: 'the resumed chat\'s line of its move',
                  );
                  pausedLines = await movesIn(world, paused.chatId);
                });

                test(
                  'then it comes back on claude-opus-5-7 at high, with its line "Now on Opus 5.7".',
                  () {
                    expect(
                      resumed,
                      containsAllInOrder([
                        '--model',
                        'claude-opus-5-7',
                        '--effort',
                        'high',
                      ]),
                    );
                    expect(pausedLines, [
                      (ChatItemKind.newVersion, 'Opus 5.7'),
                    ]);
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names Codex\'s tab astra gpt-6.3-astra, Antigravity\'s Hydrogen gemini-4-hydrogen, Grok\'s Composer composer-2.5 and its 4.7 256k grok-4.7[context=256k], their lists never read, '
        'and resting chats: Codex from astra at high, Antigravity from Hydrogen at low, Grok from Composer at high and Grok on 4.7 256k at high,',
        () {
          late String yaml;
          late StreamController<Object?> looks;
          late PauseWorld world;
          late AgentView codex;
          late AgentView antigravity;
          late AgentView composer;
          late String composerTranscript;
          late AgentView grok;

          setUpAll(() async {
            yaml = await fileOf('models.yaml', '''
codex:
  models:
    astra: gpt-6.3-astra
  efforts: [low, medium, high]
antigravity:
  models:
    Hydrogen: gemini-4-hydrogen
  efforts: [low, medium, high]
grok:
  models:
    Composer: composer-2.5
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''');
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              roleLooks: looks.stream,
              models: ModelLists(path: yaml),
            );
            codex = await codexIn(
              world,
              session: 's568-astra',
              model: 'astra',
              effort: 'high',
              state: 'idle',
            );
            antigravity = await antigravityIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000568',
              model: 'gemini-4-hydrogen',
              effort: 'low',
              state: 'idle',
            );
            composer = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000005681',
              model: 'composer-2.5',
              effort: 'high',
              state: 'idle',
            );
            // Where its session is kept, which its resumes report again
            // (mechanics only).
            composerTranscript =
                (world.terminals.records[composer.id]!['labels']
                        as Map)['ruddr.transcript']
                    as String;
            grok = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000005682',
              model: 'grok-4.7[context=256k]',
              effort: 'high',
              state: 'idle',
            );
          });

          group(
            'when models.yaml names astra gpt-6.4-astra, Hydrogen gemini-5-hydrogen and Composer composer-2.6, and the minute\'s look comes,',
            () {
              late Map<String, List<String>> runs;
              late Map<String, List<(ChatItemKind, String?)>> lines;
              late int grokLaunches;
              late Map<String, String?> rows;
              late List<Object?> typedIn;

              setUpAll(() async {
                await File(yaml).writeAsString('''
codex:
  models:
    astra: gpt-6.4-astra
  efforts: [low, medium, high]
antigravity:
  models:
    Hydrogen: gemini-5-hydrogen
  efforts: [low, medium, high]
grok:
  models:
    Composer: composer-2.6
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''');
                looks.add(null);
                final moved = {
                  'codex': codex,
                  'antigravity': antigravity,
                  'composer': composer,
                };
                for (final each in moved.values) {
                  await world.readyResumed(each);
                  await until(
                    () => world.agents.houseLinesOf(each.chatId).isNotEmpty,
                    what: 'chat ${each.chatId}\'s line of its move',
                  );
                }
                runs = {
                  for (final MapEntry(:key, :value) in moved.entries)
                    key: world.runsOf(value.chatId).last,
                };
                lines = {
                  for (final MapEntry(:key, :value) in moved.entries)
                    key: await movesIn(world, value.chatId),
                };
                grokLaunches = world.runsOf(grok.chatId).length;
                typedIn = typedInto(world, [
                  for (final each in moved.values) ...[
                    each.id,
                    world.agentOf(each.chatId)!.id,
                  ],
                ]);
                rows = {
                  for (final MapEntry(:key, :value) in moved.entries)
                    key: world.chatOf(value.chatId).model,
                };
              });

              test(
                'then Codex comes back on its thread on gpt-6.4-astra, at high.',
                () {
                  expect(
                    runs['codex'],
                    containsAllInOrder(['-m', 'gpt-6.4-astra']),
                  );
                  expect(runs['codex'], contains('s568-astra'));
                  expect(
                    runs['codex'],
                    contains('model_reasoning_effort=high'),
                  );
                },
              );

              test(
                'then Antigravity comes back on its conversation on gemini-5-hydrogen, at low.',
                () {
                  expect(
                    runs['antigravity'],
                    containsAllInOrder([
                      '--model',
                      'gemini-5-hydrogen-low',
                      '--conversation',
                      'c0ffee00-0000-4000-8000-000000000568',
                    ]),
                  );
                },
              );

              test(
                'then nothing was typed into the three chats\' terminals, the old ones or the new, so no agent\'s own default changed.',
                () {
                  expect(typedIn, isEmpty);
                },
              );

              test(
                'then Grok\'s Composer chat comes back on its session on composer-2.6, at high.',
                () {
                  expect(
                    runs['composer'],
                    containsAllInOrder([
                      '-m',
                      'composer-2.6',
                      '--effort',
                      'high',
                      '--resume',
                      'c0ffee00-0000-4000-8000-000000005681',
                    ]),
                  );
                },
              );

              test(
                'then each chat shows Ruddr\'s line: "Now on astra 6.4", "Now on Hydrogen 5" and "Now on Composer 2.6".',
                () {
                  expect(lines, {
                    'codex': [(ChatItemKind.newVersion, 'astra 6.4')],
                    'antigravity': [(ChatItemKind.newVersion, 'Hydrogen 5')],
                    'composer': [(ChatItemKind.newVersion, 'Composer 2.6')],
                  });
                },
              );

              test(
                'then each one\'s row names its new model, which its later launches pass.',
                () {
                  expect(rows, {
                    'codex': 'gpt-6.4-astra',
                    'antigravity': 'gemini-5-hydrogen',
                    'composer': 'composer-2.6',
                  });
                },
              );

              test(
                'then the Grok chat on 4.7 256k, a tab that names its version, launched once, before it.',
                () {
                  expect(grokLaunches, 1);
                },
              );

              group('when Grok\'s Composer chat is paused, then resumed,', () {
                late List<String> resumed;

                setUpAll(() async {
                  // Its launch labels the session it resumes, as Grok's
                  // hook does (mechanics only).
                  final back = world.agentOf(composer.chatId)!;
                  await world.labelSession(
                    back.id,
                    sessionId: 'c0ffee00-0000-4000-8000-000000005681',
                    path: composerTranscript,
                    source: 'resume',
                  );
                  await world.status(back.id, 'idle');
                  await world.pauses.pause(composer.chatId);
                  await until(
                    () => world.stateOf(composer.chatId).pausedAt != null,
                    what: 'the Composer chat paused',
                  );
                  await world.agents.resume(composer.chatId);
                  resumed = world.runsOf(composer.chatId).last;
                });

                test(
                  'then its resume names no model, as its session keeps composer-2.6, so a default you set again stays yours.',
                  () {
                    expect(resumed, isNot(contains('-m')));
                    expect(
                      resumed,
                      containsAllInOrder([
                        '--resume',
                        'c0ffee00-0000-4000-8000-000000005681',
                      ]),
                    );
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tabs Opus claude-opus-5-5 and Haiku claude-haiku-5-5, Claude\'s list never read, Claude\'s own default claude-opus-5-5 at xhigh, Opus\'s latest, and the role opus-coder, naming opus, '
        'and, as the server starts, a Claude chat from before S568 on claude-opus-5-5 at xhigh, reporting session "s568-old", which kept only that id, resting, '
        'and one from before in opus-coder on claude-haiku-5-5, reporting session "s568-legacy", which kept only that id, paused, '
        'and one started on Claude\'s own default, resting, and one from the tab at work, its turn not ended,',
        () {
          late String yaml;
          late StreamController<Object?> looks;
          late PauseWorld world;
          late AgentView old;
          late AgentView legacy;
          late AgentView own;
          late AgentView working;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n'
                  '    Haiku: claude-haiku-5-5\n',
            );
            final settings = await fileOf(
              'settings.json',
              '{"model": "claude-opus-5-5", "modelSettings": {"claude-opus-5-5": {"effortLevel": "xhigh"}}}',
            );
            final roles = await scratchFolder();
            await File(
              '${roles.path}/opus-coder.md',
            ).writeAsString(
              '---\nagent: claude\nmodel: opus\n---\nYou code.\n',
            );
            ModelLists lists() => ModelLists(
              path: yaml,
              own: OwnDefaults(
                settings: {
                  AgentKind.claude: ClaudeSettings(
                    claudeSettingsFile(settings),
                  ),
                },
              ),
            );
            final before = await PauseWorld.start(
              builder,
              models: lists(),
              roles: Roles(directory: roles.path),
            );
            old = await claudeIn(
              before,
              session: 's568-old',
              model: 'claude-opus-5-5',
              effort: 'xhigh',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            legacy = await claudeIn(
              before,
              session: 's568-legacy',
              model: 'claude-haiku-5-5',
              effort: 'high',
              role: 'opus-coder',
              replyModel: 'claude-haiku-5-5',
              state: 'idle',
            );
            await before.pauses.pause(legacy.chatId);
            await until(
              () => before.stateOf(legacy.chatId).pausedAt != null,
              what: 'the chat in opus-coder paused',
            );
            own = await claudeIn(
              before,
              session: 's568-own-id',
              effort: 'xhigh',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            working = await claudeIn(
              before,
              session: 's568-working',
              model: 'Opus',
              effort: 'xhigh',
              replyModel: 'claude-opus-5-5',
              state: 'working',
            );
            // A row from before S568 kept no tab, nor whether it follows
            // one (mechanics only).
            for (final each in [old, legacy]) {
              final row = (await Chat.db.findById(
                builder.build(),
                each.chatId,
              ))!;
              await Chat.db.updateRow(
                builder.build(),
                row.copyWith(followsTab: null, followsKept: null),
                columns: (t) => [t.followsTab, t.followsKept],
              );
            }
            await before.close();
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
              roleLooks: looks.stream,
              models: lists(),
              roles: Roles(directory: roles.path),
            );
            await until(
              () => world.agents.agentOf(working.chatId) != null,
              what: 'the chat at work taken in again',
            );
          });

          group(
            'when models.yaml names Opus claude-opus-5-6, and the minute\'s look comes,',
            () {
              late List<String> oldRun;
              late List<String> ownRun;
              late int workingLaunches;

              setUpAll(() async {
                await File(yaml).writeAsString(
                  'claude:\n  models:\n    Opus: claude-opus-5-6\n'
                  '    Haiku: claude-haiku-5-5\n',
                );
                looks.add(null);
                await world.readyResumed(old);
                await world.readyResumed(own);
                oldRun = world.runsOf(old.chatId).last;
                ownRun = world.runsOf(own.chatId).last;
                workingLaunches = world.runsOf(working.chatId).length;
              });

              test(
                'then the chat from before follows Opus, the tab of its id\'s family: it comes back on its session, on claude-opus-5-6 at xhigh.',
                () {
                  expect(
                    oldRun,
                    containsAllInOrder([
                      '--model',
                      'claude-opus-5-6',
                      '--effort',
                      'xhigh',
                      '--resume',
                      's568-old',
                    ]),
                  );
                },
              );

              test(
                'then the one started on Claude\'s own default, Opus\'s latest id then, comes back on claude-opus-5-6 too.',
                () {
                  expect(modelIn(ownRun), 'claude-opus-5-6');
                },
              );

              test(
                'then the one at work launched once, before it, its turn not ended.',
                () {
                  expect(workingLaunches, 1);
                },
              );

              group('when the one in opus-coder is resumed,', () {
                late List<String> run;

                setUpAll(() async {
                  await world.agents.resume(legacy.chatId);
                  run = world.runsOf(legacy.chatId).last;
                });

                test(
                  'then it comes back on its session on claude-haiku-5-5, Haiku\'s latest, the family it ran, as a role\'s short name doesn\'t decide for a chat from before.',
                  () {
                    expect(
                      run,
                      containsAllInOrder([
                        '--model',
                        'claude-haiku-5-5',
                        '--resume',
                        's568-legacy',
                      ]),
                    );
                  },
                );
              });

              group('when the one at work comes to rest,', () {
                late List<String> run;

                setUpAll(() async {
                  await world.status(working.id, 'idle');
                  await world.readyResumed(working);
                  run = world.runsOf(working.chatId).last;
                });

                test(
                  'then it comes back on its session, on claude-opus-5-6.',
                  () {
                    expect(
                      run,
                      containsAllInOrder([
                        '--model',
                        'claude-opus-5-6',
                        '--resume',
                        's568-working',
                      ]),
                    );
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tab Opus by its family, claude-opus-*, Claude\'s list never read, '
        'and, as the server starts, a Claude chat from before S568 on claude-opus-5-5 at xhigh, reporting session "l521-old", which kept only that id, paused,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            final yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-*\n',
            );
            final before = await PauseWorld.start(
              builder,
              models: ModelLists(path: yaml),
            );
            old = await claudeIn(
              before,
              session: 'l521-old',
              model: 'claude-opus-5-5',
              effort: 'xhigh',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await before.pauses.pause(old.chatId);
            await until(
              () => before.stateOf(old.chatId).pausedAt != null,
              what: 'the chat from before paused',
            );
            // A row from before S568 kept no tab, nor whether it follows
            // one (mechanics only).
            final row = (await Chat.db.findById(
              builder.build(),
              old.chatId,
            ))!;
            await Chat.db.updateRow(
              builder.build(),
              row.copyWith(followsTab: null, followsKept: null),
              columns: (t) => [t.followsTab, t.followsKept],
            );
            await before.close();
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
              models: ModelLists(path: yaml),
            );
          });

          test(
            'when it\'s resumed, '
            'then it follows Opus, the tab of its id\'s family, and comes back on its session on opus, Claude\'s own word for Opus\'s latest (L521).',
            () async {
              await world.agents.resume(old.chatId);

              expect(
                world.runsOf(old.chatId).last,
                containsAllInOrder(['--model', 'opus', '--resume', 'l521-old']),
              );
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names Codex\'s tab astra gpt-6.3-astra, Codex\'s list never read, '
        'and a Codex chat from astra at high, reporting session "l521-astra", paused,',
        () {
          late String yaml;
          late PauseWorld world;
          late AgentView codex;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'codex:\n  models:\n    astra: gpt-6.3-astra\n'
                  '  efforts: [low, medium, high]\n',
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              models: ModelLists(path: yaml),
            );
            codex = await codexIn(
              world,
              session: 'l521-astra',
              model: 'astra',
              effort: 'high',
              state: 'idle',
            );
            await world.pauses.pause(codex.chatId);
            await until(
              () => world.stateOf(codex.chatId).pausedAt != null,
              what: 'the Codex chat paused',
            );
          });

          test(
            'when models.yaml then names astra by its family, gpt-*-astra, and the chat is resumed, '
            'then it comes back on its thread on gpt-6.3-astra, the model it ran on, as no list has made astra\'s family a model yet (L521).',
            () async {
              await File(yaml).writeAsString(
                'codex:\n  models:\n    astra: gpt-*-astra\n'
                '  efforts: [low, medium, high]\n',
              );
              await world.agents.resume(codex.chatId);

              final run = world.runsOf(codex.chatId).last;
              expect(run, containsAllInOrder(['-m', 'gpt-6.3-astra']));
              expect(run, contains('l521-astra'));
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tab Opus claude-opus-5-5, and Claude\'s own default claude-opus-5-5 with no effort set, so a card shows no tab for it, '
        'and a resting Claude chat started on that default, its session naming claude-opus-5-5 at high,',
        () {
          late String yaml;
          late PauseWorld world;
          late AgentView chat;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n',
            );
            final settings = await fileOf(
              'settings.json',
              '{"model": "claude-opus-5-5"}',
            );
            world = await PauseWorld.start(
              builder,
              models: ModelLists(
                path: yaml,
                own: OwnDefaults(
                  settings: {
                    AgentKind.claude: ClaudeSettings(
                      claudeSettingsFile(settings),
                    ),
                  },
                ),
              ),
            );
            chat = await claudeIn(
              world,
              session: 's568-no-tab',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await statusLine(
              world,
              chat,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
          });

          test(
            'when models.yaml names Opus claude-opus-5-6, and the chat is paused, then resumed, '
            'then it comes back on claude-opus-5-5, following no tab, as its card showed none.',
            () async {
              await File(yaml).writeAsString(
                'claude:\n  models:\n    Opus: claude-opus-5-6\n',
              );
              await world.pauses.pause(chat.chatId);
              await world.agents.resume(chat.chatId);

              expect(
                modelIn(world.runsOf(chat.chatId).last),
                'claude-opus-5-5',
              );
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tab Opus claude-opus-5-5, and a resting Claude chat from the tab at high, its session naming claude-opus-5-5, '
        'and models.yaml naming Opus claude-opus-5-6 since, the chat not moved yet,',
        () {
          late String yaml;
          late PauseWorld world;
          late AgentView chat;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n',
            );
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: yaml),
            );
            chat = await claudeIn(
              world,
              session: 's568-typed-latest',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await statusLine(
              world,
              chat,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            await File(yaml).writeAsString(
              'claude:\n  models:\n    Opus: claude-opus-5-6\n',
            );
          });

          test(
            'when /model claude-opus-5-6 is typed in its terminal, its session naming it, and after it models.yaml names Opus claude-opus-5-7, and the chat is paused, then resumed, '
            'then it comes back on claude-opus-5-6, the id typed, which it runs on from then.',
            () async {
              await statusLine(
                world,
                chat,
                model: 'claude-opus-5-6',
                effort: 'high',
              );
              await File(yaml).writeAsString(
                'claude:\n  models:\n    Opus: claude-opus-5-7\n',
              );
              await world.pauses.pause(chat.chatId);
              await world.agents.resume(chat.chatId);

              expect(
                modelIn(world.runsOf(chat.chatId).last),
                'claude-opus-5-6',
              );
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tabs Opus claude-opus-5-5 and Haiku claude-haiku-5-5, both at low or high, and a resting Claude chat from the tab Opus at high, its session naming claude-opus-5-5,',
        () {
          late String yaml;
          late PauseWorld world;
          late AgentView chat;

          setUp(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n'
                  '    Haiku: claude-haiku-5-5\n  efforts: [low, high]\n',
            );
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: yaml),
              picking: picking,
            );
            chat = await claudeIn(
              world,
              session: 's568-refused',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await statusLine(
              world,
              chat,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
          });

          test(
            'when you pick Haiku 5.5 and Claude doesn\'t take it, its status line never naming it, and models.yaml names Opus claude-opus-5-6, and the chat is paused, then resumed, '
            'then it comes back on claude-opus-5-6, still following Opus.',
            () async {
              // Claude compacts as a pick asks, and takes no /model
              // (mechanics only).
              world.terminals.answeringSend = (terminal, text) {
                if (text == '/compact') unawaited(compacting(world, chat));
              };
              await world.picks!.pick(
                chat.chatId,
                model: 'claude-haiku-5-5',
                effort: 'high',
              );
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith(
                    'chat ${chat.chatId}\'s agent didn\'t take',
                  ),
                ),
                what: 'Claude\'s refusal of the pick',
              );
              await File(yaml).writeAsString(
                'claude:\n  models:\n    Opus: claude-opus-5-6\n'
                '    Haiku: claude-haiku-5-5\n  efforts: [low, high]\n',
              );
              await world.pauses.pause(chat.chatId);
              await world.agents.resume(chat.chatId);

              expect(
                modelIn(world.runsOf(chat.chatId).last),
                'claude-opus-5-6',
              );
            },
          );

          test(
            'when you pick Haiku 5.5, and models.yaml names Haiku claude-haiku-5-6 before Claude takes it, and the chat is paused, then resumed, '
            'then it comes back on claude-haiku-5-6, following Haiku.',
            () async {
              // Claude compacts as a pick asks, and takes its /model once
              // models.yaml names 5.6 (mechanics only).
              world.terminals.answeringSend = (terminal, text) {
                if (text == '/compact') unawaited(compacting(world, chat));
                if (text == '/model claude-haiku-5-5') {
                  File(yaml).writeAsStringSync(
                    'claude:\n  models:\n    Opus: claude-opus-5-5\n'
                    '    Haiku: claude-haiku-5-6\n  efforts: [low, high]\n',
                  );
                  world.terminals.label(terminal, {
                    'ruddr.model': 'claude-haiku-5-5',
                  });
                }
              };
              await world.picks!.pick(
                chat.chatId,
                model: 'claude-haiku-5-5',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(chat.chatId).isNotEmpty,
                what: 'the pick of Haiku 5.5 taken',
              );
              await world.pauses.pause(chat.chatId);
              await world.agents.resume(chat.chatId);

              expect(
                modelIn(world.runsOf(chat.chatId).last),
                'claude-haiku-5-6',
              );
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tabs Opus claude-opus-5-5 and Haiku claude-haiku-5-5, both at low or high, and a paused Claude chat from the tab Opus at high, its session naming claude-opus-5-5, '
        'and your pick of Haiku 5.5 waiting,',
        () {
          late String yaml;
          late PauseWorld world;
          late AgentView chat;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n'
                  '    Haiku: claude-haiku-5-5\n  efforts: [low, high]\n',
            );
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: yaml),
              picking: picking,
            );
            chat = await claudeIn(
              world,
              session: 's568-queued',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await statusLine(
              world,
              chat,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            await world.pauses.pause(chat.chatId);
            await world.picks!.pick(
              chat.chatId,
              model: 'claude-haiku-5-5',
              effort: 'high',
            );
          });

          test(
            'when models.yaml names Haiku claude-haiku-5-6, and the chat is resumed on your pick, then paused, and models.yaml names Haiku claude-haiku-5-7, and the chat is resumed again, '
            'then it comes back on claude-haiku-5-7, following Haiku.',
            () async {
              Future<void> listHaiku(String model) => File(yaml).writeAsString(
                'claude:\n  models:\n    Opus: claude-opus-5-5\n'
                '    Haiku: $model\n  efforts: [low, high]\n',
              );
              await listHaiku('claude-haiku-5-6');
              await world.agents.resume(chat.chatId);
              await world.readyResumed(chat);
              await world.pauses.pause(chat.chatId);
              await listHaiku('claude-haiku-5-7');
              await world.agents.resume(chat.chatId);

              expect(
                modelIn(world.runsOf(chat.chatId).last),
                'claude-haiku-5-7',
              );
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tab Opus claude-opus-5-5, and two resting Claude chats from the tab at high, their terminals launched under an older launch, '
        'and models.yaml naming Opus claude-opus-5-6 since,',
        () {
          late String yaml;
          late PauseWorld before;
          late AgentView first;
          late AgentView second;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n',
            );
            before = await PauseWorld.start(
              builder,
              models: ModelLists(path: yaml),
            );
            first = await claudeIn(
              before,
              session: 's568-behind-first',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            second = await claudeIn(
              before,
              session: 's568-behind-second',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            asLaunchedUnder(before, first, 1);
            asLaunchedUnder(before, second, 1);
            await before.close();
            await File(yaml).writeAsString(
              'claude:\n  models:\n    Opus: claude-opus-5-6\n',
            );
          });

          group(
            'when the server starts again, hc holding its answer to the first chat\'s new terminal a while,',
            () {
              late PauseWorld world;
              late String heldFirst;
              late List<String> endedWhileHeld;
              late List<String?> models;

              setUpAll(() async {
                final answering = Completer<void>();
                final held = holdNextRun(before.core, answering.future);
                world = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                  models: ModelLists(path: yaml),
                );
                final chat = await held;
                await watchFor(
                  () => endsOf(world, [first, second]).length > 1,
                  what: 'the other chat\'s terminal ended',
                );
                endedWhileHeld = endsOf(world, [first, second]);
                heldFirst = '${first.chatId}' == chat ? first.id : second.id;
                answering.complete();
                await world.readyResumed(first);
                await world.readyResumed(second);
                models = [
                  for (final each in [first, second])
                    modelIn(world.runsOf(each.chatId).last),
                ];
              });

              test(
                'then no other chat\'s terminal ended while hc held the first one\'s new terminal, its launch behind too.',
                () {
                  expect(endedWhileHeld, [heldFirst]);
                },
              );

              test('then both come back on claude-opus-5-6.', () {
                expect(models, ['claude-opus-5-6', 'claude-opus-5-6']);
              });
            },
          );
        },
      );

      group(
        'Given a server whose models.yaml names the tab Opus claude-opus-5-5, and a resting Claude chat from the tab at high, its session naming claude-opus-5-5, '
        'and hc going down once it has run the next terminal, its answer lost,',
        () {
          late String yaml;
          late StreamController<Object?> looks;
          late PauseWorld world;
          late AgentView chat;
          late Object? Function(String, Map<String, Object?>) answer;

          setUpAll(() async {
            yaml = await fileOf(
              'models.yaml',
              'claude:\n  models:\n    Opus: claude-opus-5-5\n',
            );
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              roleLooks: looks.stream,
              models: ModelLists(path: yaml),
            );
            chat = await claudeIn(
              world,
              session: 's568-lost',
              model: 'Opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            await statusLine(
              world,
              chat,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              final result = await Future<Object?>.value(
                answer(method, params),
              );
              if (method != 'terminal.run') return result;
              await world.core.down();
              return FakeHcCore.noReply;
            };
          });

          group(
            'when models.yaml names Opus claude-opus-5-6, the minute\'s look comes, and hc comes back reporting the new terminal,',
            () {
              late List<(ChatItemKind, String?)> lines;
              late String? model;

              setUpAll(() async {
                await File(yaml).writeAsString(
                  'claude:\n  models:\n    Opus: claude-opus-5-6\n',
                );
                looks.add(null);
                await until(
                  () => world.logLines.any(
                    (line) => line.contains('launch was lost'),
                  ),
                  what: 'hc\'s answer to the launch lost',
                );
                world.core.onCall = answer;
                await world.core.restart(
                  seq: 0,
                  terminals: world.terminals.records.values.toList(),
                );
                await world.readyResumed(chat);
                await until(
                  () => world.agents.houseLinesOf(chat.chatId).isNotEmpty,
                  what: 'the chat\'s line of its move',
                );
                lines = await movesIn(world, chat.chatId);
                model = world.chatOf(chat.chatId).model;
              });

              test('then its chat shows Ruddr\'s line "Now on Opus 5.6".', () {
                expect(lines, [(ChatItemKind.newVersion, 'Opus 5.6')]);
              });

              test('then its row names claude-opus-5-6.', () {
                expect(model, 'claude-opus-5-6');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
