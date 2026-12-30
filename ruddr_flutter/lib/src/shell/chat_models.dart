import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/decision.dart';
import '../model/growing_turn.dart';
import '../model/page.dart';
import '../model/thread.dart';
import 'app_rests.dart';
import 'chat_acts.dart' show freshActs, heardFreshLines;
import 'chat_view_size.dart';
import 'draft_sync.dart';
import 'left_kept.dart';
import 'new_chat.dart' show NewChat, newChatProvider;
import 'open_chat.dart';
import 'staged.dart';

/// The window's one store of its chats (A131; chat/p10 A): the model of
/// each chat in the list, as the server keeps it for the window (S154),
/// kept current from the one stream of the list alone, from the window's
/// start. A chat's thread, its cards, its draft, its map, its state and its
/// threads draw from it, so that opening a chat draws it as it stands, and
/// reads nothing. One you open before its model has come, as others' come
/// ahead of it on a slow network, is read by itself (A455). As the stream
/// opens again, the server says which of them stand as they're held, by the
/// marks it gave, and tells the others again (A460; phone-open/p1).
///
/// It also keeps where you left each chat, and the decisions and pages the
/// pages of a chat's history you read hold ([ChatModels.leftOf],
/// [ChatModels.heldOf]), which the server doesn't.
final chatModelsProvider = NotifierProvider<ChatModels, Map<ChatId, ChatModel>>(
  ChatModels.new,
);

/// A chat as it opens, and whether it's archived, which its row says once
/// the list has come.
typedef _Opened = ({ChatId chat, bool archived});

/// The chat open now, however it was opened, or the one the window opens
/// with, on its way ([comingChatProvider]), whose model the store reads by
/// itself when no stream brings it, or others' come ahead of it.
final _openedProvider = Provider<_Opened?>((ref) {
  final chat = ref.watch(openChatIdProvider) ?? ref.watch(comingChatProvider);
  // A new chat on its way has no model to read.
  if (chat == null || chat == NewChat.id) return null;
  return (chat: chat, archived: ref.watch(openChatProvider)?.archived ?? false);
});

/// [chat]'s model, as the store holds it now; null while the store holds
/// none, before its own comes, on the stream or read by itself as it
/// opens, and for a chat not listed.
final chatModelProvider = Provider.autoDispose.family<ChatModel?, ChatId>(
  (ref, chat) => ref.watch(chatModelsProvider.select((models) => models[chat])),
);

/// Whether what the window draws of a chat is as the server has it: its model
/// came on the stream since that last opened, or by itself as you opened it
/// (A455), and it holds its agent's message that the chat's row tells of, as
/// the row comes on a stream of its own, which can be ahead. One held from
/// before a drop, or as the phone kept it (A619), isn't until the server says
/// that it stands or tells it anew; one whose model hasn't come draws nothing
/// of it. What came to such a chat isn't there to read, so you've seen none of
/// it ([chatSeenProvider]).
final chatCurrentProvider = Provider.autoDispose.family<bool, ChatId>((
  ref,
  chat,
) {
  if (!ref.watch(_currentProvider.select((chats) => chats.contains(chat)))) {
    return false;
  }
  final told = ref.watch(
    chatsProvider.select(
      (chats) => switch (chats.value
          ?.where((each) => each.id == chat)
          .firstOrNull
          ?.line) {
        AgentMessage(:final id, :final at) => (id: id, at: at),
        _ => null,
      },
    ),
  );
  return ref.watch(
    chatModelProvider(chat).select(
      (model) =>
          model != null &&
          (told == null || model.holds(told.id, cameAt: told.at)),
    ),
  );
});

/// The chats whose models the server told so ([chatCurrentProvider]).
final _currentProvider = NotifierProvider<_Current, Set<ChatId>>(_Current.new);

class _Current extends Notifier<Set<ChatId>> {
  @override
  Set<ChatId> build() {
    ref.watch(backendProvider);
    return const {};
  }

  void add(ChatId chat) {
    if (!state.contains(chat)) state = {...state, chat};
  }

  void remove(ChatId chat) {
    if (state.contains(chat)) state = {...state}..remove(chat);
  }

  /// Lets all go but [chat], none for null.
  void keepOnly(ChatId? chat) =>
      state = {if (chat != null && state.contains(chat)) chat};
}

/// [chat]'s model while the stream keeps it current: null for one read by
/// itself as its chat opened, an archived chat's or one the stream hasn't
/// brought yet, whose pages and decisions stand as they did then (A138).
final liveChatModelProvider = Provider.autoDispose.family<ChatModel?, ChatId>((
  ref,
  chat,
) {
  final store = ref.read(chatModelsProvider.notifier);
  return ref.watch(
    chatModelsProvider.select(
      (models) => store._listed.contains(chat) ? models[chat] : null,
    ),
  );
});

/// The pages each live model holds ([ChatModel.pages]), by their chats in the
/// models' order: told again only as one of them changes, never as a chat's
/// lines come (A653).
final modelPagesProvider = Provider<List<(ChatId, Map<PageId, ChatPageState>)>>(
  (ref) {
    final store = ref.read(chatModelsProvider.notifier);
    ref.watch(chatModelsProvider.select((_) => store._pagesTold));
    return [
      for (final MapEntry(key: chat, value: model)
          in ref.read(chatModelsProvider).entries)
        if (model.pages.isNotEmpty && store._listed.contains(chat))
          (chat, model.pages),
    ];
  },
);

/// Where you left a chat (L191): the part of its thread its view drew from
/// its top down, as a page, its turn's items too, none while none was
/// kept, and where the view stood, as it was last told, whatever page
/// stands with it (A263).
@immutable
class ChatLeft {
  const ChatLeft(this.page, this.place, {this.at});

  final ThreadPage? page;
  final ThreadPlace? place;

  /// When what stood at the view's foot came, once the part of the thread
  /// that held it was let go ([LeftKept]), which is read again there as the
  /// chat opens; null for none let go.
  final DateTime? at;
}

/// What the pages of a chat's history you read hold, which its model
/// doesn't: their decisions and pages, as they stood as each page came
/// (S154), and those its model let go of as its turn moved on, or as it
/// came whole again, which its thread may still draw, drawn in their
/// cards until the chat leaves the list.
@immutable
class HistoryHeld {
  const HistoryHeld({
    this.decisions = const {},
    this.pages = const {},
    this.coming = const {},
    this.told = const {},
    this.byPieces = const {},
    this.leftComing,
  });

  final Map<DecisionId, ChatDecision> decisions;
  final Map<PageId, ChatPageState> pages;

  /// What the pages read whose records are on their way point at, by the
  /// `before` each was read at, or a fill's key (S511;
  /// [ChatHistory.follows]), until the stream tells their records in
  /// ([ChatFollows]).
  final Map<HistoryKey, Records> coming;

  /// The pages whose records the stream told in before the page itself
  /// came, kept for it.
  final Set<HistoryKey> told;

  /// Those of the pages whose records are on their way that were read by
  /// the pieces their thread draws (S598), as a scroll up reads them: what
  /// reads one again reads it so too.
  final Set<HistoryKey> byPieces;

  /// What the chat's turn pointed at and let go of as it moved on while
  /// its model's records were on their way (S511), which its thread still
  /// draws: on their way too, until its model's records are all in
  /// ([ChatFollows]); none for none.
  final Records? leftComing;

  HistoryHeld copyWith({
    Map<DecisionId, ChatDecision>? decisions,
    Map<PageId, ChatPageState>? pages,
    Map<HistoryKey, Records>? coming,
    Set<HistoryKey>? told,
    Set<HistoryKey>? byPieces,
    Records? Function()? leftComing,
  }) => HistoryHeld(
    decisions: decisions ?? this.decisions,
    pages: pages ?? this.pages,
    coming: coming ?? this.coming,
    told: told ?? this.told,
    byPieces: byPieces ?? this.byPieces,
    leftComing: leftComing == null ? this.leftComing : leftComing(),
  );
}

/// The records a chat's cards and lines point at: its decisions and pages.
typedef Records = ({Set<DecisionId> decisions, Set<PageId> pages});

/// Which page of a chat's history: one read at [before] as you scroll, or
/// a member's fill read for [fillKey] as its chat opens (A170).
typedef HistoryKey = ({String? before, String? fillKey});

/// The records [items] point at, by a card or a line.
Records recordsOf(Iterable<ThreadItem> items) {
  final decisions = <DecisionId>{};
  final pages = <PageId>{};
  for (final item in items) {
    switch (item) {
      case DecisionCard(:final decision) || DecisionLine(:final decision):
        decisions.add(decision);
      case PageCard(:final page) || PageLine(:final page):
        pages.add(page);
      default:
    }
  }
  return (decisions: decisions, pages: pages);
}

