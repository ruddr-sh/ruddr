import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
import 'chat_view_size.dart';
import 'draft_sync.dart';
import 'open_chat.dart';
import 'staged.dart';

/// The window's one store of its chats (A131; chat/p10 A): the model of
/// each chat in the list, as the server keeps it for the window (S154),
/// kept current from the one stream of the list alone, from the window's
/// start. A chat's thread, its cards, its draft, its map, its state and its
/// threads draw from it, so that opening a chat draws it as it stands, and
/// reads nothing.
///
/// It also keeps where you left each chat, and the decisions and pages the
/// pages of a chat's history you read hold ([ChatModels.leftOf],
/// [ChatModels.heldOf]), which the server doesn't.
final chatModelsProvider = NotifierProvider<ChatModels, Map<ChatId, ChatModel>>(
  ChatModels.new,
);

/// The chat open now when it's archived, which the store reads the model
/// of as it opens.
final _openArchivedProvider = Provider<ChatId?>((ref) {
  final open = ref.watch(openChatProvider);
  return open != null && open.archived ? open.id : null;
});

/// [chat]'s model, as the store holds it now; null while the store holds
/// none, before the list's first models come, for a chat not listed and
/// for an archived one until its model is read as it opens.
final chatModelProvider = Provider.autoDispose.family<ChatModel?, ChatId>(
  (ref, chat) => ref.watch(chatModelsProvider.select((models) => models[chat])),
);

/// The models the stream keeps current, by their chats: the store's, but
/// an archived chat's, read once as it opens, whose pages and decisions
/// stand as they did then (A138).
final liveChatModelsProvider = Provider<Map<ChatId, ChatModel>>((ref) {
  final models = ref.watch(chatModelsProvider);
  final store = ref.read(chatModelsProvider.notifier);
  return models.keys.every(store._listed.contains)
      ? models
      : {
          for (final MapEntry(:key, :value) in models.entries)
            if (store._listed.contains(key)) key: value,
        };
});

/// [chat]'s model while the stream keeps it current
/// ([liveChatModelsProvider]); null while it doesn't, as for an archived
/// chat.
final liveChatModelProvider = Provider.autoDispose.family<ChatModel?, ChatId>(
  (ref, chat) =>
      ref.watch(liveChatModelsProvider.select((models) => models[chat])),
);

/// Where you left a chat (L191): the part of its thread its view drew from
/// its top down, as a page, its turn's items too, none while none was
/// kept, and where the view stood, as it was last told, whatever page
/// stands with it (A263).
@immutable
class ChatLeft {
  const ChatLeft(this.page, this.place);

  final ThreadPage? page;
  final ThreadPlace? place;
}

/// What the pages of a chat's history you read hold, which its model
/// doesn't: their decisions and pages, as they stood as each page came
/// (S154), and those its model let go of as its turn moved on, or as it
/// came whole again, which its thread may still draw, drawn in their
/// cards until the chat leaves the list.
@immutable
class HistoryHeld {
  const HistoryHeld({this.decisions = const {}, this.pages = const {}});

  final Map<DecisionId, ChatDecision> decisions;
  final Map<PageId, ChatPageState> pages;
}

class ChatModels extends Notifier<Map<ChatId, ChatModel>> {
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

  /// The archived chat open now, whose model the store read as it opened
  /// ([Backend.model]), since the stream lists no archived chat; and how
  /// many such reads went out, a later one dropping an earlier's answer.
  ChatId? _archived;
  var _reads = 0;

