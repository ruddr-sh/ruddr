import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/phone_platform.dart' show isPhone;
import 'leaving.dart';

// What a screen reader says aloud as it changes, wherever it is itself (A775). A live
// region says it on a phone alone: Flutter 3.44.4's engine tells Windows and a Mac
// nothing of one. `embedder_semantics_update.cc:51` hands on that a node is live, and
// the bridge both systems share, `common/accessibility_bridge.cc`, reads it nowhere;
// what it leaves unset, `kLiveStatus`, is all that `ax_event_generator.cc:636` goes by.
// An announcement they do say.

/// [child], whose [words] a screen reader says once as they come where it can read
/// them, and once as they change; again where they left and came back the same. Those
/// it can't read yet, as of a chat made ready out of sight or of what stands under a
/// dialog, wait until it can.
class SaidAloud extends StatelessWidget {
  const SaidAloud({
    super.key,
    required this.words,
    this.asks = false,
    required this.child,
  });

  /// What's said, and heard in [child]'s place; null while there's nothing to say:
  /// [child] is heard as it is.
  final String? words;

  /// Whether they ask something of you, or refuse it: said at once, over what's being
  /// read, where the system can ([sayAloud]).
  final bool asks;

  final Widget child;

  @override
  Widget build(BuildContext context) => _Said(
    words: words,
    leaves: Leaving.follow(context),
    asks: asks,
    view: View.of(context),
    child: child,
  );
}

class _Said extends SingleChildRenderObjectWidget {
  const _Said({
    required this.words,
    required this.leaves,
    required this.asks,
    required this.view,
    super.child,
  });

  final String? words;

  /// Whether it's on its way out, heard no more: a phone's engine says a live region
  /// that comes back only where it had gone (`AccessibilityBridge.java:2027`,
  /// `SemanticsObject.mm:359`).
  final bool leaves;

  final bool asks;
  final FlutterView view;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSaid(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSaid renderObject) =>
      renderObject.says = this;
}

/// Says what it's told to once its node is among those a screen reader reads, whatever
/// keeps it out of them: only they know.
class _RenderSaid extends RenderProxyBox {
  _RenderSaid(this._says);

  _Said _says;
  set says(_Said says) {
    final changes = says.words != _says.words || says.leaves != _says.leaves;
    _says = says;
    if (!changes) return;
    if (_words == null) _last = null;
    markNeedsSemanticsUpdate();
  }

  String? get _words => _says.leaves ? null : _says.words;

  /// What it said last, since it came.
  String? _last;

  SemanticsNode? _node;

  /// What tells that the nodes changed: none while no reader is on.
  SemanticsOwner? _nodes;

  void _follow(SemanticsOwner? nodes) {
    if (nodes == _nodes) return;
    _nodes?.removeListener(_look);
    _nodes = nodes?..addListener(_look);
  }

  void _look() {
    final words = _words;
    if (words == null || words == _last) return;
    if (!(_node?.attached ?? false)) return;
    _last = words;
    // A phone says them by itself: twice, with these.
    if (!isPhone(defaultTargetPlatform)) {
      sayAloud(_says.view, words, asks: _says.asks);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow(owner.semanticsOwner);
  }

  @override
  void detach() {
    _follow(null);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_words case final words?) {
      config
        ..isSemanticBoundary = true
        ..textDirection = TextDirection.ltr
        ..label = words
        ..liveRegion = isPhone(defaultTargetPlatform);
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_says.words == null) super.visitChildrenForSemantics(visitor);
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    super.assembleSemanticsNode(node, config, children);
    _node = node;
    _follow(owner?.semanticsOwner);
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _node = null;
  }
}

/// What's to be said as this frame, or this key, is done, by the window it's in.
final _next = <FlutterView, ({Set<String> asked, Set<String> told})>{};

/// Has a screen reader say [words] in the window [view]: over what it's reading where
/// it [asks] something of you, else after it. A Mac and Linux tell the two apart, and
/// have what asks first where both come together. Windows says each at once, and keeps
/// one announcement, whose words the next takes the place of
/// (`flutter_windows_view.cc:872`): there, what comes together is said as one.
void sayAloud(FlutterView view, String words, {bool asks = false}) {
  if (!SemanticsBinding.instance.semanticsEnabled || words.isEmpty) return;
  if (_next.isEmpty) scheduleMicrotask(_sayNext);
  final (:asked, :told) = _next.putIfAbsent(view, () => (asked: {}, told: {}));
  (asks ? asked : told).add(words);
}

void _sayNext() {
  final next = Map.of(_next);
  _next.clear();
  for (final MapEntry(key: view, value: (:asked, :told)) in next.entries) {
    void say(Set<String> words, {required bool asks}) {
      if (words.isEmpty) return;
      unawaited(
        SemanticsService.sendAnnouncement(
          view,
          words.join('\n'),
          TextDirection.ltr,
          assertiveness: asks ? Assertiveness.assertive : Assertiveness.polite,
        ),
      );
    }

    if (defaultTargetPlatform == TargetPlatform.windows) {
      say({...asked, ...told}, asks: asked.isNotEmpty);
    } else {
      say(asked, asks: true);
      say(told, asks: false);
    }
  }
}
