import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show CodeRefused, ServerTooOld;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/new_team.dart' show TeamRowView;

import '../support/ask_once.dart';
import '../support/fixtures.dart';
import '../support/large_text.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/templates.dart';
import 'roles_file_captures_test.dart' show showCrew;
import 'unpair_test.dart' show tapOnPhone, unpairLink;

// What went wrong, and what to do next, read whole on the phone (L706): on
// the narrowest one, 320 wide, with its largest text.

/// The narrowest phone the stores still list, 320 wide.
const _phone320 = Size(320, 780);

/// Turns the phone to [_phone320], its text at its largest, as what it shows
/// stands.
Future<void> narrowWithLargestText(WidgetTester tester) async {
  setWindowSize(tester, _phone320);
  setTextScale(tester, largestText);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// How many of [says] show in [place], and what in it can't be read.
({int shown, List<String> unreadable}) wholeIn(
  WidgetTester tester,
  Finder place,
  List<String> says,
) => (
  shown: [
    for (final each in says)
      ...find
          .descendant(of: place, matching: find.text(each))
          .evaluate()
          .take(1),
  ].length,
  unreadable: unreadable(tester, within: place),
);

void main() {
  testWidgets(
    "Given Home on the phone, Studio-PC's server answering, and hc's core not, "
    'when the phone is 320 wide with its largest text, '
    "then its foot says whole that your agents can't run now, and to open Ruddr on Studio-PC (L706).",
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          machine: MachinePage.drawn.copyWith(
            name: 'Studio-PC',
            coreAnswers: false,
          ),
        ),
      );

      await narrowWithLargestText(tester);

      expect(
        wholeIn(tester, find.byType(MachineFoot), [
          "Your agents can't run now.",
          'Open Ruddr on Studio-PC.',
        ]),
        isA<({int shown, List<String> unreadable})>()
            .having((whole) => whole.shown, 'shown', 2)
            .having((whole) => whole.unreadable, 'unreadable', isEmpty),
      );
    },
  );

  testWidgets(
    "Given your Dock crew, whose dock-tester's role has no file, open in New team on the phone, "
    'when the phone is 320 wide with its largest text, '
    "then dock-tester's row says whole that its role is gone, and to choose another (L706).",
    (tester) async {
      await showCrew(tester, Brightness.light);

      await narrowWithLargestText(tester);
      await tester.ensureVisible(teamRowOf('dock-tester'));
      await tester.pump();

      expect(
        wholeIn(tester, find.byType(TeamRowView).last, [TeamRowView.goneWords]),
        isA<({int shown, List<String> unreadable})>()
            .having((whole) => whole.shown, 'shown', 1)
            .having((whole) => whole.unreadable, 'unreadable', isEmpty),
      );
    },
  );

  testWidgets(
    "Given Unpair… asked on the phone, Studio-PC's server too old to unpair one phone, "
    'when Unpair is tapped, 320 wide with its largest text, '
    'then the question says whole to update Ruddr on Studio-PC (L706).',
    (tester) async {
      final backend =
          FakeBackend(
              chats: ChatState.atRest,
              machine: MachineDrawn.pc.copyWith(name: 'Studio-PC'),
            )
            ..pairedPc.value = studioKept
            ..leaveFails = const ServerTooOld('unpair one phone');
      await showPairingPhone(tester, backend, scanner: StillScanner());
      await openMachineSheet(tester);
      await tapOnPhone(tester, unpairLink);
      await narrowWithLargestText(tester);

      await tapOnPhone(tester, inQuestion(find.text('Unpair')));

      expect(
        wholeIn(tester, question, [
          'Update Ruddr on Studio-PC to unpair one phone',
        ]),
        isA<({int shown, List<String> unreadable})>()
            .having((whole) => whole.shown, 'shown', 1)
            .having((whole) => whole.unreadable, 'unreadable', isEmpty),
      );
    },
  );

  testWidgets(
    'Given Scan open on a phone that keeps nothing, 320 wide with its largest text, Studio-PC refusing its code, '
    "when the camera reads Studio-PC's QR, "
    'then Scan says whole why, and to get a new one on your PC (L706).',
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: scanner,
      );
      await tapAndSlide(tester, find.text('Scan the code'));
      await narrowWithLargestText(tester);

      scanner.shows(studioQr().payload);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.ensureVisible(find.text(codeRefusedWords));
      await tester.pump();

      expect(
        wholeIn(tester, find.byType(ScanScreen), [codeRefusedWords]),
        isA<({int shown, List<String> unreadable})>()
            .having((whole) => whole.shown, 'shown', 1)
            .having((whole) => whole.unreadable, 'unreadable', isEmpty),
      );
    },
  );
}
