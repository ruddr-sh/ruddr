import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart' show UsageWindowKind;
import '../model/thread.dart';
import 'time.dart';

// Auto resume (S146, A127; agents.md, *Auto resume*): the words an
// interrupted chat says, in its working line, its row, Needs you, its stop's
// card and the Pause all panel, all made here from its cause, its tries and
// its next try; and the chats interrupted, as the status bar's end and the
// phone's foot count them.

/// Why an interruption of [agent] stopped it, its [cause], by its
/// descriptor's name (A147): "Lost connection", "Claude is at capacity",
/// "Codex's usage limit ran out", "Claude's login was refused"; a restart's
/// "Stopped by a restart" (A180); a model its plan leaves out, [model], as
/// the agent names it, "GPT-6 Luna isn't in Grok's plan" (A348), as Pause
/// all's panel heads them.
String interruptionCause(
  InterruptionCause cause,
  AgentDescriptor agent, {
  String? model,
}) => switch (cause) {
  InterruptionCause.connection => 'Lost connection',
  InterruptionCause.capacity => '${agent.name} is at capacity',
  InterruptionCause.usageLimit => "${agent.name}'s usage limit ran out",
  InterruptionCause.login => "${agent.name}'s login was refused",
  InterruptionCause.notInPlan =>
    "${model ?? 'Its model'} isn't in ${agent.name}'s plan",
  InterruptionCause.restart => 'Stopped by a restart',
  InterruptionCause.other => 'Stopped short',
};

/// What an interruption whose model its plan leaves out asks of you, after
/// why it stopped (A348): its stop card's Pick another model opens its
/// agent's card, whose Model row picks it.
const pickAnotherModel = 'pick another model';

/// What a chat's working line and its row say while its agent switches to
/// subscription [name] at a limit (S204; subscriptions.md, *The switch, at
/// the limit*): "Switching session to `Second` subscription…", the name as
/// code.
String switchingLabel(String name) =>
    'Switching session to `$name` subscription\u2026';

/// What a chat a usage limit holds waits for (S219, A165; the limits
/// page's `#desk` and `#wait`), as its row in Chats and its team's strip say
/// it: the window it waits for where it runs (S221), "Waits for `Second`'s
/// 5 hours", or its week's, as where its five hours ran out while its week
/// is out too, else the one that ran out; another subscription's five
/// hours, to move there as they reset, "Waits for `Second`'s 5 hours to
/// move there"; or room, which none has, "No subscription has room". The
/// subscription is drawn as code, unless not [code], as its row in its
/// project's Overview says it (L592).
String limitWaitWords(Interruption wait, {bool code = true}) => limitWaitSays(
  wait.waitsFor ?? LimitWait.itsReset,
  on: switch (wait.waitsOn) {
    final name? when code => '`$name`',
    final name => name,
  },
  window: wait.waitsWindow ?? wait.window,
  model: wait.model,
);

/// What a usage limit's hold waits for, [waitsFor], as a chat's row and its
/// thread's line say it alike (A165, A166): [on]'s [window], the
/// subscription as given, "Waits for Second's 5 hours", its own where none
/// is named, [model]'s own week by its name (S502), "Waits for Second's
/// Fable week"; "Waits for Second's 5 hours to move there"; "No
/// subscription has room".
String limitWaitSays(
  LimitWait waitsFor, {
  String? on,
  UsageWindowKind? window,
  String? model,
}) {
  final whose = switch (on) {
    final name? => "$name's",
    null => 'its',
  };
  final named = limitWindowWords(window, model: model);
  return switch (waitsFor) {
    LimitWait.room => 'No subscription has room',
    LimitWait.moveAt => 'Waits for $whose ${named ?? '5 hours'} to move there',
    LimitWait.itsReset => 'Waits for $whose ${named ?? 'reset'}',
  };
}

/// What a chat that isn't back says in the place of the minute it resumes
/// at, once that minute is over (L619): never a time that's gone.
const resumingLabel = 'Resuming\u2026';

/// Whether the minute [at] falls in is over at [now]: "resumes 19:43"
/// stands while a clock reads 19:43.
bool minuteOver(DateTime at, DateTime now) => !now.isBefore(_minuteEnd(at));

DateTime _minuteEnd(DateTime at) => DateTime.fromMillisecondsSinceEpoch(
  (at.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute + 1) *
      Duration.millisecondsPerMinute,
  isUtc: at.isUtc,
);