/// What tells your acts each kind of thing the chats' models hold, as
/// [models] hold them: as an act on it is made, so that it knows what they
/// hold ([Acts.toldBy]), and as they change while one is on its way (A425,
/// A519, A653). An answer stands on a chat's card until the chat's model
/// tells it, whichever of it and the decisions' list comes first; a model the
/// window no longer holds has nothing to wait for.
final _tells =
    <ActsOn<Object>, void Function(Acts acts, Map<ChatId, ChatModel> models)>{
      chatThreadActs: (acts, models) => acts.heard(chatThreadActs, [
        for (final model in models.values) ...model.threads,
      ], (thread) => thread.id),
      chatDecisionActs: (acts, models) => acts.heard(
        chatDecisionActs,
        [
          for (final model in models.values)
            for (final held in model.decisions.values) held.decision,
        ],
        (decision) => decision.id,
        absentBrings: true,
      ),
      chatPageActs: (acts, models) => acts.heard(
        chatPageActs,
        [for (final model in models.values) ...model.pages.values],
        (held) => held.page.id,
        absentBrings: true,
      ),
      chatDecisionViewActs: (acts, models) => acts.heard(
        chatDecisionViewActs,
        [
          for (final model in models.values)
            for (final MapEntry(key: id, value: held)
                in model.decisions.entries)
              (id: id, view: held.view),
        ],
        (held) => held.id,
        absentBrings: true,
      ),
      freshActs: heardFreshLines,
    };

class ChatModels extends Notifier<Map<ChatId, ChatModel>> {
  /// The models as the stream keeps them, told to your acts on what they hold
  /// that are on their way as they change, as the server's word on what they
  /// brought ([_tells]; A425).
  @override
  set state(Map<ChatId, ChatModel> models) {
    final was = stateOrNull;
    super.state = models;
    // The new chat you started takes its place once its model is here
    // (A425).
    final started = ref.read(newChatProvider)?.started;
    if (was != null &&
        started != null &&
        models.containsKey(started) &&
        !was.containsKey(started)) {
      ref.read(newChatProvider.notifier).modelCame(started);
    }
    if (identical(was, models)) return;
    final acts = ref.read(actsProvider.notifier);
    for (final MapEntry(key: on, value: tell) in _tells.entries) {
      if (acts.touchesAny(on)) tell(acts, models);
    }
  }

  /// The changes it takes, as it takes them, for the threads that follow
  /// their chats' ([changesOf]).
  late StreamController<ChatModelChange> _changes;

  /// A listing under way: the chats it lists, those listed since among
  /// them and those gone since not, and those whose models came in it so
  /// far. Each model is held as it comes, so a chat opens from it at once
  /// though another's is still on its way, as after a restart, whose server
  /// holds back a model until its tail follows (S301; A219); once all have
  /// come, the chats it doesn't list leave.
  List<ChatId>? _listing;
  final _come = <ChatId>{};

  /// Where you left each chat, as its thread last told it.
  final _left = <ChatId, ChatLeft>{};

  /// Each member's fill that landed (A170), by its chat, with the key it
  /// was read for ([ChatModel.fillKey]): the history above its turn that
  /// its model leaves out, the last that landed for its key, which its
  /// thread draws as it opens with nothing read. A key that moves lets it
  /// go.
  final _fills = <ChatId, ({String key, ChatHistory fill})>{};

  /// The reads of the members' fills on their way, one per chat (SPEC
  /// §12.5): each one drops as its chat's key moves, or the stream drops.
  final _fillReads = KeyedReads<ChatId>();

  /// The chats the stream lists now.
  final _listed = <ChatId>{};

  /// How often the pages the live models hold changed ([modelPagesProvider]).
  var _pagesTold = 0;

  /// The chat open now, whose model the store reads by itself
  /// ([Backend.model]) when it's archived, since the stream lists no
  /// archived chat, or when others' models come ahead of its own (A455).
  _Opened? _opened;

  /// The reads of such models on their way, one per chat.
  final _modelReads = KeyedReads<ChatId>();

  /// The reads of the records a chat's model that came whole again left
  /// behind, on their way or failed, one per chat ([_readLeft]).
  final _leftReads = KeyedReads<ChatId>();

  /// Whether the listing and the models that come are as the phone kept them
  /// ([ChatsListed.asKept]; A619).
  bool _asKept = false;

  /// The chats whose model held is from before the server lists them: as the
  /// phone kept it (A619), or as the stream left it as it dropped or rested
  /// (A653). The one you open is read by itself as one that hasn't come is.
  final _fromBefore = <ChatId>{};

  /// The chats whose model held was read by itself, since the stream last
  /// dropped, and hasn't come on it.
  final _byThemselves = <ChatId>{};

  /// The chats whose model held was read by itself with its messages first
  /// (S728), each with the key the stream's copy says it by once it holds
  /// them all ([ChatModel.answerKey]), and what the stream has brought of
  /// the chat since that copy came, null until then: it can be the older of
  /// the two, so it stands behind until it says so ([_catchUp]; A518). The
  /// server alone says which is newer: where it names no key, as one from
  /// before S728, the stream's copy takes the place of the one read by
  /// itself as it comes, and what it tells next brings the rest. With each,
  /// the model it took the place of as the phone kept it, which is the
  /// stream's copy where the server says that one stands (A619).
  final _answers =
      <ChatId, ({String key, ChatModel? kept, List<ChatModelChange>? copy})>{};

  /// Whether what a stream's copy brought is being taken in one step
  /// ([_catchUp]), told to the threads once it's all in.
  bool _catching = false;

  /// Each chat's mark, as the server last gave it with what it told of the
  /// chat (A460), which the stream gives back as it opens again: the server
  /// alone says by it whether what's held stands. A phone keeps them with
  /// the chats they mark, sealed, for its next start to name (A619).
  final _marks = <ChatId, String>{};

