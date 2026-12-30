import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../approvals/approval_lines.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../pages/page_pictures.dart';
import '../threads/thread_service.dart';
import '../transcripts/chat_links.dart' show linkKey;
import '../transcripts/chat_tail.dart';
import '../transcripts/entry.dart' show RunningCalls;
import '../transcripts/tail_view.dart';
import '../transcripts/transcript_service.dart';
import 'auto_resume.dart' show heldFromLive;
import 'chat_list.dart';
import 'chat_models.dart';
import 'history_expiry.dart';

/// One chat as the app reads it (SPEC §12.3, §12.4): its history in pages,
/// and its live stream: `resync` first, then the transcript's new items,
/// the agent's status, its approvals, what else blocks it, the turns it
/// finishes, and when Claude starts deleting the chat's history.
final class ChatStreams {
  ChatStreams({
    required this.agents,
    required this.transcripts,
    this.history,
    this.list,
    this.decisions,
    this.threads,
    this.approvalLines,
    this.pictures,
    this.artifactPictures,
    this.models,
    this.screenWait = const Duration(seconds: 2),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final void Function(String message) _log;

  final AgentService agents;
  final TranscriptService transcripts;

  /// What pictures a page's versions (S93), which pictures an artifact's
  /// too (S113); without it, or without [artifactPictures], an artifact
  /// has none.
  final PagePictures? pictures;

  /// The folder an artifact's pictures are kept in (S113), each version's
  /// in `<its address's path>/v<N>/` under it.
  final String? artifactPictures;

  /// The decisions, whose cards and lines a stream brings as each comes
  /// (§25); without it, a stream brings none.
  final DecisionService? decisions;

  /// The chat's threads (S94), whose lines and agent's messages through
  /// `ruddr thread` a stream brings as each comes; without it, none.
  final ThreadService? threads;

  /// The lines of the Allow?s that went (S31): a resync brings a chat's
  /// newest, and each approvalResolved its own; without it, none.
  final ApprovalLines? approvalLines;

  /// The chats' models (S154), whose one read of a chat's map after each
  /// change every stream of it shares; without it, each reads its own.
  final ChatModels? models;

  /// The rail's rows, whose context a stream sends (§22); without it, a
  /// stream tells none.
  final ChatList? list;

  /// When Claude deletes each chat's history (§9.1); without it, a chat
  /// says nothing of it.
  final HistoryExpiry? history;

  /// How long an event waits for the agent's screen text before it goes
  /// without it.
  final Duration screenWait;

  /// The page of [chatId]'s history ending at the cursor [before], or its
  /// newest.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, `invalid` for a cursor it didn't make. While the server starts,
  /// it waits for the chat rows.
  Future<ChatPage> page(int chatId, {String? before}) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    try {
      return await transcripts.page(chatId, before: before);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a page cursor of chat $chatId: ${error.message}',
      );
    }
  }

  /// [chatId]'s map (S119; scroll.md, Build notes): its history in
  /// stretches of about a page, the oldest first, each with what the
  /// thread draws of it and the cursor [page] reads the page that holds it
  /// with, and where each of its days starts ([TranscriptService.map]).
  /// Opening the thread at a stretch, or at a day's first item, is [page]
  /// with that stretch's cursor.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have. While the server starts, it waits for the chat rows.
  Future<ChatMap> map(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    return transcripts.map(chatId);
  }

  /// [chatId]'s artifacts and every link that went by in it, each once, the
  /// newest first, read from its agent's record (S103; live.md, The chat's
  /// Pages); none you removed from its Pages, until it goes by again.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have. While the server starts, it waits for the chat rows.
  Future<ChatLinks> links(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    return await _linksOf(chatId);
  }

  /// Chat [chatId]'s links as the rail's rows hold them (S808); read now
  /// without them.
  Future<ChatLinks> _linksOf(int chatId) =>
      list?.artifacts.linksOf(chatId) ?? transcripts.links(chatId);

