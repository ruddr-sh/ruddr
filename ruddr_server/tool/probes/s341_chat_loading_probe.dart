// S341's probe: how long a chat's history takes to load, through the
// server's own code, its transcripts read in place (docs/probes/
// s341-chat-loading.md, runs B and D). It prints times and counts only,
// never a line of a transcript (AGENTS.md, Sensitive content), and writes
// none: the rows' reads and the links, which hold their text, are kept in
// memory across its restarts, never in the test database or a file; the
// maps it keeps on disk hold ids, offsets, paths, times and counts
// (chat_map.dart, KeptMap.toJson). Run it through s341_run.sh beside it,
// which keeps only those lines and deletes the guard's log and the test
// database as it ends:
//
//   S341_CHATS='claude:/path/a.jsonl,codex:/path/b.jsonl' \
//     ruddr_server/tool/probes/s341_run.sh .
//
// Each chat is a transcript, oldest activity first; `S341_MEMBERS` names by
// their places in that list, from 0, those that are a coordinator's members,
// whose turns keep no fill; `S341_FOCUS` the place of the chat whose model
// the probe follows; `S341_ORDERS` the orders the devices connect in, one
// restart each, `desktop;phone,desktop` unset. Unset, it skips.
//
// The lines marked `S341: kept reads` are the rows' reads (S301): the
// runner drops them in a tree from before S301, which keeps none.
@Timeout.none
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/chats/chat_views.dart';
import 'package:ruddr_server/src/chats/row_reads.dart'; // S341: kept reads
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:test/test.dart';

import '../../test/chats/support/chat_world.dart';
import '../../test/decisions/support/decision_world.dart';
import '../../test/hc/support/waits.dart';
import '../../test/integration/test_tools/serverpod_test_tools.dart';

/// The owner's desktop view as the server kept it (views.json): sizes only.
final desktop = ChatView(
  form: 'desktop',
  height: 1080,
  textWidth: 688,
  lineHeight: 20.25,
  glyphWidth: 5.9990541880367365,
  bubbleExtra: 49.95,
  rowHeight: 30.125,
  cardHeight: 60.25,
);

/// A phone's view, upright, as the app makes one (chat_view_size.dart):
/// sizes only.
final phone = ChatView(
  form: 'phone',
  height: 915,
  textWidth: 356,
  lineHeight: 22.5,
  glyphWidth: 6.6,
  bubbleExtra: 50,
  rowHeight: 31,
  cardHeight: 62,
);