  @override
  Map<ChatId, ChatModel> build() {
    final changes = _changes = StreamController.broadcast(sync: true);
    ref.onDispose(changes.close);
    final acts = ref.read(actsProvider.notifier);
    for (final MapEntry(key: on, value: tell) in _tells.entries) {
      acts.toldBy(on, () {
        if (ref.mounted) tell(acts, state);
      });
    }
    _listing = null;
    _come.clear();
    // Before the stream opens, which names them: it holds no model yet.
    _marks.clear();
    // While nobody can see the window, it hears nothing of the chats, and
    // what it holds stands: they come again, by their marks, as you come
    // back (A653).
    final rests = ValueNotifier(ref.read(appRestsProvider));
    ref
      ..listen(appRestsProvider, (_, now) => rests.value = now)
      ..onDispose(rests.dispose);
    // Its models' history above their turns fills this device's largest
    // view of a chat (A170).
    final heard = ref
        .watch(backendProvider)
        .watchModels(
          view: ref.read(largestChatViewProvider),
          holds: () => Map.of(_marks),
          opens: () => _opened?.chat,
          rests: rests,
        )
        .listen(
          _take,
          onError: (Object error, StackTrace stack) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stack,
                library: 'ruddr',
                context: ErrorDescription("while hearing the chats' models"),
              ),
            );
          },
        );
    ref.onDispose(heard.cancel);
    _listed.clear();
    _asKept = false;
    _fromBefore.clear();
    _modelReads.dropAll();
    _byThemselves.clear();
    _answers.clear();
    _fills.clear();
    _fillReads.dropAll();
    _leftReads.dropAll();
    ref.listen(_openedProvider, (_, opened) => _open(opened));
    // None is listed yet: what's open now is read as the list comes, an
    // archived one's as its row says so.
    _opened = ref.read(_openedProvider);
    if (_opened case (:final chat, archived: true)?) {
      unawaited(_readModel(chat));
    }
    return const {};
  }

  /// [opened], the chat that opens, or none as it closes: its model is read
  /// by itself where it must be ([_readOpened]). An archived one that was
  /// open goes, unless the stream lists it now, as once it's reopened,
  /// whose model the stream's replaces; one the stream still brings stays,
  /// for its own to take its place.
  void _open(_Opened? opened) {
    if (_opened case (chat: final was, archived: true)?
        when was != opened?.chat && !_listed.contains(was)) {
      _modelReads.drop(was);
      _byThemselves.remove(was);
      _left.remove(was);
      _drop(was);
    }
    _opened = opened;
    _readOpened();
  }

  /// Reads the open chat's model by itself (`chat.model`) while the store
  /// holds none, or holds it from before the server lists it ([_fromBefore]),
  /// and no read of it is on its way: an archived chat's, which no stream
  /// brings (S154; A131), and one others' models come ahead of, as when Ruddr
  /// starts on a slow network (A455), or as you come back to it (A653).
  void _readOpened() {
    if (_opened case (:final chat, :final archived)?
        when (archived || _behindOthers(chat)) &&
            (!state.containsKey(chat) || _fromBefore.contains(chat)) &&
            !_modelReads.reading(chat)) {
      unawaited(_readModel(chat));
    }
  }

  /// Reads [chat]'s model again, what was asked of it let go, if it's the
  /// archived chat open now: no stream lists it, to read it again then.
  void _readArchived(ChatId chat) {
    if (_opened == (chat: chat, archived: true)) _readOpened();
  }

  /// Whether others' models come ahead of [chat]'s on the stream: while a
  /// listing's are on their way, in its order, unless [chat]'s is the next.
  /// The next comes no sooner read by itself, since the two share the
  /// network, nor does one listed once they're all in. What the phone kept
  /// comes with the one you open first, and the server's listing after it
  /// asks for that one (A619): until then, only one the phone didn't keep is
  /// behind.
  bool _behindOthers(ChatId chat) => switch (_listing) {
    final kept? when _asKept => !kept.contains(chat),
    final listing? =>
      listing.where((each) => !_come.contains(each)).firstOrNull != chat,
    null => false,
  };

  /// Reads [chat]'s model by itself: its thread draws it once it comes,
  /// unless the stream's came first, its cards and its other parts on their
  /// way with the stream's where it comes with its messages first (S728).
  /// One that fails is the stream's to bring; an archived chat's thread says
  /// why it failed (A182).
  ///
  /// It isn't caught up with its chat until the stream's comes: what you
  /// send meanwhile waits for its copy there with no clock running (S301).
  Future<void> _readModel(ChatId chat) async {
    final read = _modelReads.begin(chat);
    _changes.add(ChatModelReading(chat));
    final ChatModel model;
    try {
      model = await ref.read(backendProvider).model(chat);
    } catch (error, stack) {
      if (!ref.mounted || !read.lands) return;
      read.end();
      if (_opened != (chat: chat, archived: true) || state.containsKey(chat)) {
        debugPrint(
          'chat.model of ${chat.value}, which the stream brings: $error',
        );
        return;
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription("while reading an archived chat's model"),
        ),
      );
      _changes.add(ChatModelFailed(chat, error));
      return;
    }
    if (!ref.mounted || !read.lands) return;
    read.end();
    final kept = state[chat];
    if (kept != null && !_fromBefore.remove(chat)) return;
    _byThemselves.add(chat);
    if (model.answerKey case final key?) {
      _answers[chat] = (key: key, kept: kept, copy: null);
    }
    // The mark is the kept one's, which this isn't.
    _marks.remove(chat);
    _heardDraft(chat, model.draft);
    final held = _inPlaceOf(kept, model.copyWith(caughtUp: false));
    _put(held);
    ref.read(_currentProvider.notifier).add(chat);
    // What it read above its turn before the stream dropped comes on this one.
    if (kept != null) _readComingAgain(chat);
    _changes.add(ChatModelWhole(held));
  }

  /// [whole], a chat's model come whole, in the place of [was], the one held,
  /// if any: what [was] held that it lets go of is the chat's history's, and
  /// what's on its way to it, or stands [asHeld], shows as [was] had it.
  ChatModel _inPlaceOf(
    ChatModel? was,
    ChatModel whole, {
    Set<ModelPart> asHeld = const {},
  }) {
    if (was == null) return whole;
    _letGo(whole.chat, was, whole);
    _readLeft(was, whole);
    return _keeping(was, whole, asHeld: asHeld);
  }

  /// [chat]'s model came on the stream, or the word that it stands: as the
  /// server has it, or as the phone kept it.
  void _told(ChatId chat) {
    final current = ref.read(_currentProvider.notifier);
    if (_asKept) {
      _fromBefore.add(chat);
      current.remove(chat);
    } else {
      _fromBefore.remove(chat);
      current.add(chat);
    }
  }

  /// Reads [chat]'s model again, the archived chat open now, whose read
  /// failed (A182), unless the store holds it since.
  void readAgain(ChatId chat) {
    if (chat != _opened?.chat || state.containsKey(chat)) return;
    unawaited(_readModel(chat));
  }

  /// What changes in [chat] from now on, as the store takes it: its model
  /// whole again after a listing, or that it stands as held, each change of
  /// its thread and of the threads in it, its turn moving on, and the stream
  /// dropping.
  Stream<ChatModelChange> changesOf(ChatId chat) => _changes.stream.where(
    (change) => switch (change) {
      ChatModelWhole(:final model) => model.chat == chat,
      ChatModelHeld(chat: final held) => held == chat,
      ChatModelGone(chat: final gone) => gone == chat,
      ChatThreadChanged(chat: final changed) => changed == chat,
      ChatThreadsChanged(chat: final changed) => changed == chat,
      ChatTurnMoved(chat: final moved) => moved == chat,
      ChatFillRead(chat: final read) => read == chat,
      ChatModelReading(chat: final reading) => reading == chat,
      ChatModelFailed(chat: final failed) => failed == chat,
      ChatModelsDropped() => true,
      _ => false,
    },
  );

  /// [chat]'s fill for its model's key, the last that landed for it
  /// (A170); null while none did, or its model names none.
  ChatHistory? fillOf(ChatId chat) =>
      switch ((state[chat]?.fillKey, _fills[chat])) {
        (final key?, (key: final read, :final fill)?) when read == key => fill,
        _ => null,
      };

  /// Whether a read of [chat]'s fill for its model's key is on its way.
  bool readingFill(ChatId chat) => _fillReads.reading(chat);

  /// Reads [chat]'s fill for its model's key (A170; [Backend.fill]), as
  /// its thread opens or its turn moves on while it's open, unless one
  /// landed for that key or one is on its way. It lands only as its
  /// chat's newest read, the key it asked for, the key the server read
  /// for and its model's key all one; one that fails lands none. Its end,
  /// landed or not, the chat's changes tell ([ChatFillRead]), with why it
  /// failed (A182), and it stays on its way as the thread closes, for the
  /// thread that opens next.
  void readFill(ChatId chat) {
    final key = state[chat]?.fillKey;
    if (key == null || fillOf(chat) != null || _fillReads.reading(chat)) {
      return;
    }
    unawaited(_readFill(chat, key, _fillReads.begin(chat)));
  }

  Future<void> _readFill(
    ChatId chat,
    String key,
    KeyedRead<ChatId> read,
  ) async {
    ChatHistory? fill;
    Object? failed;
    try {
      fill = await ref.read(backendProvider).fill(chat, key);
    } catch (error) {
      failed = error;
    }
    if (!ref.mounted || !read.lands) return;
    read.end();
    if (fill != null && fill.fillKey == key && state[chat]?.fillKey == key) {
      _fills[chat] = (key: key, fill: fill);
      ref
          .read(historyHeldProvider.notifier)
          .read(chat, fill, key: (before: null, fillKey: key));
    }
    _changes.add(ChatFillRead(chat, failed: failed));
  }

  /// Reads again each page of [chat]'s history, and its fill, whose records
  /// were on their way as the stream that would have told them dropped
  /// (S511): no other stream ends them, so its cards would stand as bars
  /// for good. Each comes with its records, or with them on their way on
  /// the streams open now. One that fails leaves them so until the model
  /// comes whole again.
  void _readComingAgain(ChatId chat) {
    final coming = ref.read(historyHeldProvider)[chat]?.coming;
    for (final key in [...?coming?.keys]) {
      unawaited(_readAgain(chat, key));
    }
  }

  /// Reads the page of [chat]'s history [key] says again, and holds what it
  /// brings; none where it failed, or the chat left meanwhile.
  Future<ChatHistory?> _readAgain(ChatId chat, HistoryKey key) async {
    final backend = ref.read(backendProvider);
    final pieces =
        ref.read(historyHeldProvider)[chat]?.byPieces.contains(key) ?? false;
    final ChatHistory history;
    try {
      history = switch (key) {
        (:final before?, fillKey: _) => await backend.history(
          chat,
          before,
          pieces: pieces,
        ),
        (before: _, :final fillKey?) => await backend.fill(chat, fillKey),
        _ => const ChatHistory(ThreadPage(items: [])),
      };
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription("while reading a chat's records again"),
        ),
      );
      return null;
    }
    if (!ref.mounted || !state.containsKey(chat)) return null;
    ref
        .read(historyHeldProvider.notifier)
        .read(chat, history, key: key, pieces: pieces);
    return history;
  }

  /// Reads the records [was] still waited for that [whole], its chat's
  /// model come whole again, doesn't hold, as it's of a later turn (A518):
  /// the thread still draws their cards, and no stream brings them any
  /// more, since each brings its own model's alone. They stay on their way
  /// ([HistoryHeld.leftComing]) until the pages above [whole]'s turn that
  /// hold them are in; one that fails leaves them so until the model comes
  /// whole again.
  void _readLeft(ChatModel was, ChatModel whole) {
    final chat = whole.chat;
    _letGoComing(chat, was, whole);
    final held = ref.read(historyHeldProvider)[chat];
    final left = held?.leftComing;
    if (left == null) return;
    unawaited(
      _readLeftPages(
        chat,
        (
          decisions: left.decisions.difference({...held!.decisions.keys}),
          pages: left.pages.difference({...held.pages.keys}),
        ),
        turn: {for (final item in was.turn.items) item.id},
        before: whole.turn.before,
      ),
    );
  }

  /// Reads the pages of [chat]'s history from the one that ends at [before]
  /// up, until they hold all of [left], or reach above [turn], the items of
  /// the turn that pointed at it.
  Future<void> _readLeftPages(
    ChatId chat,
    Records left, {
    required Set<String> turn,
    required String? before,
  }) async {
    final read = _leftReads.begin(chat);
    var (:decisions, :pages) = left;
    while (before != null && (decisions.isNotEmpty || pages.isNotEmpty)) {
      final page = (await _readAgain(chat, (
        before: before,
        fillKey: null,
      )))?.page;
      if (page == null || !read.lands) return;
      final holds = recordsOf(page.items);
      decisions = decisions.difference(holds.decisions);
      pages = pages.difference(holds.pages);
      if (!page.items.any((item) => turn.contains(item.id))) break;
      before = page.before;
    }
    read.end();
    if (state[chat] case final model?) _comingIn(model);
  }

  /// Where you left [chat], as its thread last told it; null for a chat
  /// you haven't opened, or one that left the list since.
  ChatLeft? leftOf(ChatId chat) => _left[chat];

  /// Keeps [left] as where you left [chat], while it's listed.
  void leave(ChatId chat, ChatLeft left) {
    if (!state.containsKey(chat)) return;
    // Its place still to be read again stays so until its view moves on.
    final was = _left[chat];
    _left[chat] = was?.at != null && was!.place == left.place
        ? ChatLeft(left.page, left.place, at: was.at)
        : left;
  }

  /// How many threads draw each chat now.
  final _drawn = <ChatId, int>{};

  /// A thread draws [chat] from now on: it's none of those you left.
  void opens(ChatId chat) {
    _drawn[chat] = (_drawn[chat] ?? 0) + 1;
    ref.read(leftKeptProvider).opened((chat: chat, thread: null));
  }

  /// A thread that drew [chat] goes: with none left, what's kept of it is of
  /// a chat you left ([LeftKept]). Told right after, as no provider may be
  /// read while one goes, nor is a chat another thread draws at once left.
  void closes(ChatId chat) {
    _drawn[chat] = (_drawn[chat] ?? 1) - 1;
    scheduleMicrotask(() {
      if (!ref.mounted || (_drawn[chat] ?? 0) > 0) return;
      _drawn.remove(chat);
      final held = ref.read(historyHeldProvider)[chat];
      final bytes =
          bytesOfItems(_left[chat]?.page?.items ?? const []) +
          bytesOfItems(_fills[chat]?.fill.page.items ?? const []) +
          bytesOfCard *
              ((held?.decisions.length ?? 0) + (held?.pages.length ?? 0));
      if (bytes == 0) return;
      ref
          .read(leftKeptProvider)
          .left(
            (chat: chat, thread: null),
            bytes: bytes,
            go: () => _forget(chat),
          );
    });
  }

  /// Lets go of what's kept of [chat]'s history, which you left, but for
  /// where its view stood.
  void _forget(ChatId chat) {
    if (!ref.mounted) return;
    _fills.remove(chat);
    ref.read(historyHeldProvider.notifier).forget(chat);
    if (_left[chat] case ChatLeft(:final page?, :final place, :final at)) {
      _left[chat] = ChatLeft(
        null,
        place,
        at:
            page.items.where((item) => item.id == place?.at).firstOrNull?.at ??
            at,
      );
    }
  }

  /// Keeps [place] as where [chat]'s view stands, while it's listed, with
  /// what of its thread was kept with the place before: at its foot, or up
  /// its thread, as its view last told it (A263).
  void stands(ChatId chat, ThreadPlace? place) {
    if (!state.containsKey(chat)) return;
    final was = _left[chat];
    _left[chat] = ChatLeft(
      was?.page,
      place,
      at: place == was?.place ? was?.at : null,
    );
  }

  void _take(ChatModelChange change) {
    if (_standsBehind(change)) return;
    // What the threads hear of it: a model as the store takes it.
    var told = change;
    switch (change) {
      case ChatsListed(:final chats, :final asKept):
        _asKept = asKept;
        _listing = chats;
        _come.clear();
        // One that left the list isn't followed any more.
        _marks.removeWhere((chat, _) => !chats.contains(chat));
        _listedIfAll();
        // One open since before they were listed, as the chat Ruddr comes
        // back to or a notification's.
        _readOpened();
      case ChatModelWhole(model: final whole, :final asHeld):
        if (_listed.add(whole.chat)) _pagesTold++;
        // Its mark says nothing of what comes in its place: a server that
        // marks gives another, and one from before S643 gives none.
        if (asHeld.isEmpty) _marks.remove(whole.chat);
        _leftReads.drop(whole.chat);
        final was = state[whole.chat];
        final model = _inPlaceOf(was, whole, asHeld: asHeld);
        // What it read above its turn since comes on this stream.
        if (was != null && !_byThemselves.remove(whole.chat)) {
          _readComingAgain(whole.chat);
        }
        _heardDraft(model.chat, model.draft);
        _comingIn(model);
        _put(model);
        _told(model.chat);
        told = ChatModelWhole(model);
        _comes(model.chat);
      // It stands as held (A460): its turn, its decisions and its pages are
      // what they were, and so is each part but those on their way.
      case ChatModelHeld(:final chat):
        if (_listed.add(chat)) _pagesTold++;
        _heardDraft(chat, change.draft);
        _change(chat, (model) => _standing(model, change));
        _told(chat);
        // As after its model: what it read above its turn comes on this
        // stream.
        _readComingAgain(chat);
        _comes(chat);
      case ChatMarked(:final chat, :final mark, :final changes):
        changes.forEach(_take);
        // A mark says what the stream's copy holds, and waits behind with it.
        if (_answers[chat] case (:final key, :final kept, :final copy?)) {
          _answers[chat] = (
            key: key,
            kept: kept,
            copy: [...copy, ChatMarked(chat, mark)],
          );
          return;
        }
        if (mark == null) {
          _marks.remove(chat);
        } else {
          _marks[chat] = mark;
        }
        return;
      case ChatModelGone(:final chat):
        _listed.remove(chat);
        _marks.remove(chat);
        final asked = _modelReads.reading(chat) || _answers.containsKey(chat);
        _modelReads.drop(chat);
        _answers.remove(chat);
        _left.remove(chat);
        _fills.remove(chat);
        _fillReads.drop(chat);
        _leftReads.drop(chat);
        _fromBefore.remove(chat);
        ref.read(_currentProvider.notifier).remove(chat);
        _drop(chat);
        // One gone as the listing goes on leaves it, as one whose model
        // the server couldn't build.
        if (_listing case final listing?) {
          _listing = [
            for (final each in listing)
              if (each != chat) each,
          ];
          _come.remove(chat);
          _listedIfAll();
        }
        if (asked) _readArchived(chat);
      case ChatThreadChanged(
        :final chat,
        change: final changed,
        :final follows,
      ):
        _heardDraft(chat, changed.draft);
        _change(chat, (model) => _following(_changed(model, changed), follows));
      case ChatTurnMoved(
        :final chat,
        :final turn,
        :final fillKey,
        :final follows,
      ):
        _change(chat, (model) {
          final held = _following(
            _held(model.withTurn(turn, fillKey: fillKey)),
            follows,
          );
          _letGo(chat, model, held);
          _letGoComing(chat, model, held);
          return held;
        });
      case ChatDecisionChanged(:final chat, :final decision):
        _change(
          chat,
          (model) => model.copyWith(
            decisions: {...model.decisions, decision.decision.id: decision},
          ),
        );
      // What moved of one it holds as its card (S527; chat-open/p2 A)
      // takes its place, moved; one it doesn't hold, let go meanwhile,
      // moves nothing.
      case ChatDecisionMoved(:final chat, :final move):
        _change(chat, (model) {
          final held = model.decisions[move.id];
          if (held == null) return model;
          return model.copyWith(
            decisions: {...model.decisions, move.id: held.moved(move)},
          );
        });
      case ChatPageMoved(:final chat, :final move, :final follows):
        _change(chat, (model) {
          final held = model.pages[move.id];
          if (held == null) return model;
          return _pageChanged(chat, model, held.moved(move), follows);
        });
      case ChatPageChanged(:final chat, :final page, :final follows):
        _change(chat, (model) => _pageChanged(chat, model, page, follows));
      case ChatStateChanged(:final chat, state: final changed):
        _change(
          chat,
          (model) => model.copyWith(
            state: changed,
            follows: _came(model.follows, ModelPart.state),
          ),
        );
      case ChatFollows(
        :final chat,
        :final follows,
        before: null,
        fillKey: null,
      ):
        // It only shrinks: a part held from before, which its model came
        // whole again without ([_keeping]), stays in.
        _change(chat, (model) {
          final now = model.copyWith(
            follows: model.follows.intersection(follows),
          );
          _comingIn(now);
          return now;
        });
      case ChatFollows(
        :final chat,
        :final follows,
        :final before,
        :final fillKey,
      ):
        if (!follows.contains(ModelPart.records)) {
          ref.read(historyHeldProvider.notifier).recordsIn(chat, (
            before: before,
            fillKey: fillKey,
          ));
        }
      case ChatThreadsChanged(:final chat, :final threads):
        _change(
          chat,
          (model) => model.copyWith(
            threads: threads,
            follows: _came(model.follows, ModelPart.threads),
          ),
        );
      case ChatAnsweredChanged(:final chat, :final answered):
        _change(chat, (model) => model.copyWith(answered: answered));
      case ChatCaughtUp(:final chat, :final caughtUp):
        _change(chat, (model) => model.copyWith(caughtUp: caughtUp));
      // Its goal and its loop, as each stands now (S531).
      case ChatGoalChanged(:final chat, :final goal, :final loop):
        _change(chat, (model) => model.withGoal(goal, loop));
      case ChatModelsDropped():
        // Its listing is over: a chat you open from now on waits for the
        // next one, since an answer would name a copy that only the stream
        // that went would have brought (S728).
        _listing = null;
        _come.clear();
        _asKept = false;
        // What came to a chat since isn't there to read, but to an archived
        // one, which no stream lists.
        ref.read(_currentProvider.notifier).keepOnly(switch (_opened) {
          (:final chat, archived: true)? => chat,
          _ => null,
        });
        // Each model held is from before now, but an archived chat's, which
        // no stream brings.
        _fromBefore.addAll([
          for (final chat in state.keys)
            if (_opened != (chat: chat, archived: true)) chat,
        ]);
        // A read on its way may not fit the models that come whole again.
        _fillReads.dropAll();
        _byThemselves.clear();
        // One read by itself stands until the next stream's copy, which is
        // the newer. One still on its way is let go, since no stream would
        // bring its other parts, and is read again as the next lists it
        // (S728).
        _answers.clear();
        final asked = switch (_opened) {
          (:final chat, archived: _)? when _modelReads.reading(chat) => chat,
          _ => null,
        };
        _modelReads.dropAll();
        if (asked != null) _readArchived(asked);
        // Nothing is caught up while the stream is away, each model kept
        // until its own comes whole again (S301).
        if (state.values.any((model) => model.caughtUp)) {
          state = {
            for (final MapEntry(key: chat, value: model) in state.entries)
              chat: _listed.contains(chat)
                  ? model.copyWith(caughtUp: false)
                  : model,
          };
        }
      case ChatFillRead():
      case ChatModelReading():
      case ChatModelFailed():
    }
    if (!_catching) _changes.add(told);
  }

  /// Whether [change] waits behind the model of its chat read by itself with
  /// its messages first ([_answers]): what the stream brings of the chat
  /// from its copy on, a model come whole or the word that the one held
  /// stands, until it says, by the answer's key, that the copy holds every
  /// message the answer does, which then takes its place.
  bool _standsBehind(ChatModelChange change) {
    final chat = switch (change) {
      ChatModelWhole(:final model) => model.chat,
      ChatModelHeld(:final chat) ||
      ChatThreadChanged(:final chat) ||
      ChatTurnMoved(:final chat) ||
      ChatDecisionChanged(:final chat) ||
      ChatDecisionMoved(:final chat) ||
      ChatPageChanged(:final chat) ||
      ChatPageMoved(:final chat) ||
      ChatStateChanged(:final chat) ||
      ChatThreadsChanged(:final chat) ||
      ChatAnsweredChanged(:final chat) ||
      ChatCaughtUp(:final chat) ||
      ChatGoalChanged(:final chat) ||
      ChatFollows(:final chat) => chat,
      _ => null,
    };
    final answer = _answers[chat];
    if (chat == null || answer == null) return false;
    if (change case ChatFollows(
      :final answerKey?,
    ) when answerKey == answer.key) {
      _catchUp(chat, answer.copy ?? const [], kept: answer.kept);
      return false;
    }
    if (answer.copy == null &&
        change is! ChatModelWhole &&
        change is! ChatModelHeld) {
      return false;
    }
    _answers[chat] = (
      key: answer.key,
      kept: answer.kept,
      copy: [...?answer.copy, change],
    );
    return true;
  }

  /// The stream's [copy] of [chat], its model and what changed since, holds
  /// every message of the one read by itself, and takes its place in one
  /// step: its thread hears of it once, whole, so that no message it shows
  /// goes and comes back. A copy that starts at the word that the model held
  /// stands is of [kept], the one held then.
  void _catchUp(
    ChatId chat,
    List<ChatModelChange> copy, {
    required ChatModel? kept,
  }) {
    _answers.remove(chat);
    _catching = true;
    try {
      if (kept != null && copy.firstOrNull is ChatModelHeld) {
        _put(kept);
      }
      copy.forEach(_take);
    } finally {
      _catching = false;
    }
    if (state[chat] case final model? when copy.isNotEmpty) {
      _heardDraft(chat, model.draft);
      _changes.add(ChatModelWhole(model));
    }
    // What the chat leaves out, its threads' (S94), goes to them, and what
    // went from them.
    for (final change in copy) {
      if (change case ChatThreadChanged(
        change: ThreadChange(
          :final threaded,
          :final answers,
          :final gone,
          :final pulled,
        ),
      ) when threaded.isNotEmpty || gone.isNotEmpty || pulled.isNotEmpty) {
        _changes.add(
          ChatThreadChanged(
            chat,
            ThreadChange(
              threaded: threaded,
              answers: answers,
              gone: gone,
              pulled: pulled,
            ),
          ),
        );
      }
    }
  }

  /// [chat]'s model with [change], once the store holds it, which the
  /// server tells what changed in it after it (S154).
  void _change(ChatId chat, ChatModel Function(ChatModel model) change) {
    if (state[chat] case final model?) _put(change(model));
  }

  /// Holds [model] as its chat's. A member's fill key that moved, its turn
  /// moving on or its view, lets go of the fill read for the key before, and
  /// of its read on its way (A170).
  void _put(ChatModel model) {
    final chat = model.chat;
    final was = state[chat];
    if (was?.fillKey != model.fillKey) {
      _fills.remove(chat);
      _fillReads.drop(chat);
    }
    if (!identical(was?.pages, model.pages)) _pagesTold++;
    state = {...state, chat: model};
  }

  /// Lets [chat]'s model go, and what its history held.
  void _drop(ChatId chat) {
    if (!state.containsKey(chat)) return;
    _keepOnly({...state}..remove(chat));
  }

  /// Holds [models] alone of those held: a chat that leaves lets what its
  /// history held go.
  void _keepOnly(Map<ChatId, ChatModel> models) {
    _pagesTold++;
    _fills.removeWhere((chat, _) => !models.containsKey(chat));
    final left = ref.read(leftKeptProvider);
    for (final chat in state.keys) {
      if (!models.containsKey(chat)) left.opened((chat: chat, thread: null));
    }
    state = models;
    ref.read(historyHeldProvider.notifier).keepOnly(models);
  }

  /// The decisions and pages [was], [chat]'s model, held that [now] lets
  /// go, as its turn moved on or it came whole again: what its thread drew
  /// of them is its history now, whose cards draw them as a page of
  /// history read does.
  void _letGo(ChatId chat, ChatModel was, ChatModel now) {
    if (identical(was.decisions, now.decisions) &&
        identical(was.pages, now.pages)) {
      return;
    }
    ref
        .read(historyHeldProvider.notifier)
        .hold(
          chat,
          decisions: {
            for (final MapEntry(:key, :value) in was.decisions.entries)
              if (!now.decisions.containsKey(key)) key: value,
          },
          pages: {
            for (final MapEntry(:key, :value) in was.pages.entries)
              if (!now.pages.containsKey(key)) key: value,
          },
        );
  }

  /// What [was]'s turn pointed at while its model's records were on their
  /// way, which [now]'s no longer holds: its thread still draws their
  /// cards, which stay on their way with them ([HistoryHeld.leftComing]).
  void _letGoComing(ChatId chat, ChatModel was, ChatModel now) {
    if (!was.follows.contains(ModelPart.records)) return;
    final had = recordsOf(was.turn.items);
    final holds = recordsOf(now.turn.items);
    ref.read(historyHeldProvider.notifier).leftComing(chat, (
      decisions: had.decisions.difference(holds.decisions),
      pages: had.pages.difference(holds.pages),
    ));
  }

  /// Once [model]'s records are all in, what its turn let go of on their
  /// way is in too, unless it's being read ([_readLeft]): a card of it whose
  /// record didn't come draws as one whose record is gone.
  void _comingIn(ChatModel model) {
    if (model.follows.contains(ModelPart.records) ||
        _leftReads.reading(model.chat)) {
      return;
    }
    ref.read(historyHeldProvider.notifier).leftComingIn(model.chat);
  }

  /// [chat]'s model came in the listing under way, if there's one, or the
  /// word that it stands as held.
  void _comes(ChatId chat) {
    if (_listing case final listing?) {
      // A chat listed as the listing goes on joins it, as the server
      // builds its model after those it listed.
      if (!listing.contains(chat)) _listing = [...listing, chat];
      _come.add(chat);
      _listedIfAll();
    }
  }

  /// Ends the listing under way once every chat it lists has its model.
  void _listedIfAll() {
    if (_listing case final listing? when listing.every(_come.contains)) {
      _listedAll();
    }
  }

  /// The listing under way has all its models, each held as it came: the
  /// chats it doesn't list leave, but the chat open now whose model was
  /// read by itself, and where you left a chat that left the list goes.
  void _listedAll() {
    final listing = _listing ?? const <ChatId>[];
    _listing = null;
    _come.clear();
    _pagesTold++;
    _listed
      ..clear()
      ..addAll(listing);
    // Their turns have the last word on a Start fresh of yours that the
    // server answered, or whose answer was lost (A426).
    heardFreshLines(ref.read(actsProvider.notifier), {
      for (final chat in listing) chat: ?state[chat],
    }, relisted: true);
    final opened = _opened;
    bool stays(ChatId chat) =>
        _listed.contains(chat) ||
        chat == opened?.chat &&
            (opened!.archived || _byThemselves.contains(chat));
    if (state.keys.every(stays)) return;
    _keepOnly({
      for (final MapEntry(key: chat, value: model) in state.entries)
        if (stays(chat)) chat: model,
    });
    _left.removeWhere((chat, _) => !state.containsKey(chat));
    _fromBefore.removeWhere((chat) => !state.containsKey(chat));
  }

  /// [model] with [change], as the server's model takes it (S154): its turn
  /// with each item, which it puts in place as it's read ([GrowingTurn]);
  /// and its draft, its map's change and its history's expiry.
  static ChatModel _changed(ChatModel model, ThreadChange change) {
    final turns =
        change.items.isNotEmpty ||
        change.gone.isNotEmpty ||
        change.pulled.isNotEmpty ||
        change.answers.isNotEmpty;
    // A decision or a page the items hold newly comes after them (S523),
    // and none is let go here: only a turn that moved on lets them go
    // ([_held]).
    return model.copyWith(
      turn: turns ? GrowingTurn.after(model.turn, change) : null,
      draft: change.draft,
      map: switch (change.map) {
        final changed? => (model.map ?? const ChatMap()).changedFrom(
          changed.first,
          changed.map,
        ),
        null => null,
      },
      expiry: change.expiry,
      follows: _came(
        _came(model.follows, change.map == null ? null : ModelPart.map),
        change.expiry == null ? null : ModelPart.historyExpiry,
      ),
    );
  }

  /// [model] with [page], one of its pages as it stands now, whole or
  /// moved, and [follows] on their way after it: one of the chat's own that
  /// left it, dropped or taken by another, told once more, goes unless its
  /// turn holds its card or a line (S166). One the turn is about to hold
  /// comes before what holds it, and stays.
  ChatModel _pageChanged(
    ChatId chat,
    ChatModel model,
    ChatPageState page,
    Set<ModelPart> follows,
  ) {
    final id = page.page.id;
    final left =
        _isOwn(chat, model.pages[id]) &&
        !_isOwn(chat, page) &&
        !_turnHolds(model.turn, id);
    if (!left) {
      return _following(
        model.copyWith(pages: {...model.pages, id: page}),
        follows,
      );
    }
    final held = _following(
      model.copyWith(pages: {...model.pages}..remove(id)),
      follows,
    );
    _letGo(chat, model.copyWith(pages: {...model.pages, id: page}), held);
    return held;
  }

  /// [model] with its records on their way too, when [follows], what a
  /// turn, new items or a page that moved name on their way after them,
  /// names them (S523): the records their new cards and questions point
  /// at, whose cards stand as bars till they come, as a model's do. The
  /// other parts it names are its model's, on their way since it came,
  /// which only a model says, and only shrink: one its model come again
  /// kept from the one before stays in ([_keeping]).
  static ChatModel _following(ChatModel model, Set<ModelPart> follows) =>
      !follows.contains(ModelPart.records) ||
          model.follows.contains(ModelPart.records)
      ? model
      : model.copyWith(
          follows: Set.unmodifiable({...model.follows, ModelPart.records}),
        );

  /// [follows] with [part] come, which its own change brings (S511); as
  /// it was for none.
  static Set<ModelPart> _came(Set<ModelPart> follows, ModelPart? part) =>
      part != null && follows.contains(part)
      ? Set.unmodifiable({...follows}..remove(part))
      : follows;

  /// [whole], a model come whole again, with what [was] held of the parts
  /// it names on their way (S511): each view shows what it had, none
  /// included, until what changed comes (loading.md), so a part [was] had
  /// in isn't on its way to it. Its records it let go of stand in the
  /// history held ([_letGo]), where its cards still find them; those its
  /// turn holds now are on their way. So with each part that stands
  /// [asHeld], which none comes in the place of (A460).
  static ChatModel _keeping(
    ChatModel was,
    ChatModel whole, {
    Set<ModelPart> asHeld = const {},
  }) {
    bool keeps(ModelPart part) =>
        whole.follows.contains(part) || asHeld.contains(part);
    return whole.copyWith(
      map: keeps(ModelPart.map) ? was.map : null,
      state: keeps(ModelPart.state) ? was.state : null,
      threads: keeps(ModelPart.threads) ? was.threads : null,
      expiry: keeps(ModelPart.historyExpiry) ? was.expiry : null,
      follows: {
        for (final part in whole.follows)
          if (part == ModelPart.records || was.follows.contains(part)) part,
      },
    );
  }

  /// [was], a chat's model that stands as held (A460), with what [held]
  /// tells of it as it stands now: its draft, the threads answered, its goal
  /// and loop, its history's expiry and whether the server is caught up with
  /// it, each as it was when it's the same, so that nothing draws again.
  /// Each part on its way shows what [was] had of it, as a model come whole
  /// again does ([_keeping]).
  static ChatModel _standing(ChatModel was, ChatModelHeld held) => was
      .withGoal(held.goal, held.loop)
      .copyWith(
        draft: held.draft,
        answered: listEquals(was.answered, held.answered)
            ? null
            : held.answered,
        expiry: held.expiry,
        caughtUp: held.caughtUp,
        follows: was.follows.intersection(held.follows),
      );

  /// Whether [held] is a page [chat] holds, which its agent hasn't
  /// dropped, as its row last told says (S166).
  static bool _isOwn(ChatId chat, ChatPageState? held) =>
      held != null && held.page.chat == chat && !held.page.dropped;

  /// Whether [turn] holds a card or a line of page [id].
  static bool _turnHolds(ThreadPage turn, PageId id) => turn.items.any(
    (item) => switch (item) {
      PageCard(:final page) || PageLine(:final page) => page == id,
      _ => false,
    },
  );

  /// [model] with the decisions and pages it no longer holds let go: a
  /// model's are its turn's, then every page its chat holds that its agent
  /// hasn't dropped, as their rows last told say, and their questions
  /// (S166).
  static ChatModel _held(ChatModel model) {
    final turn = recordsOf(model.turn.items);
    final decisions = turn.decisions;
    final pages = <PageId>{
      for (final MapEntry(:key, :value) in model.pages.entries)
        if (_isOwn(model.chat, value)) key,
      ...turn.pages,
    };
    for (final page in model.pages.values) {
      if (pages.contains(page.page.id)) decisions.addAll(page.questions);
    }
    if (model.decisions.keys.every(decisions.contains) &&
        model.pages.keys.every(pages.contains)) {
      return model;
    }
    return model.copyWith(
      decisions: {
        for (final MapEntry(:key, :value) in model.decisions.entries)
          if (decisions.contains(key)) key: value,
      },
      pages: {
        for (final MapEntry(:key, :value) in model.pages.entries)
          if (pages.contains(key)) key: value,
      },
    );
  }

  /// [draft], what you're writing in [chat] as the server keeps it, goes to
  /// its composer, which takes it unless you wrote since (SPEC §6), and to
  /// its staged tab: from the store, for every chat in the list, so that a
  /// chat's draft is in its box from its first frame. A copy taken in one
  /// step ([_catchUp]) tells its last alone.
  void _heardDraft(ChatId chat, ChatDraft? draft) {
    if (draft == null || _catching) return;
    ref.read(draftSyncProvider).heard(chat, draft);
    ref.read(stagedProvider.notifier).heard(chat, draft);
  }
}

