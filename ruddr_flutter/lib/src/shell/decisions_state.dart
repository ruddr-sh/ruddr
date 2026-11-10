import 'package:flutter/foundation.dart';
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
/// its Decisions tab, or nothing while it is closed; whether Expand gave it
/// the whole window; whether, expanded, its thread shows as a column on its
/// right (the decisions page's expanded state, How it behaves 5); and the
/// newest version of it you had seen as it opened.
@immutable
class SidePanel {
  const SidePanel({
    this.decision,
    this.expanded = false,
    this.thread = false,
    this.seenAtOpen,
  });

  /// The decision it shows, or null while it is closed.
  final DecisionId? decision;

  final bool expanded;

  /// Whether the expanded decision's thread column is open.
  final bool thread;

  /// The newest version of [decision] you had seen as it opened, its row's
  /// then: what a patch after it changed stays marked as changed until you
  /// leave the decision, though the window tells the server you saw the
  /// rest (decisions-app.md, A37's answer 1). Null while the window didn't
  /// know.
  final int? seenAtOpen;

  @override
  bool operator ==(Object other) =>
      other is SidePanel &&
      other.decision == decision &&
      other.expanded == expanded &&
      other.thread == thread &&
      other.seenAtOpen == seenAtOpen;

  @override
  int get hashCode => Object.hash(decision, expanded, thread, seenAtOpen);
}

/// The side panel, closed at launch. It stays open as other chats open,
/// until it is closed.
final sidePanelProvider = NotifierProvider<SidePanelNotifier, SidePanel>(
  SidePanelNotifier.new,
);

class SidePanelNotifier extends Notifier<SidePanel> {
  @override
  SidePanel build() => const SidePanel();

  /// Shows [decision], beside the chat or, expanded, still over the window,
  /// its thread's column as it was. One it shows already keeps what you had
  /// seen of it as it opened.
  void open(DecisionId decision) => state = SidePanel(
    decision: decision,
    expanded: state.expanded,
    thread: state.thread,
    seenAtOpen: decision == state.decision
        ? state.seenAtOpen
        : ref
              .read(decisionsProvider)
              .value
              ?.where((each) => each.id == decision)
              .firstOrNull
              ?.seenVersion,
  );

  /// Closes the panel, docked again for the next one it shows.
  void close() => state = const SidePanel();

  /// Gives the panel the whole window.
  void expand() {
    if (state.decision == null) return;
    state = SidePanel(
      decision: state.decision,
      expanded: true,
      thread: state.thread,
      seenAtOpen: state.seenAtOpen,
    );
  }

  /// Docks the panel beside the chat again.
  void collapse() => state = SidePanel(
    decision: state.decision,
    thread: state.thread,
    seenAtOpen: state.seenAtOpen,
  );

  /// Opens the expanded decision's thread column, or closes it.
  void toggleThread() => state = SidePanel(
    decision: state.decision,
    expanded: state.expanded,
    thread: !state.thread,
    seenAtOpen: state.seenAtOpen,
  );
}

/// What you're about to give a decision from its field (the decisions
/// page's `.dbar`; decisions-app.md, A37's answers): the options you
/// picked, your words, what a note pins to, and why the last didn't go.
@immutable
class DecisionField {
  const DecisionField({
    this.picked = const [],
    this.words = '',
    this.pin = 'q',
    this.refusal,
  });

  /// The options picked, by id, in the order you picked them.
  final List<String> picked;

  /// What you wrote, as you wrote it.
  final String words;

  /// What a note pins to: `q` for the question, an option's id, or a
  /// capture's name.
  final String pin;

  /// What the server said as it refused the last you gave, until you write,
  /// pick or give again.
  final String? refusal;

  DecisionField copyWith({
    List<String>? picked,
    String? words,
    String? pin,
    String? refusal,
  }) => DecisionField(
    picked: picked ?? this.picked,
    words: words ?? this.words,
    pin: pin ?? this.pin,
    refusal: refusal,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionField &&
      listEquals(other.picked, picked) &&
      other.words == words &&
      other.pin == pin &&
      other.refusal == refusal;

  @override
  int get hashCode => Object.hash(Object.hashAll(picked), words, pin, refusal);
}

/// What you're about to give decision [id], which each decision keeps while
/// the window runs, its panel closed or showing another too.
final decisionFieldProvider =
    NotifierProvider.family<DecisionFieldNotifier, DecisionField, DecisionId>(
      DecisionFieldNotifier.new,
    );

class DecisionFieldNotifier extends Notifier<DecisionField> {
  DecisionFieldNotifier(this.id);

