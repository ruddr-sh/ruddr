import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/session_starts.dart';
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';
import 'support/grok_kit.dart';
import 'support/grok_mirrors.dart';

/// A Grok agent's answer lands where its question was asked (S880; S94,
/// threads.md, The agent's answer lands in the thread), however soon the next
/// message comes after the turn before: the server writes Grok's transcript,
/// and puts each turn's end before the next message, though it reads that end
/// after it, or started again between the two. Each message, its answer and its
/// turn's end as Grok keeps them, read by its own reader.
void main() {
  withServerpod(
    'Where a Grok agent\'s answer lands',
    (builder, _) {
      group(
        'Given a Grok chat, and your "Shall the notes list the fixes?" in its thread "Release notes", which Grok answered "They do, under Fixed.", its turn over and at rest, that end not read yet,',
        () {
          late _GrokThread it;

          setUpAll(() async {
            it = await _GrokThread.start(
              builder,
              topic: 'Release notes',
              words: 'Shall the notes list the fixes?',
              holdsRests: true,
            );
            await it.answers(
              '[thread t1 · Release notes] Shall the notes list the fixes?',
              reply: 'They do, under Fixed.',
            );
            await it.rests();
          });

          group(
            'when another agent\'s "Parser checked." goes in, which Grok answers "Noted.", and that end is read,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;
              late List<(String?, int?)> live;

              setUpAll(() async {
                await it.answers(
                  '<hc from="t7 reviewer">Parser checked.</hc>',
                  reply: 'Noted.',
                );
                await it.readsOn();
                await it.rests();
                await it.readsEnds(2);
                (:inThread, :inChat) = await it.items();
                live = it.toldAnswers();
              });

              test(
                'then the thread holds your words and its answer alone.',
                () {
                  expect(drawn(inThread), [
                    (
                      ChatItemKind.userText,
                      'Shall the notes list the fixes?',
                      it.thread.id,
                    ),
                    (
                      ChatItemKind.assistantText,
                      'They do, under Fixed.',
                      it.thread.id,
                    ),
                  ]);
                },
              );

              test('then the chat holds the mail and its answer.', () {
                expect(drawn(inChat), [
                  (ChatItemKind.threadLine, 'Release notes', it.thread.id),
                  (ChatItemKind.fromAgent, 'Parser checked.', null),
                  (ChatItemKind.assistantText, 'Noted.', null),
                ]);
              });

              test('then each answer was told live where it stands.', () {
                expect(live, [
                  ('They do, under Fixed.', it.thread.id),
                  ('Noted.', null),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a Grok chat with your thread "Release notes", and another agent\'s "Parser checked." in the chat, which Grok answered "Noted.", its turn over and at rest, that end not read yet,',
        () {
          late _GrokThread it;

          setUpAll(() async {
            it = await _GrokThread.start(
              builder,
              topic: 'Release notes',
              words: 'Shall the notes list the fixes?',
              holdsRests: true,
            );
            await it.answers(
              '<hc from="t7 reviewer">Parser checked.</hc>',
              reply: 'Noted.',
            );
            await it.rests();
          });

          group(
            'when your "Shall the notes list the fixes?" goes in from the thread, which Grok answers "They do, under Fixed.", and that end is read,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;
              late List<(String?, int?)> live;

              setUpAll(() async {
                await it.answers(
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
                  reply: 'They do, under Fixed.',
                );
                await it.readsOn();
                await it.rests();
                await it.readsEnds(2);
                (:inThread, :inChat) = await it.items();
                live = it.toldAnswers();
              });

              test('then the thread holds your words and their answer.', () {
                expect(drawn(inThread), [
                  (
                    ChatItemKind.userText,
                    'Shall the notes list the fixes?',
                    it.thread.id,
                  ),
                  (
                    ChatItemKind.assistantText,
                    'They do, under Fixed.',
                    it.thread.id,
                  ),
                ]);
              });

              test(
                'then the chat holds the mail and its answer, with the thread\'s line.',
                () {
                  expect(
                    drawn(inChat),
                    unorderedEquals([
                      (ChatItemKind.threadLine, 'Release notes', it.thread.id),
                      (ChatItemKind.fromAgent, 'Parser checked.', null),
                      (ChatItemKind.assistantText, 'Noted.', null),
                    ]),
                  );
                },
              );

              test('then each answer was told live where it stands.', () {
                expect(live, [
                  ('Noted.', null),
                  ('They do, under Fixed.', it.thread.id),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a Grok chat, and your "Shall the notes list the fixes?" in its thread "Release notes", which Grok answered "They do, under Fixed.", its turn over once the server had stopped,',
        () {
          late _GrokThread it;

          setUpAll(() async {
            it = await _GrokThread.start(
              builder,
              topic: 'Release notes',
              words: 'Shall the notes list the fixes?',
              holdsRests: false,
            );
            await it.answers(
              '[thread t1 · Release notes] Shall the notes list the fixes?',
              reply: 'They do, under Fixed.',
            );
            await it.serverStops();
            await it.rests();
          });

          group(
            'when another agent\'s "Parser checked." goes in, which Grok answers "Noted.", and the server starts again,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await it.takes(
                  '<hc from="t7 reviewer">Parser checked.</hc>',
                  reply: 'Noted.',
                );
                await it.serverStarts();
                await it.writes('Noted.');
                await it.rests();
                await it.readsEnds(2);
                (:inThread, :inChat) = await it.items();
              });

              test(
                'then the thread holds your words and its answer alone.',
                () {
                  expect(drawn(inThread), [
                    (
                      ChatItemKind.userText,
                      'Shall the notes list the fixes?',
                      it.thread.id,
                    ),
                    (
                      ChatItemKind.assistantText,
                      'They do, under Fixed.',
                      it.thread.id,
                    ),
                  ]);
                },
              );

              test('then the chat holds the mail and its answer.', () {
                expect(drawn(inChat), [
                  (ChatItemKind.threadLine, 'Release notes', it.thread.id),
                  (ChatItemKind.fromAgent, 'Parser checked.', null),
                  (ChatItemKind.assistantText, 'Noted.', null),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a Grok chat, and your "Shall the notes list the fixes?" in its thread "Release notes", which Grok answered "They do, under Fixed.", its turn over once the server had stopped, and after it another agent\'s "Parser checked.", which Grok answered "Noted.", that turn over too,',
        () {
          late _GrokThread it;

          setUpAll(() async {
            it = await _GrokThread.start(
              builder,
              topic: 'Release notes',
              words: 'Shall the notes list the fixes?',
              holdsRests: false,
            );
            await it.answers(
              '[thread t1 · Release notes] Shall the notes list the fixes?',
              reply: 'They do, under Fixed.',
            );
            await it.serverStops();
            await it.rests();
            await it.takes(
              '<hc from="t7 reviewer">Parser checked.</hc>',
              reply: 'Noted.',
            );
            await it.rests();
          });

          group(
            'when your "And the docs?" goes in from the thread, which Grok answers "Under Docs.", and the server starts again,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await it.takes(
                  '[thread t1 · Release notes] And the docs?',
                  reply: 'Under Docs.',
                );
                await it.serverStarts();
                await it.writes('Under Docs.');
                await it.rests();
                await it.readsEnds(3);
                (:inThread, :inChat) = await it.items();
              });

              test(
                'then the thread holds both your messages and their answers.',
                () {
                  expect(drawn(inThread), [
                    (
                      ChatItemKind.userText,
                      'Shall the notes list the fixes?',
                      it.thread.id,
                    ),
                    (
                      ChatItemKind.assistantText,
                      'They do, under Fixed.',
                      it.thread.id,
                    ),
                    (ChatItemKind.userText, 'And the docs?', it.thread.id),
                    (ChatItemKind.assistantText, 'Under Docs.', it.thread.id),
                  ]);
                },
              );

              test(
                'then the chat holds the mail and its answer, with the thread\'s line.',
                () {
                  expect(
                    drawn(inChat),
                    unorderedEquals([
                      (ChatItemKind.threadLine, 'Release notes', it.thread.id),
                      (ChatItemKind.fromAgent, 'Parser checked.', null),
                      (ChatItemKind.assistantText, 'Noted.', null),
                    ]),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A Grok chat of a [ThreadWorld] with a thread of yours, its transcript the
/// server's ([GrokMirrors]), and its Grok, whose store and files a test writes
/// as Grok does (mechanics only).
final class _GrokThread {
  _GrokThread._(
    this._world,
    this._grok,
    this._running,
    this._session,
    this._chat,
    this.thread,
    this._letGo,
  );

  /// Starts it, Grok at rest, with nothing said to it: your thread [topic]
  /// begun with [words], typed to it. With [holdsRests], no rest of its is read
  /// until [readsOn].
  static Future<_GrokThread> start(
    TestSessionBuilder builder, {
    required String topic,
    required String words,
    required bool holdsRests,
  }) async {
    final world = await ThreadWorld.start(builder);
    // What names each session's transcript on its terminal, as `run` has it.
    final starts = SessionStarts(gateway: world.chats.agents.gateway)..start();
    addTearDown(starts.close);
    final grok = await GrokMirrors.follow(world.chats.agents.gateway);
    final letGo = holdsRests ? await grok.holdsReaderAsks() : null;
    final agent = await world.chats.launch(kind: AgentKind.grok);
    final terminal = await hcHolds(
      world.chats.agents.gateway,
      address: agent.id,
      shows: (terminal) => terminal.argv.isNotEmpty,
      what: 'its Grok\'s command line',
    );
    final session = programOf(
      AgentKind.grok,
    )!.sessionIn(terminal.argv)!.id;
    await grok.storesEmpty(session);
    final running = RunningGrok(grokSessionsFolder(grok.home), session);
    addTearDown(running.end);
    await statusShown(
      world.chats.agents,
      world.chats.terminals,
      agent.id,
      'idle',
    );
    await until(
      () => world.told.any(
        (told) => told.chatId == agent.chatId && told.event is TailCallsRunning,
      ),
      what: 'its row\'s tail open',
    );
    return _GrokThread._(
      world,
      grok,
      running,
      session,
      (
        agent: agent,
        chatId: agent.chatId,
        path: grok.mirrors.fileOf(session),
        token: '',
      ),
      await world.threads.begin(agent.chatId, words, topic: topic),
      letGo,
    );
  }

  final ThreadWorld _world;
  GrokMirrors _grok;
  final RunningGrok _running;
  final String _session;
  final ThreadChat _chat;
  final ChatThread thread;
  final Future<void> Function()? _letGo;

  final _ends = <GrokUsageTurn>[];
  var _messages = 0;

  /// Has Grok take [message] and answer it with [reply], now, once hc says it
  /// works.
  Future<void> takes(String message, {required String reply}) async {
    await _hcSays('working');
    _running.takes(
      message,
      id: 'c0ffee00-0000-4000-8000-00000000000${++_messages}',
      sent: DateTime.now(),
      reply: reply,
    );
  }

  /// [takes], and waits until the server wrote [reply] into its transcript.
  Future<void> answers(String message, {required String reply}) async {
    await takes(message, reply: reply);
    await writes(reply);
  }

  /// Waits until the server wrote [reply] into its transcript.
  Future<void> writes(String reply) => until(
    () => _grok
        .wholeLinesOf(_session)
        .any((line) => line.contains('"text":"$reply"')),
    what: '"$reply" in its transcript',
  );

  /// Ends its turn now, as Grok does: in its `usage.json`, then at rest.
  Future<void> rests() async {
    _ends.add((
      number: _ends.length + 1,
      ended: DateTime.now(),
      model: 'grok-4.7',
      calls: 1,
      tokens: 21000,
    ));
    await _grok.keeps(_session, 'usage.json', grokUsage(_ends));
    await _hcSays('done');
  }

  Future<void> _hcSays(String state) => statusShown(
    _world.chats.agents,
    _world.chats.terminals,
    _chat.agent.id,
    state,
  );

  /// Lets the server read the rests it was held from.
  Future<void> readsOn() => _letGo!();

  /// Waits until its transcript holds [count] turns' ends, and the chat and its
  /// threads took them.
  Future<void> readsEnds(int count) async {
    await until(
      () =>
          _grok
              .wholeLinesOf(_session)
              .where((line) => line.contains('"grok":"turn"'))
              .length ==
          count,
      what: '$count turns\' ends in its transcript',
    );
    await until(
      () =>
          _world.told
              .where(
                (told) =>
                    told.chatId == _chat.chatId &&
                    told.event is TailTurnFinished,
              )
              .length ==
          count,
      what: '$count turns\' ends told',
    );
    await _world.threads.written;
  }

  /// Stops what writes its transcript, as the server's stop does.
  Future<void> serverStops() => _grok.mirrors.close();

  /// Starts it again, following hc as it is now.
  Future<void> serverStarts() async {
    final gateway = HcGateway(
      socketPath: _world.chats.core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
    );
    _grok = await _grok.restarted(gateway);
    gateway.start();
    addTearDown(gateway.stop);
  }

  /// The newest pages of its thread and of its chat.
  Future<({List<ChatItem> inThread, List<ChatItem> inChat})> items() async => (
    inThread: await _world.threadItems(thread.id!),
    inChat: await _world.chatItems(_chat),
  );

  /// Grok's answers as its chat's live reading told them, each with its thread.
  List<(String?, int?)> toldAnswers() => [
    for (final (:chatId, :event) in _world.told)
      if (chatId == _chat.chatId)
        if (event case TailItems(:final items))
          for (final item in items)
            if (item.kind == ChatItemKind.assistantText)
              (item.text, item.threadId),
  ];
}
