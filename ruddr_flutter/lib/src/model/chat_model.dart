import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'chat_map.dart';
import 'chat_thread.dart';
import 'decision.dart';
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
    this.expiry,
  });

  final ChatId chat;

  /// Its foot: its newest page, with where the turns stand as it begins
  /// ([ThreadPage.lead]) and where the page above it ends, and after it the
  /// messages queued now, which no page holds.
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

  /// When Claude starts deleting its history; null until the server says.
  final HistoryExpiry? expiry;

  ChatModel copyWith({
    ThreadPage? turn,
    Map<DecisionId, ChatDecision>? decisions,
    Map<PageId, ChatPageState>? pages,
    ChatDraft? draft,
    ChatMap? map,
    StateView? state,
    List<ChatThread>? threads,
    HistoryExpiry? expiry,
  }) => ChatModel(
    chat: chat,
    turn: turn ?? this.turn,
    decisions: decisions ?? this.decisions,
    pages: pages ?? this.pages,
    draft: draft ?? this.draft,
    map: map ?? this.map,
    state: state ?? this.state,
    threads: threads ?? this.threads,
    expiry: expiry ?? this.expiry,
  );
}

/// A decision as a chat's thread draws its card or a line of yours on it:
/// its row and its latest version with its thread.
@immutable
class ChatDecision {
  const ChatDecision(this.decision, this.view);

  final Decision decision;
  final DecisionView view;
}

/// A page as a chat's thread draws its card: its row, its latest version
/// with its thread (none for a review, which has none), the questions
/// asked on it, and a review's head.
@immutable
class ChatPageState {
  const ChatPageState(
    this.page, {
    this.view,
    this.questions = const [],
    this.review,
  });

  final AgentPage page;
  final AgentPageView? view;

  /// The decisions asked on it, each among the chat's decisions.
  final List<DecisionId> questions;

  /// A review page's head, as its card draws it; null for another page.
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
  });

  final ThreadPage page;
  final Map<DecisionId, ChatDecision> decisions;
  final Map<PageId, ChatPageState> pages;
}

/// What changes in the window's chats, as their one stream tells it
/// (S154): the chats listed, each one's model whole, then each change, in
/// the order they happen. Nothing comes for a chat before its model, and
/// each opening, after a drop too, starts again with the list and every
/// model whole.
@immutable
sealed class ChatModelChange {
  const ChatModelChange();
}

/// The chats listed now, most recently active first; their models follow,
/// and take the place of every model held.
final class ChatsListed extends ChatModelChange {
  const ChatsListed(this.chats);

  final List<ChatId> chats;
}

/// A chat's model whole: after [ChatsListed], and for a chat newly listed.
final class ChatModelWhole extends ChatModelChange {
  const ChatModelWhole(this.model);

  final ChatModel model;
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
  const ChatThreadChanged(this.chat, this.change);

  final ChatId chat;
  final ThreadChange change;
}

/// A chat's turn moved on: the turn whole, in place of the one held.
final class ChatTurnMoved extends ChatModelChange {
  const ChatTurnMoved(this.chat, this.turn);

  final ChatId chat;
  final ThreadPage turn;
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
  const ChatPageChanged(this.chat, this.page);

  final ChatId chat;
  final ChatPageState page;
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

/// The stream dropped, and opens again: nothing comes until its list.
final class ChatModelsDropped extends ChatModelChange {
  const ChatModelsDropped();
}
