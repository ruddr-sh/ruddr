import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';
import 'decisions_state.dart';
import 'on_show.dart';

/// Marks decision [id]'s replies seen while what calls it shows them, a reply
/// that comes meanwhile too, so that none calls you as you read it
/// (decisions-app.md, A37's answers). With [versions], each version it shows
/// newer than the newest you had seen is marked seen too, as the panel
/// marks it; without, the version you saw stays where it was, as on the
/// phone, which draws no patch marks, so the desktop still marks what a
/// patch changed (A39's answers). Nothing is seen while it isn't [showing]
/// the decision, as on its way out.
void useDecisionSeen(
  WidgetRef ref,
  DecisionId id, {
  required bool versions,
  required bool showing,
}) {
  final (unseen, seenVersion) = ref.watch(
    decisionsProvider.select((decisions) {
      final row = decisions.value?.where((each) => each.id == id).firstOrNull;
      return (row?.replyUnseen ?? false, row?.seenVersion);
    }),
  );
  final shown = versions
      ? ref.watch(
          decisionViewProvider(id).select((view) => view.value?.version),
        )
      : null;
  // The version it shows, once it is newer than the newest you had seen.
  final newer = switch ((shown, seenVersion)) {
    (final shown?, final seen?) when shown > seen => shown,
    _ => null,
  };
  useEffect(() {
    if (showing && (unseen || newer != null)) {
      unawaited(seeDecisionIn(ref, id, version: newer));
    }
    return null;
  }, [id, showing, unseen, newer]);
}

/// Tells the server you saw decision [id]'s replies, and its [version] when
/// given: a call it doesn't take leaves the mark, and is reported.
Future<void> seeDecisionIn(WidgetRef ref, DecisionId id, {int? version}) async {
  try {
    await ref.read(backendProvider).seeDecision(id, version: version);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while marking a decision's replies seen"),
      ),
    );
  }
}

/// [child], decision [decision] shown, its replies and versions seen while
/// it is on show ([OnShow]; [useDecisionSeen]), in the panel's Decisions
/// and in a page's question: only this builds again as that turns, never
/// [child] (A280).
class DecisionSeen extends HookConsumerWidget {
  const DecisionSeen({super.key, required this.decision, required this.child});

  final DecisionId decision;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useDecisionSeen(ref, decision, versions: true, showing: OnShow.of(context));
    return child;
  }
}