  final DecisionId id;

  /// Whether the field asks for the keys the next time it shows, as a
  /// check's card's Note asks it to.
  var _keysAsked = false;

  @override
  DecisionField build() => const DecisionField();

  /// Picks [option], or unpicks it: of several, ticks or unticks it; of one,
  /// picks it in place of another, and a second pick unpicks it, so that the
  /// field can send a note again.
  void pick(String option, {required bool several}) {
    final picked = state.picked;
    state = state.copyWith(
      picked: picked.contains(option)
          ? [
              for (final each in picked)
                if (each != option) each,
            ]
          : several
          ? [...picked, option]
          : [option],
    );
  }

  /// Keeps [words] as what you wrote.
  void write(String words) {
    if (words == state.words) return;
    state = state.copyWith(words: words);
  }

  /// Pins the next note to [pin].
  void pinTo(String pin) => state = state.copyWith(pin: pin);

  /// Asks the field for the keys, now if it shows, else as it next does.
  void askForKeys() {
    _keysAsked = true;
    ref.notifyListeners();
  }

  /// Whether the field was asked for the keys since it last took them, which
  /// it takes now.
  bool takeKeys() {
    final asked = _keysAsked;
    _keysAsked = false;
    return asked;
  }

  /// Gives [decision] at [view], the version you see, what [givingOf] says
  /// the field holds: it clears at once, and comes back with the server's
  /// reason if it refuses.
  Future<void> give(
    Decision decision,
    DecisionView view, {
    bool done = false,
  }) async {
    final giving = givingOf(state, decision, view, done: done);
    if (giving == null) return;
    final given = state;
    state = const DecisionField();
    final backend = ref.read(backendProvider);
    try {
      await switch (giving) {
        DecisionGiving(note: true) => backend.noteDecision(
          id,
          version: view.version,
          pin: giving.pin,
          text: giving.words,
        ),
        _ => backend.answerDecision(
          id,
          version: view.version,
          options: giving.options,
          note: giving.words.isEmpty ? null : giving.words,
        ),
      };
    } on Refused catch (refused) {
      if (ref.mounted) _giveBack(given, refused.reason);
    } catch (error, stack) {
      if (ref.mounted) _giveBack(given, "the server didn't take it");
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while giving a decision your words'),
        ),
      );
    }
  }

  /// Puts back [given], what didn't go, with [reason]: its words ahead of
  /// what you wrote since, with a blank line between, and its pick and pin
  /// unless you made others since.
  void _giveBack(DecisionField given, String reason) {
    final since = state;
    state = DecisionField(
      picked: since.picked.isEmpty ? given.picked : since.picked,
      words: since.words.isEmpty
          ? given.words
          : '${given.words}\n\n${since.words}',
      pin: since.pin == 'q' ? given.pin : since.pin,
      refusal: reason,
    );
  }
}

/// What [field] gives [decision] at [view], as its button says it: an answer
/// of what you picked, your words going with it, a note of your words alone,
/// or, of several, an answer of none with neither; for a check, [done]
/// answers it, your words as its note. Null when there's nothing to give.
DecisionGiving? givingOf(
  DecisionField field,
  Decision decision,
  DecisionView view, {
  bool done = false,
}) {
  final words = field.words.trim();
  // In the decision's order, however they were picked.
  final picked = [
    for (final option in view.options)
      if (field.picked.contains(option.id)) option.id,
  ];
  return switch (decision.kind) {
    DecisionKind.check when done => DecisionGiving.answer(const [], words),
    DecisionKind.one || DecisionKind.several when picked.isNotEmpty =>
      DecisionGiving.answer(picked, words),
    _ when words.isNotEmpty => DecisionGiving.note(field.pin, words),
    DecisionKind.several => const DecisionGiving.answer([], ''),
    _ => null,
  };
}

/// What a decision's field gives: a note on [pin], or an answer of
/// [options], with [words], trimmed, which may be none for an answer.
@immutable
class DecisionGiving {
  const DecisionGiving.note(this.pin, this.words)
    : note = true,
      options = const [];

  const DecisionGiving.answer(this.options, this.words)
    : note = false,
      pin = 'q';

  final bool note;
  final String pin;
  final List<String> options;
  final String words;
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