/// When words that say [at], a minute an agent resumes at, next change
/// after [now]: at midnight, as its day names it, or once it's over
/// ([minuteOver]), whichever comes first; null with it over, or none.
DateTime? _resumeChange(DateTime? at, DateTime now) {
  if (at == null || minuteOver(at, now)) return null;
  final (over, midnight) = (_minuteEnd(at), nextMidnight(now));
  return over.isBefore(midnight) ? over : midnight;
}

/// When a chat a usage limit holds resumes (A165), as its row in Chats says
/// it in its time's place: "resumes 11:01", "resumes Mon 11:01"; a wait for
/// room its time alone, "Sun 01:01", as the page draws it; "Resuming…" once
/// that minute is over. Null for none known.
String? limitWaitTime(Interruption wait, DateTime now) =>
    switch ((wait.waitsFor, wait.resumesAt)) {
      (_, null) => null,
      (_, final at?) when minuteOver(at, now) => resumingLabel,
      (LimitWait.room, final at?) => tryLabel(at, now),
      (_, final at?) => 'resumes ${tryLabel(at, now)}',
    };

/// When a chat a usage limit holds resumes (A165), as its row in
/// Interrupted says it: "resumes 11:01", or for room "waits until Sun
/// 01:01"; "Resuming…" once that minute is over. Null for none known.
String? limitWaitWhen(Interruption wait, DateTime now) =>
    switch ((wait.waitsFor, wait.resumesAt)) {
      (_, null) => null,
      (_, final at?) when minuteOver(at, now) => resumingLabel,
      (LimitWait.room, final at?) => 'waits until ${tryLabel(at, now)}',
      (_, final at?) => 'resumes ${tryLabel(at, now)}',
    };

/// The word a chat a usage limit holds reads in its team's strip (A165; the
/// limits page's `#wait`, pin 1): "waits · 11:01", or "waits" with no time
/// known, and "resuming…" once that minute is over; never hc's "error".
String limitWaitWord(Interruption wait, DateTime now) =>
    switch (wait.resumesAt) {
      null => 'waits',
      final at when minuteOver(at, now) => resumingLabel.toLowerCase(),
      final at => 'waits · ${tryLabel(at, now)}',
    };

/// When the words of a chat a usage limit holds next change after [now]
/// ([limitWaitTime], [limitWaitWhen], [limitWaitWord]; [_resumeChange]);
/// null with no time, or no [wait].
DateTime? limitWaitChange(Interruption? wait, DateTime now) =>
    _resumeChange(wait?.resumesAt, now);

/// The head of Interrupted's group of chats that one usage limit holds
/// alike, [agent]'s, by its descriptor's name (A165, A166, A147; the
/// limits page's `#wait`, pin 3): which window ran out where they run,
/// "Claude's 5 hours ran out on Second", a model's own week by its name,
/// "Claude's Fable week ran out on Second" (S502); for a move as another's
/// five hours reset, which window ran out on [runsOn], where they run,
/// "Claude's week ran out on Main"; with room nowhere, "No subscription has
/// room". A subscription not known is unnamed.
String limitHead(Interruption wait, AgentDescriptor agent, {String? runsOn}) {
  final window =
      limitWindowWords(wait.window, model: wait.model) ?? 'usage limit';
  final on = switch (wait.waitsFor) {
    LimitWait.itsReset => wait.waitsOn,
    _ => runsOn,
  };
  return switch ((wait.waitsFor, on)) {
    (LimitWait.room, _) => 'No subscription has room',
    (_, final on?) => "${agent.name}'s $window ran out on $on",
    _ => "${agent.name}'s $window ran out",
  };
}

/// A usage window as a limit's words name it: "5 hours", "week", and a
/// model's own week by the model's name, "Fable week" (S502); null for one
/// whose model isn't named, as a server before S502 tells it, and for none
/// known.
String? limitWindowWords(UsageWindowKind? window, {String? model}) =>
    switch ((window, model)) {
      (UsageWindowKind.fiveHours, _) => '5 hours',
      (UsageWindowKind.week, _) => 'week',
      (UsageWindowKind.model, final model?) => '$model week',
      _ => null,
    };

