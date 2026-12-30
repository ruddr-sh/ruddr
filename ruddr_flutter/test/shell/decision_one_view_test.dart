import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/code_lines.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/descendant.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';

// A decision has one view (the owner, 2026-12-22; A434): from the same
// view, the side panel and the phone's own screen say the same words of it,
// whatever state it's in, its head's too (A503), as only its layout differs. A
// state that's new fails here until both draw it: [p8In] doesn't compile
// without it.

/// When each is drawn, after all that happened to it.
final drawnAt = DateTime(2026, 11, 6, 14, 50);

/// A decision and its view, as the server has them.
typedef Stands = ({Decision decision, DecisionView view});

DateTime at(int minute) => DateTime(2026, 11, 6, 14, minute);

/// Your answer of [options], at 14:44.
DecisionEntry answered(List<String> options) => DecisionEntry(
  id: 'n9',
  kind: DecisionEntryKind.answer,
  at: at(44),
  version: 1,
  options: options,
);

/// The settle on [options], at 14:45.
DecisionEntry settledOn(List<String> options) =>
    DecisionEntry(kind: DecisionEntryKind.settle, at: at(45), options: options);

/// P8, of one choice, in [state], as its agent left it there.
Stands p8In(DecisionState state) => switch (state) {
  DecisionState.waiting => (
    decision: DecisionsPage.p8,
    view: DecisionsPage.p8View,
  ),
  DecisionState.notBlocking => (
    decision: DecisionsPage.p8.copyWith(state: state, goesOnWith: 'A'),
    view: DecisionsPage.p8View,
  ),
  DecisionState.settled => (
    decision: DecisionsPage.p8.copyWith(state: state, latestVersion: 2),
    view: DecisionsPage.p8Settled,
  ),
  DecisionState.built => (
    decision: DecisionsPage.p8.copyWith(state: state, latestVersion: 2),
    view: DecisionsPage.p8Settled.copyWith(commits: DecisionsPage.rowsCommits),
  ),
  DecisionState.withdrawn => (
    decision: DecisionsPage.p8.copyWith(
      state: state,
      withdrawnAt: at(45),
      withdrawnReason: 'Opened twice: P7 asks where the window goes.',
    ),
    view: DecisionsPage.p8View.copyWith(
      thread: [
        DecisionEntry(
          kind: DecisionEntryKind.withdraw,
          at: at(45),
          text: 'Opened twice: P7 asks where the window goes.',
        ),
      ],
    ),
  ),
};

/// What the panel says that the phone doesn't, as the design page draws
/// them: the capture bar's own name, and where to pin a note, since the
/// phone has no pin.
const onTheDesktopAlone = {
  'captures',
  'pin one to an option, a capture or the question.',
};

/// Where one that waits on you comes of those of its chat that do, which the
/// phone's head says in the place of the pill's "Waits on you" (L280).
final whichOfThem = RegExp(r'^\d+ of \d+ waiting on you$');

/// The words of [head], each of its parts apart, whatever their case, but for
/// [chat], the decision's, which the phone's names, where the panel stands
/// beside it. The phone joins a pill's words with a comma, as they stand in a
/// line.
Set<String> _headOf(WidgetTester tester, Finder head, {String? chat}) => {
  for (final words in wordsIn(tester, head))
    for (final part in words.split(RegExp(' · |, ')))
      if (part != chat) part.toLowerCase(),
};

/// The words [finder] finds, but for quoted code's, which stand together: a line
/// goes on in rows by the room it has, each row a text of its own.
List<String> _wordsOf(WidgetTester tester, Finder finder) {
  final words = wordsIn(tester, finder);
  final code = descendant(of: finder, matching: find.byType(CodeLines));
  for (var at = 0; at < code.evaluate().length; at++) {
    final rows = wordsIn(tester, code.at(at));
    rows.forEach(words.remove);
    words.add(rows.join());
  }
  return words;
}

/// The words of [within] but for those of [without], each of a line's parts
/// apart, whatever their case.
Set<String> _shown(
  WidgetTester tester,
  Finder within, {
  required List<Finder> without,
}) {
  final words = _wordsOf(tester, within);
  for (final part in without) {
    final inside = descendant(of: within, matching: part);
    if (inside.evaluate().isEmpty) continue;
    _wordsOf(tester, inside).forEach(words.remove);
  }
  return {
    for (final each in words)
      for (final part in each.split(RegExp(r' · |(?<=No notes yet\.) ')))
        if (part.trim() case final said when said.isNotEmpty)
          said.toLowerCase(),
  };
}

/// What answers says under the decision's box, but for the phone's tick
/// beside it.
List<String> _answers(WidgetTester tester) => [
  for (final button in tester.widgetList<Button>(
    find.descendant(
      of: find.byType(DecisionFoot),
      matching: find.byType(Button),
    ),
  ))
    if (button.look == ButtonLook.primary) button.label,
];