/// The whole of an item of [ChatId]'s that its model or a page of its
/// history holds cut, read from where it is ([ThreadItem.wholeAt]) as it
/// opens, and kept while what opened it shows (S154).
final wholeItemProvider = FutureProvider.autoDispose
    .family<ThreadItem, (ChatId, String)>(
      (ref, of) => ref.read(backendProvider).item(of.$1, of.$2),
      retry: (_, _) => null,
    );

/// [ChatId]'s message by its item's id, [String], whole (A626): asked for
/// where a reply you began is on one the pages this window holds don't have,
/// and kept while its card shows. One asked for with no connection is asked
/// for again as the chat comes back after the drop.
final chatMessageProvider = FutureProvider.autoDispose
    .family<ThreadItem, (ChatId, String)>((ref, of) async {
      final (chat, id) = of;
      var failed = false;
      final comes = ref
          .read(chatModelsProvider.notifier)
          .changesOf(chat)
          .where(
            (change) => change is ChatModelWhole || change is ChatModelHeld,
          )
          .listen((_) {
            if (failed) ref.invalidateSelf();
          });
      ref.onDispose(comes.cancel);
      try {
        return await ref.read(backendProvider).message(chat, id);
      } catch (_) {
        failed = true;
        rethrow;
      }
    }, retry: (_, _) => null);

