import 'dart:async';
import 'dart:io' show SocketException;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:ruddr_client/call_connections.dart'
    show CallConnections, CallCut;
import 'package:ruddr_client/note_words.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadChange;
import 'package:flutter_test/flutter_test.dart';

import 'wire_fixtures.dart';

/// Chat [chat]'s model as the server tells it, its turn [turn], with its
/// [map] or none, and no decision, page, draft, state or thread.
wire.ChatModel wireModelOf(
  int chat, {
  required wire.ChatTurn turn,
  wire.ChatMap? map,
}) => wire.ChatModel(
  chatId: chat,
  turn: turn,
  decisions: [],
  pages: [],
  draft: wire.ChatDraft(text: '', at: DateTime.utc(2026), version: 0),
  map: map ?? wire.ChatMap(first: 0, stretches: [], days: []),
  state: wire.ChatState(blocks: [], units: []),
  threads: [],
);

/// What [changes], the chats' models' stream's, bring of a chat's thread, in
/// order.
List<ThreadChange> threadChangesIn(List<ChatModelChange> changes) => [
  for (final change in changes)
    if (change case ChatThreadChanged(change: final brought)) brought,
];

/// A server for the backend's own tests: each stream the backend opens is
/// one the test drives, each page it reads is one the test set, and each
/// call it makes stays on record.
/// server's own [wire.AgentException], and the backend gets it as from the
/// app's client, whatever was asked ([asRefused]; A684).
class FakeApi implements ServerApi {
  /// The calls and streams it lacks, each by its endpoint and its method, as
  /// `notes.setTitle`: the server is older than the app, and answers for each
  /// what the app's client makes of an older one's answer (A642).
  final lacks = <String>{};

  void _has(String call) {
    if (lacks.contains(call)) throw ServerLacks(call);
  }

  /// [call]'s stream of [events], or the end that a server without it gives.
  Stream<T> _streamOf<T>(String call, Stream<T> events) =>
      lacks.contains(call) ? Stream.error(ServerLacks(call)) : _heard(events);

  /// [events], the server's, a refusal that ends them as the app's client
  /// gives it.
  Stream<T> _heard<T>(Stream<T> events) => events.handleError(
    (Object error, StackTrace stack) =>
        Error.throwWithStackTrace(asRefused(error), stack),
  );

  /// Each opening of the rail's rows, in order.
  final lists = <StreamController<wire.ChatListEvent>>[];

  /// Each chat's stream, in order: one for each time the models' stream
  /// told its model whole, which [watchModels] tells what's added to it
  /// as the server tells a chat's model's changes (S154).
  final chats = <int, List<StreamController<wire.ChatEvent>>>{};

  /// The page each chat's [page] reads, by where it ends.
  final pages = <(int, String?), wire.ChatPage>{};

  /// The pages [page] holds on their way until [letPageCome] lets them, by
  /// chat and where they end.
  final heldPages = <(int, String?)>{};

  /// The holds of the pages asked for while held, each made as its page is
  /// asked for, in the zone that asks, so that a widget test's own clock
  /// lets it come.
  final _holds = <(int, String?), Completer<void>>{};

  /// Lets [chatId]'s page that ends at [before], held on its way, come.
  void letPageCome(int chatId, {String? before}) {
    heldPages.remove((chatId, before));
    _holds.remove((chatId, before))?.complete();
  }

  /// The parts each chat's model names on their way as it's told whole
  /// (S511), for the test to tell as the server reads them; none for a
  /// chat not here.
  final modelFollows = <int, List<wire.ChatModelPart>>{};

  /// What the backend called, in order, with what it passed.
  final calls = <List<Object?>>[];

  /// The roles in the server's roles/ folder, which [roles] reads.
  var roleFiles = <wire.AgentRole>[];