  @override
  Map<ChatId, ChatModel> build() {
    final changes = _changes = StreamController.broadcast(sync: true);
    ref.onDispose(changes.close);
    _listing = null;
    _come.clear();
    // Its models' history above their turns fills this device's largest
    // view of a chat (A170).
    final heard = ref
        .watch(backendProvider)
        .watchModels(view: ref.read(largestChatViewProvider))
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
    _archived = null;
    _fills.clear();
    _fillReads.dropAll();
    listenSelf((was, models) {
      // A member's fill key that moved, its turn moving on or its view,
      // lets go of the fill read for the key before, and of its read on
      // its way (A170).
      for (final MapEntry(key: chat, value: model) in models.entries) {
        if (was?[chat]?.fillKey != model.fillKey) {
          _fills.remove(chat);
          _fillReads.drop(chat);
        }
      }
      // A chat that leaves the list lets what its history held go.
      if (was == null || was.keys.every(models.containsKey)) return;
      _fills.removeWhere((chat, _) => !models.containsKey(chat));
      ref.read(historyHeldProvider.notifier).keepOnly(models);
    });
    ref.listen(_openArchivedProvider, (_, chat) {
      unawaited(_openArchived(chat));
    }, fireImmediately: true);
    return const {};
  }

  /// [chat], an archived chat that opens, or none as it closes (S154's
  /// `chat.model`; A131): its model read once, kept while it's open, its
  /// thread drawing once it comes, nothing else read. The one open before
  /// goes, unless the stream lists it now, as once it's reopened, whose
  /// model the stream's replaces.
  Future<void> _openArchived(ChatId? chat) async {
    final was = _archived;
    if (was == chat) return;
    _archived = chat;
    final read = ++_reads;
    if (was != null && !_listed.contains(was)) {
      _left.remove(was);
      state = {...state}..remove(was);
    }
    if (chat == null || _listed.contains(chat)) return;
    await _readArchived(chat, read);
  }