/// The lines a run's rest stands for (A170; [RunRest]), read as its run
/// shows them all, as a cut item reads its whole as it opens
/// ([wholeItemProvider]), a page at a time (S598), and kept while the run
/// shows them: of [ChatId]'s history, from the rest's cursor back, the
/// newest page as it opens and each before it as it's asked for
/// ([RunRestReader.readOn]), until one holds the first of its places.
final runRestProvider = NotifierProvider.autoDispose
    .family<RunRestReader, RestLines, RestRead>(RunRestReader.new);

/// What [runRestProvider] has read of a rest's lines.
@immutable
class RestLines {
  const RestLines({
    this.lines = const [],
    this.reading = false,
    this.whole = false,
    this.failed,
  });

  /// Those read, the oldest first, each call with what its result
  /// answered it: of the pages read, the lines of its run in its places
  /// (A174), or, a rest a server before S238 sent, with no places, from
  /// its first line, by its id, up to the run's line after it, else to the
  /// cursor's end. No thinking.
  final List<ThreadItem> lines;

  /// Whether a page of them is on its way.
  final bool reading;

  /// Whether they're all read: a page reached the first of them, or the
  /// chat's start.
  final bool whole;

  /// Why the last page asked for failed, until it's asked for again.
  final Object? failed;
}