  @override
  Stream<wire.ChatListEvent> watchList() {
    // The models' stream hears the rows too, as the server's lists them.
    final stream = StreamController<wire.ChatListEvent>.broadcast();
    stream.stream.listen(_heardRows, onError: (Object _) {});
    lists.add(stream);
    final opened = _listOpened;
    _listOpened = null;
    opened?.complete();
    if (!tellsAgents || !isThere) return _heard(stream.stream);
    return Stream.multi((listener) {
      listener.add(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.agents,
          agents: [...agentDescriptors],
        ),
      );
      final rows = stream.stream.listen(
        listener.addSync,
        onError: listener.addErrorSync,
        onDone: listener.closeSync,
      );
      // Its future is the root zone's, which a widget test never runs: handed
      // on, the stream's end would wait for it and never come.
      listener.onCancel = () => unawaited(rows.cancel());
    });
  }

  /// Whether the server tells its agents, [agentDescriptors], as the rail's
  /// rows' stream opens, ahead of them (A621); false as one from before it.
  var tellsAgents = true;

  /// The next opening of the rail's rows, as the backend opens them again
  /// after a drop.
  Future<void> get listOpened => (_listOpened ??= Completer()).future;
  Completer<void>? _listOpened;

  /// The chats' models' streams opened, in order (S154).
  final modelStreams = <StreamController<wire.ChatModelEvent>>[];

  /// The chats listed now, as the rows told them, and each one's turn as
  /// the models' stream holds it: its newest page, with what its stream
  /// brought since.
  List<int>? _listed;
  final _turns = <int, wire.ChatTurn>{};

  /// Serves the chats' models as the server does: as each opens, the
  /// chats listed and each one's model whole, those the rows told, or
  /// before any row, those it has a newest page of; then what the rows and
  /// each chat's stream tell ([chats]).
  ///
  /// While [modelsHeld] is set, one opened then answers once it completes,
  /// as a server slow to answer a reconnect does; while [modelsRefused] is,
  /// each fails as it opens, as from a PC that says its server isn't there.
  /// The views each opening of the models told, in order (A170).
  final viewsTold = <wire.ChatView?>[];

  /// Whether each opening of the models named cards, in order (S527).
  final modelsCards = <bool>[];

  /// The chat each opening of the models said the app opens on, in order (S840);
  /// null for none.
  final modelsShows = <int?>[];

  /// What each opening of the models said the app holds, in order: each
  /// chat's mark, by the chat (S643); null for one that takes no marks.
  final modelsHolds = <Map<int, String>?>[];

  @override
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  }) {
    viewsTold.add(view);
    modelsShows.add(shows);
    modelsCards.add(cards);
    modelsHolds.add(
      holds == null ? null : {for (final chat in holds) chat.chatId: chat.mark},
    );
    if (modelsRefused) return Stream.error(const ServerGone());
    final stream = StreamController<wire.ChatModelEvent>();
    modelStreams.add(stream);
    void answer() {
      if (stream.isClosed) return;
      final listed = _listed ??= [
        for (final (chat, before) in pages.keys)
          if (before == null) chat,
      ];
      // Each opening reads every turn anew, as the server does.
      _turns.clear();
      if (listed.isNotEmpty) _list(stream, listed);
    }

    if (modelsHeld case final held?) {
      unawaited(held.future.then((_) => answer()));
    } else {
      answer();
    }
    return _heard(stream.stream);
  }

  /// While set, the models' streams opened answer only once it completes.
  Completer<void>? modelsHeld;

  /// While true, each models' stream opened fails at once.
  var modelsRefused = false;

  /// The chats whose stream each models' stream opened.
  final _following = <(StreamController<wire.ChatModelEvent>, int)>{};

  /// What the rows tell, the models' stream tells as the server does: the
  /// chats listed and their models whole, then each chat that comes into
  /// the list or leaves it.
  void _heardRows(wire.ChatListEvent event) {
    final rows = [...?event.rows, ?event.row];
    switch (event.kind) {
      case wire.ChatListEventKind.snapshot:
        final listed = [
          for (final row in rows)
            if (row.archivedAt == null) row.chatId,
        ];
        _listed = listed;
        if (modelStreams.lastOrNull case final stream?) _list(stream, listed);
      case wire.ChatListEventKind.added || wire.ChatListEventKind.changed:
        final listed = _listed;
        final stream = modelStreams.lastOrNull;
        if (listed == null || stream == null) return;
        for (final row in rows) {
          final shown = row.archivedAt == null;
          if (shown && !listed.contains(row.chatId)) {
            listed.add(row.chatId);
            _tellModel(stream, row.chatId);
          } else if (!shown && listed.remove(row.chatId)) {
            stream.add(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.gone,
                chatId: row.chatId,
              ),
            );
          }
        }
      case wire.ChatListEventKind.removed:
        final gone = event.chatId ?? event.row?.chatId;
        if (gone != null && (_listed?.remove(gone) ?? false)) {
          modelStreams.lastOrNull?.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.gone,
              chatId: gone,
            ),
          );
        }
      case wire.ChatListEventKind.agents || wire.ChatListEventKind.unknown:
    }
  }

  void _list(StreamController<wire.ChatModelEvent> stream, List<int> listed) {
    stream.add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.listed,
        chatIds: [...listed],
      ),
    );
    for (final chat in listed) {
      if (!modelsInLine.contains(chat)) _tellModel(stream, chat);
    }
  }

  /// The chats listed whose models wait behind others' on the models'
  /// stream, until [letModelCome] lets each come.
  final modelsInLine = <int>{};

  /// Lets [chat]'s model, in line behind others', come on the models'
  /// stream, its turn its newest page as it stands now.
  void letModelCome(int chat) {
    modelsInLine.remove(chat);
    _tellModel(modelStreams.last, chat);
  }

  /// Tells [chat]'s model whole on [stream], its turn its newest page with
  /// what its stream brought since, and opens its stream, whose events the
  /// models' stream tells as the server does.
  void _tellModel(StreamController<wire.ChatModelEvent> stream, int chat) {
    final turn = _turns[chat] ??= switch (pages[(chat, null)]) {
      final page? => wire.ChatTurn(
        items: page.items,
        before: page.before,
        lead: page.lead,
      ),
      null => wire.ChatTurn(items: []),
    };
    stream.add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.model,
        chatId: chat,
        model: wireModelOf(
          chat,
          turn: turn,
          map: chatMapOf[chat],
        ).copyWith(follows: modelFollows[chat]),
      ),
    );
    if (!_following.add((stream, chat))) return;
    final events = StreamController<wire.ChatEvent>(sync: true);
    (chats[chat] ??= []).add(events);
    events.stream.listen(
      (event) => _heardChat(stream, chat, event),
      onError: (Object error, StackTrace trace) {
        if (!stream.isClosed) stream.addError(error, trace);
      },
    );
  }

  /// What [chat]'s stream told, as the models' stream tells it: its items,
  /// its draft, its map, its screen and its history's expiry; the rest
  /// comes with the rows.
  void _heardChat(
    StreamController<wire.ChatModelEvent> stream,
    int chat,
    wire.ChatEvent event,
  ) {
    if (stream.isClosed) return;
    switch (event.kind) {
      // Its stream starting over is its model whole again, its turn with
      // the messages queued now.
      case wire.ChatEventKind.resync:
        final turn = _turns[chat] ?? wire.ChatTurn(items: []);
        final items = [
          for (final item in turn.items)
            if (item.queued != true) item,
        ];
        // The lines of Allow?s that went meanwhile are in the turn where
        // they went, as the server keeps them; one older than the turn
        // isn't.
        for (final line in event.approvalLines ?? const <wire.ChatItem>[]) {
          if (items.isNotEmpty && line.at.isBefore(items.first.at)) continue;
          if (items.any((item) => item.id == line.id)) continue;
          final at = items.indexWhere((item) => item.at.isAfter(line.at));
          items.insert(at < 0 ? items.length : at, line);
        }
        _turns[chat] = turn.copyWith(items: [...items, ...?event.items]);
        _tellModel(stream, chat);
        if (event.screenText case final screen?) {
          stream.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.screen,
              chatId: chat,
              screenText: screen,
            ),
          );
        }
        if (event.draft case final draft?) {
          stream.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.draft,
              chatId: chat,
              draft: draft,
            ),
          );
        }
      // A went Allow?'s line comes among the turn's items, as the server's
      // model tells it.
      case wire.ChatEventKind.items || wire.ChatEventKind.approvalResolved:
        final items = event.items ?? const <wire.ChatItem>[];
        final gone = {...?event.removedIds, ...?event.pulledIds};
        final turn = _turns[chat];
        if (turn != null) {
          final kept = [
            for (final item in turn.items)
              if (!gone.contains(item.id)) item,
          ];
          for (final item in items) {
            final at = kept.indexWhere((each) => each.id == item.id);
            if (at >= 0) {
              kept[at] = item;
            } else {
              kept.add(item);
            }
          }
          _turns[chat] = turn.copyWith(items: kept);
        }
        if (items.isNotEmpty || gone.isNotEmpty) {
          stream.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.items,
              chatId: chat,
              items: items,
              removedIds: event.removedIds,
              pulledIds: event.pulledIds,
            ),
          );
        }
        if (event.screenText case final screen?) {
          stream.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.screen,
              chatId: chat,
              screenText: screen,
            ),
          );
        }
        if (event.draft case final draft?) {
          stream.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.draft,
              chatId: chat,
              draft: draft,
            ),
          );
        }
      // Its transcript switched, its turn is the new one's newest page.
      case wire.ChatEventKind.transcriptSwitched:
        final page = pages[(chat, null)] ?? wire.ChatPage(items: []);
        final turn = _turns[chat] = wire.ChatTurn(
          items: page.items,
          before: page.before,
          lead: page.lead,
        );
        stream.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.turn,
            chatId: chat,
            turn: turn,
          ),
        );
      case wire.ChatEventKind.draft:
        stream.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.draft,
            chatId: chat,
            draft: event.draft,
          ),
        );
      case wire.ChatEventKind.map:
        stream.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.map,
            chatId: chat,
            map: event.map,
          ),
        );
      case wire.ChatEventKind.historyExpiry:
        stream.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.historyExpiry,
            chatId: chat,
            historyExpiresAt: event.historyExpiresAt,
          ),
        );
      default:
    }
  }

  /// Sends [event] on the chats' models' stream opened last, and lets it
  /// arrive.
  Future<void> tellModels(wire.ChatModelEvent event) async {
    modelStreams.last.add(event);
    await pumpEventQueue();
  }

  /// Tells [model] whole on the chats' models' stream opened last, and lets
  /// it arrive.
  Future<void> tellModel(wire.ChatModel model) => tellModels(
    wire.ChatModelEvent(
      kind: wire.ChatModelEventKind.model,
      chatId: model.chatId,
      model: model,
    ),
  );

  /// Each chat's model whole, by the chat, which [model] gives.
  final wholeModels = <int, wire.ChatModel>{};

  /// While a chat is here, each read of its model answers only once its
  /// own completes.
  final modelReadsHeld = <int, Completer<void>>{};

  @override
  Future<wire.ChatModel> model(int chatId) async {
    calls.add(['model', chatId]);
    if (modelReadsHeld[chatId] case final held?) await held.future;
    return wholeModels[chatId] ??
        (throw StateError('no model of chat $chatId'));
  }

  /// The pages of each chat's history, by the chat and the cursor each
  /// ends at, which [history] gives.
  final histories = <(int, String), wire.ChatHistory>{};

  /// What each chat's fill holds, as `chat.fill` gives it (A170); none
  /// for a chat not here.
  final fills = <int, wire.ChatHistory>{};

  @override
  Future<wire.ChatHistory> fill(int chatId, String key) async {
    calls.add(['fill', chatId, key]);
    return fills[chatId] ??
        wire.ChatHistory(items: [], decisions: [], pages: [], fillKey: key);
  }

  /// One no history holds is the page that ends there, as [page] reads it,
  /// whatever [pieces] asks, as a server before S598's sends it.
  @override
  Future<wire.ChatHistory> history(
    int chatId,
    String before, {
    bool pieces = false,
  }) async {
    calls.add(['history', chatId, before, pieces]);
    if (histories[(chatId, before)] case final history?) return history;
    final page = await this.page(chatId, before: before);
    return wire.ChatHistory(
      items: page.items,
      before: page.before,
      lead: page.lead,
      decisions: [],
      pages: [],
    );
  }

  /// Each item whole, by its chat and where it is, which [item] gives.
  final wholeItems = <(int, String), wire.ChatItem>{};

  @override
  Future<wire.ChatItem> item(int chatId, String wholeAt) async {
    calls.add(['item', chatId, wholeAt]);
    return wholeItems[(chatId, wholeAt)] ??
        (throw StateError('no item at $wholeAt'));
  }

  /// Each message, by its chat and its item's id, which [message] gives.
  final messages = <(int, String), wire.ChatItem>{};

  @override
  Future<wire.ChatItem> message(int chatId, String itemId) async {
    calls.add(['message', chatId, itemId]);
    return messages[(chatId, itemId)] ??
        (throw _notThere('no message $itemId in chat $chatId'));
  }

  /// Each state block whole, by its chat and its id, which [stateBlock]
  /// gives.
  final wholeBlocks = <(int, String), wire.StateBlockView>{};

  @override
  Future<wire.StateBlockView> stateBlock(int chatId, String block) async {
    calls.add(['stateBlock', chatId, block]);
    return wholeBlocks[(chatId, block)] ??
        (throw StateError('no block $block'));
  }

  /// The units of the last week that a chat's state left out, by its chat,
  /// which [earlierUnits] gives (S924).
  final earlierUnitsOf = <int, List<wire.StateUnit>>{};

  @override
  Future<List<wire.StateUnit>> earlierUnits(int chatId) async {
    calls.add(['earlierUnits', chatId]);
    return earlierUnitsOf[chatId] ?? const [];
  }

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) async {
    calls.add(['page', chatId, before]);
    if (heldPages.contains((chatId, before))) {
      await (_holds[(chatId, before)] ??= Completer()).future;
    }
    return pages[(chatId, before)] ?? wire.ChatPage(items: []);
  }

  /// The id each send to a chat, write in a thread, thread's start, Resolve
  /// and launch carried (S301, S629), in order; null for one with none.
  final sendIds = <String?>[];

  /// What the server says became of each send, by its id (S307), which
  /// [sendFate] answers; no record of one it doesn't hold.
  final sendFates = <String, wire.SendFate>{};

  @override
  Future<wire.SendFate> sendFate(String sendId) async {
    calls.add(['sendFate', sendId]);
    return sendFates[sendId] ?? wire.SendFate(kind: wire.SendFateKind.none);
  }

  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  }) async {
    _reaches();
    sendIds.add(sendId);
    calls.add([
      'sendToChat',
      chatId,
      text,
      // Its images, when it carries any, each by its name and bytes.
      if (images.isNotEmpty) [for (final image in images) _imageNamed(image)],
      // That it leaves the chat's draft, when it does (L156).
      if (keepsDraft) 'keepsDraft',
      // That it stops its chat's loop, when it does (S531).
      if (stopsLoop) 'stopsLoop',
      ...?chipsNamed(chips),
    ]);
    return false;
  }

  /// [chips], when there are any, as a call names them: each its kind,
  /// where it starts and ends, and its value (S230).
  static List<Object?>? chipsNamed(List<wire.MessageChip>? chips) =>
      chips == null || chips.isEmpty
      ? null
      : [
          [
            for (final chip in chips)
              [chip.kind.name, chip.start, chip.end, chip.value],
          ],
        ];

  /// The [words] a note or a thread is on, when there are any, as a call
  /// names them: `words`, their text and where they start (S409).
  static List<Object?>? wordsNamed(wire.QuotedWords? words) => switch (words) {
    wire.QuotedWords(:final text, :final start) => [
      ['words', text, start],
    ],
    null => null,
  };

  /// Each watch of a chat's lists, by its chat, each opening in order
  /// (S230).
  final shortcutsStreams = <int, List<StreamController<wire.ShortcutsEvent>>>{};

  @override
  Stream<wire.ShortcutsEvent> watchShortcuts(int chatId) {
    final controller = StreamController<wire.ShortcutsEvent>();
    (shortcutsStreams[chatId] ??= []).add(controller);
    return _heard(controller.stream);
  }

  /// Each watch of a new chat's lists, by its agent, folder, role and
  /// project.
  final shortcutsForStreams =
      <
        (wire.AgentKind, String, String?, int?),
        List<StreamController<wire.ShortcutsEvent>>
      >{};

  @override
  Stream<wire.ShortcutsEvent> watchShortcutsFor(
    wire.AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) {
    final controller = StreamController<wire.ShortcutsEvent>();
    (shortcutsForStreams[(kind, folder, role, projectId)] ??= []).add(
      controller,
    );
    return _heard(controller.stream);
  }

  /// What each folder on this machine holds, by the path asked; one with
  /// none is refused as the server refuses it.
  final machineFolders = <String, List<wire.FilesEntry>>{};

  @override
  Future<List<wire.FilesEntry>> machineFolder(String path) async {
    calls.add(['machineFolder', path]);
    return machineFolders[path] ??
        (throw asRefused(
          wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message: '$path is no folder here',
          ),
        ));
  }

  /// The images of messages of yours the server keeps, by their chat and id,
  /// which [chatImage] reads.
  final chatImages = <(int, String), ByteData>{};

  /// Reads the picture, whole, by where it is: as `chatImage`, `pageImage`,
  /// `noteImage` or `draftImage` in [calls].
  @override
  Future<Picture> readPicture(
    String id,
    PictureOfYours at, {
    PictureRoom? room,
  }) async {
    final bytes = switch (at) {
      InChat(:final chat) => _read(
        ['chatImage', chat.value, id],
        chatImages[(chat.value, id)],
        'no image $id in chat ${chat.value}',
      ),
      OnPage(:final page) => _read(
        ['pageImage', page.value, id],
        pageImages[(page.value, id)],
        'no image $id on page ${page.value}',
      ),
      InNote(:final note) => _read(
        ['noteImage', note, id],
        noteImages[(note, id)],
        'no image $id in note $note',
      ),
      InBoxes() => _read(
        ['draftImage', id],
        ByteData.sublistView(Uint8List.fromList(const [1, 2, 3])),
        '',
      ),
    };
    return (bytes: Uint8List.sublistView(bytes), whole: null);
  }

  /// The pictures in words on GitHub that the server reads there, by their
  /// addresses, each asked for told in [calls] with the room it's for.
  final gitHubPictures = <String, ({Picture picture, bool lasts})>{};

  @override
  Future<({Picture picture, bool lasts})> readGitHubPicture(
    String address,
    InGitHubWords at, {
    PictureRoom? room,
  }) async {
    calls.add(['gitHubPicture', address, room]);
    return gitHubPictures[address] ??
        (throw const Refused('GitHub no longer has this picture.'));
  }

  /// Refuses what the server hasn't, as [message] names it, as the server
  /// answers every call of yours: with its words for you beside it (S839).
  static Object _notThere(String message) => asRefused(
    wire.AgentException(
      kind: wire.AgentErrorKind.notFound,
      message: message,
      says: 'It\'s no longer there.',
    ),
  );

  ByteData _read(List<Object?> call, ByteData? bytes, String none) {
    calls.add(call);
    return bytes ?? (throw _notThere(none));
  }

  /// Each page's notes' images the server serves, by the page and their
  /// ids (S567).
  final pageImages = <(int, String), ByteData>{};

  @override
  Future<void> cancel(int chatId, String messageId) async {
    calls.add(['cancel', chatId, messageId]);
    if (cancelRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What taking a message back that the server refuses throws; none while
  /// null.
  wire.AgentException? cancelRefusal;

  /// What a Send again of a message Not sent the server refuses throws, as
  /// the server's refusal (S766); none while null.
  wire.AgentException? sendAgainRefusal;

  @override
  Future<bool> sendAgain(int chatId, String messageId) async {
    calls.add(['sendAgain', chatId, messageId]);
    if (sendAgainRefusal case final refusal?) throw asRefused(refusal);
    return false;
  }

  @override
  Future<void> pause(int chatId) async {
    calls.add(['pause', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What a Pause, a Start fresh, its Undo, an Archive, a Reopen, a
  /// Delete, a rename, a pick, a pin and the idle rule the server refuses
  /// throw, as the server's refusal; none while null.
  wire.AgentException? chatMenuRefusal;

  /// What a Start fresh's agent says of its wait for its next rest
  /// ([wire.AgentView.freshAtRest]); null, as one that started at once.
  bool? freshAtRest;

  @override
  Future<wire.AgentView> startFresh(int chatId) async {
    calls.add(['startFresh', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
    return wire.AgentView(
      id: 't14',
      chatId: chatId,
      kind: wire.AgentKind.codex,
      cwd: '/home/you/code/larch',
      live: true,
      pendingApprovals: [],
      freshAtRest: freshAtRest,
    );
  }

  @override
  Future<void> undoFresh(int chatId) async {
    calls.add(['undoFresh', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> archive(int chatId) async {
    calls.add(['archive', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> reopen(int chatId) async {
    calls.add(['reopen', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> deleteChat(int chatId) async {
    calls.add(['deleteChat', chatId]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What [watchFound]'s snapshot holds: Bring in's list.
  var foundRepositories = <wire.FoundRepository>[];

  /// Each watch of Bring in's list, in order, its snapshot of
  /// [foundRepositories] sent: what a test adds to one is the server's
  /// next event on it.
  final foundStreams = <StreamController<wire.FoundEvent>>[];

  /// Whether each watch of Bring in's list tells, after its snapshot, that
  /// the read it started ended, as one that found the same; else a test
  /// tells it on [foundStreams].
  var foundReadAtOnce = true;

  @override
  Stream<wire.FoundEvent> watchFound() {
    calls.add(['watchFound']);
    final stream = StreamController<wire.FoundEvent>()
      ..add(
        wire.FoundEvent(
          kind: wire.FoundEventKind.snapshot,
          repositories: foundRepositories,
        ),
      );
    if (foundReadAtOnce) {
      stream.add(wire.FoundEvent(kind: wire.FoundEventKind.read));
    }
    foundStreams.add(stream);
    return _heard(stream.stream);
  }

  /// What [bringInFound] answers.
  var broughtIn = wire.BringInStart(
    outcome: wire.BringInOutcome.broughtIn,
    chatId: 21,
    coming: wire.ComingIn.stopping,
  );

  /// What the server refuses [bringInFound] with, while it does.
  wire.AgentException? bringInRefusal;

  @override
  Future<wire.BringInStart> bringInFound(wire.LaunchRequest request) async {
    calls.add(['bringInFound', request]);
    if (bringInRefusal case final refusal?) throw asRefused(refusal);
    return broughtIn;
  }

  @override
  Future<wire.AgentView> resume(int chatId) async {
    calls.add(['resume', chatId]);
    return wire.AgentView(
      id: 't14',
      chatId: chatId,
      kind: wire.AgentKind.codex,
      cwd: '/home/you/code/larch',
      live: true,
      pendingApprovals: [],
    );
  }

  /// Why Pause all is refused, as the server words it while an agent is
  /// blocked; null while it pauses.
  String? pauseAllBlocked;

  /// Why the server refuses a Pause all for another reason, while it does.
  wire.AgentException? pauseAllRefusal;

  /// The chats Resume all brings back.
  var resumedAll = <int>[];

  @override
  Future<void> pauseAll({required bool now, required bool compactFirst}) async {
    calls.add(['pauseAll', now, compactFirst]);
    if (pauseAllRefusal case final refusal?) throw asRefused(refusal);
    if (pauseAllBlocked case final words?) {
      throw asRefused(
        wire.AgentException(kind: wire.AgentErrorKind.blocked, message: words),
      );
    }
  }

  @override
  Future<List<int>> resumeAll() async {
    calls.add(['resumeAll']);
    return resumedAll;
  }

  /// Each opening of Pause all's stream, in order.
  final pauseAllWatches = <StreamController<wire.PauseAllTold?>>[];

  @override
  Stream<wire.PauseAllTold?> watchPauseAll() {
    final stream = StreamController<wire.PauseAllTold?>();
    pauseAllWatches.add(stream);
    return _heard(stream.stream);
  }

  /// Sends [told] on Pause all's stream opened last, and lets it arrive:
  /// null as the client gives a server from before S699.
  Future<void> tellPauseAll(wire.PauseAllTold? told) async {
    pauseAllWatches.last.add(told);
    await pumpEventQueue();
  }

  /// What `agents.setResumesAfterRestart()` throws, while it's set.
  Object? resumesAfterRestartFailure;

  @override
  Future<void> setResumesAfterRestart(bool on) async {
    calls.add(['setResumesAfterRestart', on]);
    if (resumesAfterRestartFailure case final failure?) {
      throw asRefused(failure);
    }
  }

  @override
  Future<void> resumeInterrupted(int chatId) async =>
      calls.add(['resumeInterrupted', chatId]);

  @override
  Future<List<int>> resumeAllInterrupted() async {
    calls.add(['resumeAllInterrupted']);
    return const [];
  }

  @override
  Future<List<int>> updateAll() async {
    calls.add(['updateAll']);
    return const [];
  }

  @override
  Future<void> interrupt(String agentId) async =>
      calls.add(['interrupt', agentId]);

  /// What [pullQueue] pulls back from each chat's queue; nothing comes back
  /// from any other.
  final pulls = <int, wire.PulledMessages>{};

  /// What [pullQueue] and [pullQueueOf] answer when set, as the server
  /// refusing them.
  Object? pullRefusal;

  @override
  Future<wire.PulledMessages?> pullQueue(int chatId) async {
    calls.add(['pullQueue', chatId]);
    if (pullRefusal case final refusal?) throw asRefused(refusal);
    return pulls[chatId];
  }

  /// What [pullQueueOf] pulls back from each box's queue, by its chat and its
  /// thread, null for the chat's composer; nothing comes back from any other.
  final boxPulls = <(int, int?), List<wire.PulledMessage>>{};

  @override
  Future<List<wire.PulledMessage>> pullQueueOf(
    int chatId, {
    int? threadId,
  }) async {
    calls.add(['pullQueueOf', chatId, threadId]);
    if (pullRefusal case final refusal?) throw asRefused(refusal);
    return boxPulls[(chatId, threadId)] ?? const [];
  }

  /// What an Allow?'s answer the server refuses throws, as the server's
  /// refusal; none while null.
  wire.AgentException? answerRefusal;

  /// What each Allow?, by its id, came to before its answer from here, as you
  /// answered it on the PC meanwhile; any other takes the answer it's given.
  final approvalsWent = <String, wire.ApprovalAnswer>{};

  /// What its word on an answer to an Allow? waits for, as for the agent's hook
  /// to take it; nothing while null.
  Completer<void>? holdsAnswers;

  /// The answers to an Allow? that its agent got, in order, each by its id.
  final allows = <(String, bool)>[];

  /// Whether its word on the next answer to an Allow? is lost on its way, once
  /// the agent got it, as the connection breaks.
  var losesNextAllow = false;

  /// No call gets to a server that [isThere] no more, as on a phone with no
  /// signal.
  void _reaches() {
    if (!isThere) throw const SocketException('Network is unreachable');
  }

  @override
  Future<wire.ApprovalAnswer> answer(
    String approvalId, {
    required bool allow,
  }) async {
    _reaches();
    calls.add(['answer', approvalId, allow]);
    if (answerRefusal case final refusal?) throw asRefused(refusal);
    if (holdsAnswers case final held?) await held.future;
    if (approvalsWent[approvalId] case final went?) return went;
    allows.add((approvalId, allow));
    if (losesNextAllow) {
      losesNextAllow = false;
      approvalsWent[approvalId] = wire.ApprovalAnswer(
        outcome: wire.ApprovalOutcome.alreadyAnswered,
        allow: allow,
      );
      throw const CallCut();
    }
    return wire.ApprovalAnswer(
      outcome: wire.ApprovalOutcome.done,
      allow: allow,
    );
  }

  /// Each watch of a chat's terminal, in order ([terminal]): what the test
  /// sends on it as the server, and what its view told it, each in order:
  /// its size, how much of its output was drawn, and what was typed. One
  /// the server refused isn't among them.
  final terminalWatches =
      <
        ({
          StreamController<wire.TerminalEvent> events,
          List<wire.TerminalView> told,
        })
      >[];

  /// What fails each watch of a terminal in place of its events, as the
  /// server's refusal; none while null.
  Object? terminalRefusal;

  @override
  Stream<wire.TerminalEvent> terminal(
    int chatId,
    Stream<wire.TerminalView> view,
  ) {
    calls.add(['terminal', chatId]);
    if (terminalRefusal case final refusal?) {
      return Stream.error(asRefused(refusal));
    }
    final events = StreamController<wire.TerminalEvent>();
    final told = <wire.TerminalView>[];
    view.listen(told.add);
    terminalWatches.add((events: events, told: told));
    return _heard(events.stream);
  }

  /// Each watch of a chat's terminals of yours, by its chat, in order: what
  /// the test sends on it (S378).
  final terminalsWatches = <int, List<StreamController<wire.TerminalsEvent>>>{};

  @override
  Stream<wire.TerminalsEvent> watchTerminals(int chatId) {
    calls.add(['watchTerminals', chatId]);
    final events = StreamController<wire.TerminalsEvent>();
    terminalsWatches.putIfAbsent(chatId, () => []).add(events);
    return _heard(events.stream);
  }

  /// Each watch of a project's terminals of yours, by its project, in
  /// order: what the test sends on it (S378).
  final projectTerminalsWatches =
      <int, List<StreamController<wire.TerminalsEvent>>>{};

  @override
  Stream<wire.TerminalsEvent> watchProjectTerminals(int projectId) {
    calls.add(['watchProjectTerminals', projectId]);
    final events = StreamController<wire.TerminalsEvent>();
    projectTerminalsWatches.putIfAbsent(projectId, () => []).add(events);
    return _heard(events.stream);
  }

  /// What `terminals.open` answers, as the server started it; it fails
  /// with [terminalRefusal] instead while one is set.
  wire.ChatTerminal? opened;

  @override
  Future<wire.ChatTerminal> openTerminal(int chatId) async {
    calls.add(['openTerminal', chatId]);
    if (terminalRefusal case final refusal?) throw asRefused(refusal);
    return opened!;
  }

  /// Each view of a terminal of yours, by its address, as [terminalWatches]
  /// holds an agent's.
  final yourTerminalWatches =
      <
        String,
        ({
          StreamController<wire.TerminalEvent> events,
          List<wire.TerminalView> told,
        })
      >{};

  @override
  Stream<wire.TerminalEvent> yourTerminal(
    String address,
    Stream<wire.TerminalView> view,
  ) {
    calls.add(['yourTerminal', address]);
    final events = StreamController<wire.TerminalEvent>();
    final told = <wire.TerminalView>[];
    view.listen(told.add);
    yourTerminalWatches[address] = (events: events, told: told);
    return _heard(events.stream);
  }

  /// A tab's × as the server takes it; it fails with [terminalRefusal]
  /// instead while one is set.
  @override
  Future<void> endTerminal(String address) async {
    calls.add(['endTerminal', address]);
    if (terminalRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Each launch's request, whole, in order: its model and effort among the
  /// rest (S85).
  final launchRequests = <wire.LaunchRequest>[];

  /// What [launch] answers when set, as the server refusing it; else the
  /// agent it starts.
  Object? launchRefusal;

  @override
  Future<wire.AgentView> launch(
    wire.LaunchRequest request, {
    String? sendId,
  }) async {
    sendIds.add(sendId);
    launchRequests.add(request);
    if (launchRefusal case final refusal?) throw asRefused(refusal);
    calls.add([
      'launch',
      request.kind,
      request.cwd,
      request.task,
      request.avatarSeed,
      request.role,
      // Its first message's images, when it carries any, each by its name
      // and bytes.
      if (request.images case final images? when images.isNotEmpty)
        [for (final image in images) _imageNamed(image)],
    ]);
    return wire.AgentView(
      id: 't9',
      chatId: 9,
      kind: request.kind,
      cwd: request.cwd,
      live: true,
      pendingApprovals: [],
    );
  }

  @override
  Future<List<wire.AgentRole>> roles({int? projectId}) async {
    calls.add(['roles', projectId]);
    return [...roleFiles];
  }

  /// The watches of the roles' files, in the order they opened, for the
  /// test to tell (A569).
  final roleWatches = <StreamController<wire.RolesEvent?>>[];

  @override
  Stream<wire.RolesEvent?> watchRoles({int? projectId}) {
    calls.add(['watchRoles', projectId]);
    final watch = StreamController<wire.RolesEvent?>();
    roleWatches.add(watch);
    return _heard(watch.stream);
  }

  /// What [saveRole] and [saveTeam] fail with, while it's set.
  Object? saveFailure;

  /// What [role], [saveRole] and [moveRole] answer.
  wire.RoleTemplate? roleTemplate;

  @override
  Future<wire.RoleTemplate> role(
    String name,
    wire.TemplatePlace place, {
    int? projectId,
  }) async {
    calls.add(['role', name, place, projectId]);
    return roleTemplate!;
  }

  @override
  Future<wire.RoleTemplate> saveRole(
    wire.RoleTemplate template, {
    int? projectId,
  }) async {
    calls.add(['saveRole', template, projectId]);
    if (saveFailure case final failure?) throw asRefused(failure);
    return roleTemplate ?? template;
  }

  @override
  Future<wire.RoleTemplate> moveRole(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  ) async {
    calls.add(['moveRole', name, from, to, projectId]);
    return roleTemplate!;
  }

  /// The team templates [teams] reads.
  var teamTemplates = <wire.TeamTemplate>[];

  @override
  Future<List<wire.TeamTemplate>> teams({int? projectId}) async {
    calls.add(['teams', projectId]);
    return [...teamTemplates];
  }

  @override
  Future<wire.TeamTemplate> saveTeam(
    wire.TeamTemplate template, {
    int? projectId,
  }) async {
    calls.add(['saveTeam', template, projectId]);
    if (saveFailure case final failure?) throw asRefused(failure);
    return template;
  }

  @override
  Future<wire.TeamTemplate> moveTeam(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  ) async {
    calls.add(['moveTeam', name, from, to, projectId]);
    return teamTemplates.firstWhere((team) => team.name == name);
  }

  @override
  Future<wire.TeamTemplate> saveTeamFrom(
    int coordinatorChatId,
    String name,
    wire.TemplatePlace place,
  ) async {
    calls.add(['saveTeamFrom', coordinatorChatId, name, place]);
    return teamTemplates.firstWhere((team) => team.name == name);
  }

  /// Why the server refuses a team's start; null as it takes it.
  wire.AgentException? teamRefusal;

  @override
  Future<wire.AgentView> startTeam(
    String cwd,
    wire.TeamTemplate template, {
    String? name,
  }) async {
    calls.add(['startTeam', cwd, template, name]);
    if (teamRefusal case final refusal?) throw asRefused(refusal);
    return wire.AgentView(
      id: 't12',
      chatId: 12,
      kind: wire.AgentKind.claude,
      cwd: cwd,
      live: true,
      pendingApprovals: [],
    );
  }

  /// What `agents.models()` gives (S85).
  var agentModels = <wire.AgentModels>[];

  /// What `agents.descriptors()` gives (S180): Claude and Codex as the
  /// fake's server describes them ([FakeAgents]), unless a test says
  /// others; and how many times the app read them, which its calls leave
  /// out, as the app reads them by itself as it starts.
  var agentDescriptors = [
    for (final agent in FakeAgents.all.all) wireDescriptorOf(agent),
  ];
  var descriptorReads = 0;

  /// What `agents.descriptors()` waits for, while it's set, as a server
  /// slow to answer.
  Future<void>? descriptorsHeld;

  @override
  Future<List<wire.AgentDescriptor>> descriptors() async {
    descriptorReads++;
    if (descriptorsHeld case final held?) await held;
    return [...agentDescriptors];
  }

  @override
  Future<List<wire.AgentModels>> models() async {
    calls.add(['models']);
    return [...agentModels];
  }

  @override
  Future<void> pick(int chatId, String model, String effort) async {
    calls.add(['pick', chatId, model, effort]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> pickSubscription(int chatId, int? subscriptionId) async =>
      calls.add(['pickSubscription', chatId, subscriptionId]);

  /// What `agents.pickAgent` refuses with, while it's set (S656), as a
  /// server that can't move the chat.
  wire.AgentException? agentPickRefusal;

  @override
  Future<void> pickAgent(int chatId, wire.NextAgent next) async {
    calls.add(['pickAgent', chatId, next]);
    if (agentPickRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> pinSubscription(int chatId, bool pinned) async {
    calls.add(['pinSubscription', chatId, pinned]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> rename(int chatId, String? name) async {
    calls.add(['rename', chatId, name]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What the server says to a role given, when it refuses it.
  Object? roleRefusal;

  @override
  Future<void> setRole(int chatId, String? role) async {
    calls.add(['setRole', chatId, role]);
    if (roleRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> compact(int chatId) async => calls.add(['compact', chatId]);

  @override
  Future<void> setAutoCompact(int chatId, bool on) async {
    calls.add(['setAutoCompact', chatId, on]);
    if (chatMenuRefusal case final refusal?) throw asRefused(refusal);
  }

  /// The number of each chat's last draft, by chat, which [setDraft]
  /// numbers the next one after.
  final draftVersions = <int, int>{};

  /// How long ago each draft written was typed, over which, and which write of
  /// which device's it is, in order; a note's title and words among them.
  final draftsTyped = <(Duration?, int?, String?)>[];

  void _typed(Duration? ago, int? over, wire.DraftWrite? write) =>
      draftsTyped.add((
        ago,
        over,
        write == null ? null : '${write.device} ${write.count}',
      ));

  @override
  Future<wire.ChatDraft> setDraft(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) async {
    calls.add(['setDraft', chatId, text]);
    _typed(typedAgo, typedOver, write);
    final version = draftVersions[chatId] = (draftVersions[chatId] ?? 0) + 1;
    return wire.ChatDraft(
      text: text,
      at: DateTime.utc(2026, 11, 9, 14, 2),
      version: version,
      images: images,
      chips: chips,
      extra: extra,
      write: write,
    );
  }

  /// What the server tells of your boxes, in order.
  final draftsTold = StreamController<wire.DraftsEvent>.broadcast(sync: true);

  @override
  Stream<wire.DraftsEvent> watchDrafts() =>
      _streamOf('drafts.watch', draftsTold.stream);

  /// Each box's draft written, in order.
  final boxDrafts = <wire.PlaceDraft>[];

  @override
  Future<wire.ChatDraft> setBoxDraft(
    wire.DraftPlace place,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? title,
    wire.NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) async {
    _typed(typedAgo, typedOver, write);
    final stored = wire.ChatDraft(
      text: text,
      at: DateTime.utc(2026, 11, 9, 14, 2),
      version: boxDrafts.length + 1,
      images: images,
      chips: chips,
      title: title,
      newChat: newChat,
      extra: extra,
    );
    boxDrafts.add(wire.PlaceDraft(place: place, draft: stored));
    return stored;
  }

  /// Each picture put up, in order, its id `picture-1` and on.
  final putUps = <wire.ChatImage>[];

  @override
  Future<String> putUpPicture(
    String name,
    Uint8List bytes, {
    required String key,
    void Function(int there)? onSent,
  }) async {
    putUps.add(wire.ChatImage(name: name, bytes: ByteData.sublistView(bytes)));
    return 'picture-${putUps.length}';
  }

  /// [image] with its bytes: those put up, for one that goes by its id.
  wire.ChatImage _withBytes(wire.ChatImage image) =>
      switch (image.id?.split('picture-')) {
        ['', final number] => putUps[int.parse(number) - 1],
        _ => image,
      };

  /// [image] as [calls] has it: its name and bytes.
  List<Object?> _imageNamed(wire.ChatImage image) => [
    image.name,
    Uint8List.sublistView(_withBytes(image).bytes),
  ];

  /// What each staging call answers with, the draft and its staged
  /// messages, as the server stores it; an empty draft, none staged, when
  /// unset.
  wire.ChatDraft? stagedAnswer;

  wire.ChatDraft _staged(int chatId) =>
      stagedAnswer ??
      wire.ChatDraft(
        text: '',
        at: DateTime.utc(2026, 11, 9, 14, 2),
        version: draftVersions[chatId] = (draftVersions[chatId] ?? 0) + 1,
        staged: const [],
      );

  @override
  Future<wire.ChatDraft> stage(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    String? sendId,
  }) async {
    calls.add(['stage', chatId, text, ?_sendIdNamed(sendId)]);
    return _staged(chatId);
  }

  @override
  Future<wire.ChatDraft> bringBack(int chatId, int stagedId) async {
    calls.add(['bringBack', chatId, stagedId]);
    return _staged(chatId);
  }

  @override
  Future<wire.ChatDraft> discardStaged(int chatId, int stagedId) async {
    calls.add(['discardStaged', chatId, stagedId]);
    return _staged(chatId);
  }

  /// Each chat's map, by chat, which its model holds; an empty one where
  /// none is set.
  final chatMapOf = <int, wire.ChatMap>{};

  /// Each search of a chat's words, by its chat, in order: what the test
  /// sends on it (S758).
  final chatFinds = <int, List<StreamController<wire.ChatFound>>>{};

  @override
  Stream<wire.ChatFound> findInChat(int chatId, String words) {
    calls.add(['findInChat', chatId, words]);
    final finds = StreamController<wire.ChatFound>();
    chatFinds.putIfAbsent(chatId, () => []).add(finds);
    return _streamOf('chat.find', finds.stream);
  }

  /// What each of chat's subagents, its opened runs and its commands' views are
  /// told, in the order they were asked for, by the chat and, but for the first,
  /// the run's id: the test tells it, or fails it, on its stream (S976).
  final subagentsWatched = <int, List<StreamController<wire.SubagentsNow>>>{};
  final subagentWatched =
      <(int, String), List<StreamController<wire.SubagentEvent>>>{};
  final commandWatched =
      <(int, String), List<StreamController<wire.CommandPrinted>>>{};

  /// The pages of its subagents' runs, by the run's id and where each ends, and
  /// each search asked for in one.
  final subagentPages = <(String, String?), wire.ChatPage>{};
  final subagentFinds = <String, List<StreamController<wire.ChatFound>>>{};

  @override
  Stream<wire.SubagentsNow> watchSubagents(int chatId) {
    final told = StreamController<wire.SubagentsNow>();
    (subagentsWatched[chatId] ??= []).add(told);
    return _streamOf('chat.watchSubagents', told.stream);
  }

  /// Each watch of what a chat is on, by the chat, in order (S1027).
  final onWatched = <int, List<StreamController<wire.ChatOn>>>{};

  @override
  Stream<wire.ChatOn> watchOn(int chatId) {
    final told = StreamController<wire.ChatOn>();
    (onWatched[chatId] ??= []).add(told);
    return _streamOf('chat.watchOn', told.stream);
  }

  @override
  Future<void> unlink(int chatId, String repository, int number) async =>
      calls.add(['unlink', chatId, repository, number]);

  @override
  Stream<wire.SubagentEvent> watchSubagent(int chatId, String id) {
    final told = StreamController<wire.SubagentEvent>();
    (subagentWatched[(chatId, id)] ??= []).add(told);
    return _streamOf('chat.watchSubagent', told.stream);
  }

  @override
  Future<wire.ChatPage> subagentPage(
    int chatId,
    String id, {
    String? before,
  }) async {
    calls.add(['subagentPage', chatId, id, before]);
    return subagentPages[(id, before)]!;
  }

  @override
  Stream<wire.ChatFound> findSubagent(int chatId, String id, String words) {
    calls.add(['findSubagent', chatId, id, words]);
    final finds = StreamController<wire.ChatFound>();
    (subagentFinds[id] ??= []).add(finds);
    return _streamOf('chat.findSubagent', finds.stream);
  }

  @override
  Stream<wire.CommandPrinted> watchCommand(int chatId, String id) {
    final told = StreamController<wire.CommandPrinted>();
    (commandWatched[(chatId, id)] ??= []).add(told);
    return _streamOf('chat.watchCommand', told.stream);
  }

  /// Each search of every chat's messages asked for, in order: the test tells
  /// it, or fails it, on its stream (S836).
  final messagesFinds = <StreamController<wire.ChatsFound>>[];

  @override
  Stream<wire.ChatsFound> findInMessages(String words) {
    calls.add(['findInMessages', words]);
    final finds = StreamController<wire.ChatsFound>();
    messagesFinds.add(finds);
    return _heard(finds.stream);
  }

  /// Each chat's artifacts and links, by chat, which [chatLinks] gives; none
  /// where none is set.
  final chatLinksOf = <int, wire.ChatLinks>{};

  /// Why the server refuses a chat's links, while it does.
  wire.AgentException? chatLinksRefusal;

  @override
  Future<wire.ChatLinks> chatLinks(int chatId) async {
    if (chatLinksRefusal case final refusal?) throw asRefused(refusal);
    return chatLinksOf[chatId] ?? wire.ChatLinks(artifacts: [], links: []);
  }

  @override
  Future<void> removeChatLink(int chatId, String url) async =>
      calls.add(['removeLink', chatId, url]);

  /// Each artifact's pictures, by its chat's id, its address and whether
  /// dark, which [artifactPicture] reads; a picture not set is one the
  /// server can't take, or whose file has gone.
  final artifactPictures = <(int, String, bool), ByteData>{};

  @override
  Future<ByteData?> artifactPicture(int chatId, String url, bool dark) async {
    calls.add(['artifactPicture', chatId, url, dark]);
    return artifactPictures[(chatId, url, dark)];
  }

  /// Each opening of each project's artifacts' stream, by its id, in
  /// order (S171).
  final artifactsStreams = <int, List<StreamController<wire.ArtifactsEvent>>>{};

  /// Whether each opening of a project's artifacts' stream named cards,
  /// by its id, in order (S527).
  final artifactsCards = <int, List<bool>>{};

  @override
  Stream<wire.ArtifactsEvent> watchProjectArtifacts(
    int projectId, {
    bool cards = false,
  }) {
    (artifactsCards[projectId] ??= []).add(cards);
    final stream = StreamController<wire.ArtifactsEvent>();
    (artifactsStreams[projectId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  /// Each watch of a project's numbers, by its project, in order: what the
  /// test sends on it (S621), null as a server from before them says.
  final numbersStreams =
      <int, List<StreamController<wire.ProjectNumbersEvent?>>>{};

  @override
  Stream<wire.ProjectNumbersEvent?> watchProjectNumbers(int projectId) {
    final stream = StreamController<wire.ProjectNumbersEvent?>();
    (numbersStreams[projectId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  /// The projects, in the order they were made, which [projects] lists.
  var projectViews = <wire.ProjectView>[];

  /// How many times the projects were listed: a listing is no call of [calls],
  /// as the rail's rows ask for it on their own.
  var projectListings = 0;

  /// What a listing of the projects waits for before it answers, when set.
  Completer<void>? holdProjects;

  /// What a listing of the projects answers when set, as a server that
  /// can't list them.
  Object? projectsRefusal;

  /// Each project's notes, by its id, which [notes] reads.
  final noteViews = <int, List<wire.NoteView>>{};

  /// What [saveNote] answers when set, as the server refusing it.
  Object? noteRefusal;

  /// The next time the projects are asked for.
  Future<void> get projectsAsked => (_projectsAsked ??= Completer()).future;
  Completer<void>? _projectsAsked;

  @override
  Future<List<wire.ProjectView>> projects() async {
    projectListings++;
    final asked = _projectsAsked;
    _projectsAsked = null;
    asked?.complete();
    await holdProjects?.future;
    if (projectsRefusal case final refusal?) throw asRefused(refusal);
    return [...projectViews];
  }

  /// Each opening of the projects' stream, in order.
  final projectWatches = <StreamController<wire.ProjectEvent>>[];

  @override
  Stream<wire.ProjectEvent> watchProjects() {
    final stream = StreamController<wire.ProjectEvent>();
    projectWatches.add(stream);
    return _heard(stream.stream);
  }

  /// Sends [event] on the projects' stream opened last, and lets it arrive.
  Future<void> tellProjects(wire.ProjectEvent event) async {
    projectWatches.last.add(event);
    await pumpEventQueue();
  }

  /// What New project and a colour's pick answer, as the server keeps the
  /// project, by its folder or its id; a refusal when set.
  final madeViews = <String, wire.ProjectView>{};
  final colouredViews = <int, wire.ProjectView>{};
  Object? makeRefusal;

  @override
  Future<wire.ProjectView> makeProject(
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  }) async {
    calls.add([
      'makeProject',
      folder,
      name,
      color,
      if (makeFolder != null) 'makeFolder: $makeFolder',
    ]);
    if (makeRefusal case final refusal?) throw asRefused(refusal);
    return madeViews[folder]!;
  }

  /// What a colour's pick waits for before it is answered, as from a slow
  /// server; none when null.
  Completer<void>? holdColour;

  @override
  Future<wire.ProjectView> setProjectColor(int projectId, String color) async {
    calls.add(['setProjectColor', projectId, color]);
    await holdColour?.future;
    return colouredViews[projectId]!;
  }

  /// How many open PRs each project's two repositories have (S673), by its
  /// id; none for one not named.
  final openPullsOf = <int, List<wire.RepositoryPulls>>{};

  @override
  Future<List<wire.RepositoryPulls>> openPulls(int projectId) async {
    calls.add(['openPulls', projectId]);
    return openPullsOf[projectId] ?? const [];
  }

  /// What each pick of a project's repository answers (S673), by its id; a
  /// refusal when set.
  final pickedViews = <int, wire.ProjectView>{};
  Object? pickRefusal;

  @override
  Future<wire.ProjectView> pickGitHub(int projectId, String repository) async {
    calls.add(['pickGitHub', projectId, repository]);
    if (pickRefusal case final refusal?) throw asRefused(refusal);
    return pickedViews[projectId]!;
  }

  /// What each rename answers, as the server keeps the project once it
  /// moved, by its id; a refusal when set; and what it waits for before it
  /// is answered, as a rename that runs, none when null.
  final renamedViews = <int, wire.ProjectView>{};
  Object? renameRefusal;
  Completer<void>? holdRename;

  @override
  Future<wire.ProjectView> renameProject(int projectId, String name) async {
    calls.add(['renameProject', projectId, name]);
    await holdRename?.future;
    if (renameRefusal case final refusal?) throw asRefused(refusal);
    return renamedViews[projectId]!;
  }

  /// What a project's archive, reopen, delete and pointing at a folder (S837)
  /// are refused with; none when null.
  Object? projectActRefusal;

  @override
  Future<void> archiveProject(int projectId) async {
    calls.add(['archiveProject', projectId]);
    if (projectActRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> reopenProject(int projectId) async {
    calls.add(['reopenProject', projectId]);
    if (projectActRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What goes with each project deleted, by its id.
  final deletions = <int, wire.ProjectDeletion>{};

  @override
  Future<wire.ProjectDeletion> projectDeletion(int projectId) async {
    calls.add(['projectDeletion', projectId]);
    return deletions[projectId]!;
  }

  @override
  Future<void> deleteProject(int projectId) async {
    calls.add(['deleteProject', projectId]);
    if (projectActRefusal case final refusal?) throw asRefused(refusal);
  }

  /// How each folder fits a project whose own is gone, by its path.
  final folderFit = <String, wire.ProjectFit>{};

  @override
  Future<wire.ProjectFit> folderFits(int projectId, String folder) async {
    calls.add(['folderFits', projectId, folder]);
    return folderFit[folder]!;
  }

  /// What a pointing at a folder answers, by the folder.
  final pointedViews = <String, wire.ProjectView>{};

  @override
  Future<wire.ProjectView> pointProjectAt(
    int projectId,
    String folder, {
    String? yes,
  }) async {
    calls.add(['pointProjectAt', projectId, folder, yes]);
    if (projectActRefusal case final refusal?) throw asRefused(refusal);
    return pointedViews[folder]!;
  }

  /// The folders New project offers, which [projectFolders] answers.
  var folderViews = <wire.ProjectFolder>[];

  @override
  Future<List<wire.ProjectFolder>> projectFolders() async {
    calls.add(['projectFolders']);
    return [...folderViews];
  }

  @override
  Future<String> folderHere(String typed) async {
    calls.add(['folderHere', typed]);
    return typed;
  }

  /// What each completion answers, by what was typed.
  final completions = <String, List<String>>{};

  @override
  Future<List<String>> completeFolder(String typed) async {
    calls.add(['completeFolder', typed]);
    return [...?completions[typed]];
  }

  @override
  Future<List<wire.NoteView>> notes(int projectId) async {
    calls.add(['notes', projectId]);
    final views = [...?noteViews[projectId]];
    final held = holdsNotes;
    holdsNotes = null;
    await held?.future;
    return views;
  }

  /// What the next read of a project's notes waits on, once they're read.
  Completer<void>? holdsNotes;

  /// What the next save of a note whole waits on before it's answered.
  Completer<void>? holdsNoteSave;

  /// What the next picture put in a note waits on before it's answered.
  Completer<void>? holdsNotePicture;

  /// What the next move of a note waits on before it's answered.
  Completer<void>? holdsNoteMove;

  /// The images each save of a note carried, in order, as
  /// [saveNote] got them (L114).
  final savedNoteImages = <List<wire.ChatImage>>[];

  /// The picks each save of a note named, in order, null for one that named
  /// none at all, which the server reads as an older app's (S757).
  final savedNoteChips = <List<wire.MessageChip>?>[];

  /// The notes' images the server keeps, by note and id, which [noteImage]
  /// reads.
  final noteImages = <(String, String), ByteData>{};

  /// Saves [note] as the server answers it, dated 14:05: each new image's
  /// empty id the server's for it, its name after the time.
  @override
  Future<wire.NoteView> saveNote(
    wire.NoteView note, {
    List<wire.ChatImage> images = const [],
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'saveNote',
      note.id,
      note.projectId,
      note.title,
      note.text,
      ...?note.images,
      ...?chipsNamed(note.chips),
    ]);
    savedNoteImages.add([for (final image in images) _withBytes(image)]);
    savedNoteChips.add(note.chips);
    final held = holdsNoteSave;
    holdsNoteSave = null;
    await held?.future;
    if (noteRefusal case final refusal?) throw asRefused(refusal);
    var next = 0;
    return note.copyWith(
      images: note.images == null
          ? null
          : [
              for (final id in note.images!)
                id.isEmpty ? '20261109T140500.000Z-${images[next++].name}' : id,
            ],
      updatedAt: DateTime.utc(2026, 11, 9, 14, 5),
    );
  }

  /// The images [addNotePicture] got, in order.
  final addedNoteImages = <wire.ChatImage>[];

  /// The note [id] of [noteViews] as [change] leaves it, a new one in project
  /// [projectId], one revision on.
  wire.NoteView _changeNote(
    String id,
    int? projectId,
    wire.NoteView Function(wire.NoteView note) change,
  ) {
    if (noteRefusal case final refusal?) throw asRefused(refusal);
    final (at, had) = noteViews.entries
        .expand((each) => each.value.map((note) => (each.key, note)))
        .firstWhere(
          (each) => each.$2.id == id,
          orElse: () => (
            projectId!,
            wire.NoteView(id: id, projectId: projectId, title: '', text: ''),
          ),
        );
    final now = change(had);
    final note = now.copyWith(
      rev: (had.rev ?? 0) + 1,
      updatedAt: DateTime.utc(2026, 11, 9, 14, 5),
    );
    noteViews[at] = [
      for (final each in noteViews[at] ?? const <wire.NoteView>[])
        if (each.id != id) each,
      note,
    ];
    return note;
  }

  @override
  Future<wire.NoteView> setNoteTitle(
    String id,
    int projectId,
    String title, {
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) async {
    _typed(typedAgo, typedOver, write);
    calls.add(['setNoteTitle', id, projectId, title]);
    _has('notes.setTitle');
    return _changeNote(id, projectId, (note) => note.copyWith(title: title));
  }

  @override
  Future<wire.NoteView> setNoteWords(
    String id,
    int projectId,
    String words, {
    List<wire.NotePlace> places = const [],
    List<wire.MessageChip> chips = const [],
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) async {
    _typed(typedAgo, typedOver, write);
    calls.add([
      'setNoteWords',
      id,
      projectId,
      words,
      for (final place in places) '${place.placement}@${place.at}',
      ...?chipsNamed(chips),
    ]);
    _has('notes.setWords');
    return _changeNote(id, projectId, (note) {
      final had = note.images ?? const <String>[];
      final (words: was, :at) = noteWordsIn(note.text, had.length);
      final pictures = picturesUnder(
        words,
        was: was,
        pictures: [
          for (final (index, id) in had.indexed)
            (placement: note.placements![index], id: id, at: at[index]),
        ],
        places: [
          for (final place in places)
            (placement: place.placement, at: place.at),
        ],
      );
      return note.copyWith(
        text: noteTextOf(words, [for (final each in pictures) each.at]),
        images: [for (final each in pictures) each.id],
        placements: [for (final each in pictures) each.placement],
        chips: chips,
      );
    });
  }

  @override
  Future<wire.NoteView> addNotePicture(
    String id,
    int projectId,
    String placement,
    wire.ChatImage image, {
    required String after,
    wire.DraftPlace? box,
  }) async {
    calls.add(['addNotePicture', id, projectId, placement, image.name, after]);
    final held = holdsNotePicture;
    holdsNotePicture = null;
    await held?.future;
    _has('notes.addPicture');
    addedNoteImages.add(_withBytes(image));
    return _changeNote(id, projectId, (note) {
      final had = note.images ?? const <String>[];
      final (:words, :at) = noteWordsIn(note.text, had.length);
      final pictures = picturesWith(
        words,
        [
          for (final (index, id) in had.indexed)
            (placement: note.placements![index], id: id, at: at[index]),
        ],
        placement: placement,
        id: image.id ?? '20261109T140500.000Z-${image.name}',
        after: after,
      );
      return note.copyWith(
        text: noteTextOf(words, [for (final each in pictures) each.at]),
        images: [for (final each in pictures) each.id],
        placements: [for (final each in pictures) each.placement],
      );
    });
  }

  @override
  Future<wire.NoteView> takeNotePicture(String id, String placement) async {
    calls.add(['takeNotePicture', id, placement]);
    _has('notes.takePicture');
    return _changeNote(id, null, (note) {
      final had = note.images ?? const <String>[];
      final (:words, :at) = noteWordsIn(note.text, had.length);
      final left = [
        for (final (index, id) in had.indexed)
          if (note.placements![index] != placement)
            (placement: note.placements![index], id: id, at: at[index]),
      ];
      return note.copyWith(
        text: noteTextOf(words, [for (final each in left) each.at]),
        images: [for (final each in left) each.id],
        placements: [for (final each in left) each.placement],
      );
    });
  }

  @override
  Future<void> deleteNote(String id) async => calls.add(['deleteNote', id]);

  @override
  Future<wire.NoteView> moveNote(String noteId, int projectId) async {
    calls.add(['moveNote', noteId, projectId]);
    final held = holdsNoteMove;
    holdsNoteMove = null;
    await held?.future;
    return wire.NoteView(
      id: noteId,
      projectId: projectId,
      title: '',
      text: '',
      updatedAt: DateTime.utc(2026, 11, 9, 14, 5),
    );
  }

  /// What [postIssue] answers; GitHub's words to refuse it with, when set.
  wire.PostedIssue posted = wire.PostedIssue(
    number: 12,
    url: 'https://github.com/acme/app/issues/12',
  );
  String? postRefusal;

  @override
  Future<String> gitHubWords(int projectId, String words) async {
    calls.add(['gitHubWords', projectId, words]);
    return words;
  }

  @override
  Future<List<String>> homeFolders() async {
    _has('projects.homeFolders');
    return const ['/home/you'];
  }

  @override
  Future<wire.PostedIssue> postIssue(
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool? holdsPictures,
  }) async {
    calls.add([
      'postIssue',
      noteId,
      title,
      body,
      ?_sendIdNamed(sendId),
      if (holdsPictures ?? false) 'holds pictures',
    ]);
    if (postRefusal case final words?) {
      throw asRefused(
        wire.AgentException(kind: wire.AgentErrorKind.failed, message: words),
      );
    }
    return posted;
  }

  /// Each opening of the decisions' stream, in order.
  final decisionLists = <StreamController<wire.DecisionEvent>>[];

  /// Each opening of each decision's stream, by its row's id, in order.
  final decisionViews = <int, List<StreamController<wire.DecisionViewEvent>>>{};

  /// Each decision's captures, by its row's id and their names, which
  /// [capture] reads.
  final captureFiles = <(int, String), ByteData>{};

  @override
  Stream<wire.DecisionEvent> watchDecisions() {
    final stream = StreamController<wire.DecisionEvent>();
    decisionLists.add(stream);
    final opened = _decisionsOpened;
    _decisionsOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of the decisions' stream, as the backend opens it
  /// again after a drop.
  Future<void> get decisionsOpened => (_decisionsOpened ??= Completer()).future;
  Completer<void>? _decisionsOpened;

  /// Each version asked of each decision's stream as it opened, by its
  /// row's id, in order: null for its latest.
  final decisionVersionsAsked = <(int, int?)>[];

  @override
  Stream<wire.DecisionViewEvent> watchDecision(int decisionId, {int? version}) {
    final stream = StreamController<wire.DecisionViewEvent>();
    decisionVersionsAsked.add((decisionId, version));
    (decisionViews[decisionId] ??= []).add(stream);
    final opened = _viewOpened;
    _viewOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of a decision's stream, as the backend opens it again
  /// after a drop.
  Future<void> get viewOpened => (_viewOpened ??= Completer()).future;
  Completer<void>? _viewOpened;

  /// What [searchDecisions] finds for each text, by the project it looks
  /// in, null for every project, and the chat whose Decisions it looks in,
  /// null for none; nothing for any other.
  final searchResults = <(String, int?, int?), List<wire.DecisionMatch>>{};

  @override
  Future<List<wire.DecisionMatch>> searchDecisions(
    String text, {
    int? projectId,
    int? chatId,
  }) async {
    calls.add(['searchDecisions', text, projectId, chatId]);
    return searchResults[(text, projectId, chatId)] ?? const [];
  }

  @override
  Future<ByteData> capture(int decisionId, String name) async {
    calls.add(['capture', decisionId, name]);
    return captureFiles[(decisionId, name)] ??
        (throw _notThere('no capture $name'));
  }

  /// What [note] and [answerDecision] answer when set, as the server
  /// refusing them; else the entry each makes.
  Object? decisionRefusal;

  /// Its call names the element clicked after the note's words, when there
  /// is one: its path, its text, the page's address and version; then its
  /// images, when it carries any.
  @override
  Future<wire.DecisionEntry> note(
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'note',
      decisionId,
      version,
      pin,
      text,
      if (path != null) ...[path, element, address, pageVersion],
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (decisionRefusal case final refusal?) throw asRefused(refusal);
    return wire.DecisionEntry(
      id: 'n1',
      kind: wire.DecisionEntryKind.note,
      at: DateTime.utc(2026, 11, 6, 17, 36),
      pin: pin,
      path: path,
      element: element,
      address: address,
      pageVersion: pageVersion,
      version: version,
      text: text,
      sendId: sendId,
    );
  }

  /// Its call names [withNotes] after the note, when the app sends it;
  /// then its images, when it carries any.
  @override
  Future<wire.DecisionEntry> answerDecision(
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    _reaches();
    calls.add([
      'answer',
      decisionId,
      version,
      options,
      note,
      if (withNotes != null) 'withNotes: $withNotes',
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (decisionRefusal case final refusal?) throw asRefused(refusal);
    return wire.DecisionEntry(
      id: 'n2',
      kind: wire.DecisionEntryKind.answer,
      at: DateTime.utc(2026, 11, 6, 17, 44),
      version: version,
      options: options,
      text: note,
      sendId: sendId,
    );
  }

  @override
  Future<void> deleteDecisionNote(int decisionId, String note) async {
    calls.add(['deleteDecisionNote', decisionId, note]);
    if (decisionRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<wire.DecisionEntry> editDecisionNote(
    int decisionId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'editDecisionNote',
      decisionId,
      note,
      text,
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (decisionRefusal case final refusal?) throw asRefused(refusal);
    return wire.DecisionEntry(
      kind: wire.DecisionEntryKind.edit,
      at: DateTime.utc(2026, 11, 6, 17, 48),
      edits: note,
      text: text,
      sendId: sendId,
    );
  }

  @override
  Future<void> seen(int decisionId, {int? version, int? upTo}) async =>
      calls.add(['seen', decisionId, version, ?upTo]);

  @override
  Future<void> seenChat(int chatId, {bool? shows, DateTime? upTo}) async =>
      calls.add(['seenChat', chatId, shows, ?upTo]);

  /// Each opening of the pages' stream, in order.
  final pageLists = <StreamController<wire.PageEvent>>[];

  /// Each opening of each page's stream, by its row's id, in order.
  final pageViews = <int, List<StreamController<wire.PageViewEvent>>>{};

  /// Each version asked of each page's stream as it opened, by its row's
  /// id, in order: null for its latest.
  final pageVersionsAsked = <(int, int?)>[];

  /// Each page's files, by its row's id, the version and their paths,
  /// which [pageFile] reads.
  final pageFiles = <(int, int, String), ByteData>{};

  @override
  Stream<wire.PageEvent> watchPages() {
    final stream = StreamController<wire.PageEvent>();
    pageLists.add(stream);
    final opened = _pagesOpened;
    _pagesOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of the pages' stream, as the backend opens it again
  /// after a drop.
  Future<void> get pagesOpened => (_pagesOpened ??= Completer()).future;
  Completer<void>? _pagesOpened;

  @override
  Stream<wire.PageViewEvent> watchPage(int pageId, {int? version}) {
    final stream = StreamController<wire.PageViewEvent>();
    pageVersionsAsked.add((pageId, version));
    (pageViews[pageId] ??= []).add(stream);
    final opened = _pageOpened;
    _pageOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of a page's stream, as the backend opens it again
  /// after a drop.
  Future<void> get pageOpened => (_pageOpened ??= Completer()).future;
  Completer<void>? _pageOpened;

  /// The kit the server serves pages, which [pagesKit] gives.
  String kit = '';

  @override
  Future<String> pagesKit() async {
    calls.add(['pagesKit']);
    return kit;
  }

  @override
  Future<ByteData> pageFile(int pageId, int version, String path) async {
    calls.add(['pageFile', pageId, version, path]);
    return pageFiles[(pageId, version, path)] ??
        (throw _notThere('v$version keeps no file $path'));
  }

  /// Each file's part [pageFilePart] and [filesPageFilePart] give, by its
  /// path and the range asked of it, or what they throw.
  final fileParts = <(String, int?, int?), Object>{};

  Future<wire.PageFilePart> _filePart(String path, int? first, int? last) =>
      switch (fileParts[(path, first, last)]) {
        final wire.PageFilePart part => Future.value(part),
        final thrown => Future.error(thrown ?? StateError('no part of $path')),
      };

  @override
  Future<wire.PageFilePart?> pageFilePart(
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  ) async {
    _has('pages.filePart');
    return _filePart(path, first, last);
  }

  @override
  Future<wire.PageFilePart> filesPageFilePart(
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  ) => _filePart(path, first, last);

  /// What [savePage] answers, unless it throws [saveRefusal].
  wire.MarkdownSaved saved = wire.MarkdownSaved(saved: [], refused: []);
  wire.AgentException? saveRefusal;

  @override
  Future<wire.MarkdownSaved> savePage(
    int pageId,
    int version,
    List<wire.MarkdownChange> changes,
  ) async {
    calls.add(['savePage', pageId, version, changes]);
    if (saveRefusal case final refusal?) throw asRefused(refusal);
    return saved;
  }

  /// Each page's pictures, by its row's id, the version and whether dark,
  /// which [pagePicture] reads; a picture not set is one the server can't
  /// take.
  final pagePictures = <(int, int, bool), ByteData>{};

  @override
  Future<ByteData?> pagePicture(int pageId, int version, bool dark) async {
    calls.add(['pagePicture', pageId, version, dark]);
    return pagePictures[(pageId, version, dark)];
  }

  /// The style the server keeps for your lists of pages, on the phone
  /// (true) and the desktop (false); a list where none is kept.
  final pagesStyles = <bool, wire.PagesStyle>{};

  @override
  Future<wire.PagesStyle> pagesStyle(bool phone) async =>
      pagesStyles[phone] ?? wire.PagesStyle.list;

  @override
  Future<void> setPagesStyle(bool phone, wire.PagesStyle style) async {
    calls.add(['setPagesStyle', phone, style]);
    pagesStyles[phone] = style;
  }

  /// What [notePage], [writePage] and [resolvePageNote] answer when set,
  /// as the server refusing them; else the entry each makes.
  Object? pageRefusal;

  /// The words of each note on a whole issue that left the issue's box as it
  /// was, in order.
  final keptDrafts = <String>[];

  /// The draft each note on a whole issue took of the issue's box, in order.
  final draftsTaken = <int>[];

  @override
  Future<wire.PageEntry> notePage(
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) async {
    if (keepsDraft ?? false) keptDrafts.add(text);
    if (takes != null) draftsTaken.add(takes);
    calls.add([
      'notePage',
      pageId,
      version,
      path,
      element,
      address,
      text,
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ...?wordsNamed(words),
      ?_sendIdNamed(sendId),
    ]);
    if (pageRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      id: 'n3',
      kind: wire.PageEntryKind.note,
      at: DateTime.utc(2026, 11, 10, 15, 2),
      version: version,
      path: path,
      element: element,
      address: address,
      words: words,
      text: text,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> writePage(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'writePage',
      pageId,
      note,
      text,
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (pageRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      id: 'n4',
      kind: wire.PageEntryKind.write,
      at: DateTime.utc(2026, 11, 10, 15, 6),
      note: note,
      text: text,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> resolvePageNote(
    int pageId,
    String note, {
    String? sendId,
  }) async {
    calls.add(['resolvePageNote', pageId, note, ?_sendIdNamed(sendId)]);
    if (pageRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      kind: wire.PageEntryKind.resolve,
      at: DateTime.utc(2026, 11, 10, 15, 8),
      note: note,
      upTo: 3,
      yours: true,
    );
  }

  @override
  Future<void> setPageNotes(int pageId, wire.PageNotes notes) async =>
      calls.add(['setPageNotes', pageId, notes]);

  @override
  Future<void> setNotesLine(int pageId, String line) async =>
      calls.add(['setNotesLine', pageId, line]);

  @override
  Future<void> sendPageNotes(int pageId) async =>
      calls.add(['sendPageNotes', pageId]);

  @override
  Future<void> deletePageNote(int pageId, String note) async {
    calls.add(['deletePageNote', pageId, note]);
    if (pageRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<wire.PageEntry> editPageNote(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'editPageNote',
      pageId,
      note,
      text,
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (pageRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      kind: wire.PageEntryKind.edit,
      at: DateTime.utc(2026, 11, 6, 17, 48),
      edits: note,
      text: text,
      sendId: sendId,
    );
  }

  /// A call's send id (S491), when it carries one, as one argument more.
  static String? _sendIdNamed(String? sendId) =>
      sendId == null ? null : 'sendId: $sendId';

  /// A call's [images], when it carries any, as one argument more: each by
  /// its name and bytes, as [sendToChat] records them.
  List<Object?>? _imagesNamed(List<wire.ChatImage>? images) =>
      images == null || images.isEmpty
      ? null
      : [
          [for (final image in images) _imageNamed(image)],
        ];

  @override
  Future<void> seenPage(int pageId, {int? version, int? upTo}) async =>
      calls.add(['seenPage', pageId, version, ?upTo]);

  @override
  Future<void> readPage(int pageId, String note, {int? upTo}) async =>
      calls.add(['readPage', pageId, note, ?upTo]);

  /// What [openReview] answers: the review's page row, or the server's
  /// refusal when it's an error.
  Object? reviewOpens;

  @override
  Future<wire.Page> openReview(int chatId) async {
    calls.add(['openReview', chatId]);
    return switch (reviewOpens) {
      final wire.Page row => row,
      final Object refusal => throw asRefused(refusal),
      null => throw asRefused(
        wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'no review opens',
        ),
      ),
    };
  }

  /// Each opening of each review's stream, by its page's id, in order.
  final reviewStreams = <int, List<StreamController<wire.ReviewEvent>>>{};

  @override
  Stream<wire.ReviewEvent> watchReview(int pageId) {
    final stream = StreamController<wire.ReviewEvent>();
    (reviewStreams[pageId] ??= []).add(stream);
    final opened = _reviewOpened;
    _reviewOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of a review's stream, as the backend opens it again
  /// after a drop.
  Future<void> get reviewOpened => (_reviewOpened ??= Completer()).future;
  Completer<void>? _reviewOpened;

  /// Each opening of each project's work's stream, by its id, in order.
  final workStreams = <int, List<StreamController<wire.WorkEvent>>>{};

  @override
  Stream<wire.WorkEvent> watchWork(int projectId) {
    final stream = StreamController<wire.WorkEvent>();
    (workStreams[projectId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  /// Each opening of each project's PRs' stream, by its id, in order
  /// (S556).
  final pullRequestStreams =
      <int, List<StreamController<wire.PullRequestEvent>>>{};

  @override
  Stream<wire.PullRequestEvent> watchPullRequests(int projectId) {
    final stream = StreamController<wire.PullRequestEvent>();
    (pullRequestStreams[projectId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  @override
  Future<void> pinPullRequest(int projectId, int number, bool pinned) async {
    calls.add(['pinPullRequest', projectId, number, pinned]);
  }

  @override
  Future<void> ignorePullRequest(
    int projectId,
    int number,
    bool ignored,
  ) async {
    calls.add(['ignorePullRequest', projectId, number, ignored]);
  }

  /// How a PR stands after each of your acts on it (S1006), and whom it may be
  /// asked of, as the server answers them.
  wire.PullRequestStanding pullStanding = wire.PullRequestStanding(
    state: wire.PullRequestState.open,
    may: [],
    reviewers: [],
  );
  List<wire.PullRequestPerson> pullPersons = [];

  /// [on] as a call names it: its page's id, or its project's with its number.
  static List<Object?> _placeOf(wire.PullRequestPlace on) => [
    ?on.pageId,
    ?on.projectId,
    ?on.number,
  ];

  @override
  Future<wire.PullRequestStanding> movePull(
    wire.PullRequestPlace on,
    wire.PullRequestAct act, {
    String? word,
  }) async {
    calls.add(['movePull', ..._placeOf(on), act, ?word]);
    return pullStanding;
  }

  @override
  Future<wire.PullRequestStanding> askForReview(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) async {
    calls.add(['askForReview', ..._placeOf(on), people, teams]);
    return pullStanding;
  }

  @override
  Future<wire.PullRequestStanding> takeAskBack(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) async {
    calls.add(['takeAskBack', ..._placeOf(on), people, teams]);
    return pullStanding;
  }

  @override
  Future<List<wire.PullRequestPerson>> pullPeople(
    wire.PullRequestPlace on,
    String find,
  ) async {
    calls.add(['pullPeople', ..._placeOf(on), find]);
    return pullPersons;
  }

  /// What each of a PR's review's calls answers with (S567): the page as
  /// the server tells it, which the test sets, none refusing it.
  wire.Page? pullPage;

  wire.Page _pullPageOr(String call) =>
      pullPage ??
      (throw asRefused(
        wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'no review for $call',
        ),
      ));

  @override
  Future<wire.Page> openPull(int projectId, int number) async {
    calls.add(['openPull', projectId, number]);
    return _pullPageOr('openPull');
  }

  @override
  Future<void> setReviewAsk(int pageId, String ask) async {
    calls.add(['setReviewAsk', pageId, ask]);
  }

  @override
  Future<wire.Page> giveReview(
    int pageId,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'giveReview',
      pageId,
      chatId,
      ask,
      ...?chipsNamed(chips),
      if (!keepAsk) 'its own ask kept',
      if (check != null) 'its log of $check named',
      ?_sendIdNamed(sendId),
    ]);
    return _pullPageOr('giveReview');
  }

  @override
  Future<wire.AgentView> startReviewer(
    int pageId,
    wire.LaunchRequest request, {
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'startReviewer',
      pageId,
      request.kind,
      request.task,
      ...?chipsNamed(request.chips),
      request.avatarSeed,
      request.role,
      request.model,
      request.effort,
      if (!keepAsk) 'its own ask kept',
      if (check != null) 'its log of $check named',
      ?_sendIdNamed(sendId),
    ]);
    return wire.AgentView(
      id: 't9',
      chatId: 9,
      kind: request.kind,
      cwd: request.cwd,
      live: true,
      pendingApprovals: [],
    );
  }

  @override
  Future<wire.Page> takeReviewBack(int pageId) async {
    calls.add(['takeReviewBack', pageId]);
    return _pullPageOr('takeReviewBack');
  }

  /// Each opening of each project's routines' stream, by its id, none for
  /// the chats in no project, in order (S682).
  final routineStreams = <int?, List<StreamController<wire.RoutinesEvent>>>{};

  /// Each opening of the stream of the routines that go with each chat, by
  /// its id, in order (S745). Null, added to one, is a server's from before
  /// it.
  final routinesWithStreams =
      <int, List<StreamController<wire.RoutinesEvent?>>>{};

  @override
  Stream<wire.RoutinesEvent?> watchRoutinesWith(int chatId) {
    final stream = StreamController<wire.RoutinesEvent?>();
    (routinesWithStreams[chatId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  /// What the server throws at a call on a routine, when it refuses it.
  Object? routineRefusal;

  @override
  Stream<wire.RoutinesEvent> watchRoutines(int? projectId) {
    final stream = StreamController<wire.RoutinesEvent>();
    (routineStreams[projectId] ??= []).add(stream);
    return _streamOf('routines.watch', stream.stream);
  }

  @override
  Future<void> setRoutineActive(int id, bool active) =>
      _routineCall(['setRoutineActive', id, active]);

  @override
  Future<void> deleteRoutine(int id) => _routineCall(['deleteRoutine', id]);

  @override
  Future<void> undeleteRoutine(int id) => _routineCall(['undeleteRoutine', id]);

  Future<void> _routineCall(List<Object?> call) async {
    calls.add(call);
    if (routineRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Each opening of each project's Collaborators list's stream, by its
  /// id, in order (S556).
  final collaboratorStreams =
      <int, List<StreamController<wire.CollaboratorsEvent>>>{};

  @override
  Stream<wire.CollaboratorsEvent> watchCollaborators(int projectId) {
    final stream = StreamController<wire.CollaboratorsEvent>();
    (collaboratorStreams[projectId] ??= []).add(stream);
    return _heard(stream.stream);
  }

  @override
  Future<void> addCollaborator(int projectId, String login) async {
    calls.add(['addCollaborator', projectId, login]);
  }

  @override
  Future<void> removeCollaborator(int projectId, String login) async {
    calls.add(['removeCollaborator', projectId, login]);
  }

  /// Each opening of each issue's glance's stream, by its project's id and
  /// its number, in order (S569).
  final issueStreams = <(int, int), List<StreamController<wire.IssueGlance>>>{};

  @override
  Stream<wire.IssueGlance> watchIssue(
    int projectId,
    int number, {
    String? repository,
  }) {
    final stream = StreamController<wire.IssueGlance>();
    (issueStreams[(projectId, number)] ??= []).add(stream);
    return _heard(stream.stream);
  }

  /// What the server throws at a reply's keep, discard or Post, or at an
  /// issue's Start or its Undo, when it refuses it (S569, S579).
  Object? issueRefusal;

  /// What the server answers that it kept your reply as (A804); null as one from
  /// before that does.
  String? replyKeptAs;

  @override
  Future<String?> replyToIssue(
    int projectId,
    int number,
    String words, {
    required bool joins,
    String? repository,
    wire.DraftPlace? box,
    int? takes,
  }) async {
    calls.add([
      'replyToIssue',
      projectId,
      number,
      words,
      if (joins) 'joins',
      if (repository != null) 'in $repository',
      if (takes != null) 'takes $takes',
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
    return replyKeptAs;
  }

  @override
  Future<void> discardIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) async {
    calls.add(['discardIssueReply', projectId, number]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> replyFromBox(
    int projectId,
    int number, {
    String? repository,
  }) async {
    calls.add(['replyFromBox', projectId, number]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Each opening of what waits for Post in each project, by its id, in
  /// order (S709).
  final unpostedStreams = <int, List<StreamController<wire.UnpostedEvent>>>{};

  @override
  Stream<wire.UnpostedEvent> watchUnposted(int projectId) {
    final stream = StreamController<wire.UnpostedEvent>();
    (unpostedStreams[projectId] ??= []).add(stream);
    return _streamOf('unposted.watch', stream.stream);
  }

  /// What the server refuses Delete of what isn't posted, and its Undo,
  /// with; null takes them.
  Object? unpostedRefusal;

  @override
  Future<String> dropUnposted(String key) async {
    calls.add(['dropUnposted', key]);
    if (unpostedRefusal case final refusal?) throw asRefused(refusal);
    return 'dropped $key';
  }

  @override
  Future<String> dropDraft(int pageId, String note) async {
    _has('unposted.dropDraft');
    calls.add(['dropDraft', pageId, note]);
    if (unpostedRefusal case final refusal?) throw asRefused(refusal);
    return 'dropped $pageId/$note';
  }

  @override
  Future<String> dropIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) async {
    _has('unposted.dropReply');
    calls.add(['dropIssueReply', projectId, number]);
    if (unpostedRefusal case final refusal?) throw asRefused(refusal);
    return 'dropped $projectId#$number';
  }

  @override
  Future<void> restoreUnposted(String dropped) async {
    calls.add(['restoreUnposted', dropped]);
    if (unpostedRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> seenIssue(int projectId, int number, int upTo) async {
    calls.add(['seenIssue', projectId, number, upTo]);
    _has('issues.seen');
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  /// The sheet the server reads for each issue's Post, by its project's id
  /// and its number (S569); none is refused, as with no reply waiting.
  final issuePostSheets = <(int, int), wire.IssuePostSheet>{};

  @override
  Future<wire.IssuePostSheet> issuePostSheet(
    int projectId,
    int number, {
    String? repository,
  }) async {
    calls.add(['issuePostSheet', projectId, number]);
    return issuePostSheets[(projectId, number)] ??
        (throw asRefused(
          wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message: 'no reply waits for Post',
          ),
        ));
  }

  @override
  Future<void> postIssueReply(
    int projectId,
    int number,
    String words, {
    String? repository,
  }) async {
    calls.add([
      'postIssueReply',
      projectId,
      number,
      words,
      if (repository != null) 'in $repository',
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Each opening of each project's open issues' stream, by its id, in
  /// order (S579).
  final openIssuesStreams = <int, List<StreamController<wire.IssuesEvent>>>{};

  @override
  Stream<wire.IssuesEvent> watchIssues(int projectId) {
    final stream = StreamController<wire.IssuesEvent>();
    (openIssuesStreams[projectId] ??= []).add(stream);
    return _streamOf('issues.watchOpen', stream.stream);
  }

  @override
  Future<void> lookedAtIssues(
    int projectId,
    wire.IssueTab tab,
    DateTime upTo,
  ) async {
    calls.add(['lookedAtIssues', projectId, tab, upTo]);
  }

  /// What Find answers in each tab of each project's Issues view from a server
  /// before S1020, by its project's id and its tab, whatever the words (S579);
  /// none where unset.
  final issuesFound = <(int, wire.IssueTab), List<wire.IssueFound>>{};

  /// What Find answers across each project's Issues view (S1020), by its
  /// project's id and the tab it's asked in, whatever the words; none where unset.
  final issuesFoundAll = <(int, wire.IssueTab), wire.IssuesFound>{};

  @override
  Future<wire.IssuesFound> findAllIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  ) async {
    calls.add(['findAllIssues', projectId, tab, words]);
    _has('issues.findAll');
    return issuesFoundAll[(projectId, tab)] ??
        wire.IssuesFound(found: [], elsewhere: []);
  }

  @override
  Future<List<wire.IssueFound>> findIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  ) async {
    calls.add(['findIssues', projectId, tab, words]);
    return issuesFound[(projectId, tab)] ?? const [];
  }

  @override
  Future<void> giveIssue(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'giveIssue',
      projectId,
      number,
      chatId,
      ask,
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> startIssueCoordinator(
    int projectId,
    int number,
    wire.LaunchRequest request, {
    String? element,
    String? text,
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) async {
    calls.add([
      'startIssueCoordinator',
      projectId,
      number,
      request.kind,
      request.cwd,
      request.task,
      ...?chipsNamed(request.chips),
      request.avatarSeed,
      request.role,
      request.model,
      request.effort,
      ?element,
      ?text,
      ...?wordsNamed(words),
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      if (draft case final draft?) {'draft': draft},
      ?_sendIdNamed(sendId),
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  /// The page [openIssue] gives, as the server makes it.
  wire.Page? issuePage;

  @override
  Future<wire.Page> openIssue(int projectId, int number) async {
    calls.add(['openIssue', projectId, number]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
    return issuePage!;
  }

  @override
  Future<wire.PageEntry> noteToIssue(
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) async {
    calls.add([
      'noteToIssue',
      projectId,
      number,
      chatId,
      element,
      text,
      ...?wordsNamed(words),
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      if (draft case final draft?) {'draft': draft},
      ?_sendIdNamed(sendId),
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      id: 'n1',
      kind: wire.PageEntryKind.note,
      at: DateTime.utc(2026, 12, 3, 9),
      path: element,
      element: element,
      words: words,
      text: text,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> askIssueDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) async {
    if (keepsDraft ?? false) keptDrafts.add(text);
    if (takes != null) draftsTaken.add(takes);
    calls.add([
      'askIssueDraft',
      projectId,
      number,
      note,
      text,
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
    return wire.PageEntry(
      id: 'n2',
      kind: note == null ? wire.PageEntryKind.note : wire.PageEntryKind.write,
      at: DateTime.utc(2026, 12, 3, 9),
      note: note,
      text: text,
      draft: true,
      sendId: sendId,
    );
  }

  @override
  Future<wire.ChatDraft> setIssueDraft(
    int projectId,
    int number,
    String text, {
    required bool note,
    String? repository,
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) async {
    calls.add([
      'setIssueDraft',
      projectId,
      number,
      text,
      note,
      ?repository,
      if (extra?.isNotEmpty ?? false) extra,
    ]);
    _typed(typedAgo, typedOver, write);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
    return wire.ChatDraft(
      text: text,
      at: DateTime.utc(2026, 12, 3, 9),
      version: 4,
    );
  }

  @override
  Future<void> takeIssueBack(int projectId, int number) async {
    calls.add(['takeIssueBack', projectId, number]);
    if (issueRefusal case final refusal?) throw asRefused(refusal);
  }

  /// What the server throws at a mark, when it refuses it.
  Object? reviewRefusal;

  @override
  Future<void> markReview(int pageId, List<String> changes, bool marked) async {
    calls.add(['markReview', pageId, changes, marked]);
    if (reviewRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> markReviewFile(int pageId, String path, bool marked) async {
    calls.add(['markReviewFile', pageId, path, marked]);
    if (reviewRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> markReviewCommit(int pageId, String sha, bool marked) async {
    calls.add(['markReviewCommit', pageId, sha, marked]);
    if (reviewRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Each review's tests as `reviews.tests` reads them (S518), by its
  /// page; none read for one not here.
  final reviewTestsRead = <int, wire.ReviewTests>{};

  @override
  Future<wire.ReviewTests> reviewTests(int pageId) async {
    calls.add(['reviewTests', pageId]);
    return reviewTestsRead[pageId] ?? wire.ReviewTests(head: '', files: []);
  }

  @override
  Future<void> markReviewTests(
    int pageId,
    String path,
    List<String> marks,
    bool marked,
  ) async {
    calls.add(['markReviewTests', pageId, path, marks, marked]);
    if (reviewRefusal case final refusal?) throw asRefused(refusal);
  }

  /// Noted with its folder after its page, when a unit's scope gives one
  /// (S459).
  @override
  Future<void> seenReview(
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) async => calls.add(['seenReview', pageId, ?folder, ?heads]);

  @override
  Future<void> reopenReview(int pageId) async {
    calls.add(['reopenReview', pageId]);
    if (reviewRefusal case final refusal?) throw asRefused(refusal);
  }

  @override
  Future<void> openedReview(int pageId) async =>
      calls.add(['openedReview', pageId]);

  @override
  Future<void> seenReviewGitHub(int pageId, DateTime upTo) async =>
      calls.add(['seenReviewGitHub', pageId, upTo]);

  /// The lines each file's end gives, by its review, its path and its side:
  /// those asked for, from 1; read at [reviewHead], with the tokens
  /// [reviewTokens] gives them.
  final reviewFiles = <(int, String, wire.ReviewSide), List<String>>{};
  String reviewHead = 'head';
  final reviewTokens =
      <(int, String, wire.ReviewSide), List<wire.ReviewToken>>{};

  /// Where each position's name is defined, by its review, path, side, line
  /// and start; none for one it hasn't.
  final reviewDefinitionPlaces =
      <(int, String, wire.ReviewSide, int, int), List<wire.ReviewPlace>>{};

  /// What each position's language says, by the same; nothing for one it
  /// hasn't.
  final reviewHovers = <(int, String, wire.ReviewSide, int, int), String>{};

  /// What a definition, its uses and a hover asked of a review's code throw, as
  /// the server's refusal; none while null.
  wire.AgentException? reviewLanguageRefusal;

  @override
  Future<List<wire.ReviewPlace>> reviewDefinition(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) async {
    calls.add(['reviewDefinition', pageId, path, side, line, start]);
    if (reviewLanguageRefusal case final refusal?) throw asRefused(refusal);
    return reviewDefinitionPlaces[(pageId, path, side, line, start)] ??
        const [];
  }

  /// Where each name of a review's code is used or implemented, by its
  /// position (S162); a position with none has none.
  final reviewUsagePlaces =
      <(int, String, wire.ReviewSide, int, int), List<wire.ReviewPlace>>{};
  final reviewImplementationPlaces =
      <(int, String, wire.ReviewSide, int, int), List<wire.ReviewPlace>>{};

  @override
  Future<List<wire.ReviewPlace>> reviewUsages(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) async {
    calls.add(['reviewUsages', pageId, path, side, line, start]);
    if (reviewLanguageRefusal case final refusal?) throw asRefused(refusal);
    return reviewUsagePlaces[(pageId, path, side, line, start)] ?? const [];
  }

  @override
  Future<List<wire.ReviewPlace>> reviewImplementations(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) async {
    calls.add(['reviewImplementations', pageId, path, side, line, start]);
    if (reviewLanguageRefusal case final refusal?) throw asRefused(refusal);
    return reviewImplementationPlaces[(pageId, path, side, line, start)] ??
        const [];
  }

  @override
  Future<String?> reviewHover(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? commit,
  }) async {
    calls.add(['reviewHover', pageId, path, side, line, start, ?commit]);
    if (reviewLanguageRefusal case final refusal?) throw asRefused(refusal);
    return reviewHovers[(pageId, path, side, line, start)];
  }

  /// Each symbol's places, by its review, file, end and position.
  final reviewSymbolPlaces =
      <
        (int, String, wire.ReviewSide, int, int),
        List<wire.ReviewSymbolPlace>
      >{};

  /// What `reviews.symbolsNamed` answers, by the review's page and the
  /// words.
  final reviewFoundSymbols = <(int, String), List<wire.ReviewFoundSymbol>>{};

  /// What `reviews.symbolsNamed` answers of a folder alone, a unit's scope
  /// (S459), by the review's page, the words and the folder.
  final reviewFoundSymbolsIn =
      <(int, String, String), List<wire.ReviewFoundSymbol>>{};

  /// Noted with its folder after its reading ahead, when a unit's scope
  /// gives one (S459).
  @override
  Future<List<wire.ReviewFoundSymbol>> reviewSymbolsNamed(
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) async {
    calls.add(['reviewSymbolsNamed', pageId, words, ahead, ?folder]);
    return switch (folder) {
          final folder? => reviewFoundSymbolsIn[(pageId, words, folder)],
          null => reviewFoundSymbols[(pageId, words)],
        } ??
        const [];
  }

  @override
  Future<List<wire.ReviewSymbolPlace>> reviewPlaces(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) async {
    calls.add(['reviewPlaces', pageId, path, side, line, start, ahead]);
    return reviewSymbolPlaces[(pageId, path, side, line, start)] ?? const [];
  }

  /// Each review file's blame, by its review and path, as `reviews.blame`
  /// reads it (S199); none for one not set.
  final reviewBlames = <(int, String), wire.ReviewBlame>{};

  @override
  Future<wire.ReviewBlame?> reviewBlame(
    int pageId,
    String path, {
    String? commit,
  }) async {
    calls.add(['reviewBlame', pageId, path, ?commit]);
    return reviewBlames[(pageId, path)];
  }

  /// Each PR's review's Post sheet, by its review, as `reviews.postSheet`
  /// reads it (S258); one not set is refused, as with GitHub off.
  final reviewPostSheets = <int, wire.ReviewPostSheet>{};

  /// What `reviews.post` answers (S258), or the refusal it throws.
  wire.ReviewPosted reviewPosted = wire.ReviewPosted(comments: 0, replies: 0);
  wire.AgentException? reviewPostRefusal;

  @override
  Future<wire.PageEntry> askReviewSummary(
    int pageId,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add(['askReviewSummary', pageId, text, ?_sendIdNamed(sendId)]);
    return wire.PageEntry(
      id: 'n1',
      kind: wire.PageEntryKind.note,
      at: DateTime.utc(2026, 12, 1),
      path: 'summary',
      text: text,
      draft: true,
    );
  }

  @override
  Future<wire.PageEntry> noteOnGitHub(
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'noteOnGitHub',
      pageId,
      thread,
      text,
      draft,
      ?_sendIdNamed(sendId),
    ]);
    return wire.PageEntry(
      id: 'n1',
      kind: wire.PageEntryKind.note,
      at: DateTime.utc(2026, 12, 1),
      text: text,
      github: thread,
      draft: draft,
    );
  }

  @override
  Future<wire.PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'askDraft',
      pageId,
      note,
      text,
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    return wire.PageEntry(
      id: 'n2',
      kind: wire.PageEntryKind.write,
      at: DateTime.utc(2026, 12, 1),
      note: note,
      text: text,
      draft: true,
    );
  }

  @override
  Future<wire.PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? adds,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'editDraft',
      pageId,
      note,
      text,
      ?_sendIdNamed(sendId),
      if (adds != null) 'adds: $adds',
    ]);
    return wire.PageEntry(
      id: 'n2',
      kind: wire.PageEntryKind.draft,
      at: DateTime.utc(2026, 12, 1),
      note: note,
      text: text,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> makeDraft(int pageId, String answer) async {
    calls.add(['makeDraft', pageId, answer]);
    return wire.PageEntry(
      id: 'n3',
      kind: wire.PageEntryKind.draft,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      text: 'drafted',
    );
  }

  @override
  Future<wire.PageEntry> resolveHere(
    int pageId,
    int thread, {
    String? sendId,
  }) async {
    calls.add(['resolveHere', pageId, thread, ?_sendIdNamed(sendId)]);
    return wire.PageEntry(
      kind: wire.PageEntryKind.resolve,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      yours: true,
    );
  }

  @override
  Future<wire.ReviewGitHubThread> resolveOnGitHub(
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  }) async {
    calls.add([
      'resolveOnGitHub',
      pageId,
      thread,
      resolved,
      if (onGitHubAlone ?? false) 'on GitHub alone',
    ]);
    return wire.ReviewGitHubThread(
      id: thread,
      path: 'lib/tide_table.dart',
      side: wire.ReviewSide.head,
      commit: 'a' * 40,
      outdated: false,
      resolved: resolved,
      comments: [],
    );
  }

  @override
  Future<wire.PageEntry> commentOnGitHub(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add(['commentOnGitHub', pageId, thread, text, ?_sendIdNamed(sendId)]);
    return wire.PageEntry(
      id: 'n2',
      kind: wire.PageEntryKind.draft,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      text: text,
      yours: true,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'commentOnLines',
      pageId,
      path,
      address,
      text,
      ?_sendIdNamed(sendId),
    ]);
    return wire.PageEntry(
      id: 'n2',
      kind: wire.PageEntryKind.draft,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      text: text,
      yours: true,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'commentOnLinesNow',
      pageId,
      path,
      address,
      text,
      ?_sendIdNamed(sendId),
    ]);
    return wire.PageEntry(
      id: 'n2',
      kind: wire.PageEntryKind.draft,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      text: text,
      yours: true,
      sendId: sendId,
    );
  }

  @override
  Future<wire.PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) async {
    calls.add([
      'draftOnLines',
      pageId,
      path,
      address,
      text,
      ?_sendIdNamed(sendId),
    ]);
    return wire.PageEntry(
      id: 'n1',
      kind: wire.PageEntryKind.note,
      at: DateTime.utc(2026, 12, 1),
      note: 'n1',
      text: text,
      draft: true,
      sendId: sendId,
    );
  }

  @override
  Future<void> setReviewBox(int pageId, wire.ReviewBox box) async {
    calls.add(['setReviewBox', pageId, box]);
  }

  @override
  Future<void> prepareAgain(int pageId) async =>
      calls.add(['prepareAgain', pageId]);

  @override
  Future<void> prepare(int pageId) async => calls.add(['prepare', pageId]);

  @override
  Future<wire.PageEntry> discardDraft(int pageId, String note) async {
    calls.add(['discardDraft', pageId, note]);
    return wire.PageEntry(
      kind: wire.PageEntryKind.discard,
      at: DateTime.utc(2026, 12, 1),
      note: note,
    );
  }

  @override
  Future<wire.ReviewPostSheet> reviewPostSheet(int pageId) async {
    calls.add(['reviewPostSheet', pageId]);
    return reviewPostSheets[pageId] ??
        (throw asRefused(
          wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: 'GitHub is off on this server',
          ),
        ));
  }

  @override
  Future<wire.ReviewPosted> postReview(
    int pageId,
    wire.ReviewVerdict verdict,
    String summary,
    String stamp, {
    wire.DraftPlace? box,
  }) async {
    calls.add(['postReview', pageId, verdict, summary, stamp]);
    if (reviewPostRefusal case final refusal?) throw asRefused(refusal);
    return reviewPosted;
  }

  /// Each review's commits' diffs, by the review and the commit, as
  /// `reviews.commitDiff` reads them (S200); one not set has no files.
  final reviewCommitDiffs = <(int, String), wire.ReviewCommitDiff>{};

  @override
  Future<wire.ReviewCommitDiff> reviewCommitDiff(
    int pageId,
    String commit, {
    String? path,
  }) async {
    calls.add(['reviewCommitDiff', pageId, commit, path]);
    return reviewCommitDiffs[(pageId, commit)] ??
        wire.ReviewCommitDiff(key: commit, sha: commit, files: []);
  }

  /// Each review's files' changes with their lines and commits, by the
  /// review and the path, as `reviews.changes` reads them as each shows
  /// (S224), a folded file's as its fold opens (S160, S202).
  final reviewChangesOf = <(int, String), wire.ReviewChanges>{};

  /// Answers to `reviews.changes` whose delivery the scenario controls, by
  /// the review and the path, ahead of [reviewChangesOf].
  final reviewChangesAnswers = <(int, String), Future<wire.ReviewChanges?>>{};

  @override
  Future<wire.ReviewChanges?> reviewChanges(int pageId, String path) async {
    calls.add(['reviewChanges', pageId, path]);
    if (reviewChangesAnswers[(pageId, path)] case final answer?) return answer;
    return reviewChangesOf[(pageId, path)] ??
        (throw StateError('no file $path in review $pageId'));
  }

  /// Each review's files' changes' commits, by the review and the path, as
  /// `reviews.changeCommits` reads them once its lines came bare (S517);
  /// none for one not given, as for a folder that moved as it was read.
  final reviewChangeCommitsOf = <(int, String), wire.ReviewChangeCommits>{};

  /// Answers to `reviews.changeCommits` whose delivery the scenario
  /// controls, by the review and the path, ahead of
  /// [reviewChangeCommitsOf], as a blame held open or one that fails.
  final reviewChangeCommitsAnswers =
      <(int, String), Future<wire.ReviewChangeCommits?>>{};

  @override
  Future<wire.ReviewChangeCommits?> reviewChangeCommits(
    int pageId,
    String path,
  ) async {
    calls.add(['reviewChangeCommits', pageId, path]);
    if (reviewChangeCommitsAnswers[(pageId, path)] case final answer?) {
      return answer;
    }
    return reviewChangeCommitsOf[(pageId, path)];
  }

  /// Each review's commits' lenses, by the review and the commit's key, as
  /// `reviews.commitChanges` reads them as each is asked (S224).
  final reviewLenses = <(int, String), wire.ReviewCommitChanges>{};

  @override
  Future<List<wire.ReviewCommitChanges>> reviewCommitChanges(
    int pageId,
    List<String> commits,
  ) async {
    calls.add(['reviewCommitChanges', pageId, commits]);
    return [for (final commit in commits) ?reviewLenses[(pageId, commit)]];
  }

  /// Each review file's code, as `reviews.code` answers it (S161), by the
  /// review's page and the file's path: none for one not given.
  final reviewCodes = <(int, String), wire.ReviewCode>{};

  /// Code responses whose delivery is controlled by the scenario, by page
  /// and path. Removing one lets later requests read [reviewCodes] again.
  final reviewCodeAnswers = <(int, String), Future<wire.ReviewCode?>>{};

  /// Each commit's files' code, as `reviews.code` answers it with a
  /// commit (S410), by the review's page, the commit and the file's path:
  /// none for one not given.
  final reviewCommitCodes = <(int, String, String), wire.ReviewCode>{};

  @override
  Future<wire.ReviewCode?> reviewCode(
    int pageId,
    String path, {
    String? commit,
  }) async {
    calls.add(['reviewCode', pageId, path, ?commit]);
    if (commit != null) return reviewCommitCodes[(pageId, commit, path)];
    if (reviewCodeAnswers[(pageId, path)] case final answer?) return answer;
    return reviewCodes[(pageId, path)];
  }

  /// Where the links of reviews' Markdown files lead, as `reviews.linked` says
  /// (S946), by the review's page, the file they're in and their address: none
  /// for one not given.
  final reviewLinks = <(int, String, String), wire.ReviewLinked>{};

  @override
  Future<wire.ReviewLinked?> reviewLinked(
    int pageId,
    String from,
    String at,
    String address,
  ) async {
    calls.add(['reviewLinked', pageId, from, at, address]);
    return reviewLinks[(pageId, from, address)];
  }

  /// Each watch of a review's check opened, in order; and what its lines, its
  /// Find and its files answer (S970).
  final checkWatches = <StreamController<wire.ReviewCheckEvent>>[];
  wire.ReviewCheckLines checkLines = wire.ReviewCheckLines(first: 1, lines: []);
  wire.ReviewCheckFound checkFound = wire.ReviewCheckFound(lines: [], all: 0);
  List<String?> checkFiles = [];

  @override
  Stream<wire.ReviewCheckEvent> watchReviewCheck(int pageId, String check) {
    calls.add(['watchReviewCheck', pageId, check]);
    final events = StreamController<wire.ReviewCheckEvent>();
    checkWatches.add(events);
    return _streamOf('reviews.watchCheck', events.stream);
  }

  @override
  Future<wire.ReviewCheckLines> reviewCheckLines(
    int pageId,
    String check,
    int from,
    int to,
  ) async {
    calls.add(['reviewCheckLines', pageId, check, from, to]);
    return checkLines;
  }

  @override
  Future<wire.ReviewCheckFound> findInReviewCheck(
    int pageId,
    String check,
    String words,
  ) async {
    calls.add(['findInReviewCheck', pageId, check, words]);
    return checkFound;
  }

  @override
  Future<List<String?>> reviewCheckFiles(
    int pageId,
    String check,
    List<String> paths,
  ) async {
    calls.add(['reviewCheckFiles', pageId, check, paths]);
    return checkFiles;
  }

  /// The pictures of its reviews' Markdown files, by the review's page, the file
  /// and the address there: none for one not given.
  final reviewPictures = <(int, String, String), wire.ReviewPicture>{};

  @override
  Future<wire.ReviewPicture?> reviewPicture(
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) async {
    calls.add(['reviewPicture', pageId, from, at, address, ?has]);
    return reviewPictures[(pageId, from, address)];
  }

  /// Each review's texts, as `reviews.texts` gives them (S172), by the
  /// review's page and their blob: none for one not given.
  final reviewBlobs = <(int, String), String>{};

  @override
  Future<List<wire.ReviewText>> reviewTexts(
    int pageId,
    List<String> blobs, {
    String? commit,
  }) async {
    calls.add(['reviewTexts', pageId, blobs, ?commit]);
    return [
      for (final blob in blobs)
        if (reviewBlobs[(pageId, blob)] case final text?)
          wire.ReviewText(blob: blob, text: text),
    ];
  }

  @override
  Future<wire.ReviewLines> reviewLines(
    int pageId,
    String path,
    wire.ReviewSide side,
    int from,
    int to,
  ) async {
    calls.add(['reviewLines', pageId, path, side, from, to]);
    final lines = reviewFiles[(pageId, path, side)] ?? const <String>[];
    return wire.ReviewLines(
      base: 'base',
      head: reviewHead,
      path: path,
      side: side,
      first: from,
      lines: lines.sublist(
        (from - 1).clamp(0, lines.length),
        to.clamp(0, lines.length),
      ),
      tokens: reviewTokens[(pageId, path, side)] ?? const [],
    );
  }

  @override
  Future<void> seenState(
    int chatId,
    DateTime at, {
    required bool opened,
  }) async => calls.add(['seenState', chatId, at, opened]);

  @override
  Future<void> openedState(int chatId) async =>
      calls.add(['openedState', chatId]);

  @override
  Future<void> readState(int chatId, String block, int version) async =>
      calls.add(['readState', chatId, block, version]);

  @override
  Future<void> closedState(int chatId, DateTime at) async =>
      calls.add(['closedState', chatId, at]);

  /// What [askState] answers when set, as the server refusing it; else the
  /// entry it makes.
  Object? askRefusal;

  /// Its call names its images after the words, when it carries any, and
  /// its send id after them, when it carries one (S497).
  @override
  Future<wire.StateEntry> askState(
    int chatId,
    String block,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) async {
    calls.add([
      'askState',
      chatId,
      block,
      text,
      ...?_imagesNamed(images),
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
    ]);
    if (askRefusal case final refusal?) throw asRefused(refusal);
    return wire.StateEntry(
      id: 'q1',
      kind: wire.StateEntryKind.question,
      text: text,
      at: DateTime.utc(2026, 11, 6, 17, 20),
      sendId: sendId,
    );
  }

  /// Files' worktrees, folders, files and what Find finds, by project,
  /// worktree and what they're asked by (S132; A118); a file's tokens by
  /// its text's hash too (S148); the trees' and the files' notes' streams
  /// by project and worktree, each opening in order.
  final filesWorktreesOf = <int, List<wire.FilesWorktree>>{};
  final filesFiles = <(int, String, String), wire.FilesFile>{};
  final filesTreeStreams =
      <(int, String), List<StreamController<wire.FilesTreeEvent>>>{};
  final fileStreams =
      <(int, String, String), List<StreamController<wire.FilesFileEvent>>>{};
  final filesCodeOf = <(int, String, String, String), wire.FilesCode>{};
  final filesHovers = <(int, String, String, int, int), String>{};
  final filesDefinitions =
      <(int, String, String, int, int), List<wire.ReviewPlace>>{};
  final filesSymbolPlaces =
      <(int, String, String, int, int), List<wire.ReviewSymbolPlace>>{};
  final filesNames = <(int, String, String), wire.FilesNames>{};
  final filesMatches = <(int, String, String), wire.FilesMatches>{};

  /// What Find finds in a review's folder (S209), by its page, its
  /// folder's key and the words.
  final reviewNames = <(int, String, String), wire.FilesNames>{};
  final reviewMatches = <(int, String, String), wire.FilesMatches>{};
  final filesNoteStreams =
      <(int, String), List<StreamController<wire.ThreadEvent>>>{};

  /// The thread a note of Files' starts; none refuses it.
  wire.ChatThread? filesNoted;

  @override
  Future<List<wire.FilesWorktree>> filesWorktrees(int projectId) async {
    calls.add(['filesWorktrees', projectId]);
    return filesWorktreesOf[projectId] ?? const [];
  }

  /// Who last wrote each file (S792), by project, worktree and path.
  final filesWriters = <(int, String, String), int>{};

  @override
  Future<int?> filesWriter(int projectId, String worktree, String path) async {
    calls.add(['filesWriter', projectId, worktree, path]);
    _has('files.writer');
    return filesWriters[(projectId, worktree, path)];
  }

  @override
  Future<wire.FilesFile> filesFile(
    int projectId,
    String worktree,
    String path,
  ) async {
    calls.add(['filesFile', projectId, worktree, path]);
    return filesFiles[(projectId, worktree, path)] ??
        (throw asRefused(
          wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message: 'no file $path',
          ),
        ));
  }

  @override
  Stream<wire.FilesTreeEvent> watchFilesTree(int projectId, String worktree) {
    final controller = StreamController<wire.FilesTreeEvent>();
    (filesTreeStreams[(projectId, worktree)] ??= []).add(controller);
    return _heard(controller.stream);
  }

  @override
  Stream<wire.FilesFileEvent> watchFile(
    int projectId,
    String worktree,
    String path,
  ) {
    final controller = StreamController<wire.FilesFileEvent>();
    (fileStreams[(projectId, worktree, path)] ??= []).add(controller);
    return _streamOf('files.watchFile', controller.stream);
  }

  @override
  Future<wire.FilesCode?> filesCode(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async {
    calls.add(['filesCode', projectId, worktree, path, hash]);
    return filesCodeOf[(projectId, worktree, path, hash)];
  }

  @override
  Future<List<wire.ReviewSymbolPlace>> filesPlaces(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    calls.add(['filesPlaces', projectId, worktree, path, line, start]);
    return filesSymbolPlaces[(projectId, worktree, path, line, start)] ??
        const [];
  }

  /// Each worktree file's blame, by its project, worktree, path and its
  /// text's hash, as `files.blame` reads it (S199); none for one not set.
  final filesBlames = <(int, String, String, String), wire.ReviewBlame>{};

  @override
  Future<wire.ReviewBlame?> filesBlame(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async {
    calls.add(['filesBlame', projectId, worktree, path, hash]);
    return filesBlames[(projectId, worktree, path, hash)];
  }

  @override
  Future<String?> filesHover(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    calls.add(['filesHover', projectId, worktree, path, line, start]);
    return filesHovers[(projectId, worktree, path, line, start)];
  }

  @override
  Future<List<wire.ReviewPlace>> filesDefinition(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    calls.add(['filesDefinition', projectId, worktree, path, line, start]);
    return filesDefinitions[(projectId, worktree, path, line, start)] ??
        const [];
  }

  /// Where each name of a worktree's files is used or implemented, by its
  /// position (S162); a position with none has none.
  final filesUsagePlaces =
      <(int, String, String, int, int), List<wire.ReviewPlace>>{};
  final filesImplementationPlaces =
      <(int, String, String, int, int), List<wire.ReviewPlace>>{};

  @override
  Future<List<wire.ReviewPlace>> filesUsages(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    calls.add(['filesUsages', projectId, worktree, path, line, start]);
    return filesUsagePlaces[(projectId, worktree, path, line, start)] ??
        const [];
  }

  @override
  Future<List<wire.ReviewPlace>> filesImplementations(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    calls.add(['filesImplementations', projectId, worktree, path, line, start]);
    return filesImplementationPlaces[(
          projectId,
          worktree,
          path,
          line,
          start,
        )] ??
        const [];
  }

  /// What words name (S741), by their chat; none for none.
  final filesNamedIn = <int, List<wire.NamedFile>>{};

  @override
  Future<List<wire.NamedFile>> filesNamed(
    int chatId,
    List<wire.NamedText> texts,
  ) async {
    calls.add([
      'filesNamed',
      chatId,
      for (final text in texts) ...[text.at, ...text.words],
    ]);
    _has('files.named');
    return filesNamedIn[chatId] ?? const [];
  }

  @override
  Future<wire.FilesNames> filesFindByName(
    int projectId,
    String worktree,
    String words,
  ) async {
    calls.add(['filesFindByName', projectId, worktree, words]);
    return filesNames[(projectId, worktree, words)] ??
        wire.FilesNames(paths: [], more: false);
  }

  @override
  Future<wire.FilesMatches> filesFindWords(
    int projectId,
    String worktree,
    String words,
  ) async {
    calls.add(['filesFindWords', projectId, worktree, words]);
    return filesMatches[(projectId, worktree, words)] ??
        wire.FilesMatches(matches: [], more: false);
  }

  @override
  Future<wire.FilesNames> filesFindByNameInReview(
    int pageId,
    String folder,
    String words,
  ) async {
    calls.add(['filesFindByNameInReview', pageId, folder, words]);
    return reviewNames[(pageId, folder, words)] ??
        wire.FilesNames(paths: [], more: false);
  }

  @override
  Future<wire.FilesMatches> filesFindWordsInReview(
    int pageId,
    String folder,
    String words,
  ) async {
    calls.add(['filesFindWordsInReview', pageId, folder, words]);
    return reviewMatches[(pageId, folder, words)] ??
        wire.FilesMatches(matches: [], more: false);
  }

  @override
  Future<wire.ChatThread> filesNote(
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    wire.FilesNoted? noted,
  }) async {
    calls.add([
      'filesNote',
      projectId,
      worktree,
      path,
      first,
      last,
      text,
      topic,
      chatId,
      ...?chipsNamed(chips),
      ?_sendIdNamed(sendId),
      if (noted != null) 'noted: ${noted.lines.join(' / ')} in ${noted.marks}',
    ]);
    return filesNoted ??
        (throw asRefused(
          wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message:
                'no chat wrote in $worktree: name the chat that answers '
                'your note',
          ),
        ));
  }

  /// Each Markdown file the server draws as its page (S433), and each file
  /// such a page loads, by the project, the worktree and the path; one not
  /// set it refuses, as not there.
  final filesPages = <(int, String, String), String>{};
  final filesPageFiles = <(int, String, String), ByteData>{};

  @override
  Future<String> filesPage(int projectId, String worktree, String path) async {
    calls.add(['filesPage', projectId, worktree, path]);
    return filesPages[(projectId, worktree, path)] ??
        (throw _notThere('no $path in $worktree'));
  }

  @override
  Future<ByteData> filesPageFile(
    int projectId,
    String worktree,
    String path,
  ) async {
    calls.add(['filesPageFile', projectId, worktree, path]);
    return filesPageFiles[(projectId, worktree, path)] ??
        (throw _notThere('no $path in $worktree'));
  }

  /// Where the links of Files' Markdown files lead, as `files.linked` says
  /// (A731), by their project, their worktree, the file they're in and their
  /// address: none for one not given.
  final filesLinks = <(int, String, String, String), wire.FilesLinked>{};

  @override
  Future<wire.FilesLinked?> filesLinked(
    int projectId,
    String worktree,
    String from,
    String address,
  ) async {
    calls.add(['filesLinked', projectId, worktree, from, address]);
    return filesLinks[(projectId, worktree, from, address)];
  }

  /// What [filesSave] answers, unless it throws [filesSaveRefusal].
  wire.MarkdownSaved filesSaved = wire.MarkdownSaved(saved: [], refused: []);
  wire.AgentException? filesSaveRefusal;

  @override
  Future<wire.MarkdownSaved> filesSave(
    int projectId,
    String worktree,
    String path,
    String opened,
    List<wire.MarkdownChange> changes,
  ) async {
    calls.add(['filesSave', projectId, worktree, path, opened, changes]);
    if (filesSaveRefusal case final refusal?) throw asRefused(refusal);
    return filesSaved;
  }

  @override
  Stream<wire.ThreadEvent> watchFilesNotes(int projectId, String worktree) {
    final controller = StreamController<wire.ThreadEvent>();
    (filesNoteStreams[(projectId, worktree)] ??= []).add(controller);
    return _heard(controller.stream);
  }

  /// The page each thread's [threadPage] reads, by where it ends.
  final threadPages = <(int, String?), wire.ChatPage>{};

  @override
  Future<wire.ChatPage> threadPage(int threadId, String? before) async {
    calls.add(['threadPage', threadId, before]);
    return threadPages[(threadId, before)] ?? wire.ChatPage(items: const []);
  }

  /// What [startThread], [writeInThread], [resolveThread], [readThread]
  /// and [retitleThread] answer: [threadRefusal] when set, as the server
  /// refusing them; else [thread].
  Object? threadRefusal;
  late wire.ChatThread thread;

  Future<wire.ChatThread> _thread() async {
    if (threadRefusal case final refusal?) throw asRefused(refusal);
    return thread;
  }

  @override
  Future<wire.ChatThread> startThread(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
  }) {
    sendIds.add(sendId);
    calls.add([
      'startThread',
      chatId,
      text,
      topic,
      fromItem,
      images?.length ?? 0,
      ...?chipsNamed(chips),
      ...?wordsNamed(words),
    ]);
    return _thread();
  }

  @override
  Future<wire.ChatThread> writeInThread(
    int threadId,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) {
    sendIds.add(sendId);
    calls.add([
      'writeInThread',
      threadId,
      text,
      images?.length ?? 0,
      ...?chipsNamed(chips),
    ]);
    return _thread();
  }

  @override
  Future<wire.ChatThread> resolveThread(int threadId, {String? sendId}) {
    sendIds.add(sendId);
    calls.add(['resolveThread', threadId]);
    return _thread();
  }

  @override
  Future<wire.ChatThread> readThread(int threadId, {DateTime? upTo}) {
    calls.add(['readThread', threadId, ?upTo]);
    return _thread();
  }

  @override
  Future<wire.ChatThread> retitleThread(int threadId, String title) {
    calls.add(['retitleThread', threadId, title]);
    return _thread();
  }

  /// Each opening of the account's stream, in order.
  final accounts = <StreamController<wire.RuddrAccount>>[];

  @override
  Stream<wire.RuddrAccount> watchAccount() {
    final stream = StreamController<wire.RuddrAccount>();
    accounts.add(stream);
    return _heard(stream.stream);
  }

  /// Sends [account] on the account's stream opened last, and lets it
  /// arrive.
  Future<void> tellAccount(wire.RuddrAccount account) async {
    accounts.last.add(account);
    await pumpEventQueue();
  }

  /// The link `account.signIn()` gives.
  String signInLink = 'https://ruddr.sh/sign-in#a7Kq';

  /// What `account.signIn()` throws, while it's set.
  Object? signInFailure;

  @override
  Future<String> signIn({
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  }) async {
    calls.add(['signIn', ?plan, ?cycle]);
    if (signInFailure case final failure?) throw asRefused(failure);
    return signInLink;
  }

  @override
  Future<void> cancelSignIn() async => calls.add(['cancelSignIn']);

  @override
  Future<void> signOut() async => calls.add(['signOut']);

  @override
  Future<void> readPlan({required bool atFront}) async =>
      calls.add(['readPlan', if (atFront) 'atFront']);

  /// The link `account.siteLink(page)` gives for each page.
  final siteLinks = <wire.SiteLinkPage, String>{};

  @override
  Future<String> siteLink(
    wire.SiteLinkPage page, {
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  }) async {
    calls.add(['siteLink', page, ?plan, ?cycle]);
    return siteLinks[page]!;
  }

  /// What `account.price()` gives: none until named.
  wire.RuddrPrice? priceGiven;

  @override
  Future<wire.RuddrPrice?> price() async {
    calls.add(['price']);
    return priceGiven;
  }

  /// Each opening of the star's stream, in order.
  final starAsks = <StreamController<wire.StarAsk?>>[];

  @override
  Stream<wire.StarAsk?> watchStarAsk() {
    final stream = StreamController<wire.StarAsk?>();
    starAsks.add(stream);
    return _heard(stream.stream);
  }

  /// Sends [ask] on the star's stream opened last, and lets it arrive: null
  /// as the client gives a server from before S642.
  Future<void> tellStarAsk(wire.StarAsk? ask) async {
    starAsks.last.add(ask);
    await pumpEventQueue();
  }

  /// What `star.give()` answers, and what it throws, while it's set.
  var starOutcome = wire.StarOutcome.starred;

  Object? starFailure;

  @override
  Future<wire.StarOutcome> star() async {
    calls.add(['star']);
    if (starFailure case final failure?) throw asRefused(failure);
    return starOutcome;
  }

  @override
  Future<void> closeStar() async => calls.add(['closeStar']);

  /// Each opening of the machine's stream, in order.
  final machines = <StreamController<wire.MachineEvent>>[];

  @override
  Stream<wire.MachineEvent> watchMachine() {
    final stream = StreamController<wire.MachineEvent>();
    machines.add(stream);
    final opened = _machineOpened;
    _machineOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// Each opening of the disk's stream, in order.
  final disks = <StreamController<wire.DiskEvent>>[];

  @override
  Stream<wire.DiskEvent> watchDisk() {
    final stream = StreamController<wire.DiskEvent>();
    disks.add(stream);
    return _heard(stream.stream);
  }

  @override
  Future<void> measureDisk() async => calls.add(['measureDisk']);

  /// What `machine.startCore()` throws, while it's set.
  Object? coreStartFailure;

  @override
  Future<void> startCore() async {
    calls.add(['startCore']);
    if (coreStartFailure case final failure?) throw asRefused(failure);
  }

  /// What `machine.setAwakePick(pick)` throws, while it's set.
  Object? awakePickFailure;

  @override
  Future<void> setAwakePick(wire.AwakePick pick) async {
    calls.add(['setAwakePick', pick]);
    if (awakePickFailure case final failure?) throw asRefused(failure);
  }

  /// Each `machine.awakeHeld` the backend opened, in order: its answers' end,
  /// what it said, and whether it's open still.
  final awakeHolds = <FakeAwakeHold>[];

  @override
  Stream<bool> awakeHeld(Stream<wire.AwakeHeld> says) {
    final hold = FakeAwakeHold._(says);
    awakeHolds.add(hold);
    final opened = _awakeOpened;
    _awakeOpened = null;
    opened?.complete();
    return hold._answers.stream;
  }

  /// The next opening of it, as the backend opens it again after a drop.
  Future<void> get awakeOpened => (_awakeOpened ??= Completer()).future;
  Completer<void>? _awakeOpened;

  @override
  Future<void> goesToSleep() async => calls.add(['goesToSleep']);

  @override
  Future<void> wokeUp() async => calls.add(['wokeUp']);

  /// What `machine.add(what)` throws, while it's set.
  Object? addFailure;

  @override
  Future<void> addToMachine(String what) async {
    calls.add(['addToMachine', what]);
    if (addFailure case final failure?) throw asRefused(failure);
  }

  /// The address `machine.signInAgent` answers with, none while unset; and
  /// what it throws, while that's set.
  String? agentSignInPage;
  Object? agentSignInFailure;

  @override
  Future<String?> signInAgent(wire.AgentKind agent, {String? way}) async {
    calls.add(['signInAgent', agent, way]);
    if (agentSignInFailure case final failure?) throw asRefused(failure);
    return agentSignInPage;
  }

  @override
  Future<void> cancelAgentSignIn() async => calls.add(['cancelAgentSignIn']);

  /// How many times `machine.lookForAgents` was asked, apart from [calls], as
  /// every new chat asks it.
  var agentLooks = 0;

  @override
  Future<void> lookForAgents() async => agentLooks++;

  @override
  Future<void> readAgentSignIn(wire.AgentKind agent) async =>
      calls.add(['readAgentSignIn', agent]);

  /// `machine.rename(name)`: the name it gives back, its host's for an
  /// empty one.
  @override
  Future<String?> renameMachine(String name) async {
    calls.add(['renameMachine', name]);
    return name.isEmpty ? 'desk' : name;
  }

  /// `machine.restart()`, with the token it carried: it restarts.
  @override
  Future<bool> restart() async {
    calls.add(['restart', pairedToken]);
    return true;
  }

  @override
  Future<void> startLoop() async => calls.add(['startLoop']);

  @override
  Future<void> readProviders() async => calls.add(['readProviders']);

  /// What `machine.resetUsage()` throws, while it's set.
  Object? resetFailure;

  @override
  Future<void> resetUsage(wire.AgentKind agent) async {
    calls.add(['resetUsage', agent]);
    if (resetFailure case final failure?) throw asRefused(failure);
  }

  /// What `machine.keepSubscription()` throws, while it's set, and what it
  /// answers that it kept, the one it was given when not set.
  Object? subscriptionFailure;
  wire.ProviderSubscription? subscriptionKept;

  @override
  Future<wire.ProviderSubscription> keepSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  ) async {
    calls.add(['keepSubscription', name, token, plan]);
    _has('machine.keepSubscription');
    if (subscriptionFailure case final failure?) throw asRefused(failure);
    return subscriptionKept ?? wire.ProviderSubscription(id: 2, name: name);
  }

  @override
  Future<void> addSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  ) async {
    calls.add(['addSubscription', name, token, plan]);
  }

  /// What `machine.setSubscriptionPlan()` throws, while it's set.
  Object? planFailure;

  @override
  Future<void> setSubscriptionPlan(int id, wire.SubscriptionPlan plan) async {
    calls.add(['setSubscriptionPlan', id, plan]);
    if (planFailure case final failure?) throw asRefused(failure);
  }

  /// Each `machine.signInSubscription` opened, by its agent: its events, which a test
  /// sends, and what its view told it.
  final signInWatches =
      <
        ({
          wire.AgentKind agent,
          StreamController<wire.TerminalEvent> events,
          List<wire.TerminalView> told,
        })
      >[];

  @override
  Stream<wire.TerminalEvent> signInSubscription(
    wire.AgentKind agent,
    Stream<wire.TerminalView> view,
  ) {
    calls.add(['signInSubscription', agent]);
    final events = StreamController<wire.TerminalEvent>();
    final told = <wire.TerminalView>[];
    view.listen(told.add);
    signInWatches.add((agent: agent, events: events, told: told));
    return _heard(events.stream);
  }

  /// What `machine.removeSubscription()` throws, while it's set.
  Object? removeFailure;

  @override
  Future<void> removeSubscription(int id) async {
    calls.add(['removeSubscription', id]);
    if (removeFailure case final failure?) throw asRefused(failure);
  }

  /// Sends [event] on the disk's stream opened last, and lets it arrive.
  Future<void> tellDisk(wire.DiskEvent event) async {
    disks.last.add(event);
    await pumpEventQueue();
  }

  /// The next opening of the machine's stream, as the backend opens it
  /// again after a drop.
  Future<void> get machineOpened => (_machineOpened ??= Completer()).future;
  Completer<void>? _machineOpened;

  /// Sends [event] on the machine's stream opened last, and lets it arrive.
  Future<void> tellMachine(wire.MachineEvent event) async {
    machines.last.add(event);
    await pumpEventQueue();
  }

  /// Each opening of the calls' stream, in order, with each place the
  /// backend sent on it.
  final callWatches =
      <
        ({StreamController<wire.CallEvent> stream, List<wire.AppPlace> places})
      >[];

  @override
  Stream<wire.CallEvent> watchCalls(Stream<wire.AppPlace> place) {
    final stream = StreamController<wire.CallEvent>();
    final places = <wire.AppPlace>[];
    final heard = place.listen(places.add);
    // Its future is the root zone's, which a widget test never runs: handed on,
    // the stream's end would wait for it and never come.
    stream.onCancel = () => unawaited(heard.cancel());
    callWatches.add((stream: stream, places: places));
    final opened = _callsOpened;
    _callsOpened = null;
    opened?.complete();
    return _heard(stream.stream);
  }

  /// The next opening of the calls' stream, as the backend opens it again
  /// after a drop.
  Future<void> get callsOpened => (_callsOpened ??= Completer()).future;
  Completer<void>? _callsOpened;

  /// Sends [event] on the calls' stream opened last, and lets it arrive.
  Future<void> tellCall(wire.CallEvent event) async {
    callWatches.last.stream.add(event);
    await pumpEventQueue();
  }

  @override
  Future<void> registerDevice(
    wire.DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  }) async => calls.add(['registerDevice', platform, fcmToken, ?noteKey]);

  /// What it was told of your scrolls, in order, with the version that told
  /// each.
  final scrolled = <({List<wire.ScrollStretch> stretches, String? version})>[];

  @override
  Future<void> tellScrolled(
    List<wire.ScrollStretch> stretches, {
    String? version,
  }) async => scrolled.add((stretches: stretches, version: version));

  /// The token each call carries, as the backend last set it (S269).
  String? get pairedToken => _pairedToken;
  String? _pairedToken;

  @override
  set pairedToken(String? token) {
    _loadingToken = null;
    _pairedToken = token;
  }

  /// The token the app was loading as it last started, which becomes
  /// [pairedToken] once it's read, unless one was set since, as the client's
  /// key has it (PairedKey).
  Future<String?>? pairedTokenRead;
  Future<String?>? _loadingToken;

  @override
  set pairedTokenLoading(Future<String?> loading) {
    pairedTokenRead = loading;
    _loadingToken = loading;
    void loaded(String? token) {
      if (identical(_loadingToken, loading)) pairedToken = token;
    }

    unawaited(loading.then(loaded, onError: (Object _) => loaded(null)));
  }

  /// Whether the backend last said the app is paired, as its watch says
  /// (S446): whether its calls and streams go, as the client's holds them
  /// till then. Paired till told otherwise.
  @override
  bool paired = true;

  /// Each opening of the pairing's watch, in order: the push target and the
  /// model it named, the token it carried, and the stream the test drives.
  final pairingWatches =
      <
        ({
          String? target,
          String? model,
          String? token,
          StreamController<wire.PairingState?> states,
        })
      >[];

  /// What each `pairing.claimWithKeys` answers, in order: a token, as a
  /// server that holds no EndpointId gives it, a [wire.PairingToken], a
  /// future of a token the test answers later, the
  /// [wire.AgentException] it's refused with, or any other exception, as its
  /// answer lost on the way.
  final claimAnswers = <Object>[];

  /// The secret each `pairing.claimWithKeys` and `pairing.claimInstead`
  /// named, in order (A537).
  final claimedSecrets = <String?>[];

  /// The model each `pairing.claimWithKeys` named, in order; none for a
  /// desktop's, or a phone's that can't say.
  final claimedModels = <String?>[];

  /// The key of its computer's server (S956) each of the two named, in order;
  /// none for a claim that named none.
  final claimedKeys = <String?>[];

  @override
  Future<wire.PairingToken> claimPairing(
    wire.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
    String? hereKey,
  }) async {
    claimedModels.add(model);
    claimedSecrets.add(secret);
    claimedKeys.add(hereKey);
    calls.add(['claimPairing', platform, code, endpointId]);
    return _claimAnswer();
  }

  @override
  Future<wire.PairingToken> claimPairingInstead(
    wire.DevicePlatform platform, {
    String? secret,
    String? hereKey,
  }) async {
    claimedSecrets.add(secret);
    claimedKeys.add(hereKey);
    calls.add(['claimPairingInstead', platform]);
    return _claimAnswer();
  }

  /// The next of [claimAnswers], as a claim answers it.
  Future<wire.PairingToken> _claimAnswer() async {
    final answer = claimAnswers.removeAt(0);
    return switch (answer) {
      Exception() => throw asRefused(answer),
      // One the test answers later, as a server slow to.
      Future<String>() => wire.PairingToken(token: await answer),
      String() => wire.PairingToken(token: answer),
      _ => answer as wire.PairingToken,
    };
  }

  /// Each opening of `pairing.pairPhone()`, in order.
  final phonePairings = <StreamController<wire.PhonePairingEvent?>>[];

  @override
  Stream<wire.PhonePairingEvent?> pairPhone() {
    final stream = StreamController<wire.PhonePairingEvent?>();
    phonePairings.add(stream);
    return _heard(stream.stream);
  }

  /// Sends [event] on the pairing opened last, and lets it arrive.
  Future<void> tellPhonePairing(wire.PhonePairingEvent? event) async {
    phonePairings.last.add(event);
    await pumpEventQueue();
  }

  @override
  Future<wire.PairingToken> claimPairingAt(
    Uri address,
    wire.DevicePlatform platform,
    String code, {
    String? endpointId,
    String? model,
    String? secret,
  }) async {
    claimedModels.add(model);
    claimedSecrets.add(secret);
    calls.add(['claimPairingAt', address, platform, code, endpointId]);
    return _claimAnswer();
  }

  @override
  Stream<wire.PairingState?> watchPairing(String? pushTarget, {String? model}) {
    final states = StreamController<wire.PairingState?>();
    pairingWatches.add((
      target: pushTarget,
      model: model,
      token: pairedToken,
      states: states,
    ));
    return _heard(states.stream);
  }

  /// Each opening of `pairing.phones()`, in order.
  final phoneLists = <StreamController<wire.PairedPhonesEvent?>>[];

  @override
  Stream<wire.PairedPhonesEvent?> pairedPhones() {
    final stream = StreamController<wire.PairedPhonesEvent?>();
    phoneLists.add(stream);
    return _heard(stream.stream);
  }

  @override
  Future<void> unpairPhone(int phone) async =>
      calls.add(['unpairPhone', phone]);

  /// What `pairing.leave()` ends with, in order: null once it's answered, a
  /// future of its answer the test gives later, or what it fails with; an
  /// answer at once past them.
  final leaveAnswers = <Object?>[];

  @override
  Future<void> leavePairing() async {
    calls.add(['leavePairing']);
    _has('pairing.leave');
    if (leaveAnswers.isEmpty) return;
    switch (leaveAnswers.removeAt(0)) {
      case null:
        return;
      case final Future<void> later:
        await later;
      case final fails:
        throw asRefused(fails);
    }
  }

  /// What `changes.list` answers: the server's build and its changes, by
  /// their mark, which an app that holds them names.
  var serverChanges = wire.ServerChanges(build: '', changes: []);

  /// How many of the next asks for them are lost on their way.
  var losesChanges = 0;

  @override
  Future<wire.ServerChanges> changes({String? held}) async {
    calls.add(['changes', ?held]);
    if (losesChanges > 0) {
      losesChanges--;
      throw const SocketException('Connection reset by peer');
    }
    return held != null && held == serverChanges.mark
        ? serverChanges.copyWith(changes: [], asHeld: true)
        : serverChanges;
  }

  /// What `feedback.answer` says came of the next report: sent unless set.
  var answerOutcome = wire.AnswerReportOutcome.sent;

  /// `feedback.answer(answer)`, with what it carried.
  @override
  Future<wire.AnswerReportOutcome> reportAnswer(
    wire.AnsweredWrong answer, {
    String? sendId,
  }) async {
    calls.add(['reportAnswer', answer, ?_sendIdNamed(sendId)]);
    return answerOutcome;
  }

  /// Sends [event] on the rail's rows opened last, and lets it arrive.
  Future<void> list(wire.ChatListEvent event) async {
    send(event);
    await pumpEventQueue();
  }

  /// Sends [event] on the rail's rows opened last, for a test that awaits
  /// what the app makes of it.
  void send(wire.ChatListEvent event) => lists.last.add(event);

  /// Sends [event] on [chatId]'s stream opened last, and lets it arrive.
  /// A chat no row told, and no newest page, the server lists as it first
  /// tells of it, with an empty turn.
  Future<void> tell(int chatId, wire.ChatEvent event) async {
    if (chats[chatId] == null && modelStreams.isNotEmpty) {
      final listed = _listed = [...?_listed, chatId];
      _list(modelStreams.last, listed);
    }
    chats[chatId]!.last.add(event);
    await pumpEventQueue();
  }

  /// Drops every stream open now, as a closed WebSocket does, and lets the
  /// backend open them again.
  Future<void> drop() async {
    await close();
    await pumpEventQueue();
  }

  /// Refuses the rail's rows opened last for the token they carry, as
  /// Serverpod's dispatch does an unpaired app's (S446).
  void refuseList() {
    lists.last.addError(wire.ServerpodClientUnauthorized());
    unawaited(lists.last.close());
  }

  /// Drops every stream open now, as a closed WebSocket does, for a test
  /// that awaits the backend opening them again, as [listOpened].
  Future<void> close() async {
    for (final stream in [..._opened]) {
      if (stream.isClosed) continue;
      stream.addError(const wire.WebSocketClosedException());
      final ended = stream.close();
      // One that tells its end at once, as a chat's does, has nobody on it by
      // now, and gives a future of the root zone's: past that one, a widget
      // test runs nothing it waits for.
      if (stream.hasListener) await ended;
    }
    // The pairing's watches the app still listens to.
    for (final watch in pairingWatches) {
      final states = watch.states;
      if (states.isClosed || !states.hasListener) continue;
      states.addError(const wire.WebSocketClosedException());
      await states.close();
    }
  }

  /// Each stream opened until now, but the pairing's watches.
  Iterable<StreamController<Object?>> get _opened => [
    ...lists,
    for (final each in chats.values) ...each,
    ...modelStreams,
    ...decisionLists,
    for (final each in decisionViews.values) ...each,
    ...pageLists,
    for (final each in pageViews.values) ...each,
    for (final each in reviewStreams.values) ...each,
    ...machines,
    ...pauseAllWatches,
    ...projectWatches,
    for (final watch in callWatches) watch.stream,
  ];

  /// Whether the server answers what asks whether it's there ([answers]), and
  /// a message, or an answer to a decision or an Allow?, gets to it.
  var isThere = true;

  /// How many times it was asked whether it's there.
  var asked = 0;

  @override
  Future<bool> answers(Duration within) async {
    asked++;
    if (isThere) return true;
    await Future<void>.delayed(within);
    return false;
  }

  @override
  final opening = ValueNotifier(0);

  /// The connections the app's calls go on: one that hangs there goes by
  /// [CallConnections.apart], and so ends as the server is heard again after a
  /// gap (A638).
  final connections = CallConnections();

  @override
  void leaveConnections() => connections.leaves();

  @override
  void endCallsLeft() => connections.endsLeft();

  /// How many times the app ended its streams' connection.
  var cuts = 0;

  @override
  void cutStreams() {
    cuts++;
    for (final stream in [
      ..._opened,
      for (final watch in pairingWatches) watch.states,
    ]) {
      if (stream.isClosed || !stream.hasListener) continue;
      unawaited(stream.close());
    }
  }

  /// Ends every stream open now, at once, as the phone's PC is found nearer
  /// (A435): the backend opens each again there.
  void move() {
    for (final stream in [
      ..._opened,
      for (final watch in pairingWatches) watch.states,
    ]) {
      if (stream.isClosed || !stream.hasListener) continue;
      stream.addError(const ServerMoved());
      unawaited(stream.close());
    }
  }
}

/// One `machine.awakeHeld` that [FakeApi] took.
class FakeAwakeHold {
  FakeAwakeHold._(Stream<wire.AwakeHeld> says) {
    final heard = says.listen((held) => said.add((held.held, held.onBattery)));
    // Its future is the root zone's, which a widget test never runs, as
    // [FakeApi.watchCalls] says.
    _answers.onCancel = () {
      open = false;
      unawaited(heard.cancel());
    };
  }

  final _answers = StreamController<bool>();

  /// What it said: whether the computer is held, and on its battery.
  final said = <(bool held, bool onBattery)>[];

  var open = true;

  /// The connection drops.
  Future<void> drop() => _answers.close();
}
