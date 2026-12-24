import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'chat_models.dart';
import 'news.dart' show chatsOnScreenProvider;
import 'thread_state.dart';

// The last answer you had on screen (feedback.md, *An agent's answer*;
// stores/p1 A; A403), which Send feedback quotes: the app keeps which
// answer it was, never its words, and forgets it as it closes.

/// An agent's answer a chat's thread showed: its chat, and the ids of its
/// blocks, the oldest first ([Bubble]), never their words.
@immutable
class AnswerShown {
  const AnswerShown(this.chat, this.blocks);

  final ChatId chat;
  final List<String> blocks;

  @override
  bool operator ==(Object other) =>
      other is AnswerShown &&
      other.chat == chat &&
      listEquals(other.blocks, blocks);

  @override
  int get hashCode => Object.hash(chat, Object.hashAll(blocks));
}

/// The last answer you had on screen: the lowest of an agent's replies any
/// part of which showed in its chat's view, in the chat whose thread was
/// on screen last ([chatsOnScreenProvider]); none until one has. A reply
/// is a bubble of the agent's, never your words, a call, its thinking or
/// the agent's words in a turn you didn't start. A view with none in it
/// leaves the last as it was.
final lastAnswerProvider = NotifierProvider<LastAnswer, AnswerShown?>(
  LastAnswer.new,
);

class LastAnswer extends Notifier<AnswerShown?> {
  /// The lowest answer in each chat's view as its thread last told it,
  /// none for a view with none in it.
  final _inView = <ChatId, AnswerShown?>{};

  @override
  AnswerShown? build() {
    // A chat that comes on screen again, as one a page covered, shows its
    // view's answer as it stands.
    ref.listen(chatsOnScreenProvider, (before, now) {
      for (final chat in now) {
        if (before?.contains(chat) ?? false) continue;
        if (_inView[chat] case final shown?) state = shown;
      }
    });
    return null;
  }

  /// [chat]'s view shows [answer] lowest of its answers now, or none: the
  /// last answer on screen while its thread is.
  void inView(ChatId chat, AnswerShown? answer) {
    _inView[chat] = answer;
    if (answer == null) return;
    if (ref.read(chatsOnScreenProvider).contains(chat)) state = answer;
  }
}

/// An answer as Send feedback quotes it: its words, whole, each block a
/// paragraph as its bubble draws them; its chat's agent; what the chat ran
/// on as it wrote it, as far as the app knows; and its time, its first
/// block's, as its bubble stamps it.
@immutable
class QuotedAnswer {
  const QuotedAnswer({
    required this.text,
    required this.agent,
    required this.runsOn,
    required this.at,
  });

  final String text;
  final AgentKind agent;

  /// The model the chat runs on now, or none: none where it doesn't say,
  /// and where the app knows its model changed since the answer, as a
  /// wrong model is worse than none.
  final RunsOn? runsOn;

  final DateTime at;
}

/// [shown] as Send feedback quotes it, read from its chat's thread where
/// the window holds it, else from what the window kept of the chat as you
/// left it; none once neither holds it, or its chat is gone.
QuotedAnswer? quotedAnswerOf(Ref ref, AnswerShown shown) {
  final items = ref.read(threadProvider(shown.chat).exists)
      ? ref.read(threadProvider(shown.chat)).items
      : ref.read(chatModelsProvider.notifier).leftOf(shown.chat)?.page?.items;
  final chat = ref
      .read(chatsProvider)
      .value
      ?.where((each) => each.id == shown.chat)
      .firstOrNull;
  if (items == null || chat == null) return null;
  final ids = shown.blocks.toSet();
  final at = [
    for (final (index, item) in items.indexed)
      if (item is AgentMessage && ids.contains(item.id)) index,
  ];
  if (at.isEmpty) return null;
  final blocks = [for (final index in at) items[index] as AgentMessage];
  return QuotedAnswer(
    text: [for (final block in blocks) block.text].join('\n\n'),
    // The agent that wrote it, the one a move's line below it parted the
    // chat from too (A458).
    agent: writersOf(items, chat.kind)(blocks.first.id),
    runsOn: _runsOnFor(chat.runsOn, items, at.first, at.last),
    at: blocks.first.at,
  );
}

/// What the chat ran on as it wrote the answer whose blocks stand from
/// [first] to [last] in [items], as [now] has it: [now], unless a pick
/// came to apply after it, when only a pick before it to the same model by
/// its id says the model is the same. A model is its id (L428), never its
/// label: a tab's label is its family's latest, as "Opus", which names
/// another version once the lists move on, and a pick's line carries the
/// label alone; so a pick since with no id leaves the model unsaid, as a
/// wrong model is worse than none (the coordinator on A403, 4). A move to
/// another agent since leaves it unsaid too: [now] is that agent's (A458).
RunsOn? _runsOnFor(RunsOn? now, List<ThreadItem> items, int first, int last) {
  if (items.skip(last + 1).any((item) => item is AgentSwitch)) return null;
  final pickedSince = items.skip(last + 1).any((item) => item is RunsOnChange);
  if (!pickedSince || now == null) return now;
  final before = items
      .take(first)
      .whereType<RunsOnChange>()
      .lastOrNull
      ?.runsOn
      .id;
  return before != null && before == now.id ? now : null;
}