/// What a place says of a decision, by where in it: its `head`, the
/// `question`'s part, which holds the rest but its options, and each option's by
/// its id.
typedef Said = Map<String, Set<String>>;

/// What the side panel and the phone's screen each say of [stands], started
/// apart; with [passed], once an answer passed on to it. The phone says an
/// option on its own page, but for how many captures it has, which the page
/// shows. `briefs` is what the phone's question's page says of each option,
/// and `options` what the panel says of each but for its text, which a brief
/// leaves out.
Future<({Said panel, Said phone, Said briefs, Said options})> saidOf(
  WidgetTester tester,
  Stands stands, {
  PassedOn? passed,
}) async {
  final Stands(:decision, :view) = stands;
  final pane = find.byType(DecisionPane);
  final frame = [find.byType(DecisionHeader), find.byType(DecisionFoot)];
  final bar = find.byType(CaptureBar);
  Finder option(DecisionBlock option) =>
      find.descendant(of: pane, matching: find.byKey(ValueKey(option.id)));
  FakeBackend backend() =>
      DecisionsPage.backend(decisions: [decision], views: {decision.id: view});
  Future<void> pass() async {
    if (passed == null) return;
    containerOf(tester).read(passedOnProvider.notifier).state = passed;
    await settle(tester);
  }

  // All that shows but its options, and each of these.
  Said said() => {
    'question': _shown(
      tester,
      pane,
      without: [...frame, bar, for (final each in view.options) option(each)],
    ),
    for (final each in view.options)
      each.id: _shown(tester, option(each), without: [bar]),
  };

  await showDecision(
    tester,
    backend(),
    decision.id,
    clock: drawingClock(drawnAt),
  );
  await pass();
  final panel = {
    'head': _headOf(tester, find.byType(DecisionHeader)),
    ...said(),
  };
  panel['question']!.removeAll(onTheDesktopAlone);
  await tester.pumpWidget(const SizedBox());

  await showPhoneDecision(tester, backend(), decision.id, at: drawnAt);
  await pass();
  final briefs = said();
  final phone = {
    'head': {
      for (final words in _headOf(
        tester,
        onDecision(find.byType(PhoneAppBar)),
        chat: DecisionsPage.chats
            .firstWhere((each) => each.id == decision.chat)
            .name,
      ))
        whichOfThem.hasMatch(words) ? 'waits on you' : words,
    },
    'question': briefs.remove('question')!,
  };
  for (final each in view.options) {
    await swipeLeft(tester);
    phone[each.id] = _shown(tester, option(each), without: [bar]);
  }
  final count = RegExp(r'^\d+ captures?$');
  return (
    panel: {
      for (final MapEntry(key: part, value: words) in panel.entries)
        part: {...words}..removeWhere(count.hasMatch),
    },
    phone: phone,
    briefs: briefs,
    options: {
      for (final each in view.options)
        each.id: panel[each.id]!.difference({each.text.toLowerCase()}),
    },
  );
}

