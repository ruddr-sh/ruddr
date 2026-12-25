import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/send_once.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import 'chat_world.dart';

/// Leaves in [chats]'s database what a server that took your message
/// [text], sent to chat [chatId] with [sendId], kept before it stopped
/// ahead of typing it (S307; SendOnce): its send saved, never handed to
/// its agent (mechanics only).
Future<void> savedUnsent(
  ChatWorld chats,
  int chatId,
  String sendId,
  String text,
) => chats.withSession(
  (session) => SentMessage.db.insertRow(
    session,
    SentMessage(
      sendId: sendId,
      chatId: chatId,
      at: DateTime.now().toUtc(),
      given: jsonEncode(SendGiven(text: text).toJson()),
    ),
  ),
);

/// Adds [lines] to the transcript at [path], as its agent writes them
/// (mechanics only).
Future<void> writeLines(String path, List<String> lines) => File(
  path,
).writeAsString(lines.map((line) => '$line\n').join(), mode: FileMode.append);

/// The fate of [sendId] in [chats] once it is [kind], asked every 10 ms
/// until it is, for up to [hangAfter] (mechanics only).
Future<SendFate> fateOnce(
  ChatWorld chats,
  String sendId,
  SendFateKind kind,
) async {
  final deadline = DateTime.now().add(hangAfter);
  while (true) {
    final fate = await chats.agents.sendOnce.fateOf(sendId);
    if (fate.kind == kind) return fate;
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException(
        'waited for $sendId to be ${kind.name}; it stood at ${fate.kind.name}',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Holds a pull of agent [agentId]'s queue in [agents] (S57), which holds
/// its lane, until the returned [release] lets it end; let go after the
/// test or group that made it (mechanics only).
Future<({Future<void> Function() release})> holdPull(
  AgentService agents,
  String agentId,
) async {
  final pulling = Completer<void>();
  final ends = Completer<void>();
  addTearDown(() {
    if (!ends.isCompleted) ends.complete();
  });
  final pull = agents.pulling(agentId, () async {
    pulling.complete();
    await ends.future;
  });
  await pulling.future;
  return (
    release: () async {
      if (!ends.isCompleted) ends.complete();
      await pull;
    },
  );
}

/// Why [send] fails, whose message holds [words], as hc types it in [chats]
/// and loses its connection before it answers: null where it doesn't. hc is
/// back, and answers what's sent after, once this returns (mechanics only).
Future<AgentErrorKind?> answerLost(
  ChatWorld chats,
  String words,
  Future<void> Function() send,
) async {
  final typed = Completer<void>();
  final answers = Completer<void>();
  addTearDown(() {
    if (!answers.isCompleted) answers.complete();
  });
  chats.terminals.answeringSend = (terminal, text) async {
    if (!text.contains(words) || typed.isCompleted) return;
    typed.complete();
    await answers.future;
  };
  final sent = send().then<AgentErrorKind?>(
    (_) => null,
    onError: (Object error) => (error as AgentException).kind,
  );
  await untilDone(typed.future, 'hc to type it');
  await chats.core.down();
  final lost = await sent;
  await chats.core.listen();
  await until(() => chats.agents.gateway.connected, what: 'hc back');
  return lost;
}

/// Has the server of [chats] stop as [send]'s message to [agent] waits for
/// its turn behind a pull of its agent's queue, taken and not yet typed;
/// ends once [send] did, broken off (mechanics only).
Future<void> stoppedBeforeTyped(
  ChatWorld chats,
  AgentView agent,
  Future<void> Function() send,
) async {
  final (release: releasePull) = await holdPull(chats.agents, agent.id);
  final sent = send().then<void>((_) {}, onError: (Object _) {});
  await turnAsked(chats.agents, agent.chatId);
  await chats.close();
  await releasePull();
  await sent;
}

/// Waits until chat [chatId]'s record in [agents] holds a turn ask of its
/// lane but those [earlier], as a message the server took does once it
/// asks for its turn (mechanics only).
Future<void> turnAsked(
  AgentService agents,
  int chatId, {
  Set<int> earlier = const {},
}) => until(
  () =>
      agents
          .recordOf(chatId)
          ?.liveAsks
          .any((ask) => ask.isTurn && !earlier.contains(ask.id)) ??
      false,
  what: 'its turn asked of its lane',
);