  /// The artifact at [url] of chat [chatId] pictured in the app's [dark] or
  /// light theme (S113; pages.md, A page's picture): the file it was last
  /// published from, as [links] lists it, its top at 1,280 by 800 as WebP,
  /// as a page's version is pictured, its file's folder served to the
  /// browser as the artifact's own files are. Kept per artifact and
  /// version, taken the first time either theme is asked for, so it may
  /// take some seconds. Null for one the chat doesn't list, one with no
  /// file or whose file has gone, and one that can't be pictured.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have. While the server starts, it waits for the chat rows.
  Future<ByteData?> artifactPicture(
    int chatId,
    String url, {
    required bool dark,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = _chat(chatId);
    final pictures = this.pictures;
    final kept = artifactPictures;
    if (pictures == null || kept == null) return null;
    final key = linkKey(url);
    final artifact = (await _linksOf(
      chatId,
    )).artifacts.where((artifact) => artifact.url == key).firstOrNull;
    final path = artifact?.path;
    final address = _artifactPath.firstMatch(key ?? '');
    if (artifact == null || path == null || address == null) return null;
    // A path the record names from the chat's folder.
    final file = File(path.startsWith('/') ? path : '${chat.cwd}/$path');
    if (!await file.exists()) return null;
    final folder =
        '$kept/${address[1]}/${address[2]}/v${artifact.version ?? 0}';
    await Directory(folder).create(recursive: true);
    final bytes = await pictures.of(
      folder,
      file.uri.pathSegments.last,
      dark: dark,
      root: file.parent.path,
    );
    return bytes == null ? null : ByteData.sublistView(bytes);
  }

  /// An artifact's address's path, `artifact/<id>` or
  /// `code/artifact/<id>`, its id as a folder's name can hold it.
  static final _artifactPath = RegExp(
    r'^https://claude\.ai/((?:code/)?artifact)/([A-Za-z0-9_-]+)(?=$|[/?#])',
  );

  /// [chatId]'s live stream. Its `resync` holds the agent's status, its
  /// pending approvals and the messages in Claude's queue now, as its
  /// transcript records them (§9.4); items come as the
  /// agent writes them, and every id matches the pages'. Each approval
  /// comes as `approval` and goes as `approvalResolved`, with its line
  /// (S31), as the resync brings the newest of those that went; one whose
  /// card shows something else now, as a dialog whose hook's ask came late
  /// (S657), comes as `approval` again, under its id. Claude's own
  /// dialog brings its screen's text, and so does `needsAttention`, sent
  /// when the agent blocks on anything but a permission, or when an agent
  /// other than Claude blocks on one (§10). The `resync` says when Claude
  /// starts deleting the chat's history, and `historyExpiry` each time that
  /// moves, whether the chat's agent is live or not (§9.1). It holds the
  /// chat's draft too, and `draft` brings each one a write or clear stores
  /// (§6).
  ///
  /// A chat whose agent hasn't come, as a session coming in waits to stop
  /// outside, has its line in the `resync` (§8.5); its stream ends when the
  /// agent comes, for the app to watch it again with its agent. So does a
  /// stream that began with no live agent to follow, once one is live.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have.
  /// While the server starts, the stream waits for the chat rows; if the
  /// server stops first, it ends with no error, as when its connection
  /// drops, for the app to open it again, and if their read fails, it
  /// brings that failure and ends.
  Stream<ChatEvent> watch(int chatId) {
    if (!agents.isLoaded) return _onceLoaded(() => watch(chatId));
    _chat(chatId);
    final subscriptions = <StreamSubscription<Object?>>[];
    TailView? tail;
    HistoryFollow? expiry;
    var cancelled = false;
    late final StreamController<ChatEvent> controller;
    // The chat's map as this stream last told it, or as it stood when the
    // stream began (S119): each time items or lines come, or the transcript
    // switches, what changed in it since goes as a `map` event. One read at
    // a time, and one waiting at most.
    ChatMap? told;
    var mapRead = Future<void>.value();
    var mapWaits = false;
    late final void Function(FutureOr<ChatEvent> Function() event) send;
    void readMap() {
      if (mapWaits) return;
      mapWaits = true;
      mapRead = mapRead.then((_) async {
        mapWaits = false;
        if (cancelled) return;
        final ChatMap now;
        try {
          now =
              await (models?.readMap(chatId) ??
                  transcripts.mapRead(chatId).then((read) => read.map));
        } on Object catch (error) {
          _log('could not read chat $chatId\'s map: $error');
          return;
        }
        final change = switch (told) {
          final before? => mapChange(before, now),
          null => null,
        };
        told = now;
        if (change != null && !cancelled) {
          send(() => ChatEvent(kind: ChatEventKind.map, map: change));
        }
      });
    }

    // Events go out in the order they happen, an event that reads the
    // screen holding back those after it.
    var sent = Future<void>.value();
    send = (event) {
      sent = sent.then((_) async {
        final out = await event();
        if (cancelled) return;
        controller.add(out);
        // An Allow?'s line that went comes with its event (S31).
        if (out.kind == ChatEventKind.items ||
            out.kind == ChatEventKind.approvalResolved ||
            out.kind == ChatEventKind.transcriptSwitched) {
          readMap();
        }
      });
    };

    controller = StreamController<ChatEvent>(
      onListen: () async {
        try {
          // The chat's one tail, its rail's, from where that tail stands
          // (S520; TranscriptService.tailOf): never a second.
          tail = await transcripts.tailOf(chatId);
          expiry = await history?.follow(chatId);
        } on Object catch (error, stack) {
          controller.addError(error, stack);
        }
        if (cancelled) {
          await tail?.close();
          await expiry?.close();
          return;
        }
        // hc's terminal of the chat, as its tail follows it; else the one
        // its record ran last once it ended (S169).
        final agentId =
            agents.agentOf(chatId)?.id ?? agents.rowOf(chatId)?.hcAddress;
        final view = agents.agents[agentId];
        AgentStatusView? lastStatus = view?.status;
        var shown = {
          for (final approval in view?.pendingApprovals ?? <ApprovalRequest>[])
            approval.id: approval,
        };
        var attention = attentionOf(view);
        // A session coming in: waiting to stop outside, or a bring-in that
        // didn't finish (§8.5); then Claude's own queue, as its transcript
        // records it (§9.4); then what the server holds for a paused agent,
        // or one resuming (§21).
        final queued = [
          ?agents.bringLine(chatId),
          ...?tail?.queued,
          ...agents.heldOf(chatId),
        ];
        var context = switch (list?.rowOf(chatId)) {
          final row? => _contextOf(row),
          null => null,
        };
        // The date as the moves start flowing: each move after it comes
        // after the resync, which must not read a later one.
        final historyAt = expiry?.current;
        // The draft as its changes start flowing, for the same reason.
        final draft = agents.draftOf(chatId);
        send(
          () async => ChatEvent(
            kind: ChatEventKind.resync,
            status: lastStatus,
            approvals: shown.values.toList(),
            approvalLines: await _recentLinesOf(chatId),
            items: queued,
            screenText:
                attention != null ||
                    shown.values.any((a) => a.kind == ApprovalKind.dialog)
                ? await _screenOf(agentId!)
                : null,
            historyExpiresAt: historyAt,
            contextTokens: context?.tokens,
            contextWindow: context?.window,
            lastTurnEndedAt: context?.endedAt,
            cacheWarmUntil: context?.warmUntil,
            draft: draft,
          ),
        );
        // The map as the stream begins, which its `map` events tell the
        // changes of (S119).
        transcripts.mapOpens(chatId);
        readMap();
        // The chat's draft, each time a write or clear stores it (§6).
        subscriptions.add(
          agents.draftChanges.where((change) => change.chatId == chatId).listen(
            (change) {
              send(
                () => ChatEvent(kind: ChatEventKind.draft, draft: change.draft),
              );
            },
          ),
        );
        // The context as the rail's row tells it (§22), each time it moves.
        if (list case final list?) {
          subscriptions.add(
            list.changes.listen((event) {
              final row = event.row;
              if (row == null || row.chatId != chatId) return;
              final now = _contextOf(row);
              if (now == context) return;
              context = now;
              send(
                () => ChatEvent(
                  kind: ChatEventKind.context,
                  contextTokens: now.tokens,
                  contextWindow: now.window,
                  lastTurnEndedAt: now.endedAt,
                  cacheWarmUntil: now.warmUntil,
                ),
              );
            }),
          );
        }
        if (expiry case final expiry?) {
          subscriptions.add(
            expiry.moves.listen((at) {
              send(
                () => ChatEvent(
                  kind: ChatEventKind.historyExpiry,
                  historyExpiresAt: at,
                ),
              );
            }),
          );
        }
        // The lines only the live tail brings. Then those of the server's
        // records its pages hold too: its decisions' cards and lines, as
        // each comes (§25).
        List<StreamSubscription<Object?>> liveLines() => [
          agents.liveLines.where((live) => live.chatId == chatId).listen((
            live,
          ) {
            // One put back takes the place of what it was (S934).
            send(
              () => ChatEvent(
                kind: ChatEventKind.items,
                items: [live.line],
                removedIds: [?live.line.was],
                pulledIds: [?live.line.was],
              ),
            );
          }),
          if (decisions case final decisions?)
            decisions.chatLines
                .where((recorded) => recorded.chatId == chatId)
                .listen((recorded) {
                  send(
                    () => ChatEvent(
                      kind: ChatEventKind.items,
                      items: [recorded.line],
                    ),
                  );
                }),
          // Its threads' lines, and their agent's messages, marked (S94).
          if (threads case final threads?)
            threads.chatLines
                .where((recorded) => recorded.chatId == chatId)
                .listen((recorded) {
                  send(
                    () => ChatEvent(
                      kind: ChatEventKind.items,
                      items: [recorded.line],
                    ),
                  );
                }),
        ];
        // A held message goes once it went in, or was dropped (§21); a
        // line of the records once it's taken away, as Undo takes a Start
        // fresh's (S101) and an issue's card (A688), and a thread's as it's
        // taken back (S600).
        subscriptions.addAll([
          for (final gone in [
            agents.heldGone,
            agents.linesGone,
            ?decisions?.linesGone,
            ?threads?.linesGone,
          ])
            gone.where((gone) => gone.chatId == chatId).listen((gone) {
              send(
                () => ChatEvent(
                  kind: ChatEventKind.items,
                  items: [],
                  removedIds: [gone.id],
                ),
              );
            }),
        ]);
        if (agentId == null) {
          // A chat whose agent hasn't come: a session coming in that stops
          // outside first (§8.5), or a launch whose answer hc lost (§12.3).
          // Its stream ends when the agent comes, and the app watches again
          // with it.
          subscriptions
            ..addAll(liveLines())
            ..add(
              agents.watchFleet().listen((event) {
                final comes = switch (event.kind) {
                  FleetEventKind.snapshot =>
                    event.agents?.any((agent) => agent.chatId == chatId) ??
                        false,
                  FleetEventKind.added ||
                  FleetEventKind.changed => event.agent?.chatId == chatId,
                  _ => false,
                };
                if (!comes) return;
                sent = sent.then((_) {
                  if (!cancelled && !controller.isClosed) controller.close();
                });
              }),
            );
          return;
        }
        subscriptions
          ..add(
            agents.watchFleet().listen((event) {
              final (ours, agent) = switch (event.kind) {
                FleetEventKind.snapshot => (
                  true,
                  event.agents
                      ?.where((agent) => agent.id == agentId)
                      .firstOrNull,
                ),
                // An agent that moved to another chat is gone from this one.
                FleetEventKind.added || FleetEventKind.changed
                    when event.agent?.id == agentId =>
                  (true, event.agent!.chatId == chatId ? event.agent : null),
                FleetEventKind.removed when event.agentId == agentId => (
                  true,
                  null,
                ),
                _ => (false, null),
              };
              if (!ours) return;
              final status = agent?.status;
              if (status != lastStatus) {
                lastStatus = status;
                send(
                  () => ChatEvent(kind: ChatEventKind.status, status: status),
                );
              }
              final now = {
                for (final approval
                    in agent?.pendingApprovals ?? <ApprovalRequest>[])
                  approval.id: approval,
              };
              for (final id in shown.keys) {
                if (!now.containsKey(id)) {
                  ChatEvent resolved(ChatItem? line) => ChatEvent(
                    kind: ChatEventKind.approvalResolved,
                    approvalId: id,
                    items: line == null ? null : [line],
                  );
                  switch (approvalLines?.wentLine(chatId, id)) {
                    // A dialog's that went as its key went, once that key
                    // ends (S499): the events after it go meanwhile.
                    case final Future<ChatItem?> ending:
                      unawaited(
                        ending.then((line) => send(() => resolved(line))),
                      );
                    case final ChatItem line:
                      send(() => resolved(line));
                    case null:
                      send(() => resolved(null));
                  }
                }
              }
              for (final approval in now.values) {
                if (shown[approval.id] case final was?
                    when _sameCard(was, approval)) {
                  continue;
                }
                send(
                  () async => ChatEvent(
                    kind: ChatEventKind.approval,
                    approval: approval,
                    screenText: approval.kind == ApprovalKind.dialog
                        ? await _screenOf(agentId)
                        : null,
                  ),
                );
              }
              shown = now;
              final blocked = attentionOf(agent);
              if (blocked != null && blocked != attention) {
                send(
                  () async => ChatEvent(
                    kind: ChatEventKind.needsAttention,
                    screenText: await _screenOf(agentId),
                  ),
                );
              }
              attention = blocked;
            }),
          )
          ..addAll(liveLines());
        // With no transcript to follow, the stream ends once its chat's
        // agent is live, for the app to watch it again and follow it: it
        // never stays open without following its transcript.
        void endOnceLive() {
          subscriptions.add(
            agents.watchFleet().listen((event) {
              final live = switch (event.kind) {
                FleetEventKind.snapshot =>
                  event.agents?.any(
                        (agent) => agent.chatId == chatId && agent.live,
                      ) ??
                      false,
                FleetEventKind.added || FleetEventKind.changed =>
                  event.agent?.chatId == chatId && event.agent!.live,
                _ => false,
              };
              if (!live) return;
              sent = sent.then((_) {
                if (!cancelled && !controller.isClosed) controller.close();
              });
            }),
          );
        }

        final events = tail?.events;
        if (events == null) {
          // No live agent when the tail was asked for: an ended chat, or an
          // agent that came while the stream opened.
          endOnceLive();
          return;
        }
        // The calls its app holds running, whose ends it tells in their
        // place (S279), and no other's: those this stream told, and those
        // the newest page its app reads with the resync draws running, of
        // the calls its tail found running as it began.
        final toldCalls = <String>{};
        if (tail!.running.isNotEmpty) {
          try {
            toldCalls.addAll([
              for (final item in (await transcripts.page(chatId)).items)
                if (RunningCalls.runs(item)) item.id,
            ]);
          } on Object catch (error) {
            _log('could not read chat $chatId\'s newest page: $error');
          }
          if (cancelled) return;
        }
        // [items] it tells, then the calls among [ended] it told running;
        // those [removed] it holds no more.
        List<ChatItem> shownOf(
          List<ChatItem> items,
          List<ChatItem> ended,
          List<String> removed,
        ) {
          final shown = [
            for (final item in items)
              if (!heldFromLive(
                agents,
                chatId,
                item,
                unasked: tail!.unasked,
              ))
                item,
          ];
          toldCalls
            ..addAll([
              for (final item in shown)
                if (RunningCalls.runs(item)) item.id,
            ])
            ..removeAll(removed);
          return [
            ...shown,
            for (final call in ended)
              if (toldCalls.remove(call.id)) call,
          ];
        }

        subscriptions.add(
          events.listen(
            (event) {
              final out = switch (event) {
                // A run of tries' line stands for what each try draws
                // (S244): its error and Ruddr's resume stay out, as a
                // limit's agent's error does (S549). Then the calls it told
                // that stopped.
                TailItems(
                  :final items,
                  :final removedIds,
                  :final pulledIds,
                  :final ended,
                ) =>
                  switch (shownOf(items, ended, removedIds)) {
                    final shown
                        when shown.isEmpty &&
                            (items.isNotEmpty || ended.isNotEmpty) &&
                            removedIds.isEmpty &&
                            pulledIds.isEmpty =>
                      null,
                    final shown => ChatEvent(
                      kind: ChatEventKind.items,
                      items: shown,
                      removedIds: removedIds,
                      pulledIds: pulledIds,
                    ),
                  },
                TailTurnFinished(:final duration) => ChatEvent(
                  kind: ChatEventKind.turnFinished,
                  duration: duration,
                ),
                TailSwitched() => ChatEvent(
                  kind: ChatEventKind.transcriptSwitched,
                ),
                // The rail's row tells the context, the window with it; the
                // queue's moves come as items; a turn that ended short, its
                // row's interruption (S146); an interrupt, its own line; a
                // turn nothing typed, its notice's line and the row's work; its
                // agent's version, its record's (S147); its words for what it
                // does now, its row's status (S255); the server's typed note,
                // its record's proof (S296); the calls its open turn runs as
                // it starts, its row's (S279), whose ends it tells only of
                // those it told.
                TailCallsRunning() ||
                TailTurnStarted() ||
                TailWords() ||
                TailTurnBegan() ||
                TailTurnFailed() ||
                TailTurnInterrupted() ||
                TailVersion() ||
                TailTitle() ||
                TailRunsOn() ||
                TailWindow() ||
                TailWrote() ||
                TailContext() ||
                TailDequeued() ||
                TailNoteIn() ||
                TailThreadSpan() ||
                TailLoopStop() => null,
              };
              if (out != null) send(() => out);
            },
            onDone: () {
              // The tail ended, its terminal gone from the chat, before or
              // after the stream began to listen to it.
              if (!cancelled) endOnceLive();
            },
          ),
        );
      },
      onCancel: () async {
        cancelled = true;
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        await tail?.close();
        await expiry?.close();
        await sent;
      },
    );
    return controller.stream;
  }

  /// What [row] tells of its agent's context, as the stream sends it.
  static _ContextNow _contextOf(ChatListRow row) => (
    tokens: row.contextTokens,
    window: row.contextWindow,
    endedAt: row.lastTurnEndedAt,
    warmUntil: row.cacheWarmUntil,
  );

  /// The stream [open] opens once the chat rows are read. A cancel while
  /// it waits finishes at once, and opens nothing.
  Stream<ChatEvent> _onceLoaded(Stream<ChatEvent> Function() open) {
    StreamSubscription<ChatEvent>? opened;
    var cancelled = false;
    late final StreamController<ChatEvent> controller;
    controller = StreamController<ChatEvent>(
      onListen: () async {
        try {
          await agents.loaded;
        } on AgentException {
          // The server stopped before it read the rows.
          if (!cancelled) await controller.close();
          return;
        } on Object catch (error, stack) {
          // The read failed: the watch gets why, and ends.
          if (!cancelled) {
            controller.addError(error, stack);
            await controller.close();
          }
          return;
        }
        if (cancelled) return;
        try {
          opened = open().listen(
            controller.add,
            onError: controller.addError,
            onDone: controller.close,
          );
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onPause: () => opened?.pause(),
      onResume: () => opened?.resume(),
      onCancel: () {
        cancelled = true;
        return opened?.cancel();
      },
    );
    return controller.stream;
  }

  Chat _chat(int chatId) =>
      agents.chat(chatId) ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      ));

  /// Chat [chatId]'s newest lines of the Allow?s that went (S31), or null
  /// when there's no record of them, or its read fails: the next resync
  /// brings them.
  Future<List<ChatItem>?> _recentLinesOf(int chatId) async {
    try {
      return await approvalLines?.recentOf(chatId);
    } on Object {
      return null;
    }
  }

  /// What [agentId]'s screen shows now, or null when hc can't say within
  /// [screenWait].
  Future<String?> _screenOf(String agentId) async {
    try {
      return (await agents.gateway.read(agentId).timeout(screenWait)).text;
    } on Object {
      return null;
    }
  }

  /// Whether the cards of [a] and [b], one approval's, show the same.
  static bool _sameCard(ApprovalRequest a, ApprovalRequest b) =>
      a.kind == b.kind && a.tool == b.tool && a.summary == b.summary;
}

/// The block of [agent] that needs you outside an approval card, told
/// apart by its kind and since when: `blocked` on anything but a
/// permission, and a permission of an agent with no Allow? hook, as
/// Codex ([AgentCan.allowHook]), whose prompt and keys the card doesn't
/// know (§10, §17.1). A chat's stream and
/// its model (S154) bring its screen's text with it.
String? attentionOf(AgentView? agent) {
  final status = agent?.status;
  if (status == null ||
      status.state != AgentState.blocked ||
      (status.blockKind == 'permission' &&
          agentCan(agent!.kind, AgentCan.allowHook))) {
    return null;
  }
  return '${status.blockKind} ${status.since?.microsecondsSinceEpoch}';
}

/// What changed in a chat's map from [before] to [now], both whole (S119),
/// as a `map` event tells it: the stretches from the first that changed
/// on, and the days that start from there on; null when none did. The
/// newest stretch changes as it grows, and a cut gives it a cursor.
ChatMap? mapChange(ChatMap before, ChatMap now) {
  final shared = before.stretches.length < now.stretches.length
      ? before.stretches.length
      : now.stretches.length;
  var first = 0;
  while (first < shared &&
      _sameStretch(before.stretches[first], now.stretches[first])) {
    first++;
  }
  if (first == before.stretches.length && first == now.stretches.length) {
    return null;
  }
  return mapFrom(now, first);
}

/// [map] from its stretch [first] on, as a map event tells what changed.
ChatMap mapFrom(ChatMap map, int first) => ChatMap(
  first: first,
  stretches: map.stretches.sublist(first),
  days: [
    for (final day in map.days)
      if (day.stretch >= first) day,
  ],
);

bool _sameStretch(MapStretch a, MapStretch b) =>
    a.cursor == b.cursor &&
    a.from == b.from &&
    a.to == b.to &&
    a.messages == b.messages &&
    a.runs == b.runs &&
    a.lines == b.lines;

/// A chat's context as its stream sends it (§22).
typedef _ContextNow = ({
  int? tokens,
  int? window,
  DateTime? endedAt,
  DateTime? warmUntil,
});
