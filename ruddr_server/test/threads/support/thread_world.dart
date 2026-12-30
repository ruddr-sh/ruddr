import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../../agents/support/fleet_shows.dart';
import '../../chats/support/chat_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show sends, tokenOf;
import '../../transcripts/support/fixtures.dart';

/// A Claude chat of a [ThreadWorld]: its agent, its chat, the transcript
/// it writes and the token its agent calls with.
typedef ThreadChat = ({
  AgentView agent,
  int chatId,
  String path,
  String token,
});

/// The chat services of a [ChatWorld] with the chats' threads, as `run`
/// wires them (S94): read once the agents start, before the rail's rows
/// start their tails; their lines on the chats' pages, with your messages that
/// went in with no line of their own (S752), and in a chat's live stream.
/// Stopped after the test or group that started it.
final class ThreadWorld {
  ThreadWorld._(
    this.chats,
    this.threads,
    this.directory,
    this.told,
    this.logLines,
  ) : streams = ChatStreams(
        agents: chats.agents,
        transcripts: chats.transcripts,
        list: chats.list,
        threads: threads,
      );

  final ChatWorld chats;
  final ThreadService threads;
  final ChatStreams streams;

  /// What its threads logged.
  final List<String> logLines;

  /// The server's data directory, where its threads' files are.
  final Directory directory;

  /// What the rows' tails told, as they told it, from the start.
  final List<({int chatId, TailEvent event})> told;

  /// Starts the services on a new fake core, their clock [now]; with
  /// [directory] and [hcTerminals], as a server starting again over
  /// another's data and the terminals hc still holds. On [core], when given,
  /// whose test stops it, it waits for hc's first word unless [waitsForHc] is
  /// false (ChatWorld.start). With [images], your
  /// messages' images are kept there, and one with images holds its
  /// agent's lane for [pasteHold] at most (ChatWorld.start). The agents' own
  /// reads and writes run through [agentSessions] when given, and the
  /// threads' through [threadSessions]. A message of yours typed at its
  /// agent's rest that no line shows is looked for [settleAfter] later (S752).
  /// With [outside], each session is read
  /// in the file it's in there (S778); its threads start once [beforeThreads]
  /// is done, when given, as hc's first snapshot may come before them. Each
  /// read of a chat's transcripts as it starts, its tail's among them, waits
  /// for [startPace], and each chat's tail for [tailPace] before it opens. Each
  /// read of all a chat's recorded lines waits for [recordedLinesWait], when
  /// given.
  static Future<ThreadWorld> start(
    TestSessionBuilder sessionBuilder, {
    DateTime Function()? now,
    Directory? directory,
    List<Map<String, Object?>> hcTerminals = const [],
    FakeHcCore? core,
    bool waitsForHc = true,
    ChatImages? images,
    Duration pasteHold = const Duration(seconds: 10),
    Duration settleAfter = const Duration(seconds: 10),
    WithSession? agentSessions,
    WithSession? threadSessions,
    OutsideSessions? outside,
    Future<void> Function(ChatWorld world)? beforeThreads,
    Future<void> Function()? startPace,
    Future<void>? Function(int chatId)? tailPace,
    Future<void> Function(int chatId)? recordedLinesWait,
  }) async {
    final folder = directory ?? await scratchFolder();
    final told = <({int chatId, TailEvent event})>[];
    final logLines = <String>[];
    ThreadService? threads;
    ChatWorld? its;
    final chats = await ChatWorld.start(
      sessionBuilder,
      images: images,
      pasteHold: pasteHold,
      settleAfter: settleAfter,
      agentSessions: agentSessions,
      now: now,
      hcTerminals: hcTerminals,
      core: core,
      waitsForHc: waitsForHc,
      outside: outside,
      startPace: startPace,
      tailPace: tailPace,
      recordedLines: (chatId) async {
        await recordedLinesWait?.call(chatId);
        return [
          ...?its?.agents.sentLinesOf(chatId),
          ...?threads?.chatLinesOf(chatId),
        ];
      },
      saidLines: (chatId) => [...?its?.agents.sentLinesOf(chatId)],
      beforeRows: (world) async {
        its = world;
        world.list.tailEvents.listen(told.add);
        await beforeThreads?.call(world);
        threads = ThreadService(
          directory: folder.path,
          withSession: threadSessions ?? world.withSession,
          agents: world.agents,
          transcripts: world.transcripts,
          team: world.team,
          list: world.list,
          now: now,
          log: logLines.add,
        );
        await threads!.start();
      },
    );
    final world = ThreadWorld._(chats, threads!, folder, told, logLines);
    addTearDown(world.close);
    return world;
  }