void main() {
  readsSemantics();

  testWidgets('Given P8 in each state a decision can have, '
      'when the side panel and the phone show it, '
      'then both say the same words of it.', (tester) async {
    for (final state in DecisionState.values) {
      final said = await saidOf(tester, p8In(state));

      expect(said.phone, said.panel, reason: state.name);
      expect(said.briefs, said.options, reason: state.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'Given P8 built by two commits, 51f0b7d the newest, '
    'when the side panel and the phone show it, '
    'then both heads say the same words, its version and that commit among them.',
    (tester) async {
      final said = await saidOf(tester, (
        decision: DecisionsPage.p8.copyWith(
          state: DecisionState.built,
          latestVersion: 2,
        ),
        view: DecisionsPage.p8Settled.copyWith(
          commits: DecisionsPage.rowsCommits.sublist(0, 2),
        ),
      ));

      expect(said.phone['head'], said.panel['head']);
      expect(said.phone['head'], {
        'p8',
        'shell',
        'v2',
        'built in 51f0b7d',
        'built',
      });
    },
  );

  testWidgets("Given P8 on a topic too long for the phone's line, "
      'when the side panel and the phone show it, '
      'then both heads say the same words.', (tester) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.p8On('the-live-app-in-a-window-of-its-own'),
      view: DecisionsPage.p8View,
    ));

    expect(said.phone['head'], said.panel['head']);
    expect(said.phone['head'], contains('the live app in a window of its own'));
  });

  testWidgets('Given P8 answered A, waiting on its agent, its options locked, '
      'when the side panel and the phone show it, '
      'then both say the same words of it, what you answered among them.', (
    tester,
  ) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.p8.copyWith(
        waitsOn: () => WaitsOn.agent,
        answered: () => const [TitledOption('A', 'Docked, with Pop out')],
      ),
      view: DecisionsPage.p8View.copyWith(
        thread: [
          answered(['A']),
        ],
      ),
    ));

    expect(said.phone, said.panel);
    expect(said.briefs, said.options);
    expect(said.phone['A'], contains('your answer, at 14:44'));
  });

  testWidgets('Given P8 answered A, its answer waiting for Send notes, '
      'when the side panel and the phone show it, '
      'then both say the same words of it.', (tester) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.p8.copyWith(
        waitsOn: () => null,
        answered: () => const [TitledOption('A', 'Docked, with Pop out')],
      ),
      view: DecisionsPage.p8View.copyWith(
        thread: [
          answered(['A']),
        ],
      ),
    ));

    expect(said.phone, said.panel);
    expect(said.briefs, said.options);
  });

  testWidgets(
    'Given P8 answered A, its agent replied, back on you, '
    'when the side panel and the phone show it, '
    'then both say the same words of it, that its agent replied among them.',
    (tester) async {
      final said = await saidOf(tester, (
        decision: DecisionsPage.p8.copyWith(waitsOn: () => WaitsOn.you),
        view: DecisionsPage.p8View.copyWith(
          thread: [
            answered(['A']),
            DecisionEntry(
              id: 'n10',
              kind: DecisionEntryKind.reply,
              at: at(46),
              text: 'Docked at which width?',
            ),
          ],
        ),
      ));

      expect(said.phone, said.panel);
      expect(said.briefs, said.options);
      expect(
        said.phone['question'],
        contains(
          'design pages replied to your answer, so it waits on you again.',
        ),
      );
    },
  );

  testWidgets(
    'Given P8 at v2, its A patched after your note on it, since you saw v1, '
    'when the side panel and the phone show it, '
    'then both say the same words of it, that A changed and its note among them.',
    (tester) async {
      final said = await saidOf(tester, (
        decision: DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 1),
        view: DecisionsPage.p8Thread,
      ));

      expect(said.phone, said.panel);
      expect(said.briefs, said.options);
      expect(said.phone['A'], containsAll(['changed', '1 note']));
    },
  );

  testWidgets(
    'Given P8 at v2, notes of yours at v1 on its question, on a capture of A and on Flags 2 of its page, an answer with no words, and a reply you have not seen, '
    'when the side panel and the phone show it, '
    'then both say the same words of its thread, what each is on or answered and when.',
    (tester) async {
      DecisionEntry noted(String id, int minute, {String? pin, String? on}) =>
          DecisionEntry(
            id: id,
            kind: DecisionEntryKind.note,
            at: at(minute),
            version: 1,
            pin: pin,
            path: on == null ? null : '#flags > button:nth-child(2)',
            element: on,
            text: 'Note $id',
          );
      final said = await saidOf(tester, (
        decision: DecisionsPage.p8.copyWith(
          latestVersion: 2,
          seenVersion: 2,
          replyUnseen: true,
        ),
        view: DecisionsPage.p8Patched.copyWith(
          thread: [
            noted('n1', 32, pin: 'q'),
            noted('n2', 33, pin: 'a.desktop.2560.light.png'),
            noted('n3', 34, on: 'Flags 2'),
            DecisionsPage.p8Patch,
            answered(['A']),
            DecisionEntry(
              id: 'n10',
              kind: DecisionEntryKind.reply,
              at: at(46),
              text: 'Docked at which width?',
            ),
          ],
        ),
      ));

      expect(said.phone, said.panel);
      expect(
        said.phone['question'],
        containsAll([
          'at v1',
          '14:32',
          'on a.desktop.2560.light',
          'on “flags 2”',
          'answered a',
          '14:44',
          'docked at which width?',
        ]),
      );
    },
  );

  testWidgets(
    'Given P8 at v3, its question and its context patched since you saw v1, '
    'when the side panel and the phone show it, '
    'then both say the same words of it, marked changed with its question alone.',
    (tester) async {
      final said = await saidOf(tester, (
        decision: DecisionsPage.p8.copyWith(latestVersion: 3, seenVersion: 1),
        view: DecisionsPage.p8Reasked,
      ));

      expect(said.phone, said.panel);
      expect(said.briefs, said.options);
      expect(
        [
          for (final MapEntry(key: part, value: words) in said.phone.entries)
            if (words.contains('changed')) part,
        ],
        ['question'],
      );
    },
  );

  testWidgets('Given P3, of several choices, waiting on you, '
      'when the side panel and the phone show it, '
      'then both say the same words of it.', (tester) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.p3,
      view: DecisionsPage.p3View,
    ));

    expect(said.phone, said.panel);
    expect(said.briefs, said.options);
  });

  testWidgets(
    'Given P3, of several choices, settled on 1 and 3, '
    'when the side panel and the phone show it, '
    'then both say the same words of it, which it was settled on among them.',
    (tester) async {
      final said = await saidOf(tester, (
        decision: DecisionsPage.p3.copyWith(state: DecisionState.settled),
        view: DecisionsPage.p3View.copyWith(
          thread: [
            answered(['1', '3']),
            settledOn(['1', '3']),
          ],
        ),
      ));

      expect(said.phone, said.panel);
      expect(said.briefs, said.options);
      expect(
        said.phone['question'],
        contains('settled on 1, 3 at 14:45, as you answered'),
      );
    },
  );

  testWidgets('Given P3, of several choices, settled on none, '
      'when the side panel and the phone show it, '
      'then both say the same words of it.', (tester) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.p3.copyWith(state: DecisionState.settled),
      view: DecisionsPage.p3View.copyWith(thread: [settledOn(const [])]),
    ));

    expect(said.phone, said.panel);
    expect(said.briefs, said.options);
  });

  testWidgets("Given Observações's release, a check approved and settled, "
      'when the side panel and the phone show it, '
      'then both say the same words of it.', (tester) async {
    final said = await saidOf(tester, (
      decision: DecisionsPage.releaseCheck.copyWith(
        state: DecisionState.settled,
      ),
      view: DecisionsPage.releaseCheckSettledView,
    ));

    expect(said.phone, said.panel);
    expect(said.briefs, said.options);
  });

  testWidgets(
    'Given P8 passed on to as you answered P17 with A, two left there, '
    'when the side panel and the phone show it, '
    'then both say the same words of it, what you answered among them.',
    (tester) async {
      final said = await saidOf(
        tester,
        (decision: DecisionsPage.p8, view: DecisionsPage.p8View),
        passed: PassedOn(
          answered: DecisionsPage.p17,
          answer: 'A',
          to: DecisionsPage.p8.id,
          left: 2,
        ),
      );

      expect(said.phone, said.panel);
      expect(said.briefs, said.options);
      expect(said.phone['question'], contains('open p17'));
    },
  );

  testWidgets(
    'Given P8, of one choice, waiting on you, '
    "when A and then B is picked in the side panel, and each one's page shown on the phone, "
    'then what answers says the same on both, naming its option.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        clock: drawingClock(drawnAt),
      );
      final panel = <String>[];
      for (final option in DecisionsPage.p8View.options) {
        await tester.tap(inPanel(find.text(option.title!)));
        await settle(tester);
        panel.addAll(_answers(tester));
      }
      await tester.pumpWidget(const SizedBox());

      await showPhoneDecision(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        at: drawnAt,
      );
      final phone = <String>[];
      for (var page = 0; page < DecisionsPage.p8View.options.length; page++) {
        await swipeLeft(tester);
        phone.addAll(_answers(tester));
      }

      expect(phone, panel);
      expect(phone, ['Answer A', 'Answer B']);
    },
  );

  testWidgets('Given P3, of several choices, waiting on you, '
      'when 1 and then 3 is ticked, in the side panel and on the phone, '
      'then what answers says the same on both, naming what is ticked.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p3.id,
      clock: drawingClock(drawnAt),
    );
    final panel = <String>[];
    for (final title in [
      'Captures and the live view in the app',
      'A spike before C',
    ]) {
      await tester.tap(inPanel(find.text(title)));
      await settle(tester);
      panel.addAll(_answers(tester));
    }
    await tester.pumpWidget(const SizedBox());

    await showPhoneDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p3.id,
      at: drawnAt,
    );
    final phone = <String>[];
    await swipeLeft(tester);
    await tapAndSettle(tester, onDecision(find.text('Tick 1')));
    phone.addAll(_answers(tester));
    await swipeLeft(tester);
    await swipeLeft(tester);
    await tapAndSettle(tester, onDecision(find.text('Tick 3')));
    phone.addAll(_answers(tester));

    expect(phone, panel);
    expect(phone, ['Answer 1', 'Answer 1, 3']);
  });

  testWidgets("Given Observações's release, a check to approve, "
      'when the side panel and the phone show it, '
      'then what answers says the same on both.', (tester) async {
    FakeBackend backend() => DecisionsPage.backend(
      decisions: [DecisionsPage.releaseCheck],
      views: {DecisionsPage.releaseCheck.id: DecisionsPage.releaseCheckView},
    );
    await showDecision(
      tester,
      backend(),
      DecisionsPage.releaseCheck.id,
      clock: drawingClock(drawnAt),
    );
    final panel = _answers(tester);
    await tester.pumpWidget(const SizedBox());

    await showPhoneDecision(
      tester,
      backend(),
      DecisionsPage.releaseCheck.id,
      at: drawnAt,
    );
    final phone = _answers(tester);

    expect(phone, panel);
    expect(phone, ['Approve']);
  });
}
