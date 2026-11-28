import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import 'time.dart';

// Auto resume (S146, A127; agents.md, *Auto resume*): the words an
// interrupted chat says, in its working line, its row, Needs you, its stop's
// card and the Pause all panel, all made here from its cause, its tries and
// its next try; and the chats interrupted, as the status bar's end and the
// phone's foot count them.

/// Why [interruption], of [agent], stopped it, by its descriptor's name
/// (A147): "Lost connection", "Claude is at capacity", "Codex's usage limit
/// ran out", "Claude's login was refused".
String interruptionCause(InterruptionCause cause, AgentDescriptor agent) =>
    switch (cause) {
      InterruptionCause.connection => 'Lost connection',
      InterruptionCause.capacity => '${agent.name} is at capacity',
      InterruptionCause.usageLimit => "${agent.name}'s usage limit ran out",
      InterruptionCause.login => "${agent.name}'s login was refused",
      InterruptionCause.other => 'Stopped short',
    };

/// What a chat's working line and its row say while its agent switches to
/// subscription [name] at a limit (S204; subscriptions.md, *The switch, at
/// the limit*): "Switching session to `Second` subscription…", the name as
/// code.
String switchingLabel(String name) =>
    'Switching session to `$name` subscription\u2026';

/// When Ruddr tries [interruption] again, as its line says it after its
/// cause: "trying again at 17:42", from its second try on with which it is,
/// "trying again at 17:42 (3rd)"; a usage limit's "resumes Fri 00:10", at
/// its reset once Ruddr answered its question, as its agent goes on then
/// by itself (S182); a login's "resumes once you log in"; past its 6
/// hours, "tried for 6 hours". Null with no next try known.
String? nextTryWords(Interruption interruption, DateTime now) {
  if (interruption.waitsForYouSince case final gaveUp?) {
    return 'tried for ${_hoursOf(interruption, gaveUp)}';
  }
  final next = interruption.goesOnAt(now);
  return switch ((interruption.cause, next)) {
    (InterruptionCause.login, null) => 'resumes once you log in',
    (_, null) => null,
    (InterruptionCause.usageLimit || InterruptionCause.login, final next?) =>
      'resumes ${tryLabel(next, now)}',
    (_, final next?) => [
      'trying again at ${tryLabel(next, now)}',
      if (interruption.attempt >= 1) '(${ordinal(interruption.attempt + 1)})',
    ].join(' '),
  };
}

/// What an interrupted chat's working line and its row say (agents.md,
/// *Auto resume*): its cause, then when Ruddr tries again, as "Claude is at
/// capacity · trying again at 17:42".
String interruptionWords(
  Interruption interruption,
  AgentDescriptor agent,
  DateTime now,
) => [
  interruptionCause(interruption.cause, agent),
  ?nextTryWords(interruption, now),
].join(' · ');

/// What a chat whose interruption waits for you says as its stop (its row,
/// Needs you and its card): "Lost connection for 6 hours", "Claude was at
/// capacity for 6 hours", or for another cause, its words then how long
/// Ruddr tried.
String waitsForYouWords(Interruption interruption, AgentDescriptor agent) {
  final hours = _hoursOf(
    interruption,
    interruption.waitsForYouSince ?? interruption.since,
  );
  return switch (interruption.cause) {
    InterruptionCause.connection => 'Lost connection for $hours',
    InterruptionCause.capacity => '${agent.name} was at capacity for $hours',
    final cause => '${interruptionCause(cause, agent)} · tried for $hours',
  };
}

/// [interruptionWords] of [chat]'s [interruption] on one line in [style], as
/// its row says them, its agent, of [kind], as its descriptor names it,
/// kept current as the day changes.
class InterruptionText extends HookConsumerWidget {
  const InterruptionText({
    super.key,
    required this.interruption,
    required this.kind,
    this.style,
  });

  final Interruption interruption;
  final AgentKind kind;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => interruptionWordsChange(interruption, now),
    );
    return Text(
      interruptionWords(interruption, ref.watch(agentProvider(kind)), now),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// When [interruptionWords] of [interruption] next changes after [now]: at
/// midnight, as its next try's day names it, or at an answered limit's
/// reset, once its words name Ruddr's own try (S182).
DateTime? interruptionWordsChange(Interruption? interruption, DateTime now) {
  if (interruption?.nextTryAt == null) return null;
  final midnight = nextMidnight(now);
  return switch (interruption!.resetsAt) {
    final reset?
        when interruption.answered &&
            reset.isAfter(now) &&
            reset.isBefore(midnight) =>
      reset,
    _ => midnight,
  };
}

/// How long Ruddr tried [interruption] until [until], in whole hours, at
/// least one: "6 hours".
String _hoursOf(Interruption interruption, DateTime? until) {
  final since = interruption.since;
  final hours = since == null || until == null
      ? 6
      : until.difference(since).inMinutes / 60;
  final whole = hours.round() < 1 ? 1 : hours.round();
  return '$whole ${whole == 1 ? 'hour' : 'hours'}';
}

/// [n] as an ordinal: 2nd, 3rd, 4th, 11th, 21st.
String ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final suffix = teen
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}

/// The chats whose agents are interrupted, as the status bar's end and the
/// Pause all panel count them: each with an interruption it shows
/// ([Chat.interrupted]), one that waits for its next try, members too.
final interruptedProvider = Provider<List<Chat>>((ref) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return [
    for (final chat in chats)
      if (chat.interrupted != null) chat,
  ];
});

/// The earliest next try of [chats]' interruptions at [now], an answered
/// limit's at its reset (S182); null for none.
DateTime? nextTryOf(List<Chat> chats, DateTime now) => chats
    .map((chat) => chat.interrupted?.goesOnAt(now))
    .nonNulls
    .fold(
      null,
      (DateTime? first, at) => first == null || at.isBefore(first) ? at : first,
    );

/// When [interruptedWords] of [chats] next changes after [now]: the
/// earliest of their own words' changes ([interruptionWordsChange]), an
/// answered limit's reset among them, as its agent's next try becomes
/// Ruddr's own then (S182); null for none.
DateTime? interruptedWordsChange(List<Chat> chats, DateTime now) => chats
    .map((chat) => interruptionWordsChange(chat.interrupted, now))
    .nonNulls
    .fold(
      null,
      (DateTime? first, at) => first == null || at.isBefore(first) ? at : first,
    );

/// What the status bar's end and the phone's foot say of [chats], the
/// interrupted ones, at [now]: "5 interrupted · next try 17:42", or with no
/// next try, "5 interrupted"; null for none.
String? interruptedWords(List<Chat> chats, DateTime now) {
  if (chats.isEmpty) return null;
  return [
    '${chats.length} interrupted',
    if (nextTryOf(chats, now) case final next?)
      'next try ${tryLabel(next, now)}',
  ].join(' · ');
}
