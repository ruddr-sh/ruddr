import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart' show ChatId;
import '../model/count_label.dart';
import '../model/page.dart' show PageEntryKind, PageNote;
import 'chat_draws.dart' show drawnOf;
import 'decision_thread.dart' show WaitingToSend;
import 'time.dart';

// What a thread says of itself, the same in every list of threads, a chat's,
// a page's, a file's and a review's (L718): how many replies it has, where
// your last words in it stand, and who resolved it and when.

/// How many [replies] a thread has, as its line, its row and its card say it:
/// nothing for none yet.
String repliesLabel(int replies) =>
    replies == 0 ? '' : countLabel(replies, 'reply', 'replies');

/// Where your words, a thread's last, stand until its agent has them.
enum YourWords {
  /// Waiting for you to press Send notes, on a page or a review.
  waits(WaitingToSend.line),

  /// Waiting for you to give them an agent, on a review that has none (A715).
  waitsForAgent(WaitingToSend.askLine),

  /// The server refused them (chat.md, *Your message shows as you send it*).
  notSent('Not sent'),

  /// Gone, and not yet given to its agent (L96).
  queued('Queued');

  const YourWords(this.label);

  final String label;
}

/// Where a thread stands, as its row in a list says it after its title: where
/// your [last] words in it do while its agent hasn't them, else its
/// [replies].
String threadStandsLabel(YourWords? last, {required int replies}) =>
    last?.label ?? repliesLabel(replies);

/// What a resolved thread says where its line has no room for who and when, as
/// folded in a review's code (review-threads/p1 A; design page 62's
/// `.tf .rs`), or where it isn't known, as of one resolved on GitHub.
const resolvedLabel = 'Resolved';

/// What a GitHub thread says once you resolved it here alone, GitHub's own
/// standing open (A787).
const resolvedHereLabel = 'Resolved here';

/// Who resolved a thread, its agent, by its name, [agent], or you, for
/// [byAgent] false; [whenLabelOf] says when after it: "Resolved by you at
/// 14:31", "Resolved by you yesterday", "Resolved by you on Dec 3".
String resolvedByLabel({required bool byAgent, String? agent}) =>
    'Resolved by ${byAgent ? agent ?? 'its agent' : 'you'}';

/// Who resolved a thread of [chat]'s, its agent or you ([resolvedByLabel]),
/// and when, [at], where that is known, following the clock; [after] stands
/// behind it, as a card's band has how to reopen it.
class ResolvedBy extends ConsumerWidget {
  const ResolvedBy({
    super.key,
    required this.chat,
    required this.byAgent,
    required this.at,
    this.after = '',
    this.style,
    this.maxLines,
  });

  /// Page [note]'s on its page of [chat], resolved: the version that answers
  /// it, "Resolved in v2", or who resolved it and when.
  static Widget ofNote(PageNote note, {required ChatId? chat}) {
    if (note.resolvedIn case final version? when version > 0) {
      return Text('Resolved in v$version');
    }
    final resolve = note.thread
        .where((entry) => entry.kind == PageEntryKind.resolve)
        .lastOrNull;
    // A finding is its reviewer's to resolve, whom its entry doesn't name.
    if (resolve == null || note.finding) return const Text(resolvedLabel);
    return ResolvedBy(chat: chat, byAgent: !resolve.byYou, at: resolve.at);
  }

  /// The chat whose agent it is.
  final ChatId? chat;
  final bool byAgent;
  final DateTime? at;
  final String after;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agent = ref.watch(drawnOf(chat, (chat) => chat.agentName));
    final who = resolvedByLabel(byAgent: byAgent, agent: agent);
    return switch (at) {
      final at? => Stamp(
        at,
        says: (at, now, hours) => '${whenLabelOf(who, at, now, hours)}$after',
        style: style,
        maxLines: maxLines,
      ),
      null => Text(
        '$who$after',
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: style,
      ),
    };
  }
}
