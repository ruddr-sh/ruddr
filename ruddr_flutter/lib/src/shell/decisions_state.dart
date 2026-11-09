import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';

// What the window keeps of the decisions (decisions.md): each one's view,
// read as its panel or its row needs it, the side panel that shows one, and
// what its capture bar shows.

/// Decision [id] as its panel shows it, read again when its row tells of a
/// new version, which comes only on a new watch (decisions.get): until it
/// comes, the last one stays. A decision the server refuses fails it, and
/// it stays failed.
final decisionViewProvider = StreamProvider.autoDispose
    .family<DecisionView, DecisionId>((ref, id) {
      ref.watch(
        decisionsProvider.select(
          (decisions) => decisions.value
              ?.where((decision) => decision.id == id)
              .firstOrNull
              ?.latestVersion,
        ),
      );
      return ref.watch(backendProvider).watchDecision(id);
    }, retry: (_, _) => null);

/// An open decision as Needs you or Not blocking lists it, with its
/// question.
@immutable
class ListedDecision {
  const ListedDecision(this.decision, this.question);

  final Decision decision;

  /// Its question, from its latest version.
  final String question;

  @override
  bool operator ==(Object other) =>
      other is ListedDecision &&
      other.decision == decision &&
      other.question == question;

  @override
  int get hashCode => Object.hash(decision, question);
}

/// The question of decision [id] as its row says it, once its view is read:
/// its topic and code for one the server refuses to show.
final _questionProvider = Provider.autoDispose.family<String?, DecisionId>((
  ref,
  id,
) {
  final view = ref.watch(decisionViewProvider(id));
  if (view.value case final view?) return view.question;
  if (!view.hasError) return null;
  final decision = ref
      .watch(decisionsProvider)
      .value
      ?.where((decision) => decision.id == id)
      .firstOrNull;
  return decision == null
      ? null
      : '${decision.topicLabel} ${decision.codeLabel}';
});

/// Each open decision, in the order they were opened, from the moment its
/// question is read, so that its row comes whole (decisions-app.md, A36's
/// answer 1).
final listedDecisionsProvider = Provider<List<ListedDecision>>((ref) {
  final decisions = ref.watch(decisionsProvider).value ?? const <Decision>[];
  return [
    for (final decision in decisions)
      if (decision.open)
        if (ref.watch(_questionProvider(decision.id)) case final question?)
          ListedDecision(decision, question),
  ];
});

/// What the side panel shows (shell.md, *One side panel*): a decision, in
/// its Decisions tab, or nothing while it is closed; and whether Expand gave
/// it the whole window.
@immutable
class SidePanel {
  const SidePanel({this.decision, this.expanded = false});

  /// The decision it shows, or null while it is closed.
  final DecisionId? decision;

  final bool expanded;

  @override
  bool operator ==(Object other) =>
      other is SidePanel &&
      other.decision == decision &&
      other.expanded == expanded;

  @override
  int get hashCode => Object.hash(decision, expanded);
}

/// The side panel, closed at launch. It stays open as other chats open,
/// until it is closed.
final sidePanelProvider = NotifierProvider<SidePanelNotifier, SidePanel>(
  SidePanelNotifier.new,
);

class SidePanelNotifier extends Notifier<SidePanel> {
  @override
  SidePanel build() => const SidePanel();

  /// Shows [decision], beside the chat or, expanded, still over the window.
  void open(DecisionId decision) =>
      state = SidePanel(decision: decision, expanded: state.expanded);

  /// Closes the panel, docked again for the next one it shows.
  void close() => state = const SidePanel();

  /// Gives the panel the whole window.
  void expand() {
    if (state.decision == null) return;
    state = SidePanel(decision: state.decision, expanded: true);
  }

  /// Docks the panel beside the chat again.
  void collapse() => state = SidePanel(decision: state.decision);
}

