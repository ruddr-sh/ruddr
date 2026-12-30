import 'package:flutter/foundation.dart';

import 'answered_thread.dart';
import 'chat.dart';
import 'chat_map.dart';
import 'chat_thread.dart';
import 'decision.dart';
import 'goals.dart';
import 'page.dart';
import 'review.dart';
import 'state.dart';
import 'thread.dart';

/// A chat as the server keeps it for the window (SPEC §12.1, S154; A131):
/// what its views draw in their first frame, kept current from the one
/// stream of the list ([ChatModelChange]). Opening the chat draws it, and
/// reads nothing.
@immutable
class ChatModel {
  const ChatModel({
    required this.chat,
    required this.turn,
    this.decisions = const {},
    this.pages = const {},
    this.draft,
    this.map,
    this.state,
    this.threads = const [],
    this.live = const {},
    this.answered = const [],
    this.expiry,
    this.fillKey,
    this.caughtUp = true,
    this.goal,
    this.loop,
    this.follows = const {},
    this.answerKey,
  });

  final ChatId chat;

  /// Its foot: its newest page, the history above its turn that fills the
  /// first view of the devices' chat panel (A170) and its turn, with where
  /// the turns stand as it begins ([ThreadPage.lead]) and where the page
  /// above it ends, and after it the messages queued now, which no page
  /// holds.
  final ThreadPage turn;

  /// The decisions its [turn] holds, by a card or by a line of yours, as
  /// they stand.
  final Map<DecisionId, ChatDecision> decisions;

  /// Its pages, as they stand: those its [turn] holds, by a card or by a
  /// line, then every other page the chat holds that its agent hasn't
  /// dropped (S166), whose cards stand above the turn.
  final Map<PageId, ChatPageState> pages;

  /// What you're writing in it, with what you staged; null for none yet.
  final ChatDraft? draft;

  /// Its map, which its thread's scrollbar measures it by (S119); null for
  /// none.
  final ChatMap? map;

  /// Its state (quiet.md): each block with its newest line, and its team's
  /// units; null for none.
  final StateView? state;

  /// Its threads, in the order they were started (S94).
  final List<ChatThread> threads;

  /// What stands in each of its [threads] that no page of it holds
  /// ([isLiveOnly]), by the thread, each in the order it came, as a reply you
  /// queued there: the chat's own [turn] leaves it out, and a thread that opens,
  /// or opens again, starts with it (A739). None for a thread with none.
  final Map<ChatThreadId, List<ThreadItem>> live;

  /// The threads where its agent answered words of yours, and you haven't
  /// read its answer (S356; threads.md, *A reply to your note says where it
  /// is*), the newest answer first: the bar over its box names each.
  final List<AnsweredThread> answered;

  /// When Claude starts deleting its history; null until the server says.
  final HistoryExpiry? expiry;

  /// The fill its [turn] leaves out, the history above it that fills the
  /// view, by the key the server issued it with: a team member's chat,
  /// whose fill the server doesn't keep (A170; the owner, 2026-11-27,
  /// 22:40), which its thread reads as it opens ([Backend.fill]), taking
  /// only a reply for this key. Null when its [turn] holds its fill, or
  /// has none to hold.
  final String? fillKey;

  /// Whether the server is caught up with it (S301; startup.md, *A message
  /// is on its way until a caught-up server confirms or refuses it*): its
  /// live agent's tail follows its transcript, or it has none; and its
  /// stream runs, as none is while it's dropped. While it isn't, a message
  /// of yours waits for its copy with no clock running. A server before
  /// S301 says nothing, which is caught up.
  final bool caughtUp;

  /// Its goal and its loop, as each stands (S531; goals.md, *It stands on
  /// the box's head*): null for none, and from a server before S531. Each
  /// change comes as its own ([ChatGoalChanged]).
  final ChatGoal? goal;
  final ChatLoop? loop;

  /// Its parts that come after it on the stream, each as its own change
  /// once it's read (S511; chat-open/p1 A; chat.md, *It opens on its
  /// items, and each card's record comes on its own*): a part empty here
  /// and named is on its way, as an empty list of threads or no screen,
  /// and one empty and not named is none. Told again as its own change
  /// each time it shrinks ([ChatFollows]); a part's own change takes it
  /// out. Empty once all have come, and from a server before S511.
  final Set<ModelPart> follows;