  /// Reads [chat]'s model, the archived chat open now, as the store's
  /// [read]th read: its thread draws it once it comes, or says why it
  /// failed (A182), unless another read or the list took its place since.
  Future<void> _readArchived(ChatId chat, int read) async {
    _changes.add(ChatModelReading(chat));
    final ChatModel model;
    try {
      model = await ref.read(backendProvider).model(chat);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription("while reading an archived chat's model"),
        ),
      );
      if (ref.mounted && read == _reads && !_listed.contains(chat)) {
        _changes.add(ChatModelFailed(chat, error));
      }
      return;
    }
    if (!ref.mounted || read != _reads || _listed.contains(chat)) return;
    _heardDraft(chat, model.draft);
    state = {...state, chat: model};
    _changes.add(ChatModelWhole(model));
  }

  /// Reads [chat]'s model again, the archived chat open now, whose read
  /// failed (A182), unless the store holds it since.
  void readAgain(ChatId chat) {
    if (chat != _archived || state.containsKey(chat)) return;
    unawaited(_readArchived(chat, ++_reads));
  }

  /// What changes in [chat] from now on, as the store takes it: its model
  /// whole again after a listing, each change of its thread, its turn
  /// moving on, and the stream dropping.
  Stream<ChatModelChange> changesOf(ChatId chat) => _changes.stream.where(
    (change) => switch (change) {
      ChatModelWhole(:final model) => model.chat == chat,
      ChatModelGone(chat: final gone) => gone == chat,
      ChatThreadChanged(chat: final changed) => changed == chat,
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
      ref.read(historyHeldProvider.notifier).read(chat, fill);
    }
    _changes.add(ChatFillRead(chat, failed: failed));
  }

  /// Where you left [chat], as its thread last told it; null for a chat
  /// you haven't opened, or one that left the list since.
  ChatLeft? leftOf(ChatId chat) => _left[chat];

  /// Keeps [left] as where you left [chat], while it's listed.
  void leave(ChatId chat, ChatLeft left) {
    if (state.containsKey(chat)) _left[chat] = left;
  }

  /// Keeps [place] as where [chat]'s view stands, while it's listed, with
  /// what of its thread was kept with the place before: at its foot, or up
  /// its thread, as its view last told it (A263).
  void stands(ChatId chat, ThreadPlace? place) {
    if (!state.containsKey(chat)) return;
    _left[chat] = ChatLeft(_left[chat]?.page, place);
  }

  void _take(ChatModelChange change) {
    switch (change) {
      case ChatsListed(:final chats):
        _listing = chats;
        _come.clear();
        _listedIfAll();
      case ChatModelWhole(:final model):
        _heardDraft(model.chat, model.draft);
        _listed.add(model.chat);
        if (state[model.chat] case final was?) _letGo(model.chat, was, model);
        state = {...state, model.chat: model};
        if (_listing case final listing?) {
          // A chat listed as the listing goes on joins it, as the server
          // builds its model after those it listed.
          if (!listing.contains(model.chat)) {
            _listing = [...listing, model.chat];
          }
          _come.add(model.chat);
          _listedIfAll();
        }
      case ChatModelGone(:final chat):
        _listed.remove(chat);
        _left.remove(chat);
        _fills.remove(chat);
        _fillReads.drop(chat);
        state = {...state}..remove(chat);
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
      case ChatThreadChanged(:final chat, change: final changed):
        _heardDraft(chat, changed.draft);
        _change(chat, (model) => _changed(model, changed));
      case ChatTurnMoved(:final chat, :final turn, :final fillKey):
        _change(chat, (model) {
          final held = _held(model.withTurn(turn, fillKey: fillKey));
          _letGo(chat, model, held);
          return held;
        });
      case ChatDecisionChanged(:final chat, :final decision):
        _change(
          chat,
          (model) => model.copyWith(
            decisions: {...model.decisions, decision.decision.id: decision},
          ),
        );
      case ChatPageChanged(:final chat, :final page):
        _change(chat, (model) {
          final id = page.page.id;
          // One of the chat's own that left it, dropped or taken by
          // another, told once more, goes unless its turn holds its card
          // or a line (S166). One the turn is about to hold comes before
          // what holds it, and stays.
          final left =
              _isOwn(chat, model.pages[id]) &&
              !_isOwn(chat, page) &&
              !_turnHolds(model.turn, id);
          if (!left) {
            return model.copyWith(pages: {...model.pages, id: page});
          }
          final held = model.copyWith(pages: {...model.pages}..remove(id));
          _letGo(chat, model.copyWith(pages: {...model.pages, id: page}), held);
          return held;
        });
      case ChatStateChanged(:final chat, state: final changed):
        _change(chat, (model) => model.copyWith(state: changed));
      case ChatThreadsChanged(:final chat, :final threads):
        _change(chat, (model) => model.copyWith(threads: threads));
      case ChatAnsweredChanged(:final chat, :final answered):
        _change(chat, (model) => model.copyWith(answered: answered));
      case ChatCaughtUp(:final chat, :final caughtUp):
        _change(chat, (model) => model.copyWith(caughtUp: caughtUp));
      case ChatModelsDropped():
        // A read on its way may not fit the models that come whole again.
        _fillReads.dropAll();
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
    _changes.add(change);
  }

  /// [chat]'s model with [change], once the store holds it, which the
  /// server tells what changed in it after it (S154).
  void _change(ChatId chat, ChatModel Function(ChatModel model) change) {
    if (state[chat] case final model?) {
      state = {...state, chat: change(model)};
    }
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

  /// Ends the listing under way once every chat it lists has its model.
  void _listedIfAll() {
    if (_listing case final listing? when listing.every(_come.contains)) {
      _listedAll();
    }
  }

  /// The listing under way has all its models, each held as it came: the
  /// chats it doesn't list leave, but an archived chat's open now, and
  /// where you left a chat that left the list goes.
  void _listedAll() {
    final listing = _listing ?? const <ChatId>[];
    _listing = null;
    _come.clear();
    _listed
      ..clear()
      ..addAll(listing);
    final archived = _archived;
    bool stays(ChatId chat) => _listed.contains(chat) || chat == archived;
    if (state.keys.every(stays)) return;
    state = {
      for (final MapEntry(key: chat, value: model) in state.entries)
        if (stays(chat)) chat: model,
    };
    _left.removeWhere((chat, _) => !state.containsKey(chat));
  }

  /// [model] with [change], as the server's model takes it (S154): each
  /// item in its turn replacing the one with its id, or after the rest but
  /// the messages queued now, which stay last; those that went leaving it;
  /// and its draft, its map's change and its history's expiry.
  static ChatModel _changed(ChatModel model, ThreadChange change) {
    final turn = model.turn;
    final went = {...change.gone, ...change.pulled};
    final items = [
      for (final item in turn.items)
        if (!went.contains(item.id)) item,
    ];
    for (final item in change.items) {
      final at = items.indexWhere((each) => each.id == item.id);
      if (at >= 0) {
        items[at] = item;
        continue;
      }
      final queued = item is YourMessage && item.queued;
      final foot = items.lastIndexWhere(
        (each) => !(each is YourMessage && each.queued),
      );
      items.insert(queued ? items.length : foot + 1, item);
    }
    // A decision or a page comes before the items that hold it, so none is
    // let go here: only a turn that moved on lets them go ([_held]).
    return model.copyWith(
      turn: ThreadPage(
        items: List.unmodifiable(items),
        before: turn.before,
        answers: {...turn.answers, ...change.answers},
        lead: turn.lead,
      ),
      draft: change.draft,
      map: switch (change.map) {
        final changed? => (model.map ?? const ChatMap()).changedFrom(
          changed.first,
          changed.map,
        ),
        null => null,
      },
      expiry: change.expiry,
    );
  }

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
    final decisions = <DecisionId>{};
    final pages = <PageId>{
      for (final MapEntry(:key, :value) in model.pages.entries)
        if (_isOwn(model.chat, value)) key,
    };
    for (final item in model.turn.items) {
      switch (item) {
        case DecisionCard(:final decision) || DecisionLine(:final decision):
          decisions.add(decision);
        case PageCard(:final page) || PageLine(:final page):
          pages.add(page);
        default:
      }
    }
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
  /// chat's draft is in its box from its first frame.
  void _heardDraft(ChatId chat, ChatDraft? draft) {
    if (draft == null) return;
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

/// The lines a run's rest stands for (A170; [RunRest]), read as its run
/// shows them all, as a cut item reads its whole as it opens
/// ([wholeItemProvider]), and kept while the run shows them: of
/// [ChatId]'s history, the pages from the rest's cursor back to the one
/// that holds the first of its places, each call with what its result
/// answered it, and of them the lines of its run in its places (A174);
/// the decisions and pages they hold join what the history you read holds.
/// A rest a server before S238 sent, with no places, reads from its first
/// line, by its id, up to the run's line after it, else to the cursor's
/// end.
final runRestProvider = FutureProvider.autoDispose
    .family<List<ThreadItem>, RestRead>((ref, of) async {
      final backend = ref.read(backendProvider);
      final run = of.run;
      final from = of.from;
      // Whether [item] is the first of the rest's lines, or one of its run
      // before them: what the read goes back to.
      bool reaches(ThreadItem item) => run != null && from != null
          ? item.runId == run && (item.runAt ?? from + 1) <= from
          : item.id == of.firstId;
      final pages = <ChatHistory>[];
      String? before = of.cursor;
      while (before != null) {
        final history = await backend.history(of.chat, before);
        // A run that folded, or whose rest changed, reads no more.
        if (!ref.mounted) return const [];
        pages.insert(0, history);
        if (history.page.items.any(reaches)) break;
        before = history.page.before;
      }
      final held = ref.read(historyHeldProvider.notifier);
      for (final page in pages) {
        held.read(of.chat, page);
      }
      final answers = {for (final page in pages) ...page.page.answers};
      final items = [for (final page in pages) ...page.page.items];
      final List<ThreadItem> lines;
      if (run != null && from != null) {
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
          final end? => items.indexWhere((item) => item.id == end),
          null => -1,
        };
        lines = items.sublist(first, to < first ? items.length : to);
      }
      return List.unmodifiable([
        for (final item in lines)
          if (item is! Thinking) answeredBy(item, answers),
      ]);
    }, retry: (_, _) => null);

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

  /// Takes what [history], a page of [chat]'s history, holds.
  void read(ChatId chat, ChatHistory history) =>
      hold(chat, decisions: history.decisions, pages: history.pages);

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
      chat: HistoryHeld(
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
      final held = ref.watch(
        chatModelsProvider.select((models) => models[chat]?.decisions[id]),
      );
      if (held != null) return held;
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
          ? read
          : ChatDecision(row, read.view);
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
      if (held != null) return held;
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
