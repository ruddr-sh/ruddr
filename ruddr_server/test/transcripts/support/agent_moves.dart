import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// A chat whose transcripts more than one agent writes, as a chat that
/// moves to another agent does (S648; other-agents.md, *A chat moves to
/// another agent*): its terminal, on a fake core, labels each session as
/// its agent's hook does, under the agent its launch names, and a
/// transcript service follows that core. Its sessions' files are written
/// in a scratch folder. Stopped after the test or group that started it.
final class AgentMoves {
  AgentMoves._(
    this.core,
    this.service,
    this.folder,
    this._chat,
    this._another,
  );

  final FakeHcCore core;
  final TranscriptService service;

  /// Where its sessions' files are written.
  final String folder;

  Chat _chat;

  /// Another service on its chat, as a server started again has it.
  final TranscriptService Function({required bool onItsMaps}) _another;

  /// Its chat's row, as the server holds it now.
  Chat get chat => _chat;

  /// The sessions its terminal labelled, as its hook did, each by its id.
  final _labelled = <String, Map<String, Object?>>{};

  static const _address = 't1';

  /// Starts one on a chat of [agent]'s, made at [createdAt], whose terminal
  /// labelled no session yet; its pages read by [pager] when given, with
  /// Ruddr's own lines among them, [recordedLines]', your messages' images
  /// kept in [images], and [others], chats another agent's message can come
  /// from or go to, each by the terminal it ran in; its pages' lines read by
  /// [readAside] when given, its row's and its tail's by [readRowsAside]. Its map
  /// is kept in the folder [maps] when given, else in memory alone, and cut from
  /// [mapPart] bytes at a time, as the server's unless given, their lines read by
  /// [readPartsAside] when given.
  static Future<AgentMoves> start(
    TestSessionBuilder sessionBuilder, {
    required AgentKind agent,
    required DateTime createdAt,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    String? maps,
    List<ChatItem> Function(int chatId)? recordedLines,
    ChatImages? images,
    Map<String, Chat> others = const {},
    Map<AgentKind, String> homes = const {},
    String Function(AgentKind kind)? loginsOf,
    ReadAside readAside = readOnLoop,
    ReadAside? readPartsAside,
    int mapPart = 8 * 1024 * 1024,
    ReadAside? readRowsAside,
  }) async {
    final folder = await Directory.systemTemp.createTemp('moves.');
    addTearDown(() => folder.delete(recursive: true));
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final chat = await Chat.db.insertRow(
      sessionBuilder.build(),
      Chat(agentKind: agent, cwd: folder.path, createdAt: createdAt),
    );
    core.terminals = [
      terminalRecord(_address, labels: _labelsOf(chat, agent, const {})),
    ];
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    late final AgentMoves moves;
    TranscriptService serviceOn({required bool itsMaps}) => TranscriptService(
      gateway: gateway,
      withSession: <T>(action) => action(sessionBuilder.build()),
      chatOf: (id) => id == moves.chat.id
          ? moves.chat
          : others.values.where((chat) => chat.id == id).firstOrNull,
      addressOf: (id) => id == moves.chat.id ? _address : null,
      pager: pager,
      maps: itsMaps ? MapKeeper(directory: maps) : null,
      recordedLines: recordedLines,
      images: images,
      homes: homes,
      loginsOf: loginsOf,
      senderChat: (terminal, at) => others[terminal]?.id,
      teamTarget: (_, _, printed) =>
          others.values.any((chat) => chat.id == printed) ? printed : null,
      readAside: readAside,
      readPartsAside: readPartsAside,
      mapPart: mapPart,
      readRowsAside: readRowsAside,
    );
    final service = serviceOn(itsMaps: true);
    moves = AgentMoves._(
      core,
      service,
      folder.path,
      chat,
      ({required onItsMaps}) => serviceOn(itsMaps: onItsMaps),
    );
    service.start();
    gateway.start();
    addTearDown(() async {
      await service.close();
      await gateway.stop();
    });
    await until(() => gateway.connected, what: 'hc connected');
    return moves;
  }

  /// The chat runs on [agent] from now on, as a move to it makes it.
  void movesTo(AgentKind agent) => _chat = _chat.copyWith(agentKind: agent);

  /// Its chat's map as a server started now reads it, on the maps its own
  /// keeps, so what they hold uncut from its files; or, with no map kept,
  /// cut from its files' first lines.
  Future<ChatMap> mapStartedNow({required bool onItsMaps}) async {
    final started = _another(onItsMaps: onItsMaps);
    try {
      return await started.map(chat.id!);
    } finally {
      await started.close();
    }
  }

  /// Its chat's map as a server started now reads it on the maps its own
  /// keeps, with how that read went (S342).
  Future<({ChatMap map, MapRead read})> readStartedNow() async {
    final started = _another(onItsMaps: true);
    try {
      final (:map, :read, took: _) = await started.mapRead(chat.id!);
      return (map: map, read: read);
    } finally {
      await started.close();
    }
  }

  /// A server started now on the maps its own keeps, stopped after the test
  /// or group that started it.
  TranscriptService startedNow() {
    final started = _another(onItsMaps: true);
    addTearDown(started.close);
    return started;
  }

  /// The path of [session]'s file.
  String pathOf(String session) => '$folder/$session.jsonl';

  /// Writes [lines] at the end of [session]'s file, as its agent writes
  /// them (mechanics only).
  Future<void> writes(String session, List<String> lines) async {
    await File(
      pathOf(session),
    ).writeAsString(
      lines.map((line) => '$line\n').join(),
      mode: FileMode.append,
    );
  }

  /// Its terminal, launched for [agent], labels [session] as its hook does,
  /// at [at] as [source], every session labelled before still labelled, and
  /// the chat's rows hold it at that time.
  Future<void> labels(
    AgentKind agent,
    String session, {
    required String source,
    required DateTime at,
  }) async {
    _labelled[session] = {
      'path': pathOf(session),
      'source': source,
      'at': at.millisecondsSinceEpoch,
    };
    final labels = {
      ..._labelsOf(_chat, agent, _labelled),
      'ruddr.session': session,
      'ruddr.transcript': pathOf(session),
      'ruddr.source': source,
    };
    core.push(event(++core.seq, 'labels', _address, {'labels': labels}));
    await until(
      () async => (await service.transcriptsOf(_chat.id!)).any(
        (row) => row.sessionId == session && row.at.isAtSameMomentAs(at),
      ),
      what: 'chat ${_chat.id}\'s row of $session at $at',
    );
  }

  /// The labels of [chat]'s terminal, launched for [agent], once its hook
  /// labelled [sessions].
  static Map<String, String> _labelsOf(
    Chat chat,
    AgentKind agent,
    Map<String, Map<String, Object?>> sessions,
  ) => {
    'app': 'ruddr',
    'ruddr.agent': agent.name,
    'ruddr.chat': '${chat.id}',
    for (final MapEntry(key: session, value: told) in sessions.entries)
      'ruddr.s.$session': jsonEncode(told),
  };
}