  /// On a model read by itself with its messages first alone (S728;
  /// [Backend.model]): the key by which the stream says that its own copy of
  /// the chat holds every message this one does ([ChatFollows.answerKey]).
  /// No change of it carries the key on: what holds the model keeps it.
  final String? answerKey;

  /// Whether its [turn] holds its agent's message [id], which came at
  /// [cameAt], or one its agent wrote after it: those come in their order.
  /// What else stands under them says nothing of them, as a message of yours
  /// that waits, which the server reads apart from them.
  bool holds(String id, {required DateTime cameAt}) => turn.items.reversed.any(
    (item) =>
        item.id == id || item is AgentMessage && !item.at.isBefore(cameAt),
  );

  ChatModel copyWith({
    ThreadPage? turn,
    Map<DecisionId, ChatDecision>? decisions,
    Map<PageId, ChatPageState>? pages,
    ChatDraft? draft,
    ChatMap? map,
    StateView? state,
    List<ChatThread>? threads,
    Map<ChatThreadId, List<ThreadItem>>? live,
    List<AnsweredThread>? answered,
    HistoryExpiry? expiry,
    bool? caughtUp,
    Set<ModelPart>? follows,
  }) => ChatModel(
    chat: chat,
    turn: turn ?? this.turn,
    decisions: decisions ?? this.decisions,
    pages: pages ?? this.pages,
    draft: draft ?? this.draft,
    map: map ?? this.map,
    state: state ?? this.state,
    threads: threads ?? this.threads,
    live: live ?? this.live,
    answered: answered ?? this.answered,
    expiry: expiry ?? this.expiry,
    fillKey: fillKey,
    caughtUp: caughtUp ?? this.caughtUp,
    goal: goal,
    loop: loop,
    follows: follows ?? this.follows,
  );

  /// What stands in its threads that no page holds ([live]) once the stream
  /// brought [change]: the same where nothing of it moved.
  Map<ChatThreadId, List<ThreadItem>> liveAfter(ThreadChange change) {
    // A snapshot says again whole what is live.
    final anew = change.start || change.resync;
    final was = anew ? const <ChatThreadId, List<ThreadItem>>{} : live;
    final went = {...change.gone, ...change.pulled};
    if (!anew && change.threaded.isEmpty && (went.isEmpty || was.isEmpty)) {
      return live;
    }
    final now = <ChatThreadId, Map<String, ThreadItem>>{
      for (final MapEntry(key: thread, value: items) in was.entries)
        thread: {
          for (final item in items)
            if (!went.contains(item.id)) item.id: item,
        },
    };
    for (final MapEntry(key: thread, value: items) in change.threaded.entries) {
      final stands = now.putIfAbsent(thread, () => {});
      for (final item in items) {
        if (isLiveOnly(item)) {
          stands[item.id] = item;
        } else {
          stands.remove(item.id);
        }
      }
    }
    now.removeWhere((_, items) => items.isEmpty);
    if (now.isEmpty && live.isEmpty) return live;
    return Map.unmodifiable({
      for (final MapEntry(key: thread, value: items) in now.entries)
        thread: List<ThreadItem>.unmodifiable(items.values),
    });
  }

  /// Whether it draws as [other] did: each part of it the one [other] held,
  /// as of a chat that stood while its stream was away (A460), whether the
  /// server is caught up with it or not, which draws nothing.
  bool drawsAs(ChatModel other) =>
      identical(turn, other.turn) &&
      identical(decisions, other.decisions) &&
      identical(pages, other.pages) &&
      identical(map, other.map) &&
      identical(state, other.state) &&
      identical(threads, other.threads) &&
      identical(live, other.live) &&
      identical(answered, other.answered) &&
      draft?.version == other.draft?.version &&
      expiry == other.expiry &&
      fillKey == other.fillKey &&
      goal == other.goal &&
      loop == other.loop &&
      setEquals(follows, other.follows);