void main() {
  final given = Platform.environment['S341_CHATS'];
  final chats = [
    for (final each in (given ?? '').split(','))
      if (each.contains(':'))
        (
          kind: AgentKind.values.byName(each.substring(0, each.indexOf(':'))),
          path: each.substring(each.indexOf(':') + 1),
        ),
  ];
  final members = {
    for (final each in (Platform.environment['S341_MEMBERS'] ?? '').split(','))
      ?int.tryParse(each),
  };
  final focus =
      int.tryParse(Platform.environment['S341_FOCUS'] ?? '') ??
      chats.length - 1;
  final orders = [
    for (final order
        in (Platform.environment['S341_ORDERS'] ?? 'desktop;phone,desktop')
            .split(';'))
      if (order.isNotEmpty) order.split(','),
  ];
  final clock = Stopwatch()..start();
  // ignore: avoid_print
  void say(String line) => print('S341 ${clock.elapsedMilliseconds} $line');

  withServerpod('S341 probe', (builder, _) {
    test(
      'times a chat\'s loading cold and across a restart',
      () async {
        // What a server keeps across a restart in its database or its
        // folders, which would hold the transcripts' text, kept here in
        // memory alone.
        final reads = _KeptReads(); // S341: kept reads
        final links = ChatLinkReader();
        final data = await Directory.systemTemp.createTemp('s341.');
        addTearDown(() => data.delete(recursive: true));
        File('${data.path}/views.json').writeAsStringSync(
          jsonEncode([desktop.toJson()]),
        );

        // The first server: each chat's transcript labelled in place, one at
        // a time, its moves timed once its tail follows it.
        final first = await _Server.start(
          builder,
          data: data.path,
          links: links,
          reads: reads, // S341: kept reads
          starts: false,
        );
        final ids = <int>[];
        for (final (index, chat) in chats.indexed) {
          final size = File(chat.path).lengthSync();
          final agent = await first.chats.launch(kind: chat.kind);
          ids.add(agent.chatId);
          final labelled = clock.elapsedMilliseconds;
          await first.chats.labelSession(
            agent.id,
            sessionId: 's341-$index',
            path: chat.path,
          );
          while (!(await first.chats.transcripts.transcriptsOf(
            agent.chatId,
          )).any((row) => row.path == chat.path)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          say(
            'cold chat=$index kind=${chat.kind.name} '
            'mb=${(size / 1e6).toStringAsFixed(1)} '
            'taken=${clock.elapsedMilliseconds - labelled}ms',
          );
          var at = clock.elapsedMilliseconds;
          int took() {
            final now = clock.elapsedMilliseconds;
            final took = now - at;
            at = now;
            return took;
          }

          final turn = await first.chats.transcripts.turn(agent.chatId);
          say(
            'cold chat=$index turn=${took()}ms '
            'items=${turn.turn.items.length}',
          );
          final map = await first.chats.transcripts.map(agent.chatId);
          say(
            'cold chat=$index map=${took()}ms '
            'stretches=${map.stretches.length}',
          );
          final again = await first.chats.transcripts.turn(agent.chatId);
          say('cold chat=$index turnAgain=${took()}ms');
          final model = await first.models.model(agent.chatId);
          say(
            'cold chat=$index model=${took()}ms '
            'items=${model.turn.items.length}',
          );
          var before = again.turn.before;
          for (var n = 0; n < 3 && before != null; n++) {
            final page = await first.models.historyBefore(agent.chatId, before);
            say(
              'cold chat=$index history$n=${took()}ms '
              'items=${page.items.length}',
            );
            before = page.before;
          }
        }

        // Its records' links read once, kept as the server keeps them, here
        // in memory, so a restart reads on from there.
        for (final (index, id) in ids.indexed) {
          final at = clock.elapsedMilliseconds;
          await first.chats.transcripts.links(id);
          say('cold chat=$index links=${clock.elapsedMilliseconds - at}ms');
        }
        await first.close();

        // Its members as a coordinator's, whose turns keep no fill.
        final session = builder.build();
        for (final index in members) {
          final chat = await Chat.db.findById(session, ids[index]);
          await Chat.db.updateRow(
            session,
            chat!.copyWith(coordinatorChatId: ids[focus]),
          );
        }

        // The server started again on the same hc and data, once for each
        // order the devices connect in: when each chat's tail follows, its
        // turn is kept and each device's stream tells its model.
        var last = first;
        for (final order in orders) {
          await last.close();
          final restarted = clock.elapsedMilliseconds;
          int since() => clock.elapsedMilliseconds - restarted;
          final follows = <int, int>{};
          final server = await _Server.start(
            builder,
            data: data.path,
            links: links,
            reads: reads, // S341: kept reads
            after: last,
            // Its tail's first word, as it starts following.
            told: (chatId) => follows[chatId] ??= since(),
          );
          last = server;
          final name = order.join('+');
          say('restart $name started=${since()}ms');
          void stamp(String what, Future<void> done) => unawaited(
            done.then((_) => say('restart $name $what=${since()}ms')),
          );
          stamp('summarized', server.chats.list.summarized);
          stamp('ready', server.chats.list.ready);
          stamp('warmed', server.chats.warming.warmed);
          final turns = <int, List<int>>{};
          server.chats.transcripts.turnKept.listen(
            (kept) => (turns[kept.chatId] ??= []).add(since()),
          );
          int keptCount() => turns.values.fold(0, (sum, at) => sum + at.length);
          for (final device in order) {
            final view = device == 'phone' ? phone : desktop;
            final models = <int, int>{};
            final opened = clock.elapsedMilliseconds;
            final kept = keptCount();
            final stream = server.models.watch(view: view).listen((event) {
              if (event.kind == ChatModelEventKind.listed) {
                say(
                  'restart $name $device listed='
                  '${clock.elapsedMilliseconds - opened}ms',
                );
              }
              if (event.model case final model?
                  when !models.containsKey(model.chatId)) {
                models[model.chatId] = clock.elapsedMilliseconds - opened;
                say(
                  'restart $name $device model '
                  'chat=${ids.indexOf(model.chatId)} '
                  'at=${models[model.chatId]}ms '
                  'items=${model.turn.items.length} '
                  'stretches=${model.map.stretches.length} '
                  'kb=${jsonEncode(model.toJson()).length ~/ 1024} '
                  'mapKb=${jsonEncode(model.map.toJson()).length ~/ 1024}',
                );
              }
            });
            addTearDown(stream.cancel);
            await until(
              () => ids.every(models.containsKey),
              what: 'every model on the $device',
              within: const Duration(minutes: 30),
            );
            say(
              'restart $name $device turnsKeptMeanwhile='
              '${keptCount() - kept}',
            );
          }
          await server.chats.warming.warmed.timeout(
            const Duration(minutes: 30),
          );
          for (final (index, id) in ids.indexed) {
            say(
              'restart $name chat=$index firstTailWord=${follows[id]}ms '
              'turnsKept=${turns[id]}',
            );
          }
        }
        await last.close();
      },
      skip: chats.isEmpty ? 'S341_CHATS names no transcript' : null,
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The chats' models as `run` wires them, as test/chats/support/
/// model_world.dart has them, with the devices' views and the chats' maps
/// kept in [data] across a restart, as the server keeps them, and the
/// links and the rows' reads in [links] and [reads].
final class _Server {
  _Server._(this.world, this.threads, this.state, this.models, this.views);

  final DecisionWorld world;
  final ThreadService threads;
  final StateService state;
  final ChatModels models;
  final ChatViews views;

  ChatWorld get chats => world.chats;

  static Future<_Server> start(
    TestSessionBuilder builder, {
    required String data,
    required ChatLinkReader links,
    RowReads? reads, // S341: kept reads
    _Server? after,
    void Function(int chatId)? told,
    bool starts = true,
  }) async {
    late final ThreadService threads;
    final world = await DecisionWorld.start(
      builder,
      core: after?.chats.core,
      terminals: after?.chats.terminals,
      directory: after?.world.directory,
      maps: MapKeeper(directory: '$data/maps'),
      links: links,
      reads: reads, // S341: kept reads
      beforeRows: (chats) async {
        if (told != null) {
          chats.list.tailEvents.listen((event) => told(event.chatId));
        }
        threads = ThreadService(
          directory: '$data/threads',
          withSession: chats.withSession,
          agents: chats.agents,
          transcripts: chats.transcripts,
          team: chats.team,
          list: chats.list,
        );
        await threads.start();
      },
    );
    final state = StateService(
      directory: world.directory,
      withSession: world.chats.withSession,
      team: world.chats.team,
      agents: world.chats.agents,
      decisions: world.decisions,
      rowOf: world.chats.list.rowOf,
    );
    await state.start();
    final views = ChatViews(path: '$data/views.json');
    world.chats.transcripts.fillView = () => views.view;
    views.moved.listen((_) => world.chats.transcripts.fillsMoved());
    final models = ChatModels(
      agents: world.chats.agents,
      list: world.chats.list,
      transcripts: world.chats.transcripts,
      decisions: world.decisions,
      threads: threads,
      state: state,
      views: views,
    )..start();
    // As `run` starts them after the models (server.dart:1187-1188).
    if (starts) {
      world.chats.list.readArtifacts();
      world.chats.warming.start();
    }
    final server = _Server._(world, threads, state, models, views);
    addTearDown(server.close);
    return server;
  }

  var _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await models.close();
    await state.close();
    await threads.close();
    await world.decisions.close();
    await chats.close();
  }
}

// S341: kept reads {
/// The rows' reads (S301) kept in memory across the probe's restarts, as
/// `run` keeps them in its database: never written, since they hold each
/// chat's latest message and title.
final class _KeptReads implements RowReads {
  final _reads = <int, ChatRowRead>{};

  @override
  Future<List<ChatRowRead>> load() async => [..._reads.values];

  @override
  Future<void> keep(List<ChatRowRead> reads) async {
    for (final read in reads) {
      _reads[read.chatId] = read;
    }
  }
}

// S341: kept reads }
