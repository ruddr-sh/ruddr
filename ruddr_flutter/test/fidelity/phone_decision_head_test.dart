import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/system.dart';

// A decision's head on the phone (A503), in each state it can have, for the
// coordinator to look at: on a phone 360 points wide and on one 412 wide, in
// the light and the dark theme.

/// Shows [decision] as [view] has it on a phone [width] points wide in
/// [brightness], and captures its head as [name].
Future<Size> captureHead(
  WidgetTester tester,
  Decision decision,
  DecisionView view, {
  required double width,
  required Brightness brightness,
  required String name,
}) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    DecisionsPage.backend(decisions: [decision], views: {decision.id: view}),
    decision.id,
  );
  setWindowSize(tester, Size(width, narrowPhone.height));
  await settle(tester);
  final size = await captureElement(
    tester,
    onDecision(find.byType(PhoneAppBar)),
    '$name.${width.round()}.${brightness.name}',
  );
  await tester.pumpWidget(const SizedBox());
  return size;
}

/// [captureHead] at both widths, in both themes: how wide each capture is.
Future<Set<double>> captureHeads(
  WidgetTester tester,
  String name,
  Decision decision,
  DecisionView view,
) async => {
  for (final width in [narrowPhone.width, phoneDrawing.width])
    for (final brightness in Brightness.values)
      (await captureHead(
        tester,
        decision,
        view,
        width: width,
        brightness: brightness,
        name: name,
      )).width,
};

/// How wide each phone is.
final phones = {narrowPhone.width, phoneDrawing.width};

/// The two commits that built it, 51f0b7d the newest.
final twoCommits = DecisionsPage.rowsCommits.sublist(0, 2);

void main() {
  testWidgets('Given P8 waiting on you, on the phone, '
      'when its head is captured, '
      'then each capture is as wide as its phone.', (tester) async {
    final widths = await captureHeads(
      tester,
      'decision-head-waiting',
      DecisionsPage.p8,
      DecisionsPage.p8View,
    );

    expect(widths, phones);
  });

  testWidgets('Given P8 not blocking, its agent going on with A, on the phone, '
      'when its head is captured, '
      'then each capture is as wide as its phone.', (tester) async {
    final widths = await captureHeads(
      tester,
      'decision-head-not-blocking',
      DecisionsPage.p8.copyWith(
        state: DecisionState.notBlocking,
        goesOnWith: 'A',
      ),
      DecisionsPage.p8View,
    );

    expect(widths, phones);
  });

  testWidgets('Given P8 settled at v2, on the phone, '
      'when its head is captured, '
      'then each capture is as wide as its phone.', (tester) async {
    final widths = await captureHeads(
      tester,
      'decision-head-settled',
      DecisionsPage.p8.copyWith(state: DecisionState.settled, latestVersion: 2),
      DecisionsPage.p8Settled,
    );

    expect(widths, phones);
  });

  testWidgets('Given P8 built by two commits, on the phone, '
      'when its head is captured, '
      'then each capture is as wide as its phone.', (tester) async {
    final widths = await captureHeads(
      tester,
      'decision-head-built',
      DecisionsPage.p8.copyWith(state: DecisionState.built, latestVersion: 2),
      DecisionsPage.p8Settled.copyWith(commits: twoCommits),
    );

    expect(widths, phones);
  });

  testWidgets('Given P8 withdrawn, on the phone, '
      'when its head is captured, '
      'then each capture is as wide as its phone.', (tester) async {
    final widths = await captureHeads(
      tester,
      'decision-head-withdrawn',
      DecisionsPage.p8.copyWith(state: DecisionState.withdrawn),
      DecisionsPage.p8View,
    );

    expect(widths, phones);
  });

  testWidgets(
    'Given P8 on a topic too long for its line, built by two commits, on the phone, '
    'when its head is captured, '
    'then each capture is as wide as its phone.',
    (tester) async {
      final widths = await captureHeads(
        tester,
        'decision-head-long-topic',
        DecisionsPage.p8On(
          'the-live-app-in-a-window-of-its-own',
        ).copyWith(state: DecisionState.built, latestVersion: 2),
        DecisionsPage.p8Settled.copyWith(commits: twoCommits),
      );

      expect(widths, phones);
    },
  );
}