  /// It with [goal] and [loop] as they stand now, each null for none.
  ChatModel withGoal(ChatGoal? goal, ChatLoop? loop) => ChatModel(
    chat: chat,
    turn: turn,
    decisions: decisions,
    pages: pages,
    draft: draft,
    map: map,
    state: state,
    threads: threads,
    live: live,
    answered: answered,
    expiry: expiry,
    fillKey: fillKey,
    caughtUp: caughtUp,
    goal: goal,
    loop: loop,
    follows: follows,
  );

  /// It with [turn] in place of its turn, as the turn moved on or was told
  /// again, and [fillKey] the key of the fill that turn leaves out, null
  /// for none.
  ChatModel withTurn(ThreadPage turn, {required String? fillKey}) => ChatModel(
    chat: chat,
    turn: turn,
    decisions: decisions,
    pages: pages,
    draft: draft,
    map: map,
    state: state,
    threads: threads,
    live: live,
    answered: answered,
    expiry: expiry,
    fillKey: fillKey,
    caughtUp: caughtUp,
    goal: goal,
    loop: loop,
    follows: follows,
  );
}

/// A part of a chat's model, or of a page of its history, that comes after
/// it on the stream (S511; [ChatModel.follows]): the records its cards and
/// lines point at, its decisions and pages; its map; its state; its
/// threads; its agent's screen; and its history's expiry.
enum ModelPart { records, map, state, threads, screen, historyExpiry }

/// A device's largest view of a chat (A170): what fills the first view of
/// its chat panel at its largest supported width, which it tells the
/// server as it opens the chats' models, for each chat's model to hold
/// the history above its turn that fills it. The server can't lay the
/// thread out: these are the app's own measures, its estimates of each
/// piece's height read from them.
@immutable
class LargestChatView {
  const LargestChatView({
    required this.form,
    required this.height,
    required this.textWidth,
    required this.lineHeight,
    required this.glyphWidth,
    required this.bubbleExtra,
    required this.rowHeight,
    required this.cardHeight,
  });

  /// `desktop` or `phone`: the server keeps each form's last view.
  final String form;

  /// The thread's view at its tallest, in logical pixels.
  final double height;

  /// The width a bubble's text wraps at, the chat column at its widest.
  final double textWidth;

  /// A line of a bubble's text, and a glyph of it, on average.
  final double lineHeight;
  final double glyphWidth;

  /// What a bubble adds to its lines: its padding and the gap under it.
  final double bubbleExtra;

  /// A run, folded, or a line standing alone, with its gap.
  final double rowHeight;

  /// A decision's or a page's card, with its gap.
  final double cardHeight;

  /// The least [entry] takes in a thread, its gap with it: a message as one of
  /// a line, however long.
  double leastOf(ThreadEntry entry) => switch (entry) {
    Bubble() => bubbleExtra + lineHeight,
    DecisionCardPiece() || PageCardPiece() || IssueCardPiece() => cardHeight,
    _ => rowHeight,
  };
}

/// A decision as a chat's thread draws its card or a line of yours on it:
/// its row and its latest version with its thread, as its card reads them
/// (S527; chat-open/p2 A): its question, its options' ids, titles and
/// marks, a check's context and code lines and its captures' names, and
/// each entry's kind, id and time, none of its words, its options' or its
/// commits, which its own view reads as it opens
/// (`decisionViewProvider`).
@immutable
class ChatDecision {
  const ChatDecision(this.decision, this.view);

  final Decision decision;
  final DecisionView view;

  /// It with [move], what moved of it since its stream last told it: its
  /// row, its version, each with the thread it holds, and the entries
  /// after those it holds, as its own view takes each
  /// ([DecisionView.gained]).
  ChatDecision moved(DecisionMove move) => ChatDecision(
    move.decision ?? decision,
    (move.version?.copyWith(thread: view.thread) ?? view).gainedAll(
      move.entries,
    ),
  );
}

/// What moved of a decision a chat's model holds, since its stream last
/// told it (S527; chat-open/p2 A): its row, its version as its card reads
/// it, its thread's entries after those told, each as its card reads it;
/// null or none for what stands as told.
@immutable
class DecisionMove {
  const DecisionMove(
    this.id, {
    this.decision,
    this.version,
    this.entries = const [],
  });

