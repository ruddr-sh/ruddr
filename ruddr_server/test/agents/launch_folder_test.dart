import 'dart:io';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A launch's folder as the app's "Another folder…" types it (SPEC §12.3):
/// a leading `~` is the server's home, and a folder that isn't there is
/// refused.
void main() {
  withServerpod('A launch\'s folder', (sessionBuilder, endpoints) {
    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<void> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    group('Given a server whose home holds code/demo and its README file,', () {
      late String home;
      late ChatWorld world;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('home.');
        addTearDown(() => scratch.delete(recursive: true));
        home = scratch.path;
        await Directory('$home/code/demo').create(recursive: true);
        await File('$home/code/demo/README').writeAsString('demo\n');
        world = await ChatWorld.start(sessionBuilder, home: home);
      });

      group('when Claude is launched in ~/code/demo,', () {
        late AgentView agent;
        late Chat chat;

        setUp(() async {
          agent = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: '~/code/demo'),
          );
          chat = (await Chat.db.findById(
            sessionBuilder.build(),
            agent.chatId,
          ))!;
        });

        test('then hc ran it in the home\'s code/demo.', () {
          final (_, params) = world.core.calls.lastWhere(
            (call) => call.$1 == 'terminal.run',
          );

          expect(params['cwd'], '$home/code/demo');
        });

        test('then its chat row keeps that folder.', () {
          expect(chat.cwd, '$home/code/demo');
        });
      });

      test(
        'when Codex is launched in ~, '
        'then hc ran it in the home.',
        () async {
          await world.agents.launch(
            LaunchRequest(kind: AgentKind.codex, cwd: '~'),
          );
          final (_, params) = world.core.calls.lastWhere(
            (call) => call.$1 == 'terminal.run',
          );

          expect(params['cwd'], home);
        },
      );

      group('when Claude is launched in ~/code/gone, which isn\'t there,', () {
        late int chatsBefore;
        late Object? failure;
        late int chatsAfter;

        setUp(() async {
          chatsBefore = await Chat.db.count(sessionBuilder.build());
          failure = await failureOf(
            () => world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: '~/code/gone'),
            ),
          );
          chatsAfter = await Chat.db.count(sessionBuilder.build());
        });

        test('then it fails as invalid, naming the folder in the home.', () {
          final error = failure as AgentException;

          expect(
            (error.kind, error.message),
            (AgentErrorKind.invalid, 'no folder at $home/code/gone'),
          );
        });

        test('then no chat row is left.', () {
          expect(chatsAfter, chatsBefore);
        });
      });

      test(
        'when Claude is launched in ~someone/code/demo, '
        'then it fails as invalid with the typed folder and leaves no chat row.',
        () async {
          final before = await Chat.db.count(sessionBuilder.build());
          final failure = await failureOf(
            () => world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: '~someone/code/demo'),
            ),
          );
          final error = failure as AgentException;

          expect(
            (error.kind, error.message),
            (AgentErrorKind.invalid, 'no folder at ~someone/code/demo'),
          );
          expect(await Chat.db.count(sessionBuilder.build()), before);
        },
      );

      test(
        'when Claude is launched in the home\'s code/demo/README, a file, '
        'then it fails as invalid with that file path and leaves no chat row.',
        () async {
          final before = await Chat.db.count(sessionBuilder.build());
          final failure = await failureOf(
            () => world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: '~/code/demo/README'),
            ),
          );
          final error = failure as AgentException;

          expect(
            (error.kind, error.message),
            (AgentErrorKind.invalid, 'no folder at $home/code/demo/README'),
          );
          expect(await Chat.db.count(sessionBuilder.build()), before);
        },
      );

      test(
        'when Claude is launched with a relative folder, '
        'then it is refused as invalid without creating a chat or asking hc to run it.',
        () async {
          final before = await Chat.db.count(sessionBuilder.build());
          final failure = await failureOf(
            () => world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: 'code/demo'),
            ),
          );
          final after = await Chat.db.count(sessionBuilder.build());

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(after, before);
          expect(
            world.core.calls.where((call) => call.$1 == 'terminal.run'),
            isEmpty,
          );
        },
      );

      test(
        'when Claude is launched with a missing absolute folder, '
        'then it is refused as invalid without creating a chat or asking hc to run it.',
        () async {
          final before = await Chat.db.count(sessionBuilder.build());
          final failure = await failureOf(
            () => world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: '$home/absent'),
            ),
          );
          final after = await Chat.db.count(sessionBuilder.build());

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(after, before);
          expect(
            world.core.calls.where((call) => call.$1 == 'terminal.run'),
            isEmpty,
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
