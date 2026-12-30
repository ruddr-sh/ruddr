import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import '../model/unposted.dart';
import '../theme/form_factor.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/least_height.dart' show GiveWay;
import '../widgets/switch_band.dart';
import '../widgets/view_swap.dart';
import 'chat_area.dart' show viewRise;
import 'github_row.dart';
import 'issue_glance.dart' show IssueGlanceOver, IssueGlanceScope;
import 'project_unposted.dart';
import 'unposted_state.dart';

// The tabs of a project's PRs and of its Issues, and the view under them
// (A381, A400, A398; github.md, *PR lanes and a project's PRs*, *Issues*;
// design pages 98, 106 and 122, and on the phone pages 116 and 120).

/// The tabs of a project's PRs, or of its Issues: its own, [values], then
/// Unposted, null among them, there only while something waits for Post
/// (design page 122; A398).
@immutable
class GitHubTabs<T extends Enum> {
  const GitHubTabs({
    required this.values,
    required this.labelOf,
    required this.sizesIn,
    required this.shown,
    required this.unposted,
    this.alike = false,
  });

  final List<T> values;
  final String Function(T tab) labelOf;

  /// How many each holds in a project, as [ref] watches them, built again
  /// only as one of those counts changes.
  final int Function(T tab) Function(WidgetRef ref, ProjectId project) sizesIn;

  /// Which of them a project's view shows ([GitHubTabShown]).
  final NotifierProvider<GitHubTabShown<T>, T> Function(ProjectId project)
  shown;

  /// What its Unposted lists.
  final UnpostedKind unposted;

  /// Whether they stand each as wide where they fill the phone's width, as two
  /// do (page 116); else each as wide as its words need, as three whose words
  /// no width shared alike holds (page 120), and as any with Unposted after
  /// them (page 122).
  final bool alike;

  /// How wide project [project]'s switch stands in [context]'s type, each
  /// tab saying how many it holds as [ref] reads them: with its tabs' sides
  /// whole, and at its least, their sides narrowed as far as a picker short
  /// of room narrows them (look.md, *Tabs*), as a head lays out what stands
  /// beside it.
  ({double whole, double least}) widthsIn(
    BuildContext context,
    WidgetRef ref,
    ProjectId project, {
    UnpostedTab unposted = UnpostedTab.none,
  }) {
    final tabs = _drawn(
      context,
      ref,
      project,
      unposted: unposted,
      chosen: null,
      onChosen: (_) {},
      fill: false,
    );
    return (
      whole: tabs.wholeWidthIn(context),
      least: tabs.leastWidthIn(context),
    );
  }

  /// Them drawn, each saying how many it holds, then Unposted while it
  /// [unposted] stands; [chosen] raised, a click on one [onChosen].
  Tabs<T?> _drawn(
    BuildContext context,
    WidgetRef ref,
    ProjectId project, {
    required UnpostedTab unposted,
    required T? chosen,
    required ValueChanged<T?> onChosen,
    required bool fill,
  }) {
    final sizeOf = sizesIn(ref, project);
    final even = alike && !unposted.stands;
    return Tabs<T?>(
      fill: fill && even,
      fillsByWords: fill && !even,
      values: [...values, if (unposted.stands) null],
      chosen: chosen,
      labelOf: (tab) => tab == null ? UnpostedTab.label : labelOf(tab),
      sizeOf: (tab) => tab == null ? unposted.count : sizeOf(tab),
      comesOf: (tab) => tab == null ? unposted.comes : 1,
      onChosen: onChosen,
      height: Tabs.heightOn(context),
    );
  }
}

/// Which of its [GitHubTabs] a project's PRs or Issues show, [opensOn] until
/// you switch, kept by the window while it runs.
class GitHubTabShown<T extends Enum> extends Notifier<T> {
  GitHubTabShown(this.opensOn);

  final T opensOn;

  @override
  T build() => opensOn;

  void show(T tab) => state = tab;
}

