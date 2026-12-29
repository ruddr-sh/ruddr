import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../codex/support/codex_goals.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/picture_ids.dart';
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/agent_boxes.dart';
import 'support/folding_box.dart';
import 'support/pull_world.dart' show claudeScreen;

/// A command you send with a picture is that command to its agent, as one
/// without is (S790). Claude puts its mark for a picture ahead of a message's
/// words, where it read no command: `/goal …` with a picture was a message, and
/// so was a skill.
void main() {
  withServerpod('A command with a picture', (builder, _) {
    late PauseWorld world;
    late AgentView agent;
    late FoldingBox box;
    late String session;

    /// The folder the server keeps its chats' pictures in, each named by the
    /// store's [clock].
    late String images;

    /// The store's clock: 15:00 UTC, but where Claude's own line of a message
    /// has to come by it.
    late DateTime Function() clock;

    /// The id of the send of each scenario, its own: one known is typed once.
    late String sendId;

    ChatImages store() => ChatImages(directory: images, now: () => clock());

    /// The path of the chat's picture [id].
    String kept(String id) => '$images/${agent.chatId}/$id';

    const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1];

    /// A PNG you send named [name].
    ChatImage picture(String name) => ChatImage(
      name: name,
      bytes: ByteData.sublistView(Uint8List.fromList(png)),
    );

    /// The id [picture] of [name] is kept by, come [at].
    String idOf(String at, String name) => pictureId(at, name, png);

    /// Your messages in the thread, with each picture in order.
    Future<List<(String?, String?)>> yourMessages() async => [
      for (final item in (await world.transcripts.page(agent.chatId)).items)
        if (item.kind == ChatItemKind.userText)
          (item.text, item.images?.join(' ')),
    ];

    /// The fate of the scenario's send in [world], once it's told (mechanics
    /// only).
    Future<SendFate> fateOf() async {
      late SendFate fate;
      await until(() async {
        fate = await world.agents.sendOnce.fateOf(sendId);
        return fate.kind != SendFateKind.saved;
      }, what: 'what came of $sendId');
      return fate;
    }

    setUp(() async {
      await noEarlierChats(builder);
      session = 's790-${DateTime.now().microsecondsSinceEpoch}';
      sendId = 'send-$session';
      images = '${(await scratchFolder()).path}/images';
      clock = () => DateTime.utc(2026, 12, 26, 15);
    });

    group('To Claude,', () {
      /// Claude's line of the goal [condition], as its probe wrote one.
      String goalLine(String condition) => jsonEncode({
        'type': 'attachment',
        'uuid': 'goal-$session',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'attachment': {
          'type': 'goal_status',
          'met': false,
          'sentinel': true,
          'condition': condition,
        },
      });

      /// Claude's lines of the skill [name] with [args], whose pictures came
      /// from [paths], as its probe wrote them.
      List<String> skillLines(String name, String args, List<String> paths) => [
        jsonEncode({
          'type': 'user',
          'uuid': 'skill-$session',
          'promptId': 'prompt-$session',
          'timestamp': DateTime.now().toUtc().toIso8601String(),
          'origin': {'kind': 'human'},
          'message': {
            'role': 'user',
            'content':
                '<command-message>$name</command-message>\n'
                '<command-name>/$name</command-name>\n'
                '<command-args>$args</command-args>',
          },
        }),
        jsonEncode({
          'type': 'user',
          'uuid': 'sources-$session',
          'promptId': 'prompt-$session',
          'timestamp': DateTime.now().toUtc().toIso8601String(),
          'isMeta': true,
          'turnCompanion': true,
          'message': {
            'role': 'user',
            'content': [
              for (final path in paths)
                {'type': 'text', 'text': '[Image: source: $path]'},
            ],
          },
        }),
      ];

      /// Claude's box: it folds a paste past 800 characters, or past two line
      /// breaks, and marks each picture at the start of its paste. Its
      /// transcript takes what it's given, a goal's or a skill's (mechanics
      /// only).
      FoldingBox claudeBox({bool Function(Taken taken)? keeps}) => FoldingBox(
        world.terminals,
        attaches: true,
        folds: (paste) =>
            paste.length > 800 || '\n'.allMatches(paste).length > 2,
        mark: (paste) => '[Pasted text #1]',
        screen: claudeScreen,
        keeps: keeps,
        takes: (_, taken) => appendLines(transcriptOf(world, agent), [
          if (taken case (command: 'goal', :final words)) goalLine(words),
          if (taken case (command: 'tide:review', :final words))
            ...skillLines('tide:review', words, [
              if (words.contains('[Image #1]'))
                kept(idOf('20261226T150000.000Z', 'first.png')),
              if (words.contains('[Image #2]'))
                kept(idOf('20261226T150000.001Z', 'second.png')),
            ]),
        ]),
      );

      /// A Claude chat in [state], as hc reports it (mechanics only).
      Future<void> claude(String state) async {
        world = await PauseWorld.start(builder, images: store());
        agent = await claudeIn(world, session: session, state: state);
        world.terminals.screens[agent.id] = claudeScreen('');
      }

      group('Given a resting Claude chat, '
          'when you set it the goal "Match this drawing" with one picture,', () {
        late SendFate fate;
        late List<(String?, String?)> messages;
        late String? objective;

        setUp(() async {
          await claude('idle');
          box = claudeBox();
          await world.agents.sendToChat(
            agent.chatId,
            '/goal Match this drawing',
            images: [picture('first.png')],
            sendId: sendId,
          );
          await until(() => box.took.isNotEmpty, what: 'its Enter');
          fate = await fateOf();
          messages = await yourMessages();
          objective = (await world.transcripts.goals(
            agent.chatId,
          )).goal?.objective;
        });

        test(
          'then Claude takes it as its goal, the picture named by its path after your words.',
          () {
            expect(box.took, [
              (
                command: 'goal',
                words:
                    'Match this drawing\n'
                    '[image 1]: ${kept(idOf('20261226T150000.000Z', 'first.png'))}',
              ),
            ]);
          },
        );

        test(
          'then your message is known as sent, by the goal\'s line.',
          () => expect(fate.kind, SendFateKind.typed),
        );

        test(
          'then its thread shows your goal once, your words with the picture.',
          () {
            expect(messages, [
              ('Match this drawing', idOf('20261226T150000.000Z', 'first.png')),
            ]);
          },
        );

        test('then its strip says your words alone.', () {
          expect(objective, 'Match this drawing');
        });
      });

      group(
        'Given a resting Claude chat whose image store is in Application Support, '
        'when you set it the goal "Match this drawing" with one picture,',
        () {
          late List<(String?, String?)> messages;
          late String? objective;

          setUp(() async {
            images = '$images/Application Support/Ruddr/images';
            await claude('idle');
            box = claudeBox();

            await world.agents.sendToChat(
              agent.chatId,
              '/goal Match this drawing',
              images: [picture('first.png')],
            );
            await until(() => box.took.isNotEmpty, what: 'its Enter');
            messages = await yourMessages();
            objective = (await world.transcripts.goals(
              agent.chatId,
            )).goal?.objective;
          });

          test('then the thread shows your words and the picture once.', () {
            expect(messages, [
              ('Match this drawing', idOf('20261226T150000.000Z', 'first.png')),
            ]);
          });

          test('then the strip says your words alone.', () {
            expect(objective, 'Match this drawing');
          });
        },
      );

      test(
        'Given a Claude chat in the middle of a turn, '
        'when you set it a goal of 1,100 characters with two pictures, '
        'then Claude takes it as its goal, both named by their paths after your words.',
        () async {
          final words = 'Match these drawings.'.padRight(1100, '!');
          await claude('working');
          box = claudeBox();

          await world.agents.sendToChat(
            agent.chatId,
            '/goal $words',
            images: [picture('first.png'), picture('second.png')],
          );

          expect(box.took, [
            (
              command: 'goal',
              words:
                  '$words\n'
                  '[image 1]: ${kept(idOf('20261226T150000.000Z', 'first.png'))}\n'
                  '[image 2]: ${kept(idOf('20261226T150000.001Z', 'second.png'))}',
            ),
          ]);
        },
      );

      test(
        'Given a resting Claude chat, '
        'when you set it the loop "Compare them" at 5m with one picture, '
        'then Claude takes it as its loop, its interval first, the picture named by its path.',
        () async {
          await claude('idle');
          box = claudeBox();

          await world.agents.sendToChat(
            agent.chatId,
            '/loop 5m Compare them',
            images: [picture('first.png')],
          );

          expect(box.took, [
            (
              command: 'loop',
              words:
                  '5m Compare them\n'
                  '[image 1]: ${kept(idOf('20261226T150000.000Z', 'first.png'))}',
            ),
          ]);
        },
      );

      group(
        'Given a resting Claude chat, '
        'when you send it the skill /tide:review with "Look at this" and one picture,',
        () {
          late SendFate fate;
          late List<(String?, String?)> messages;

          setUp(() async {
            await claude('idle');
            box = claudeBox();
            await world.agents.sendToChat(
              agent.chatId,
              '/tide:review Look at this',
              images: [picture('first.png')],
              sendId: sendId,
            );
            await until(() => box.took.isNotEmpty, what: 'its Enter');
            fate = await fateOf();
            messages = await yourMessages();
          });

          test('then Claude runs that skill, the picture attached.', () {
            expect(box.took, [
              (command: 'tide:review', words: '[Image #1] Look at this'),
            ]);
          });

          test(
            'then your message is known as sent, by the skill\'s line.',
            () => expect(fate.kind, SendFateKind.typed),
          );

          test(
            'then its thread shows your message once, as you sent it, with the picture.',
            () {
              expect(messages, [
                (
                  '/tide:review Look at this',
                  idOf('20261226T150000.000Z', 'first.png'),
                ),
              ]);
            },
          );
        },
      );

      test('Given a resting Claude chat, '
          'when you send it the skill /tide:review with 1,100 characters and two pictures, '
          'then Claude runs that skill, both attached.', () async {
        final words = 'Look at these.'.padRight(1100, '!');
        await claude('idle');
        box = claudeBox();

        await world.agents.sendToChat(
          agent.chatId,
          '/tide:review $words',
          images: [picture('first.png'), picture('second.png')],
        );

        expect(box.took, [
          (command: 'tide:review', words: '[Image #1] [Image #2] $words'),
        ]);
      });

      group('Given a watched Claude chat in the middle of a turn,', () {
        late List<ChatEvent> events;

        Iterable<ChatItem> queue() sync* {
          for (final event in events) {
            for (final item in event.items ?? const <ChatItem>[]) {
              if (item.queued && item.held != true) yield item;
            }
          }
        }

        setUp(() async {
          clock = DateTime.now;
          await claude('working');
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty, what: 'its thread');
          box = FoldingBox(
            world.terminals,
            attaches: true,
            folds: (paste) => false,
            mark: (paste) => '',
            screen: claudeScreen,
            takes: (_, taken) => appendLines(transcriptOf(world, agent), [
              jsonEncode({
                'type': 'queue-operation',
                'operation': 'enqueue',
                'timestamp': DateTime.now().toUtc().toIso8601String(),
                'content': '/${taken.command} ${taken.words}',
              }),
            ]),
          );
        });

        test(
          'when you send it the skill /tide:review with "Look at this" and one picture, and Claude queues it, '
          "then your message waits in Claude's queue as you sent it, with the picture.",
          () async {
            await world.agents.sendToChat(
              agent.chatId,
              '/tide:review Look at this',
              images: [picture('first.png')],
            );
            await until(
              () => queue().isNotEmpty,
              what: "its message in Claude's queue",
            );
            final queued = queue().last;
            final keeps = Directory(
              '$images/${agent.chatId}',
            ).listSync().single;

            expect(
              (queued.text, queued.images?.join(' ')),
              ('/tide:review Look at this', keeps.uri.pathSegments.last),
            );
          },
        );

        test(
          'when you send it the loop "Compare them" at 5m with one picture, and Claude queues it, '
          "then your loop waits in Claude's queue as you sent it, with the picture.",
          () async {
            await world.agents.sendToChat(
              agent.chatId,
              '/loop 5m Compare them',
              images: [picture('first.png')],
            );
            await until(
              () => queue().isNotEmpty,
              what: "its loop in Claude's queue",
            );
            final queued = queue().last;
            final keeps = Directory(
              '$images/${agent.chatId}',
            ).listSync().single;

            expect(
              (queued.text, queued.images?.join(' ')),
              ('/loop 5m Compare them', keeps.uri.pathSegments.last),
            );
          },
        );

        test(
          'when you send it the loop "Compare them" at 5m with one picture, then the skill /tide:review with "Look at this" and another, and Claude queues both, '
          'then each waits in its queue with its own picture.',
          () async {
            await world.agents.sendToChat(
              agent.chatId,
              '/loop 5m Compare them',
              images: [picture('first.png')],
            );
            await world.agents.sendToChat(
              agent.chatId,
              '/tide:review Look at this',
              images: [picture('second.png')],
            );
            Iterable<ChatItem> waiting() =>
                {for (final item in queue()) item.id: item}.values;
            await until(
              () => waiting().length >= 2,
              what: "both in Claude's queue",
            );

            expect(
              [
                for (final item in waiting()) [item.text, item.images],
              ],
              [
                [
                  '/loop 5m Compare them',
                  [endsWith('-first.png')],
                ],
                [
                  '/tide:review Look at this',
                  [endsWith('-second.png')],
                ],
              ],
            );
          },
        );
      });

      group(
        'Given a resting Claude chat with the skill /tide:review and a picture in its box, whose server stopped with its Enter still to come, and started again,',
        () {
          setUp(() async {
            await claude('idle');
            box = claudeBox();
            // hc shows no screen once the words are in, so no Enter goes.
            final stopped = Completer<void>();
            world.terminals.answeringRead = (_) =>
                box.pastes.length < 2 ? null : stopped.future;
            world.agents
                .sendToChat(
                  agent.chatId,
                  '/tide:review Look at this',
                  images: [picture('first.png')],
                  sendId: sendId,
                )
                .ignore();
            await until(
              () => box.pastes.length == 2,
              what: 'its words in the box',
            );
            final before = world;
            await before.close();
            stopped.complete();
            before.terminals.answeringRead = null;
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              images: store(),
              settleAfter: const Duration(milliseconds: 50),
            );
          });

          test(
            'when the server looks at that box, '
            'then your message is Not sent, and Claude took nothing.',
            () async {
              final fate = await fateOf();

              expect((fate.kind, box.took.length), (SendFateKind.none, 0));
            },
          );

          test(
            'when you send it again, '
            'then Claude runs that skill once, the picture attached.',
            () async {
              await fateOf();
              await world.agents.sendToChat(
                agent.chatId,
                '/tide:review Look at this',
                images: [picture('first.png')],
                sendId: sendId,
              );
              await until(() => box.took.isNotEmpty, what: 'its Enter');

              expect(box.took, [
                (command: 'tide:review', words: '[Image #1] Look at this'),
              ]);
            },
          );
        },
      );
    });

    group('Given a resting Codex chat, '
        'when you set it the goal "Match this drawing" with one picture,', () {
      late SendFate fate;
      late String? objective;

      setUp(() async {
        final goals = await CodexGoals.start();
        world = await PauseWorld.start(
          builder,
          images: store(),
          homes: {AgentKind.codex: goals.home},
        );
        agent = await codexIn(world, session: session, state: 'idle');
        world.terminals.screens[agent.id] = codexScreen('');
        box = FoldingBox(
          world.terminals,
          folds: (paste) => paste.length > 1000,
          mark: (paste) => '[Pasted Content ${paste.length} chars]',
          screen: codexScreen,
          takes: (_, taken) => goals.take(
            session,
            taken.words,
            rollout: transcriptOf(world, agent),
          ),
        );
        await world.agents.sendToChat(
          agent.chatId,
          '/goal Match this drawing',
          images: [picture('first.png')],
          sendId: sendId,
        );
        await until(() => box.took.isNotEmpty, what: 'its Enter');
        fate = await fateOf();
        objective = (await world.transcripts.goals(
          agent.chatId,
        )).goal?.objective;
      });

      test(
        'then Codex takes it as its goal, the picture\'s path after it.',
        () {
          expect(box.took, [
            (
              command: 'goal',
              words:
                  'Match this drawing\n'
                  '${kept(idOf('20261226T150000.000Z', 'first.png'))}',
            ),
          ]);
        },
      );

      test(
        'then your message is known as sent, by the goal\'s line.',
        () => expect(fate.kind, SendFateKind.typed),
      );

      test('then its strip says your words alone.', () {
        expect(objective, 'Match this drawing');
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
