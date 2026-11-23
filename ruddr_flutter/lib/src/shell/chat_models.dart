import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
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
/// its top down, as a page, its turn's items too, and where the view stood.
@immutable
class ChatLeft {
  const ChatLeft(this.page, this.place);

  final ThreadPage page;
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

  /// The models of a listing under way: the chats it lists, those listed
  /// since among them and those gone since not, and the models come so
  /// far, each with what changed in it since, which take the place of those
  /// held once all have come.
  List<ChatId>? _listing;
  final _coming = <ChatId, ChatModel>{};

  /// Where you left each chat, as its thread last told it.
  final _left = <ChatId, ChatLeft>{};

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
    _coming.clear();
    final heard = ref
        .watch(backendProvider)
        .watchModels()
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
    // A chat that leaves the list lets what its history held go.
    listenSelf((was, models) {
      if (was == null || was.keys.every(models.containsKey)) return;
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
      return;
    }
    if (!ref.mounted || read != _reads || _listed.contains(chat)) return;
    _heardDraft(chat, model.draft);
    state = {...state, chat: model};
    _changes.add(ChatModelWhole(model));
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
      ChatModelsDropped() => true,
      _ => false,
    },
  );

  /// Where you left [chat], as its thread last told it; null for a chat
  /// you haven't opened, or one that left the list since.
  ChatLeft? leftOf(ChatId chat) => _left[chat];

  /// Keeps [left] as where you left [chat], while it's listed.
  void leave(ChatId chat, ChatLeft left) {
    if (state.containsKey(chat)) _left[chat] = left;
  }

  void _take(ChatModelChange change) {
    switch (change) {
      case ChatsListed(:final chats):
        _listing = chats;
        _coming.clear();
        _listedIfAll();
      case ChatModelWhole(:final model):
        _heardDraft(model.chat, model.draft);
        if (_listing case final listing?) {
          // A chat listed as the listing goes on joins it, as the server
          // builds its model after those it listed.
          if (!listing.contains(model.chat)) {
            _listing = [...listing, model.chat];
          }
          _coming[model.chat] = model;
          _listedIfAll();
        } else {
          _listed.add(model.chat);
          if (state[model.chat] case final was?) _letGo(model.chat, was, model);
          state = {...state, model.chat: model};
        }
      case ChatModelGone(:final chat):
        _listed.remove(chat);
        _left.remove(chat);
        state = {...state}..remove(chat);
        // One gone as the listing goes on leaves it, as one whose model
        // the server couldn't build.
        if (_listing case final listing?) {
          _listing = [
            for (final each in listing)
              if (each != chat) each,
          ];
          _coming.remove(chat);
          _listedIfAll();
        }
      case ChatThreadChanged(:final chat, change: final changed):
        _heardDraft(chat, changed.draft);
        _change(chat, (model) => _changed(model, changed));
      case ChatTurnMoved(:final chat, :final turn):
        _change(chat, (model) {
          final held = _held(model.copyWith(turn: turn));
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
      case ChatModelsDropped():
    }
    _changes.add(change);
  }

  /// [chat]'s model with [change], wherever the store holds it: as the
  /// window has it, then as the listing under way does once its model came,
  /// which the server tells what changed in it after it (S154). The
  /// listing's is the newer, so of what each lets go, its copy is the one
  /// the history holds.
  void _change(ChatId chat, ChatModel Function(ChatModel model) change) {
    if (state[chat] case final model?) {
      state = {...state, chat: change(model)};
    }
    if (_coming[chat] case final model?) _coming[chat] = change(model);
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
    if (_listing case final listing? when listing.every(_coming.containsKey)) {
      _listedAll();
    }
  }

  /// The listing under way has all its models: they take the place of
  /// those held, but an archived chat's open now, and where you left a chat
  /// that left the list goes.
  void _listedAll() {
    final listing = _listing ?? const <ChatId>[];
    _listing = null;
    _listed
      ..clear()
      ..addAll(listing);
    final archived = _archived;
    for (final chat in listing) {
      if ((state[chat], _coming[chat]) case (final was?, final now?)) {
        _letGo(chat, was, now);
      }
    }
    state = {
      for (final chat in listing) chat: ?_coming[chat],
      if (archived != null && !_listed.contains(archived))
        archived: ?state[archived],
    };
    _coming.clear();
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