/// Reads a rest's lines a page at a time ([runRestProvider]), each as it's
/// asked for ([readOn]), the newest first: what shows the rest asks, once
/// it may read (`ThumbHeld`).
class RunRestReader extends Notifier<RestLines> {
  RunRestReader(this.of);

  final RestRead of;

  /// What the pages read answered, by what they answer: an older page's
  /// lines are answered by what came after them, on a page read before.
  final _answers = <String, CliAnswer>{};

  /// Where the next page ends; null once they're all read.
  String? _before;

  @override
  RestLines build() {
    _answers.clear();
    _before = of.cursor;
    return const RestLines();
  }

  /// Reads the newest page, or the page before those read, unless one is
  /// on its way or they're all read; one that failed, again.
  void readOn() {
    if (state.reading || state.whole) return;
    state = RestLines(lines: state.lines, reading: true);
    unawaited(_read());
  }

  /// Whether [item] is the first of the rest's lines, or one of its run
  /// before them: what the reads go back to.
  bool _reaches(ThreadItem item) => switch ((of.run, of.from)) {
    (final run?, final from?) =>
      item.runId == run && (item.runAt ?? from + 1) <= from,
    _ => item.id == of.firstId,
  };

  Future<void> _read() async {
    final before = _before;
    if (before == null) return;
    final ChatHistory history;
    try {
      history = await ref.read(backendProvider).history(of.chat, before);
    } catch (error) {
      // A run that folded, or whose rest changed, reads no more.
      if (!ref.mounted) return;
      state = RestLines(lines: state.lines, failed: error);
      return;
    }
    if (!ref.mounted) return;
    ref
        .read(historyHeldProvider.notifier)
        .read(of.chat, history, key: (before: before, fillKey: null));
    _answers.addAll(history.page.answers);
    final whole =
        history.page.before == null || history.page.items.any(_reaches);
    _before = whole ? null : history.page.before;
    state = RestLines(
      lines: List.unmodifiable([
        ..._linesOf(history.page.items, newest: before == of.cursor),
        ...state.lines,
      ]),
      whole: whole,
    );
  }