/// When Ruddr tries [interruption] again, as its line says it after its
/// cause: "trying again at 17:42", from its second try on with which it is,
/// "trying again at 17:42 (3rd)"; a usage limit's "resumes Fri 00:10", at
/// its reset once Ruddr answered its question, as its agent resumes then
/// by itself (S182); a login's "resumes once you log in"; a restart's
/// "resumes at 14:36", from the pause the restart made (A180; startup/p2
/// A); "Resuming…" for each once that minute is over (L619); past its 6
/// hours, "tried for 6 hours"; for a model its plan leaves
/// out, which no try gets past, "pick another model" while it waits for
/// you, and once you picked another, its try on it, "trying again at
/// 16:11" (S506, A348). Null with no next try known.
String? nextTryWords(Interruption interruption, DateTime now) {
  if (interruption.waitsForYouSince case final gaveUp?) {
    return switch (interruption.cause) {
      InterruptionCause.notInPlan => pickAnotherModel,
      _ => 'tried for ${_hoursOf(interruption, gaveUp)}',
    };
  }
  final next = interruption.resumesAt;
  return switch ((interruption.cause, next)) {
    (InterruptionCause.login, null) => 'resumes once you log in',
    (_, null) => null,
    (_, final next?) when minuteOver(next, now) => resumingLabel,
    (InterruptionCause.usageLimit || InterruptionCause.login, final next?) =>
      'resumes ${tryLabel(next, now)}',
    (InterruptionCause.restart, final next?) =>
      'resumes at ${tryLabel(next, now)}',
    (_, final next?) => [
      'trying again at ${tryLabel(next, now)}',
      if (interruption.attempt >= 1) '(${ordinal(interruption.attempt + 1)})',
    ].join(' '),
  };
}

/// What an interrupted chat's working line and its row say (agents.md,
/// *Auto resume*): its cause, then when Ruddr tries again, as "Claude is at
/// capacity · trying again at 17:42"; a restart's when it resumes alone,
/// "Resumes at 14:36", under its pause's line saying what restarted
/// (A180; design page 41, section 4).
String interruptionWords(
  Interruption interruption,
  AgentDescriptor agent,
  DateTime now,
) {
  final (:why, :next) = interruptionSays(interruption, agent, now);
  return [?why, ?next].join(' · ');
}

/// What [interruptionWords] say of [interruption], apart: why it stopped,
/// and when Ruddr tries again, null where they say none.
({String? why, String? next}) interruptionSays(
  Interruption interruption,
  AgentDescriptor agent,
  DateTime now,
) => switch ((interruption.cause, nextTryWords(interruption, now))) {
  (InterruptionCause.restart, final next?) when !interruption.waitsForYou => (
    why: null,
    next: '${next[0].toUpperCase()}${next.substring(1)}',
  ),
  (final cause, final next) => (
    why: interruptionCause(cause, agent, model: interruption.model),
    next: next,
  ),
};