  /// Stops the threads, then the chats' services; the database and the
  /// data directory stay.
  Future<void> close() async {
    await threads.close();
    await chats.close();
  }

  /// Launches Claude, labels its session with a transcript of its own,
  /// empty, and reports it idle, once its row's tail reads that unless
  /// [followed] is false, as while a tail held by `tailPace` can't.
  Future<ThreadChat> claudeChat({
    String session = 'thread-session',
    bool followed = true,
  }) => _chat(AgentKind.claude, session, followed: followed);

  /// Launches Codex, as [claudeChat] does Claude.
  Future<ThreadChat> codexChat({String session = 'thread-session'}) =>
      _chat(AgentKind.codex, session);

  Future<ThreadChat> _chat(
    AgentKind kind,
    String session, {
    bool followed = true,
  }) async {
    final agent = await chats.launch(kind: kind);
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, const []);
    await chats.labelSession(agent.id, sessionId: session, path: path);
    await statusShown(chats.agents, chats.terminals, agent.id, 'idle');
    // Its row's tail reads its transcript: one that opened after a test
    // wrote there would start past it, and tell nothing of its threads.
    if (followed) {
      await until(
        () => told.any(
          (told) =>
              told.chatId == agent.chatId && told.event is TailCallsRunning,
        ),
        what: "its row's tail open",
      );
    }
    return (
      agent: agent,
      chatId: agent.chatId,
      path: path,
      token: tokenOf(chats.core, agent.chatId),
    );
  }

  /// What the server typed into [chat]'s agent, in order.
  List<String> typedInto(ThreadChat chat) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == chat.agent.id) text! as String,
  ];

  /// What the server typed into any agent, in order: a resumed one's too.
  List<String> typed() => [
    for (final (_, text, _) in sends(chats.core)) text! as String,
  ];

  /// [chat]'s thread of [number] now, as the app's watch has it.
  ChatThread threadOf(ThreadChat chat, int number) => threads
      .threadsOf(chat.chatId)
      .singleWhere((thread) => thread.number == number);

  /// The items of thread [threadId]'s newest page.
  Future<List<ChatItem>> threadItems(int threadId) async =>
      (await threads.page(threadId)).items;

  /// The items of [chat]'s newest page.
  Future<List<ChatItem>> chatItems(ThreadChat chat) async =>
      (await chats.transcripts.page(chat.chatId)).items;

  /// Appends [lines] to [chat]'s transcript, then waits until [read] holds,
  /// its tail having read them, and the threads kept what it told.
  Future<void> write(
    ThreadChat chat,
    List<String> lines, {
    required bool Function() read,
  }) async {
    await appendLines(chat.path, lines);
    await until(read);
    await threads.written;
  }

  /// Whether [chat]'s row's latest message is [text].
  bool latestIs(ThreadChat chat, String text) =>
      chats.list.rowOf(chat.chatId)?.latestMessage == text;

  /// Whether [chat]'s tail told the item [id].
  bool toldItem(ThreadChat chat, String id) => told.any(
    (told) =>
        told.chatId == chat.chatId &&
        told.event is TailItems &&
        (told.event as TailItems).items.any((item) => item.id == id),
  );

  /// Whether [chat]'s tail told a span of thread [threadId]'s lines.
  bool toldSpanOf(ThreadChat chat, int threadId) => told.any(
    (told) =>
        told.chatId == chat.chatId &&
        told.event is TailThreadSpan &&
        (told.event as TailThreadSpan).threadId == threadId,
  );
}

/// [items] as their kinds, texts and threads, in order.
List<(ChatItemKind, String?, int?)> drawn(List<ChatItem> items) => [
  for (final item in items) (item.kind, item.text, item.threadId),
];