  final DecisionId id;
  final Decision? decision;

  /// Its version as its card reads it, with no thread.
  final DecisionView? version;
  final List<DecisionEntry> entries;
}

/// A page as a chat's thread draws its card: its row, its thread as its
/// card reads it (S527; chat-open/p2 A), each entry's kind, id, time and
/// what it points at, none of its words, the questions asked on it, and a
/// review's head. Its version and its thread's words come with its own
/// read as it opens (`pageViewProvider`), never from here.
@immutable
class ChatPageState {
  const ChatPageState(
    this.page, {
    this.view,
    this.questions = const [],
    this.review,
  });

  final AgentPage page;

  /// Its thread as its card, its lists and its door count from it; a
  /// server before S527's whole, which they read as a card's.
  final AgentPageView? view;

  /// The decisions asked on it, each among the chat's decisions.
  final List<DecisionId> questions;

  /// A review page's head, as its card draws it; null for another page.
  final ReviewHead? review;

  /// It with [move], what moved of it since its stream last told it: its
  /// row, its thread's entries after those it holds, as its own view takes
  /// each ([AgentPageView.gained]), its questions and a review's head.
  ChatPageState moved(PageMove move) => ChatPageState(
    move.page ?? page,
    view: view?.gainedAll(move.entries),
    questions: move.questions ?? questions,
    review: move.review ?? review,
  );

  ChatPageState copyWith({AgentPage? page, AgentPageView? view}) =>
      ChatPageState(
        page ?? this.page,
        view: view ?? this.view,
        questions: questions,
        review: review,
      );
}

/// What moved of a page a chat's model holds, since its stream last told
/// it, as [DecisionMove] of a decision: its row, its thread's entries
/// after those told, every question asked on it once one was asked or
/// left it, and a review's head; null or none for what stands as told.
@immutable
class PageMove {
  const PageMove(
    this.id, {
    this.page,
    this.entries = const [],
    this.questions,
    this.review,
  });

  final PageId id;
  final AgentPage? page;
  final List<PageEntry> entries;
  final List<DecisionId>? questions;
  final ReviewHead? review;
}

/// A page of a chat's history above its turn, as a scroll reads it, with
/// the decisions and pages its items hold, as they stand (S154).
@immutable
class ChatHistory {
  const ChatHistory(
    this.page, {
    this.decisions = const {},
    this.pages = const {},
    this.fillKey,
    this.follows = const {},
  });

  final ThreadPage page;
  final Map<DecisionId, ChatDecision> decisions;
  final Map<PageId, ChatPageState> pages;

  /// What of it comes after it on the chats' stream (S511): its
  /// [ModelPart.records] while they're on their way, each as its own
  /// change, until the stream tells them all in for the page, by the
  /// `before` it was read at, or a fill's key ([ChatFollows]). Empty from a
  /// server before S511, and from one that brings them whole, as to a
  /// device with no stream of its own.
  final Set<ModelPart> follows;

  /// For a fill ([Backend.fill]; A170), the key it filled for, as the
  /// server issues it as it answers; null for a page of history.
  final String? fillKey;
}

/// What changes in the window's chats, as their one stream tells it
/// (S154): the chats listed, each one's model whole, then each change, in
/// the order they happen. Nothing comes for a chat before its model, and
/// each opening, after a drop too, starts again with the list and every
/// model whole, or, for a chat the server says stands as the window holds
/// it, that it does ([ChatModelHeld]; A460).
@immutable
sealed class ChatModelChange {
  const ChatModelChange();
}

/// The chats listed now, most recently active first; their models follow,
/// each in the place of the one held, or that one stands ([ChatModelHeld]).
final class ChatsListed extends ChatModelChange {
  const ChatsListed(this.chats, {this.asKept = false});

  final List<ChatId> chats;

  /// Whether they and their models are told as a phone kept them, until the
  /// stream drops, and not by the server (A619).
  final bool asKept;
}

/// A chat's model whole: after [ChatsListed], and for a chat newly listed.
final class ChatModelWhole extends ChatModelChange {
  const ChatModelWhole(this.model, {this.asHeld = const {}});

  final ChatModel model;

