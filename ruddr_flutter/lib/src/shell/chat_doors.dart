import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'decisions_state.dart';
import 'pages_state.dart';
import 'project_decisions.dart';

// A chat's doors in its header (navigation.md, *One door per kind*; design
// page 14, state 1): Pages and Decisions, each once the chat has one, each
// counting what waits on you, each opening what it holds in the side panel,
// and on the phone its list on a screen of its own.

/// Chat [ChatId]'s door to [PanelKind] (navigation.md, *One door per
/// kind*): how many of what it holds wait on you, as its count says, or
/// null while the chat has none of it, and so no door to it. Pages counts
/// the chat's pages that wait on you, as a page stands for its questions
/// and your notes on it: with a question waiting on you, or notes of yours
/// to send; Decisions, its decisions and its team's waiting on you, Not
/// blocking ones and a page's questions among them.
final chatDoorProvider = Provider.autoDispose.family<int?, (ChatId, PanelKind)>(
  (ref, of) {
    final (chat, kind) = of;
    switch (kind) {
      case PanelKind.pages:
        final pages =
            ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
        var any = false;
        var waiting = 0;
        for (final page in pages) {
          if (page.chat != chat) continue;
          any = true;
          final questions = ref.watch(pageQuestionsProvider(page.id));
          if (questions.any((question) => question.onYou) ||
              ref.watch(pageNotesToSendProvider(page.id)) > 0) {
            waiting++;
          }
        }
        return any ? waiting : null;
      case PanelKind.decisions:
        final decisions = ref.watch(chatDecisionsProvider(chat));
        if (decisions.isEmpty) return null;
        return decisions.where((decision) => decision.onYou).length;
    }
  },
);

/// Chat [chat]'s doors, as its header and the phone's app bar end in them:
/// one for each kind the chat has, in the drawing's order.
List<Widget> chatDoorsOf(WidgetRef ref, ChatId chat) => [
  for (final kind in PanelKind.values)
    if (ref.watch(chatDoorProvider((chat, kind))) case final waiting?)
      ChatDoor(key: ValueKey(kind), chat: chat, kind: kind, waiting: waiting),
];

/// A door in a chat's header (design page 14's `.tbtn.ghost`): [kind]'s
/// icon, its name, and how many of what it holds wait on you, [waiting], in
/// the accent, none while none does. Its ground rises under the pointer and
/// while the side panel shows what it holds, the door you are in, each as
/// a small change of state does (motion.md). A click goes through it
/// ([SidePanelNotifier.door]). Where the header is narrow, its name folds
/// away, its icon and count kept ([NameAndDoors]).
class ChatDoor extends HookConsumerWidget {
  const ChatDoor({
    super.key,
    required this.chat,
    required this.kind,
    required this.waiting,
  });