/// The bytes of a capture: of decision [key].$1, by its name, [key].$2, at
/// the reading of its view's captures [key].$3
/// ([DecisionView.capturesReading]).
final captureBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, (DecisionId, String, (int, int))>(
      (ref, key) => ref.watch(backendProvider).capture(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// The parts of a decision's captures that the capture bar switches
/// (decisions.md, *Captures*), each in the bar's order: the states in their
/// names' order, the widths widest first, and the themes light, then dark,
/// then any other in its name's order.
@immutable
class CaptureParts {
  const CaptureParts({
    required this.states,
    required this.widths,
    required this.themes,
  });

  /// The parts of [captures].
  factory CaptureParts.of(Iterable<Capture> captures) {
    int themeOrder(String a, String b) {
      int rank(String theme) => switch (theme) {
        'light' => 0,
        'dark' => 1,
        _ => 2,
      };
      final ranked = rank(a).compareTo(rank(b));
      return ranked != 0 ? ranked : a.compareTo(b);
    }

    return CaptureParts(
      states: {for (final capture in captures) capture.state}.toList()..sort(),
      widths: {for (final capture in captures) capture.width}.toList()
        ..sort((a, b) => b.compareTo(a)),
      themes: {for (final capture in captures) capture.theme}.toList()
        ..sort(themeOrder),
    );
  }

  final List<String> states;
  final List<int> widths;
  final List<String> themes;

  /// Whether there's nothing to switch: no captures.
  bool get isEmpty => states.isEmpty;

  /// What the bar shows of [choice]: each part as chosen while the captures
  /// have it, else the first state, the widest width, and the theme of
  /// [brightness], the app's, when the captures have it.
  CaptureShown shownOf(CaptureChoice choice, Brightness brightness) {
    final theme = switch (brightness) {
      Brightness.light => 'light',
      Brightness.dark => 'dark',
    };
    return CaptureShown(
      state: states.contains(choice.state) ? choice.state! : states.first,
      width: widths.contains(choice.width) ? choice.width! : widths.first,
      theme: themes.contains(choice.theme)
          ? choice.theme!
          : themes.contains(theme)
          ? theme
          : themes.first,
    );
  }
}

/// What the capture bar shows: a state, a width and a theme.
@immutable
class CaptureShown {
  const CaptureShown({
    required this.state,
    required this.width,
    required this.theme,
  });

  final String state;
  final int width;
  final String theme;

  /// The name of [option]'s capture at it, whether the agent made it or
  /// not.
  String nameOf(String option) =>
      '${option.toLowerCase()}.$state.$width.$theme.png';
}

/// What you chose on a decision's capture bar, part by part; a part you
/// didn't choose shows as [CaptureParts.shownOf] starts it.
@immutable
class CaptureChoice {
  const CaptureChoice({this.state, this.width, this.theme});

  final String? state;
  final int? width;
  final String? theme;

  @override
  bool operator ==(Object other) =>
      other is CaptureChoice &&
      other.state == state &&
      other.width == width &&
      other.theme == theme;

  @override
  int get hashCode => Object.hash(state, width, theme);
}

/// What you chose on decision [id]'s capture bar, while it shows, docked or
/// expanded alike.
final captureChoiceProvider = NotifierProvider.autoDispose
    .family<CaptureChoiceNotifier, CaptureChoice, DecisionId>(
      CaptureChoiceNotifier.new,
    );

class CaptureChoiceNotifier extends Notifier<CaptureChoice> {
  CaptureChoiceNotifier(this.id);

  final DecisionId id;

  @override
  CaptureChoice build() => const CaptureChoice();

  void chooseState(String chosen) => state = CaptureChoice(
    state: chosen,
    width: state.width,
    theme: state.theme,
  );

  void chooseWidth(int chosen) => state = CaptureChoice(
    state: state.state,
    width: chosen,
    theme: state.theme,
  );

  void chooseTheme(String chosen) => state = CaptureChoice(
    state: state.state,
    width: state.width,
    theme: chosen,
  );
}
