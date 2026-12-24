import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show codexPrompt, codexReply, codexSessionMeta, codexTurnEnd;
import 'support/model_world.dart';
import 'support/relaunch_fixtures.dart' show antigravityStep;

/// A message sent while Codex, Grok or Antigravity works is in none of
/// their transcripts until its agent reads it, as none records a queue: its
/// own line, after the reply that came before it, is the first the app hears
/// of it, which then stands under that reply (A514).
void main() {
  withServerpod(
    'A message its agent read once its turn ended',
    (
      sessionBuilder,
      _,
    ) {
      final at = DateTime.utc(2026, 11, 20, 9);
      const asked = 'And on Mondays?';
      const reply = 'Mondays are as the rest.';
      const words = 'Thanks, and on holidays?';

      /// A device's stream holding the model of a chat of [kind], at work,
      /// whose transcript holds [lines]; and where that transcript is.
      Future<({ModelStream stream, int chatId, String path})> watched(
        AgentKind kind,
        List<String> lines,
      ) async {
        final world = await ModelWorld.start(sessionBuilder);
        final agent = await world.chats.launch(kind: kind);
        world.chats.terminals.status(agent.id, 'working');
        final path = await world.chats.recordFor(agent, lines, session: 's-1');
        final stream = world.watch();
        await stream.modelOf(agent.chatId);
        return (stream: stream, chatId: agent.chatId, path: path);
      }

      /// Your words and the agent's that [stream] told of chat [chatId] after
      /// its model, in order, once 'Thanks, and on holidays?' came, those in a
      /// queue marked so.
      Future<List<String>> toldBy(ModelStream stream, int chatId) async {
        List<ChatItem> told() => [
          for (final event in stream.after(chatId))
            for (final item in event.items ?? const <ChatItem>[])
              if (item.kind == ChatItemKind.userText ||
                  item.kind == ChatItemKind.assistantText)
                item,
        ];
        await stream.until(
          (_) => told().any((item) => item.text == words),
          what: 'your message',
        );
        return [
          for (final item in told())
            '${item.text}${item.queued ? ' queued' : ''}',
        ];
      }

      test(
        "Given a device's stream holding the model of a Codex chat at work on 'And on Mondays?', "
        "when Codex writes its reply, its turn's end and your 'Thanks, and on holidays?' at once, "
        'then the stream tells the reply, then yours, none of it queued.',
        () async {
          final (:stream, :chatId, :path) = await watched(AgentKind.codex, [
            codexSessionMeta('s-1', at),
            codexPrompt('m1', asked, at),
          ]);

          final done = at.add(const Duration(seconds: 20));
          await appendLines(path, [
            codexReply('r1', reply, done),
            codexTurnEnd(done),
            codexPrompt('m2', words, done),
          ]);

          expect(await toldBy(stream, chatId), [reply, words]);
        },
      );

      test(
        "Given a device's stream holding the model of a Grok chat at work on 'And on Mondays?', "
        "when Grok writes its reply, its turn's end and your 'Thanks, and on holidays?' at once, "
        'then the stream tells the reply, then yours, none of it queued.',
        () async {
          final (:stream, :chatId, :path) = await watched(AgentKind.grok, [
            grokUser('s-1', 1, asked, at),
          ]);

          final done = at.add(const Duration(seconds: 20));
          await appendLines(path, [
            grokReply('s-1', 2, reply, done),
            grokTurn('s-1', 1, done),
            grokUser('s-1', 3, words, done),
          ]);

          expect(await toldBy(stream, chatId), [reply, words]);
        },
      );

      test(
        "Given a device's stream holding the model of an Antigravity chat at work on 'And on Mondays?', "
        "when Antigravity writes its reply, which ends its turn, and your 'Thanks, and on holidays?' at once, "
        'then the stream tells the reply, then yours, none of it queued.',
        () async {
          final (:stream, :chatId, :path) = await watched(
            AgentKind.antigravity,
            [
              antigravityStep(0, 'USER_INPUT', at, content: asked),
            ],
          );

          final done = at.add(const Duration(seconds: 20));
          await appendLines(path, [
            antigravityStep(
              1,
              'PLANNER_RESPONSE',
              done,
              content: reply,
              model: 'gemini-3.8-flash',
            ),
            antigravityStep(2, 'USER_INPUT', done, content: words),
          ]);

          expect(await toldBy(stream, chatId), [reply, words]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
