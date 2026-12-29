import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/picture_ids.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/picks.dart';
import 'support/relaunch_fixtures.dart';

/// A message that waits for its agent is held once, in the form it goes in
/// (S804): written for the agent it's going to, its command known, and each
/// file and skill you picked where the words it shows have it, on every device.
void main() {
  withServerpod(
    'What waits for its agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      late PauseWorld world;
      late String session;

      setUp(
        () => session = 's804-${DateTime.now().microsecondsSinceEpoch}',
      );

      /// What chat [chatId] shows waiting, in order: each message's words, then
      /// what each pick in it covers there (mechanics only).
      List<String> waitingIn(int chatId) => [
        for (final item in world.agents.heldOf(chatId))
          [
            item.text!,
            for (final chip in item.chips ?? const <MessageChip>[])
              '${chip.kind.name} ${item.text!.substring(chip.start, chip.end)}',
          ].join(' | '),
      ];

      /// The terminal [kind]'s agent comes up in, in chat [chatId], once it has
      /// (mechanics only).
      Future<AgentView> up(int chatId, AgentKind kind) async {
        await until(
          () => switch (world.agentOf(chatId)) {
            final agent? => agent.kind == kind && agent.live,
            null => false,
          },
          what: '${kind.name} in chat $chatId',
        );
        return world.agentOf(chatId)!;
      }

      /// What [agent] is typed once it's idle, as soon as [count] messages are
      /// (mechanics only).
      Future<List<String>> typedOnce(
        AgentView agent,
        int count, {
        required String sessionId,
      }) async {
        await world.labelSession(
          agent.id,
          sessionId: sessionId,
          path: await newTranscript(sessionId),
        );
        await world.status(agent.id, 'idle');
        await until(
          () => world.typedInto(agent.id).length >= count,
          what: '$count messages typed',
        );
        return world.typedInto(agent.id);
      }

      test(
        'Given Codex on an account that sets goals, '
        'when you start a chat with "/goal Check docs/harbor.md", the file picked, '
        'then the goal that waits has that file in the objective it shows.',
        () async {
          const words = '/goal Check docs/harbor.md';
          final models = File('${(await scratchFolder()).path}/models.json');
          await models.writeAsString(
            jsonEncode({
              'codex': [
                {
                  'id': 'gpt-6.1-terra',
                  'name': 'Terra',
                  'efforts': ['low', 'high'],
                },
              ],
            }),
          );
          final reads = ModelReads(keptAt: models.path);
          addTearDown(reads.close);
          world = await PauseWorld.start(
            builder,
            models: await listing(handoverModels, reads: reads),
          );

          final codex = await world.launch(
            kind: AgentKind.codex,
            task: words,
            chips: [filePicked(words, 'docs/harbor.md')],
          );

          expect(waitingIn(codex.chatId), [
            'Check docs/harbor.md | file docs/harbor.md',
          ]);
        },
      );

      test(
        'Given Claude, '
        'when you start a chat with "/loop 5m Check docs/harbor.md", the file picked, '
        'then the loop that waits has that file, as Claude takes one, in the words it shows.',
        () async {
          const words = '/loop 5m Check docs/harbor.md';
          world = await PauseWorld.start(builder);

          final claude = await world.launch(
            task: words,
            chips: [filePicked(words, 'docs/harbor.md')],
          );

          expect(waitingIn(claude.chatId), [
            'Check @docs/harbor.md | file @docs/harbor.md',
          ]);
        },
      );

      test(
        'Given a paused Claude chat, '
        'when you send it "/goal Match docs/harbor.md" with that file picked and a picture, '
        'then the goal that waits has the file in the objective it shows, and the picture.',
        () async {
          const words = '/goal Match docs/harbor.md';
          const lamp = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1];
          final folder = (await scratchFolder()).path;
          world = await PauseWorld.start(
            builder,
            images: ChatImages(
              directory: folder,
              now: () => DateTime.utc(2026, 12, 27, 15),
            ),
          );
          final claude = await claudeIn(world, session: session, state: 'idle');
          await world.pauses.pause(claude.chatId);

          await world.agents.sendToChat(
            claude.chatId,
            words,
            chips: [filePicked(words, 'docs/harbor.md')],
            images: [
              ChatImage(
                name: 'lamp.png',
                bytes: ByteData.sublistView(
                  Uint8List.fromList(lamp),
                ),
              ),
            ],
          );
          final shown = waitingIn(claude.chatId);
          final pictures = world.agents.heldOf(claude.chatId).single.images;

          expect(
            (shown.join('\n'), pictures?.join('\n')),
            (
              'Match @docs/harbor.md | file @docs/harbor.md',
              pictureId('20261227T150000.000Z', 'lamp.png', lamp),
            ),
          );
        },
      );

      test(
        'Given Claude at work that waits on an Allow? only hc knows of, '
        'when you send it "/goal Check docs/harbor.md", the file picked, '
        'then the goal that waits has that file in the objective it shows.',
        () async {
          const words = '/goal Check docs/harbor.md';
          world = await PauseWorld.start(builder);
          final claude = await claudeIn(
            world,
            session: session,
            state: 'working',
          );
          world.terminals.refuseSend = 'blocked';

          await world.agents.sendToChat(
            claude.chatId,
            words,
            chips: [filePicked(words, 'docs/harbor.md')],
          );

          expect(waitingIn(claude.chatId), [
            'Check @docs/harbor.md | file @docs/harbor.md',
          ]);
        },
      );

      test(
        'Given Claude in a chat whose member reviewer is paused, '
        'when you send Claude "/goal Ask @reviewer about docs/harbor.md", the file picked, '
        'then the goal that waits for the reviewer has that file in the objective it shows.',
        () async {
          const words = '/goal Ask @reviewer about docs/harbor.md';
          world = await PauseWorld.start(builder, roles: await teamRoles());
          final claude = await claudeIn(world, session: session, state: 'idle');
          final reviewer = await world.pausedMember(
            claude,
            name: 'reviewer',
            session: '$session-reviewer',
          );

          await world.agents.sendToChat(
            claude.chatId,
            words,
            chips: [filePicked(words, 'docs/harbor.md')],
          );

          final held = world.agents.heldOf(claude.chatId).single;
          expect(
            (waitingIn(claude.chatId).single, held.toChatId),
            (
              'Ask @reviewer about @docs/harbor.md | file @docs/harbor.md',
              reviewer.id,
            ),
          );
        },
      );

      group(
        'Given Codex in a chat, Claude picked to take it over, and your "harbor on docs/tide.md", the skill and the file picked, that waits as Claude comes in,',
        () {
          late AgentView codex;
          late AgentView claude;

          setUp(() async {
            const words = 'harbor on docs/tide.md';
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            codex = await codexIn(world, session: session, state: 'idle');
            await world.agents.pickAgent(
              codex.chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
            await world.agents.sendToChat(
              codex.chatId,
              words,
              chips: [
                skillPicked(words, 'harbor'),
                filePicked(words, 'docs/tide.md'),
              ],
            );
            claude = await up(codex.chatId, AgentKind.claude);
          });

          test(
            'when the chat is read, '
            'then it shows the skill and the file as Claude takes them.',
            () {
              final shown = waitingIn(codex.chatId);

              expect(shown, [
                '/harbor on @docs/tide.md | skill /harbor | file @docs/tide.md',
              ]);
            },
          );

          test(
            'when Claude reports that it is ready, '
            'then it is typed the note of the move by itself, then the skill as its command.',
            () async {
              final typed = await typedOnce(
                claude,
                2,
                sessionId: '$session-claude',
              );

              expect(typed, [
                startsWith(
                  '<ruddr-move>\nYou take this chat over from Codex',
                ),
                '/harbor on @docs/tide.md',
              ]);
            },
          );

          test(
            'when another device watches and you pick Antigravity in Claude’s place, '
            'then the device shows the skill and file as Antigravity takes them after the move note.',
            () async {
              const command = '/harbor on docs/tide.md';
              final original = world.agents.heldOf(codex.chatId).single;
              final events = <ChatEvent>[];
              final watch = world.streams
                  .watch(codex.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
                what: 'the other device’s first chat snapshot',
              );
              final before = events
                  .firstWhere((event) => event.kind == ChatEventKind.resync)
                  .items!
                  .singleWhere((item) => item.id == original.id);

              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.antigravity),
              );
              final next = await up(codex.chatId, AgentKind.antigravity);
              Iterable<ChatItem> updates() => events
                  .where((event) => event.kind == ChatEventKind.items)
                  .expand((event) => event.items ?? const <ChatItem>[])
                  .where(
                    (item) => item.id == original.id && item.text == command,
                  );
              await until(
                () => updates().isNotEmpty,
                what: 'the original held item updated for Antigravity',
              );
              final after = updates().last;
              final picks = [
                for (final chip in after.chips!)
                  (chip.kind, after.text!.substring(chip.start, chip.end)),
              ];
              final typed = await typedOnce(
                next,
                2,
                sessionId: '$session-antigravity',
              );

              expect(before.text, '/harbor on @docs/tide.md');
              expect(picks, [
                (MessageChipKind.skill, '/harbor'),
                (MessageChipKind.file, 'docs/tide.md'),
              ]);
              expect(world.typedInto(claude.id), isEmpty);
              expect(typed, [
                startsWith('<ruddr-move>\nYou take this chat over from Codex'),
                command,
              ]);
            },
          );

          test(
            'when you pick Codex again, and it is back, '
            'then it is typed your message alone, the skill and the file as Codex takes them.',
            () async {
              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              final back = await up(codex.chatId, AgentKind.codex);
              final typed = await typedOnce(
                back,
                1,
                sessionId: '$session-back',
              );

              expect(typed, [r'$harbor on docs/tide.md']);
            },
          );
        },
      );

      group(
        'Given Codex in a chat that moves to Claude for your "Keep going.", as Claude comes in,',
        () {
          late AgentView codex;
          late AgentView claude;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(handoverModels),
            );
            codex = await codexIn(world, session: session, state: 'idle');
            await world.agents.pickAgent(
              codex.chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
            await world.agents.sendToChat(codex.chatId, 'Keep going.');
            claude = await up(codex.chatId, AgentKind.claude);
          });

          /// Cancels your "Keep going." (mechanics only).
          Future<void> cancelled() async {
            final waiting = world.agents
                .heldOf(codex.chatId)
                .singleWhere((item) => item.text == 'Keep going.');
            await world.agents.cancelHeld(codex.chatId, waiting.id);
          }

          test(
            'when you send "/harbor on docs/tide.md" behind it, cancel "Keep going.", and Claude is in, '
            'then Claude is typed the note of the move by itself, then your command.',
            () async {
              await world.agents.sendToChat(
                codex.chatId,
                '/harbor on docs/tide.md',
              );
              await cancelled();
              final typed = await typedOnce(
                claude,
                2,
                sessionId: '$session-claude',
              );

              expect(typed, [
                startsWith('<ruddr-move>\nYou take this chat over from Codex'),
                '/harbor on docs/tide.md',
              ]);
            },
          );

          test(
            'when you cancel it, and send "/harbor on docs/tide.md" once Claude is at rest, '
            'then Claude is typed the note of the move by itself, then your command.',
            () async {
              await cancelled();
              await typedOnce(claude, 0, sessionId: '$session-claude');
              await world.agents.sendToChat(
                codex.chatId,
                '/harbor on docs/tide.md',
              );
              await until(
                () => world.typedInto(claude.id).length >= 2,
                what: 'the note and the command',
              );

              expect(world.typedInto(claude.id), [
                startsWith('<ruddr-move>\nYou take this chat over from Codex'),
                '/harbor on docs/tide.md',
              ]);
            },
          );
        },
      );

      test(
        'Given Codex in a chat that moves to Claude for your "/status", as Claude comes in, '
        'when you pick Codex again, send "Check the harbor build.", and Codex is back, '
        'then Codex is typed that message alone, and "/status" stands Not sent, being for Codex\'s terminal.',
        () async {
          world = await PauseWorld.start(
            builder,
            models: await listing(handoverModels),
          );
          final codex = await codexIn(world, session: session, state: 'idle');
          await world.agents.pickAgent(
            codex.chatId,
            NextAgent(agentKind: AgentKind.claude),
          );
          await world.agents.sendToChat(codex.chatId, '/status');
          await up(codex.chatId, AgentKind.claude);

          await world.agents.pickAgent(
            codex.chatId,
            NextAgent(agentKind: AgentKind.codex),
          );
          final back = await up(codex.chatId, AgentKind.codex);
          await world.agents.sendToChat(
            codex.chatId,
            'Check the harbor build.',
          );
          final typed = await typedOnce(back, 1, sessionId: '$session-back');

          expect(typed, ['Check the harbor build.']);
          expect(
            [
              for (final item in world.agents.heldOf(codex.chatId))
                if (item.notSent case final why?) '${item.text} | $why',
            ],
            ['/status | status is for Codex\'s terminal'],
          );
        },
      );

      test(
        'Given a paused Codex chat that shows "harbor on docs/tide.md" waiting, the skill and the file picked, as a server before kept it in Claude\'s form, '
        'when the server starts again, '
        'then it shows them as Codex takes them.',
        () async {
          const words = '/harbor on @docs/tide.md';
          world = await PauseWorld.start(builder);
          final codex = await codexIn(world, session: session, state: 'idle');
          await world.pauses.pause(codex.chatId);
          await HeldMessage.db.insertRow(
            builder.build(),
            HeldMessage(
              chatId: codex.chatId,
              text: words,
              chips: [
                skillPicked(words, '/harbor').copyWith(value: 'harbor'),
                filePicked(
                  words,
                  '@docs/tide.md',
                ).copyWith(value: 'docs/tide.md'),
              ],
              at: DateTime.now().toUtc(),
              seq: 1,
              wakes: false,
            ),
          );
          final before = world;
          await before.close();

          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );

          expect(waitingIn(codex.chatId), [
            r'$harbor on docs/tide.md | skill $harbor | file docs/tide.md',
          ]);
        },
      );
    },
  );
}
