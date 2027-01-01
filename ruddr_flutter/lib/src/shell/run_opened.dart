import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/counts.dart' show withThousands;

import '../model/background_opened.dart';
import '../theme/palette.dart';
import '../widgets/escape_order.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/whole_or_none.dart';
import 'chat_find_state.dart';
import 'chat_find_view.dart' show useFindShows;
import 'find_field.dart' show FindKeys;
import 'find_through.dart';
import 'last_acted.dart' show ActedIn;
import 'on_show.dart' show OnShow;
import 'phone_line.dart' show phoneFrameProvider;
import 'thread_state.dart';
import 'thread_view.dart';
import 'trail.dart';
import 'window_keys.dart' show findsWithin;

// What a subagent a chat's agent runs beside its turn shows once its run is opened
// (A766; design page 150, *What a click opens*), in the side panel and on a screen
// of the phone's alike: the chat's own thread in another place. A command unfolds
// in the list instead (`command_run.dart`).

/// The run of a chat's subagent, [run], to read alone: nothing in it is written
/// to, as only its agent writes to it. Once you clicked in it, Ctrl+F opens its
/// Find, in its panel's head ([RunHead]), and Escape closes that first; on the
/// phone it has none.
class SubagentRunShows extends HookConsumerWidget {
  const SubagentRunShows({super.key, required this.run});

  final RunOf run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = runFindProvider(run);
    useFindShows(ref.read(find.notifier));
    useEffect(() {
      final leaves = [
        FindKeys.opens(() {
          if (!context.mounted ||
              !OnShow.now(context) ||
              ref.read(phoneFrameProvider).stands ||
              findsWithin(ref) != ActedIn.panel) {
            return false;
          }
          ref.read(find.notifier).ask();
          return true;
        }),
        EscapeOrder.join(() {
          if (!context.mounted ||
              !OnShow.now(context) ||
              !ref.read(find).open) {
            return false;
          }
          ref.read(find.notifier).close();
          return true;
        }),
      ];
      return () {
        for (final leave in leaves) {
          leave();
        }
      };
    }, [run]);
    return ColoredBox(
      color: Palette.of(context).page,
      child: ScrolledIn(
        view: ScrolledView.thread,
        child: ThreadView(chat: run.chat, run: run.id),
      ),
    );
  }
}

/// The name of an opened [run] in its panel's head, [child], and in its place the
/// Find of a subagent's run while that's open, as a check's log has its. It goes
/// through what it found as a chat's does, from the newest to the older ones, and
/// says which one you're on. [child] alone for no [run].
class RunHead extends ConsumerWidget {
  const RunHead({super.key, required this.run, required this.child});

  static const hint = 'Find in this run';

  final Place? run;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (run case (PlaceKind.subagent, final RunOf run)) {
      final finding = ref.watch(runFindProvider(run));
      final finds = ref.read(runFindProvider(run).notifier);
      if (finding.open) {
        final count = finding.found.length;
        return FindThroughField.of(
          hint: hint,
          typed: finding.typed,
          says: switch (finding) {
            _ when !finding.told => null,
            ChatFinding(:final on?) =>
              '${withThousands(on + 1)} of ${withThousands(count)}',
            ChatFinding(reads: true) => null,
            ChatFinding(failed: _?) => "Couldn't look",
            _ => 'No results',
          },
          asks: finding.asks,
          look: finds.look,
          step: (by) => finds.onceFound(() {
            if (finds.stepped(by) case final at?) finds.go(at);
          }),
          close: finds.close,
        );
      }
    }
    return child;
  }
}

/// What the head over an opened run says of it: its name, [builder] given what it
/// was started for, or its kind where that isn't told; or, by
/// [RunTitle.detail], what it is, its kind and its model.
/// Given null for no [run], and until what it says comes.
class RunTitle extends ConsumerWidget {
  const RunTitle({super.key, required this.run, required this.builder})
    : _detail = false;

  const RunTitle.detail({super.key, required this.run, required this.builder})
    : _detail = true;

  final Place? run;
  final Widget Function(String? words) builder;
  final bool _detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) => builder(switch (run) {
    (PlaceKind.subagent, final RunOf run) => ref.watch(
      runThreadProvider(run).select(
        (thread) => _detail ? runDetailOf(thread.run) : runTitleOf(thread.run),
      ),
    ),
    _ => null,
  });
}

/// What the head over an opened [run] says it is, at the end of the room its name
/// leaves it: its kind and its model where they stand whole, else its kind alone,
/// else nothing, never a piece of either.
class RunDetail extends ConsumerWidget {
  const RunDetail({super.key, required this.run, required this.style});

  final Place run;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:whole, :kind) = switch (run) {
      (PlaceKind.subagent, final RunOf run) => ref.watch(
        runThreadProvider(run).select(
          (thread) =>
              (whole: runDetailOf(thread.run), kind: _kindOf(thread.run)),
        ),
      ),
      _ => (whole: '', kind: null),
    };
    Widget words(String words) =>
        Text(words, maxLines: 1, softWrap: false, style: style);
    final least = WholeOrNone(child: words(kind ?? whole));
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: kind == null || kind == whole
          ? least
          : WholeOrElse(between: false, whole: words(whole), instead: least),
    );
  }
}

/// What [run] was started for, or its kind; nothing until it's told.
String runTitleOf(SubagentRun? run) =>
    run?.subagent.words ??
    run?.subagent.type ??
    (run == null ? '' : 'A subagent');

/// [run]'s kind, where its name isn't that already ([runTitleOf]).
String? _kindOf(SubagentRun? run) =>
    run?.subagent.words == null ? null : run?.subagent.type;

/// What [run] is: its kind and its model, `Explore · Haiku 5.5`, what isn't told
/// left out.
String runDetailOf(SubagentRun? run) =>
    [?_kindOf(run), ?run?.subagent.model].join(' · ');