  final ChatId chat;
  final PanelKind kind;
  final int waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final within = ref.watch(
      sidePanelProvider.select((panel) => panel.open && panel.shows == kind),
    );
    final glyph = switch (kind) {
      PanelKind.pages => Glyphs.pages,
      PanelKind.decisions => Glyphs.decide,
    };
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: within,
        label: switch (waiting) {
          0 => kind.label,
          1 => '${kind.label}, 1 waits on you',
          _ => '${kind.label}, $waiting wait on you',
        },
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            onTap: () => ref.read(sidePanelProvider.notifier).door(chat, kind),
            child: StateFade(
              on: hovered.value || within,
              builder: (context, ground, _) => Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * ground,
                  ),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                // The door you are in reads in ink, the others muted.
                child: StateFade(
                  on: within,
                  builder: (context, inside, _) {
                    final ink = Color.lerp(palette.ink2, palette.ink, inside)!;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Glyph(glyph, size: 14, color: ink),
                        Flexible(
                          child: _Whole(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 6,
                              ),
                              child: Text(
                                kind.label,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  fontWeight: FontWeight.w500,
                                  height: 1,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (waiting > 0)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 6),
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 16),
                              height: 16,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: palette.accent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$waiting',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1,
                                  color: palette.onAccent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], a door's name, whole or not at all: as wide as it is where the
/// door has the room, else none of it, not drawn, touched or read.
class _Whole extends SingleChildRenderObjectWidget {
  const _Whole({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWhole();
}

class _RenderWhole extends RenderProxyBox {
  /// Whether its child shows, whole.
  var _shows = true;

  // Folded, it takes nothing.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = child!.getDryLayout(
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    return constraints.constrain(
      whole.width <= constraints.maxWidth + precisionErrorTolerance
          ? whole
          : Size(0, whole.height),
    );
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final shows =
        child.size.width <= constraints.maxWidth + precisionErrorTolerance;
    if (shows != _shows) {
      _shows = shows;
      markNeedsSemanticsUpdate();
    }
    size = constraints.constrain(
      shows ? child.size : Size(0, child.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shows) super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shows && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shows) super.visitChildrenForSemantics(visitor);
  }
}

/// A header row's [name], and what follows it, then [doors] at its end,
/// [gap] before each (navigation.md, *One door per kind*): the doors with
/// their names while [name] stands whole before them, else with their
/// icons and counts alone, [name] taking the room left, cut short if it
/// must be. In the chat's header and the phone's app bar.
class NameAndDoors extends MultiChildRenderObjectWidget {
  NameAndDoors({
    super.key,
    required Widget name,
    required List<Widget> doors,
    this.gap = 10,
  }) : super(children: [name, ...doors]);

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderNameAndDoors(gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNameAndDoors renderObject,
  ) => renderObject.gap = gap;
}

class _DoorSlot extends ContainerBoxParentData<RenderBox> {}

/// How [NameAndDoors] lays its name and doors out: the doors at the end,
/// with their names while the name stands whole before them.
class RenderNameAndDoors extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DoorSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DoorSlot> {
  RenderNameAndDoors(this._gap);

  double _gap;

  set gap(double gap) {
    if (gap == _gap) return;
    _gap = gap;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DoorSlot) child.parentData = _DoorSlot();
  }

  @override
  void performLayout() {
    final name = firstChild!;
    final doors = [
      for (var door = childAfter(name); door != null; door = childAfter(door))
        door,
    ];
    final room = constraints.maxWidth;
    final tall = BoxConstraints(maxHeight: constraints.maxHeight);
    double widthOf(RenderBox door, bool named) => named
        ? door.getMaxIntrinsicWidth(double.infinity)
        : door.getMinIntrinsicWidth(double.infinity);
    double across(bool named) =>
        doors.fold<double>(0, (sum, door) => sum + _gap + widthOf(door, named));
    // Named while the name stands whole in the room the named doors leave:
    // laid out there, it is cut short only when it takes all of it.
    var named = doors.isNotEmpty && room - across(true) > 0;
    if (named) {
      final left = room - across(true);
      name.layout(tall.copyWith(maxWidth: left), parentUsesSize: true);
      named = name.size.width < left - precisionErrorTolerance;
    }
    final doorsWidth = across(named);
    if (!named) {
      name.layout(
        tall.copyWith(maxWidth: math.max(0, room - doorsWidth)),
        parentUsesSize: true,
      );
    }
    var height = name.size.height;
    for (final door in doors) {
      door.layout(
        tall.copyWith(maxWidth: widthOf(door, named)),
        parentUsesSize: true,
      );
      height = math.max(height, door.size.height);
    }
    size = constraints.constrain(Size(room, height));
    (name.parentData! as _DoorSlot).offset = Offset(
      0,
      (size.height - name.size.height) / 2,
    );
    var x = size.width - doorsWidth;
    for (final door in doors) {
      x += _gap;
      (door.parentData! as _DoorSlot).offset = Offset(
        x,
        (size.height - door.size.height) / 2,
      );
      x += door.size.width;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