/// What a chat whose interruption waits for you says as its stop (its row,
/// Needs you and its card): "Lost connection for 6 hours", "Claude was at
/// capacity for 6 hours"; for a model its plan leaves out, which waits for
/// you at once, its words then what it asks of you, "GPT-6 Luna isn't in
/// Grok's plan · pick another model" (A348); or for another cause, its
/// words then how long Ruddr tried.
String waitsForYouWords(Interruption interruption, AgentDescriptor agent) {
  final hours = _hoursOf(
    interruption,
    interruption.waitsForYouSince ?? interruption.since,
  );
  return switch (interruption.cause) {
    InterruptionCause.connection => 'Lost connection for $hours',
    InterruptionCause.capacity => '${agent.name} was at capacity for $hours',
    final cause => [
      interruptionCause(cause, agent, model: interruption.model),
      switch (cause) {
        InterruptionCause.notInPlan => pickAnotherModel,
        _ => 'tried for $hours',
      },
    ].join(' · '),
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

/// When [interruptionWords] of [interruption] next changes after [now], as
/// the minute it resumes at does ([_resumeChange]); null for one that waits
/// for you, or none.
DateTime? interruptionWordsChange(Interruption? interruption, DateTime now) =>
    interruption == null || interruption.waitsForYou
    ? null
    : _resumeChange(interruption.resumesAt, now);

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

/// What a lost connection's or capacity's line says (S244; agents.md,
/// *Auto resume*, *In the chat, once*), its agent by [agent]'s name: while
/// Ruddr tries, its cause and when the turn stopped, "Lost connection at
/// 03:31", "Claude is at capacity at 03:31", then how many tries, "· 5
/// tries"; once a try got through, how long it lasted, "Lost connection
/// from 03:31 to 05:49", "Claude was at capacity from 03:31 to 05:49", then
/// on which try, "· back on the 12th try", or "· back" where a message of
/// yours got through with no try. A run that ended otherwise says how long
/// it lasted and its tries, "· 3 tries", its tip why it ended
/// ([lostConnectionTip]).
({String what, String? detail}) lostConnectionWords(
  LostConnection line,
  AgentDescriptor agent,
) {
  final since = line.since ?? line.at;
  final until = line.backAt ?? line.endedAt;
  final tries = switch (line.tries) {
    < 1 => null,
    1 => '· 1 try',
    final n => '· $n tries',
  };
  if (until == null) {
    return (
      what: '${interruptionCause(line.cause, agent)} at ${_clock(since)}',
      detail: tries,
    );
  }
  final cause = switch (line.cause) {
    InterruptionCause.capacity => '${agent.name} was at capacity',
    final cause => interruptionCause(cause, agent),
  };
  return (
    what: '$cause from ${_clock(since)} to ${_clock(until)}',
    detail: switch ((line.endedFor, line.backOn)) {
      (LostConnectionEnd.back, final on?) => '· back on the ${ordinal(on)} try',
      (LostConnectionEnd.back, null) => '· back',
      _ => tries,
    },
  );
}

/// A lost connection's line's tip (S244): the agent's own words of its
/// latest failure, whole, after who said them and when, "Claude, at 04:04:
/// …"; for a run that ended other than back, why first, as "Paused.". Null
/// with neither.
String? lostConnectionTip(LostConnection line, AgentDescriptor agent) {
  final why = switch (line.endedFor) {
    null || LostConnectionEnd.back => null,
    LostConnectionEnd.paused => 'Paused.',
    LostConnectionEnd.archived => 'Archived.',
    LostConnectionEnd.fresh => 'Started fresh.',
    LostConnectionEnd.ended => 'Its agent ended.',
    LostConnectionEnd.interrupted => 'Interrupted.',
    LostConnectionEnd.usageLimit => "${agent.name}'s usage limit ran out.",
    LostConnectionEnd.login => "${agent.name}'s login was refused.",
    LostConnectionEnd.failed => 'Stopped by an error.',
    LostConnectionEnd.gaveUp => 'Ruddr gave up.',
    LostConnectionEnd.unknown => 'Ended.',
  };
  final said = switch ((line.words?.trim(), line.wordsAt)) {
    (final words?, final at?) when words.isNotEmpty =>
      '${agent.name}, at ${_clock(at)}: $words',
    (final words?, null) when words.isNotEmpty => '${agent.name}: $words',
    _ => null,
  };
  final parts = [?why, ?said];
  return parts.isEmpty ? null : parts.join('\n');
}

/// [at]'s time of day, as a line where a chat's turn stopped says it:
/// "03:31".
String _clock(DateTime at) {
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}';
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
/// Told again only as one of them draws otherwise ([DrawnChats]).
final interruptedProvider = Provider<List<Chat>>(
  (ref) => ref
      .watch(
        chatsProvider.select(
          (chats) => DrawnChats([
            for (final chat in chats.value ?? const <Chat>[])
              if (chat.interrupted != null) chat,
          ]),
        ),
      )
      .chats,
);

/// The first minute one of [chats]' interruptions resumes at that isn't
/// over at [now] (L619); null for none.
DateTime? nextTryOf(List<Chat> chats, DateTime now) => chats
    .map((chat) => chat.interrupted?.resumesAt)
    .nonNulls
    .where((at) => !minuteOver(at, now))
    .fold(
      null,
      (DateTime? first, at) => first == null || at.isBefore(first) ? at : first,
    );

/// When [interruptedWords] of [chats] next changes after [now]: the
/// earliest of their own words' changes ([interruptionWordsChange]); null
/// for none.
DateTime? interruptedWordsChange(List<Chat> chats, DateTime now) => chats
    .map((chat) => interruptionWordsChange(chat.interrupted, now))
    .nonNulls
    .fold(
      null,
      (DateTime? first, at) => first == null || at.isBefore(first) ? at : first,
    );

/// What the status bar's end and the phone's foot say of [chats], the
/// interrupted ones, at [now]: "5 interrupted · next try 17:42", or with no
/// next try, "5 interrupted"; when each is a restart's, which resumes by
/// itself, when the first does, "1 resumes at 14:36", "2 resume at 14:36"
/// (A180; design page 41, section 4). Once the last of their minutes is
/// over, "1 interrupted · Resuming…" (L619). Null for none.
String? interruptedWords(List<Chat> chats, DateTime now) {
  if (chats.isEmpty) return null;
  final next = nextTryOf(chats, now);
  if (next != null &&
      chats.every(
        (chat) => chat.interrupted?.cause == InterruptionCause.restart,
      )) {
    final resume = chats.length == 1 ? 'resumes' : 'resume';
    return '${chats.length} $resume at ${tryLabel(next, now)}';
  }
  return [
    '${chats.length} interrupted',
    if (next != null)
      'next try ${tryLabel(next, now)}'
    else if (chats.any((chat) => chat.interrupted?.resumesAt != null))
      resumingLabel,
  ].join(' · ');
}