/// A project's PRs' or Issues' switch, beside its view's heading, or in a
/// band of its own over the list where the head can't hold it (A385), and on
/// the phone across the whole width ([fill]): its [tabs], each with how many
/// it holds, the rail's tabs (look.md, *Tabs*), then Unposted, with how many
/// wait there, while something does ([unposted]; page 122; A398).
class GitHubTabSwitch<T extends Enum> extends ConsumerWidget {
  const GitHubTabSwitch({
    super.key,
    required this.tabs,
    required this.project,
    required this.unposted,
    this.fill = false,
  });

  final GitHubTabs<T> tabs;
  final ProjectId project;

  /// Unposted after its tabs ([useUnpostedTab]).
  final UnpostedTab unposted;

  /// Whether its tabs fill the width they're given.
  final bool fill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final of = (project, tabs.unposted);
    final shown = tabs.shown(project);
    return tabs._drawn(
      context,
      ref,
      project,
      unposted: unposted,
      chosen: ref.watch(unpostedShownProvider(of)) ? null : ref.watch(shown),
      onChosen: (tab) {
        final chosen = ref.read(unpostedChosenProvider(of).notifier);
        if (tab == null) return chosen.show();
        chosen.leave();
        ref.read(shown.notifier).show(tab);
      },
      fill: fill,
    );
  }
}

/// [project]'s PRs or Issues in the tab their switch shows
/// ([GitHubTabSwitch]), another tab fading in as another view does
/// (motion.md, *Another view fades in*): one to its right, forward, from
/// below, and one to its left, back, from above; or under Unposted, a
/// further tab, what waits there for Post ([UnpostedList]; design page 122;
/// A398), the tab you were on back in its place once the last goes.
///
/// An issue at a glance opens over it, in its [glance], and on the phone on
/// a screen of its own (A397, A473).
class GitHubTabsView<T extends Enum> extends HookConsumerWidget {
  const GitHubTabsView({
    super.key,
    required this.project,
    required this.tabs,
    required this.list,
    this.find = '',
    required this.glance,
    required this.switchOver,
  });

  final Project project;
  final GitHubTabs<T> tabs;

  /// What each tab lists.
  final Widget Function(T tab) list;

  /// What Find holds, which narrows Unposted too; nothing in a view with none.
  final String find;

  final IssueGlanceOver glance;

  /// Whether its switch stands over it, in a band of its own ([SwitchBand])
  /// on its rows' edge, as where its view's head can't hold it beside its
  /// heading (A385), and on the phone, whose app bar holds none (A472, A473).
  final bool switchOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(tabs.shown(project.id));
    final phone = FormFactor.of(context) == FormFactor.phone;
    final of = (project.id, tabs.unposted);
    final unposted = useUnpostedShown(ref, of);
    final unpostedTab = useUnpostedTab(context, ref, of);
    final at = unposted ? tabs.values.length : shown.index;
    final was = useRef(at);
    final forward = at >= was.value;
    was.value = at;
    final rows = UnpostedPost(
      project: project.id,
      builder: (context, post) => ViewSwap(
        rise: forward ? viewRise : -viewRise,
        child: unposted
            ? UnpostedList(
                key: const ValueKey(#unposted),
                project: project,
                kind: tabs.unposted,
                find: find,
                onPost: post,
              )
            : KeyedSubtree(key: ValueKey(shown), child: list(shown)),
      ),
    );
    final lists = IssueGlanceScope(
      project: project.id,
      child: phone
          ? rows
          : Stack(fit: StackFit.expand, children: [rows, glance]),
    );
    if (!switchOver) return lists;
    // Under a sheet you write in, the keyboard can leave it less than its
    // switch takes, on a phone on its side (L686).
    return GiveWay(
      top: SwitchBand(
        side: GitHubList.rowsSideOf(context),
        child: GitHubTabSwitch(
          tabs: tabs,
          project: project.id,
          unposted: unpostedTab,
          fill: phone,
        ),
      ),
      body: lists,
      foot: const SizedBox.shrink(),
    );
  }
}