  /// The rest's lines among [items], a page before those read, or the
  /// [newest], which ends where the run's line after it stands.
  Iterable<ThreadItem> _linesOf(
    List<ThreadItem> items, {
    required bool newest,
  }) {
    final Iterable<ThreadItem> lines;
    if ((of.run, of.from) case (final run?, final from?)) {
      lines = [
        for (final item in items)
          if (item.runId == run)
            if (item.runAt case final at?
                when at >= from && at < from + of.count)
              item,
      ];
    } else {
      final first = math.max(
        0,
        items.indexWhere((item) => item.id == of.firstId),
      );
      final to = switch (of.end) {
        final end? when newest => items.indexWhere((item) => item.id == end),
        _ => -1,
      };
      lines = items.sublist(first, to < first ? items.length : to);
    }
    return [
      for (final item in lines)
        if (item is! Thinking) answeredBy(item, _answers),
    ];
  }
}

/// What [runRestProvider] reads of a rest of [chat]: its run's places,
/// [count] of them from [from], from its [cursor] back; or, with no
/// places, from its line [firstId] up to the run's line [end].
typedef RestRead = ({
  ChatId chat,
  String? run,
  int? from,
  int count,
  String firstId,
  String cursor,
  String? end,
});

/// What the pages of each chat's history you read hold (S154), by the
/// chat: their decisions and pages as each page brought them.
final historyHeldProvider =
    NotifierProvider<HistoryHeldStore, Map<ChatId, HistoryHeld>>(
      HistoryHeldStore.new,
    );

class HistoryHeldStore extends Notifier<Map<ChatId, HistoryHeld>> {
  @override
  Map<ChatId, HistoryHeld> build() => const {};

