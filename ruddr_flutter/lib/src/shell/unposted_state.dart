import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/unposted.dart';
import '../theme/motion.dart';
import 'kept_follow.dart';

// What you haven't posted on GitHub, as a project's PRs and Issues views
// hold it (A398; github.md, *Drafts has a list*; design page 122): what the
// server tells, the tab over it, there only while something waits, and
// whether the view shows it.

/// What project [ProjectId]'s writes waiting for Post last told, for the
/// window's life, which its views open on ([KeptFollow]).
final unpostedKeptProvider = Provider<Map<ProjectId, List<Unposted>>>(
  (_) => {},
);

/// All that waits for Post in project [ProjectId], as the server tells it,
/// whichever repository it was written for.
final unpostedToldProvider = NotifierProvider.autoDispose
    .family<UnpostedFollow, AsyncValue<List<Unposted>>, ProjectId>(
      UnpostedFollow.new,
    );

/// Follows what waits for Post in project [key] while something reads it,
/// from what it last told ([unpostedKeptProvider]), as its pull requests
/// are followed.
class UnpostedFollow extends KeptFollow<ProjectId, List<Unposted>> {
  UnpostedFollow(super.key);

  @override
  Map<ProjectId, List<Unposted>> get kept => ref.read(unpostedKeptProvider);

  @override
  Stream<List<Unposted>> follow() =>
      ref.watch(backendProvider).watchUnposted(key);
}

/// Unposted of a project's PRs, its reviews, or of its Issues, its replies.
typedef UnpostedOf = (ProjectId, UnpostedKind);

/// What waits for Post in a project's PRs or its Issues, in its view's
/// order ([inWrittenOrder]): what was written for the repository it reads
/// now alone, the one its head names. Your pick of the other, its fork or
/// the source, brings that one's back. Null until the server has told it.
final unpostedProvider = Provider.autoDispose
    .family<List<Unposted>?, UnpostedOf>((ref, of) {
      final (project, kind) = of;
      final told = ref.watch(unpostedToldProvider(project)).value;
      // As GitHub reads a repository's name, whatever its case.
      final repository = ref
          .watch(projectGitHubProvider(project))
          ?.toLowerCase();
      if (told == null) return null;
      return inWrittenOrder([
        for (final row in told)
          if (row.kind == kind && row.repository.toLowerCase() == repository)
            row,
      ]);
    });

/// Whether you chose Unposted in a project's PRs or its Issues, kept by the
/// window while it runs, over the tab you were on before, which its view
/// keeps and goes back to.
final unpostedChosenProvider =
    NotifierProvider.family<UnpostedChosen, bool, UnpostedOf>(
      UnpostedChosen.new,
    );

class UnpostedChosen extends Notifier<bool> {
  UnpostedChosen(this.of);

  final UnpostedOf of;

  @override
  bool build() => false;

  void show() => state = true;

  /// Another tab is chosen, or the last write went, and Unposted with it.
  void leave() => state = false;
}

/// Whether a project's PRs or its Issues show Unposted: chosen, while
/// something waits.
final unpostedShownProvider = Provider.autoDispose.family<bool, UnpostedOf>(
  (ref, of) =>
      ref.watch(unpostedChosenProvider(of)) &&
      (ref.watch(unpostedProvider(of))?.isNotEmpty ?? false),
);

/// Whether the view shows Unposted ([unpostedShownProvider]). Once the last
/// write goes, the tab you were on before is the one chosen again, so that
/// a write that comes later never takes you off it.
bool useUnpostedShown(WidgetRef ref, UnpostedOf of) {
  final shown = ref.watch(unpostedShownProvider(of));
  final gone =
      ref.watch(unpostedChosenProvider(of)) &&
      ref.watch(unpostedProvider(of).select((rows) => rows?.isEmpty ?? false));
  final chosen = ref.read(unpostedChosenProvider(of).notifier);
  useEffect(() {
    if (gone) Future.microtask(chosen.leave);
    return null;
  }, [gone, chosen]);
  return shown;
}

/// Unposted among its view's tabs: how many wait, and how far it stands
/// open, from 0, not there, to 1, whole.
@immutable
class UnpostedTab {
  const UnpostedTab(this.count, this.comes);

  static const none = UnpostedTab(0, 0);

  /// Its label.
  static const label = 'Unposted';

  final int count;
  final double comes;

  /// Whether it stands there, coming or going too.
  bool get stands => comes > 0;
}

/// Unposted among [of]'s view's tabs, as it comes with the first write and
/// goes with the last: it opens in its place after the others, and folds
/// away there (motion.md, *The rule*), at once where the view opens on it.
UnpostedTab useUnpostedTab(BuildContext context, WidgetRef ref, UnpostedOf of) {
  final count = ref.watch(unpostedProvider(of).select((rows) => rows?.length));
  final waits = (count ?? 0) > 0;
  final opens = useAnimationController(initialValue: waits ? 1 : 0)
    ..duration = Motion.of(context).medium;
  final open = useMemoized(() => Motion.curved(opens), [opens]);
  useEffect(() => open.dispose, [open]);
  // What it last held, which it says as it folds away.
  final held = useRef(0);
  if (waits) held.value = count!;
  final told = useRef(count != null);
  useEffect(() {
    if (!told.value) {
      opens.value = waits ? 1 : 0;
    } else {
      waits ? opens.forward() : opens.reverse();
    }
    told.value = count != null;
    return null;
  }, [waits, count != null, of]);
  return UnpostedTab(held.value, useAnimation(open));
}