  /// The parts of it that stand as the window holds them, as the server
  /// says by the chat's mark (A460; [ChatMarked]): none comes, and each is
  /// empty in [model]. None for a chat the window named no mark of.
  final Set<ModelPart> asHeld;
}

/// A chat whose turn, decisions and pages stand as the window holds them,
/// in its model's place as the stream opens again (A460; phone-open/p1):
/// the server alone says so, by the chat's mark ([ChatMarked]). It brings
/// what always comes, each as it stands now, and what follows goes on from
/// what the window holds, as after a model.
final class ChatModelHeld extends ChatModelChange {
  const ChatModelHeld(
    this.chat, {
    this.draft,
    this.answered = const [],
    this.goal,
    this.loop,
    this.expiry,
    this.caughtUp = true,
    this.follows = const {},
  });

  final ChatId chat;

  /// As its model's.
  final ChatDraft? draft;
  final List<AnsweredThread> answered;
  final ChatGoal? goal;
  final ChatLoop? loop;
  final bool caughtUp;

  /// When Claude starts deleting its history; null while [follows] names
  /// it.
  final HistoryExpiry? expiry;

  /// The parts of it on their way after it, each as its own change: those
  /// that don't stand as the window holds them.
  final Set<ModelPart> follows;
}

/// A chat's mark as it moves with [changes], what the server told of the
/// chat with it (A460), taken in one step, so that neither ever stands
/// without the other: what the window gives back as its stream opens again,
/// for the server alone to say what of the chat still stands. Null once
/// what the window holds is marked no more, as after a change of it.
final class ChatMarked extends ChatModelChange {
  const ChatMarked(this.chat, this.mark, {this.changes = const []});

  final ChatId chat;
  final String? mark;
  final List<ChatModelChange> changes;
}

/// A chat archived or deleted, which leaves the list.
final class ChatModelGone extends ChatModelChange {
  const ChatModelGone(this.chat);

  final ChatId chat;
}

/// What a chat's thread gains and loses ([ThreadChange]): items appended
/// or changed, those that went, its draft, its map's change and its
/// history's expiry.
final class ChatThreadChanged extends ChatModelChange {
  const ChatThreadChanged(this.chat, this.change, {this.follows = const {}});

  final ChatId chat;
  final ThreadChange change;

  /// The parts of its chat's model on their way after it, as
  /// [ChatTurnMoved.follows]: its records while the decisions and pages
  /// its new items point at are (S523). None for items that hold none
  /// newly.
  final Set<ModelPart> follows;
}

/// A chat's turn moved on: the turn whole, in place of the one held, or
/// told again as the server kept it anew, as when its chat joined or left
/// a coordinator's team, or the view its fill fills moved.
final class ChatTurnMoved extends ChatModelChange {
  const ChatTurnMoved(
    this.chat,
    this.turn, {
    this.fillKey,
    this.follows = const {},
  });

  final ChatId chat;
  final ThreadPage turn;

  /// The key of the fill it leaves out ([ChatModel.fillKey]; A170); null
  /// for none.
  final String? fillKey;

  /// The parts of its chat's model on their way after it (S523;
  /// [ChatModel.follows]): its records while the decisions and pages its
  /// new cards point at are, each coming as it's read.
  final Set<ModelPart> follows;
}

/// A read of a member's fill for its chat's key ended (A170;
/// [ChatModels.readFill]), its reply taken or not: the chat's thread
/// takes what landed, or lets its history's line go. One that [failed],
/// with its error, a thread that draws nothing says so where its history
/// will stand, and reads it again from there (A182).
final class ChatFillRead extends ChatModelChange {
  const ChatFillRead(this.chat, {this.failed});

  final ChatId chat;
  final Object? failed;
}

/// The read of an archived chat's model as it opens (`Backend.model`)
/// began (A182): its thread waits for it, whatever an earlier read's
/// failure said.
final class ChatModelReading extends ChatModelChange {
  const ChatModelReading(this.chat);

  final ChatId chat;
}

/// The read of an archived chat's model as it opens (`Backend.model`)
/// failed, with [error] (A182): its thread says so where its history will
/// stand, and reads it again from there.
final class ChatModelFailed extends ChatModelChange {
  const ChatModelFailed(this.chat, this.error);