  /// Lets go of what the history of each chat but [chats] held: the store
  /// of the chats' models tells it the chats it holds as one leaves, which
  /// lets its history's go.
  void keepOnly(Map<ChatId, Object?> chats) {
    if (state.keys.every(chats.containsKey)) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (chats.containsKey(key)) key: value,
    };
  }

  /// Lets go of what [chat]'s history held, which its pages bring again as
  /// they're read again.
  void forget(ChatId chat) {
    if (!state.containsKey(chat)) return;
    state = {...state}..remove(chat);
  }

  /// Takes what [history], a page of [chat]'s history, holds, and, read
  /// as [key] says, by [pieces] or not (S598), with its records on their
  /// way, what they'll be: what its items point at, until the stream tells
  /// them in ([recordsIn]), unless it told them in already. One that
  /// brings its records whole ends those a read of it before had on their
  /// way.
  void read(
    ChatId chat,
    ChatHistory history, {
    HistoryKey? key,
    bool pieces = false,
  }) {
    hold(chat, decisions: history.decisions, pages: history.pages);
    if (key == null) return;
    final held = state[chat] ?? const HistoryHeld();
    if (!history.follows.contains(ModelPart.records)) {
      if (held.coming.containsKey(key)) recordsIn(chat, key);
      return;
    }
    state = {
      ...state,
      chat: held.told.contains(key)
          ? held.copyWith(told: {...held.told}..remove(key))
          : held.copyWith(
              coming: {...held.coming, key: recordsOf(history.page.items)},
              byPieces: pieces
                  ? {...held.byPieces, key}
                  : ({...held.byPieces}..remove(key)),
            ),
    };
  }

  /// Keeps [records], which [chat]'s turn let go of as it moved on while
  /// its model's were on their way, on their way with them.
  void leftComing(ChatId chat, Records records) {
    if (records.decisions.isEmpty && records.pages.isEmpty) return;
    final held = state[chat] ?? const HistoryHeld();
    final was = held.leftComing;
    state = {
      ...state,
      chat: held.copyWith(
        leftComing: () => (
          decisions: {...?was?.decisions, ...records.decisions},
          pages: {...?was?.pages, ...records.pages},
        ),
      ),
    };
  }

  /// [chat]'s model's records are all in, and with them what its turn let
  /// go of on their way ([leftComing]).
  void leftComingIn(ChatId chat) {
    final held = state[chat];
    if (held?.leftComing == null) return;
    state = {...state, chat: held!.copyWith(leftComing: () => null)};
  }

  /// The records of the page of [chat]'s history [key] says are all in,
  /// as the stream tells it (S511; [ChatFollows]): its cards whose record
  /// didn't come draw as one whose record is gone. Told before the page
  /// came, it's kept for the page.
  void recordsIn(ChatId chat, HistoryKey key) {
    final held = state[chat] ?? const HistoryHeld();
    state = {
      ...state,
      chat: held.coming.containsKey(key)
          ? held.copyWith(
              coming: {...held.coming}..remove(key),
              byPieces: {...held.byPieces}..remove(key),
            )
          : held.copyWith(told: {...held.told, key}),
    };
  }

  /// Holds [decisions] and [pages] for [chat]'s history: of a page of it
  /// read, or let go by its model as its turn moved on.
  void hold(
    ChatId chat, {
    Map<DecisionId, ChatDecision> decisions = const {},
    Map<PageId, ChatPageState> pages = const {},
  }) {
    if (decisions.isEmpty && pages.isEmpty) return;
    final held = state[chat] ?? const HistoryHeld();
    state = {
      ...state,
      chat: held.copyWith(
        decisions: {...held.decisions, ...decisions},
        pages: {...held.pages, ...pages},
      ),
    };
  }
}

/// Decision [DecisionId] as [ChatId]'s thread draws its card or a line of
/// yours on it: as the chat's model holds it, or a page of its history you
/// read, its row kept current by the decisions' list; null while neither
/// holds it.
final chatDecisionProvider = Provider.autoDispose
    .family<ChatDecision?, (ChatId, DecisionId)>((ref, of) {
      final (chat, id) = of;
      // As your acts on their way make it, as the window's list of them
      // does (A425): a card you answer folds in the frame you answer it,
      // and stays folded until the place it's read from, [on], tells it.
      ChatDecision acted(
        ChatDecision held,
        ActsOn<Decision> on,
        ActsOn<DecisionViewOf> onView,
      ) {
        final made = actedOn(ref, on, id, held.decision);
        final (id: _, :view) = actedOn(ref, onView, id, (
          id: id,
          view: held.view,
        ));
        return identical(made, held.decision) && identical(view, held.view)
            ? held
            : ChatDecision(made, view);
      }

      final held = ref.watch(
        chatModelsProvider.select((models) => models[chat]?.decisions[id]),
      );
      if (held != null) {
        return acted(held, chatDecisionActs, chatDecisionViewActs);
      }
      final read = ref.watch(
        historyHeldProvider.select((held) => held[chat]?.decisions[id]),
      );
      if (read == null) return null;
      final row = ref.watch(
        decisionsProvider.select(
          (decisions) =>
              decisions.value?.where((each) => each.id == id).firstOrNull,
        ),
      );
      return row == null || row == read.decision
          ? acted(read, decisionActs, decisionViewActs)
          : ChatDecision(row, read.view);
    });

/// Whether [ModelPart] of [ChatId]'s model is on its way, with none of it
/// held meanwhile (S511; chat-open/p1 A): its view says so until it comes,
/// never that there is none (loading.md, *No empty state before the view
/// knows*).
final partComingProvider = Provider.autoDispose
    .family<bool, (ChatId, ModelPart)>((ref, of) {
      final (chat, part) = of;
      return ref.watch(
        chatModelProvider(
          chat,
        ).select((model) => model?.follows.contains(part) ?? false),
      );
    });

/// The records [ChatId]'s cards and lines point at that are on their way
/// (S511; chat-open/p1 A): its turn's while its model, or a turn, new
/// items or a page that came since (S523), names them to come
/// ([ModelPart.records]), with what its turn let go of meanwhile, and
/// those of each page of its history read whose records are. Read once
/// for all its cards, and again only as its turn changes or a page comes
/// or ends, never as each record comes.
final _recordsComingProvider = Provider.autoDispose.family<Records, ChatId>((
  ref,
  chat,
) {
  final turn = ref.watch(
    chatModelProvider(chat).select(
      (model) => model != null && model.follows.contains(ModelPart.records)
          ? model.turn.items
          : null,
    ),
  );
  final history = ref.watch(
    historyHeldProvider.select((held) => held[chat]?.coming),
  );
  final left = ref.watch(
    historyHeldProvider.select((held) => held[chat]?.leftComing),
  );
  final coming = [
    if (turn != null) recordsOf(turn),
    ?left,
    ...?history?.values,
  ];
  return (
    decisions: {for (final records in coming) ...records.decisions},
    pages: {for (final records in coming) ...records.pages},
  );
});

/// Whether decision [DecisionId]'s record, which a card of [ChatId]'s
/// thread points at, is on its way: what brought the card, the chat's
/// model or a page of its history read, still names its records to come.
/// Once neither does, a card whose record didn't come draws as one whose
/// record is gone.
final decisionComingProvider = Provider.autoDispose
    .family<bool, (ChatId, DecisionId)>((ref, of) {
      final (chat, id) = of;
      return ref.watch(
        _recordsComingProvider(
          chat,
        ).select((coming) => coming.decisions.contains(id)),
      );
    });

/// Whether page [PageId]'s record, which a card of [ChatId]'s thread
/// points at, is on its way, as [decisionComingProvider] says a
/// decision's is.
final pageComingProvider = Provider.autoDispose.family<bool, (ChatId, PageId)>((
  ref,
  of,
) {
  final (chat, id) = of;
  return ref.watch(
    _recordsComingProvider(chat).select((coming) => coming.pages.contains(id)),
  );
});

/// Page [PageId] as [ChatId]'s thread draws its card: as the chat's model
/// holds it, or a page of its history you read, its row kept current by
/// the pages' list; null while neither holds it.
final chatPageProvider = Provider.autoDispose
    .family<ChatPageState?, (ChatId, PageId)>((ref, of) {
      final (chat, id) = of;
      final held = ref.watch(
        chatModelsProvider.select((models) => models[chat]?.pages[id]),
      );
      if (held != null) return actedOn(ref, chatPageActs, id, held);
      final read = ref.watch(
        historyHeldProvider.select((held) => held[chat]?.pages[id]),
      );
      if (read == null) return null;
      final row = ref.watch(
        agentPagesProvider.select(
          (pages) => pages.value?.where((each) => each.id == id).firstOrNull,
        ),
      );
      return row == null || row == read.page
          ? read
          : ChatPageState(
              row,
              view: read.view,
              questions: read.questions,
              review: read.review,
            );
    });
