import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/call_words.dart' show decisionNamed;

import '../backend/backend.dart';
import '../model/decision.dart';
import '../model/page.dart' show lastNumberOf;
import 'decisions_state.dart';
import 'on_show.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'threads_open.dart' show useOpenThread;

/// Marks decision [id]'s replies seen while what calls it shows them, a reply
/// that comes meanwhile too, so that none calls you as you read it
/// (decisions-app.md, A37's answers). Each version it shows newer than the
/// newest you had seen is marked seen too, in the panel and on the phone
/// alike, which both draw what a patch changed (A434). Nothing is seen while
/// it isn't [showing] the decision, as on its way out, nor while what it
/// stands in isn't seen ([OnShow.seenOf]): off show, or with you away, its
/// window behind another app's, the PC left or locked, or the phone's app
/// left, as a chat isn't (A450). A reply that comes then calls you, and is
/// seen as you come back to it.
void useDecisionSeen(WidgetRef ref, DecisionId id, {required bool showing}) {
  final (unseen, seenVersion) = ref.watch(
    decisionsProvider.select((decisions) {
      final row = decisions.value?.where((each) => each.id == id).firstOrNull;
      return (row?.replyUnseen ?? false, row?.seenVersion);
    }),
  );
  // What it shows: its version, and the latest entry of its thread drawn.
  final (shown, upTo) = ref.watch(
    decisionViewProvider(id).select(
      (view) => switch (view.value) {
        final view? => (
          view.version,
          lastNumberOf(view.thread.map((entry) => entry.id)),
        ),
        null => (null, null),
      },
    ),
  );
  // The version it shows, once it is newer than the newest you had seen.
  final newer = switch ((shown, seenVersion)) {
    (final shown?, final seen?) when shown > seen => shown,
    _ => null,
  };
  // As the phone kept it, it may miss what came to it since (A619).
  final told =
      ref.watch(serverToldProvider(KeptList.decisions)) &&
      (!ref.watch(backendProvider).decisionsKept.containsKey(id) ||
          ref.watch(decisionViewToldProvider(id)));
  final context = useContext();
  // Open, a call of its own is seen here, with you in front or not (A674),
  // once its thread is in: a reply comes to it ahead of its call.
  useOpenThread(
    ref,
    OnShow.of(context) && showing ? decisionNamed(id.value) : null,
    drawn: told && shown != null,
    holds: () => ref.read(serverToldProvider(KeptList.decisions)),
  );
  final seeing = OnShow.seenOf(context) && showing && told;
  // A reply that comes while a call is on its way is seen once it's drawn
  // too, by a call of its own (S830); nothing is before any of it is.
  useEffect(() {
    if (seeing && upTo != null && (unseen || newer != null)) {
      unawaited(seeDecisionIn(ref, id, version: newer, upTo: upTo));
    }
    return null;
  }, [id, seeing, unseen, newer, upTo]);
}

/// Whether decision [id], opened alone, is drawn: not while its page may yet
/// come ([askedOnProvider]), as the lists do or its PC answers again, since
/// it goes there then ([SidePanels]), and never as it goes. With its PC out of
/// reach it's drawn as the phone has it, and once drawn, it stays (A628).
bool useDrawnAlone(WidgetRef ref, DecisionId id) {
  final (:page, :known) = ref.watch(askedOnProvider(id));
  final read =
      ref.watch(
        decisionsProvider.select(
          (decisions) => decisions.value?.any((each) => each.id == id) ?? false,
        ),
      ) &&
      ref.watch(decisionViewProvider(id).select((view) => view.hasValue));
  final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
  final panels = ref.watch(sidePanelsProvider.notifier);
  final was = useRef<DecisionId?>(null);
  final drawn =
      was.value == id ||
      read && (page == null ? known || lost : panels.staysAlone(id));
  if (drawn) was.value = id;
  useEffect(() {
    if (drawn) panels.drawnAlone(id);
    return null;
  }, [id, drawn]);
  return drawn;
}

/// Tells the server you saw decision [id]'s replies up to [upTo], the number
/// of the latest entry drawn, and its [version] when given: a call it
/// doesn't take leaves the mark, and is reported.
Future<void> seeDecisionIn(
  WidgetRef ref,
  DecisionId id, {
  int? version,
  required int upTo,
}) async {
  try {
    await ref
        .read(backendProvider)
        .seeDecision(id, version: version, upTo: upTo);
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
/// it is on show with you in front ([OnShow.seenOf]; [useDecisionSeen]), in
/// the panel's Decisions and in a page's question: only this builds again
/// as that turns, never [child] (A280).
class DecisionSeen extends HookConsumerWidget {
  const DecisionSeen({
    super.key,
    required this.decision,
    this.alone = false,
    required this.child,
  });

  final DecisionId decision;

  /// Whether it's shown alone, and so seen only once it's drawn
  /// ([useDrawnAlone]).
  final bool alone;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Where it stands never turns it into the other.
    final drawn = !alone || useDrawnAlone(ref, decision);
    useDecisionSeen(ref, decision, showing: OnShow.of(context) && drawn);
    return child;
  }
}
