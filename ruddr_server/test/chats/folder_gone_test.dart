import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart'
    show gitRepository, teamRoles, tokenOf;
import 'support/pause_chats.dart' show holdNoChat;
import 'support/pause_world.dart';

/// A chat whose folder is gone, as a worktree removed after its merge (S831):
/// no agent starts there, and what would start one says so, your message
/// left Not sent (S766). Once the folder is back, all goes as ever.
void main() {
  const gone = 'its folder is gone: ~/code/atlas-fix-login';

  /// What chat [chatId] shows waiting or Not sent, in order: each one's
  /// words, and why it's Not sent, none while it waits.
  List<(String, String?)> shownIn(PauseWorld world, int chatId) => [
    for (final item in world.agents.heldOf(chatId)) (item.text!, item.notSent),
  ];

  /// Waits until chat [chatId] shows a message Not sent, and returns it
  /// (mechanics only).
  Future<ChatItem> notSentIn(PauseWorld world, int chatId) async {
    ChatItem? found() => world.agents
        .heldOf(chatId)
        .where((item) => item.notSent != null)
        .firstOrNull;
    await until(() => found() != null, what: 'a message Not sent');
    return found()!;
  }

  /// Why [asked] is refused (mechanics only): it fails when it isn't.
  Future<String> refusalOf(Future<Object?> asked) async {
    try {
      await asked;
    } on AgentException catch (error) {
      return error.message;
    }
    throw StateError('it was taken');
  }

  withServerpod(
    'A chat whose folder is gone',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      group(
        'Given a paused Claude chat in "~/code/atlas-fix-login", a folder you removed,',
        () {
          late PauseWorld world;
          late Directory folder;
          late AgentView paused;

          setUp(() async {
            final home = await scratchFolder('home');
            folder = Directory('$home/code/atlas-fix-login');
            await folder.create(recursive: true);
            world = await PauseWorld.start(builder, home: home);
            (paused, _) = await world.pausedChat(
              's831-gone-${DateTime.now().microsecondsSinceEpoch}',
              cwd: folder.path,
            );
            await folder.delete(recursive: true);
          });

          test(
            'when you send it "Fix the parser.", '
            'then your message is Not sent, naming the folder, and nothing ran.',
            () async {
              await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
              await notSentIn(world, paused.chatId);

              expect(shownIn(world, paused.chatId), [
                ('Fix the parser.', gone),
              ]);
              expect(world.runsOf(paused.chatId), hasLength(1));
            },
          );

          test(
            'when you resume it, '
            'then it\'s refused, naming the folder, and the chat is paused still.',
            () async {
              final refused = await refusalOf(
                world.agents.resume(paused.chatId),
              );

              expect(
                (refused, world.stateOf(paused.chatId).pausedAt != null),
                (gone, true),
              );
            },
          );

          test(
            'when another agent sends it "Look at the parser.", '
            'then that agent is told so, naming the folder, and nothing waits.',
            () async {
              final other = await world.launch();

              final refused = await refusalOf(
                world.team.send(
                  tokenOf(world.core, other.chatId),
                  'chat:${paused.chatId}',
                  'Look at the parser.',
                ),
              );

              expect(
                (refused, shownIn(world, paused.chatId).length),
                (gone, 0),
              );
            },
          );

          test(
            'when you send "Fix the parser." and, the folder back, send it again, '
            'then it goes into its agent.',
            () async {
              await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
              final notSent = await notSentIn(world, paused.chatId);
              await folder.create();

              await world.agents.sendAgain(paused.chatId, notSent.id);
              final back = await world.readyResumed(paused);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'your message typed',
              );

              expect(world.typedInto(back.id), ['Fix the parser.']);
            },
          );

          test(
            'when the folder is back and you resume it, '
            'then its agent runs again.',
            () async {
              await folder.create();

              final back = await world.agents.resume(paused.chatId);

              expect((back.chatId, back.live), (paused.chatId, true));
            },
          );
        },
      );

      test(
        'Given a paused Claude chat, and another agent\'s "Look at the parser." waiting in it since hc refused to resume it, its folder removed since, '
        'when you resume it, '
        'then that agent is owed a line that its message didn\'t go in, naming the folder.',
        () async {
          final home = await scratchFolder('home');
          final folder = Directory('$home/code/atlas-fix-login');
          await folder.create(recursive: true);
          final world = await PauseWorld.start(builder, home: home);
          final (paused, _) = await world.pausedChat(
            's831-waits',
            cwd: folder.path,
          );
          final other = await world.launch();
          world.terminals.refuseRun = 'spawn_failed';
          await world.team.send(
            tokenOf(world.core, other.chatId),
            'chat:${paused.chatId}',
            'Look at the parser.',
          );
          await until(
            () =>
                world.runsOf(paused.chatId).length == 2 &&
                !world.stateOf(paused.chatId).resuming,
            what: 'its resume refused',
          );
          world.terminals.refuseRun = null;
          await folder.delete(recursive: true);

          await refusalOf(world.agents.resume(paused.chatId));
          await until(
            () => world.agents.notSentOwedTo(other.chatId).isNotEmpty,
            what: 'the line it\'s owed',
          );

          expect(
            [
              for (final owed in world.agents.notSentOwedTo(other.chatId))
                owed.line,
            ],
            [
              'your message to chat ${paused.chatId} didn\'t go in, $gone: '
                  '"Look at the parser."',
            ],
          );
        },
      );

      test(
        'Given a coordinator at rest, and its paused reviewer, whose worktree you removed, '
        'when you send the coordinator "Ask @reviewer for a second pass", '
        'then it goes into the coordinator, waiting for no one.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
          );
          final coordinator = await world.launch(
            cwd: await gitRepository(name: 'atlas'),
          );
          await world.status(coordinator.id, 'idle');
          final reviewer = await world.pausedMember(
            coordinator,
            name: 'reviewer',
            session: 's831-reviewer',
            worktree: 'fix-login',
          );
          await Directory(reviewer.cwd).delete(recursive: true);

          await world.agents.sendToChat(
            coordinator.chatId,
            'Ask @reviewer for a second pass',
          );
          await until(
            () => world.typedInto(coordinator.id).isNotEmpty,
            what: 'your message typed',
          );

          expect(world.typedInto(coordinator.id), [
            'Ask @reviewer for a second pass',
          ]);
        },
      );

      test(
        'Given a Claude chat that runs, whose folder you removed, '
        'when you start it fresh, '
        'then it\'s refused, naming the folder, and its agent runs on.',
        () async {
          final home = await scratchFolder('home');
          final folder = Directory('$home/code/atlas-fix-login');
          await folder.create(recursive: true);
          final world = await PauseWorld.start(builder, home: home);
          final agent = await world.launch(cwd: folder.path);
          await world.labelSession(
            agent.id,
            sessionId: 's831-runs',
            path: '$home/s831-runs.jsonl',
          );
          await world.status(agent.id, 'idle');
          await folder.delete(recursive: true);

          final refused = await refusalOf(
            world.agents.startFresh(agent.chatId),
          );

          expect(
            (refused, world.agentOf(agent.chatId)?.id),
            (gone, agent.id),
          );
        },
      );
    },
  );
}