  final ChatId chat;
  final Object error;
}

/// A decision a chat's turn holds, as it stands now.
final class ChatDecisionChanged extends ChatModelChange {
  const ChatDecisionChanged(this.chat, this.decision);

  final ChatId chat;
  final ChatDecision decision;
}

/// One of a chat's model's pages, as it stands now: one the chat came to
/// hold too (S166); and one that left it, dropped or taken by another
/// chat, told once more, its row saying so, which then goes from the
/// model unless its turn holds its card or a line.
final class ChatPageChanged extends ChatModelChange {
  const ChatPageChanged(this.chat, this.page, {this.follows = const {}});

  final ChatId chat;
  final ChatPageState page;

  /// The parts of its chat's model on their way after it, as
  /// [ChatTurnMoved.follows]: its records while the questions it holds
  /// newly are (S523). None for one that holds none newly.
  final Set<ModelPart> follows;
}

/// What moved of one of a chat's model's decisions, which it holds as its
/// card (S527; chat-open/p2 A): it takes the place of the one held, moved
/// ([ChatDecision.moved]); one it doesn't hold changes nothing.
final class ChatDecisionMoved extends ChatModelChange {
  const ChatDecisionMoved(this.chat, this.move);

  final ChatId chat;
  final DecisionMove move;
}

/// What moved of one of a chat's model's pages, as [ChatDecisionMoved] of
/// a decision, then as [ChatPageChanged] tells it whole: one that left the
/// chat goes, and [follows] names its questions on their way.
final class ChatPageMoved extends ChatModelChange {
  const ChatPageMoved(this.chat, this.move, {this.follows = const {}});

  final ChatId chat;
  final PageMove move;

  /// As [ChatPageChanged.follows].
  final Set<ModelPart> follows;
}

/// A chat's state as it stands after a change.
final class ChatStateChanged extends ChatModelChange {
  const ChatStateChanged(this.chat, this.state);

  final ChatId chat;
  final StateView state;
}

/// A chat's threads as they stand after a change.
final class ChatThreadsChanged extends ChatModelChange {
  const ChatThreadsChanged(this.chat, this.threads);

  final ChatId chat;
  final List<ChatThread> threads;
}

/// The threads where a chat's agent answered words of yours, and you
/// haven't read its answer, changed (S356; [ChatModel.answered]): all of
/// them, the newest answer first.
final class ChatAnsweredChanged extends ChatModelChange {
  const ChatAnsweredChanged(this.chat, this.answered);

  final ChatId chat;
  final List<AnsweredThread> answered;
}

/// Whether the server is caught up with a chat changed (S301;
/// [ChatModel.caughtUp]).
final class ChatCaughtUp extends ChatModelChange {
  const ChatCaughtUp(this.chat, {required this.caughtUp});

  final ChatId chat;
  final bool caughtUp;
}

/// A chat's goal and its loop changed (S531; [ChatModel.goal],
/// [ChatModel.loop]): each as it stands now, null for none.
final class ChatGoalChanged extends ChatModelChange {
  const ChatGoalChanged(this.chat, {this.goal, this.loop});

  final ChatId chat;
  final ChatGoal? goal;
  final ChatLoop? loop;
}

/// What of a chat's model is still on its way, as it shrinks (S511;
/// [ChatModel.follows]): [follows], the parts to come, none once all have.
/// With [before], what of the page of its history read at that `before`
/// is, or with [fillKey], of its fill read for that key (A170)
/// ([ChatHistory.follows]), which may come before the page itself. With
/// [answerKey], the stream's copy of the chat now holds every message of the
/// one read by itself for that key (S728; [ChatModel.answerKey]).
final class ChatFollows extends ChatModelChange {
  const ChatFollows(
    this.chat,
    this.follows, {
    this.before,
    this.fillKey,
    this.answerKey,
  });

  final ChatId chat;
  final Set<ModelPart> follows;
  final String? before;
  final String? fillKey;
  final String? answerKey;
}

/// The stream dropped, and opens again: nothing comes until its list.
final class ChatModelsDropped extends ChatModelChange {
  const ChatModelsDropped();
}
