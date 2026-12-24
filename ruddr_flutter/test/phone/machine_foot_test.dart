import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart' show SignedOut;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import 'machine_foot_captures_test.dart' show footLine;
import '../support/app.dart';
import '../support/captures.dart' show windowRectOf;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';

void main() {
  testWidgets(
    "Given the phone, its PC signed out of Ruddr's account, ruddr.sh selling Anywhere at \$9.99 a month, "
    "when the machine's sheet opens, "
    'then it stands, and nothing on the screen names Anywhere, a price, its start, Renew or ruddr.sh, as Apple and Google allow no buying outside theirs (A438; page 110, what holds for all).',
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(machine: MachinePage.drawn, account: const SignedOut())
          ..price = (amount: '999', currency: 'USD'),
      );

      await openMachineSheet(tester);
      final offered = [
        for (final words in tester.widgetList<RichText>(find.byType(RichText)))
          if (RegExp(
            r'Anywhere|\$|a month|days free|Renew|ruddr\.sh',
          ).hasMatch(words.text.toPlainText()))
            words.text.toPlainText(),
      ];

      expect(
        (sheet: machinePanel.evaluate().length, offered: offered.join(' · ')),
        (sheet: 1, offered: ''),
      );
    },
  );

  group("Given the page's machine,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
    });

    testWidgets(
      'when Home opens, '
      "then its foot reads Claude's 39% and Codex's 28%, then CPU's 48%, RAM's 55% and Disk's 87%, with no resets or Fable.",
      (tester) async {
        await showPhone(tester, backend);

        expect(footWords(tester), ['39%', '28%', '48%', '55%', '87%']);
      },
    );

    testWidgets(
      'when Home opens, '
      "then Claude's and Codex's marks, then CPU's, RAM's and Disk's icons, stand in that order on its foot, each before its figure.",
      (tester) async {
        await showPhone(tester, backend);

        final marks = [
          for (final (glyph, figure) in [
            (claudeMark, '39%'),
            (codexMark, '28%'),
            (Glyphs.cpu, '48%'),
            (Glyphs.ram, '55%'),
            (Glyphs.disk, '87%'),
          ])
            (
              tester.getRect(onFoot(findGlyph(glyph))).right,
              tester.getRect(onFoot(find.text(figure))).left,
            ),
        ];
        expect([
          for (final (mark, _) in marks) mark,
        ], orderedEquals([for (final (mark, _) in marks) mark]..sort()));
        expect([
          for (final (mark, figure) in marks) mark < figure,
        ], everyElement(isTrue));
      },
    );

    testWidgets("when you tap the machine's half of its foot, "
        'then the Machine panel rises as a sheet across the screen.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openMachineSheet(tester);

      final screen = tester.getRect(find.byType(Home));
      final sheet = tester.getRect(machinePanel);
      expect((sheet.left, sheet.right), (screen.left, screen.right));
      // To the screen's foot, as zoomed sizes add up to it (L128).
      expect(sheet.bottom, greaterThanOrEqualTo(screen.bottom - 1e-9));
    });

    testWidgets("when you tap the machine's half of its foot, "
        'then the sheet reads no window of a vendor, Pause all at its foot.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openMachineSheet(tester);

      final words = panelWords(tester);
      expect(words.where((words) => words.startsWith('resets in')), isEmpty);
      expect(words, contains('Hold to pause all'));
    });

    testWidgets(
      "when you tap the machine's half of its foot, "
      "then the sheet rises from the screen's foot within the motion limit.",
      (tester) async {
        await showPhone(tester, backend);

        await tester.tap(onFoot(findGlyph(Glyphs.ram)));
        await tester.pump();
        await tester.pump(midMotion);
        final rising = tester.getRect(machinePanel).top;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(machinePanel).top;
        await tester.pump(motionLimit);
        final risen = tester.getRect(machinePanel).top;

        expect(
          rising,
          inExclusiveRange(risen, tester.getRect(find.byType(Home)).bottom),
        );
        expect(atLimit, risen);
      },
    );
  });

  testWidgets("Given the page's chats and machine, "
      'when Home opens, '
      "then its foot is under the list, at the screen's foot.", (tester) async {
    await showPhone(
      tester,
      FakeBackend(chats: ChatState.chats, machine: MachinePage.drawn),
    );

    final home = tester.getRect(find.byType(Home));
    final foot = tester.getRect(machineFoot);
    expect(foot.bottom, moreOrLessEquals(home.bottom));
    expect(windowRectOf(tester, find.byType(ChatList)).top, lessThan(foot.top));
  });

  testWidgets("Given the page's machine, Claude's and Codex's figures on it, "
      'when Home opens, '
      "then its foot draws its line between Codex's figure and CPU's (L499).", (
    tester,
  ) async {
    await showPhone(tester, FakeBackend(machine: MachinePage.drawn));

    final line = tester.getRect(footLine);
    expect(
      (
        afterCodex: line.left > tester.getRect(onFoot(find.text('28%'))).right,
        beforeCpu:
            line.right < tester.getRect(onFoot(findGlyph(Glyphs.cpu))).left,
      ),
      (afterCodex: true, beforeCpu: true),
    );
  });

  testWidgets(
    "Given the page's machine with neither Claude nor Codex on it, as a PC with no agent set up yet, "
    'when Home opens, '
    "then its foot reads CPU's, RAM's and Disk's figures alone, with no line before them (L499).",
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          machine: MachinePage.drawn.copyWith(
            providers: const [
              ProviderReading(
                vendor: AgentKind.claude,
                state: ProviderReadState.notHere,
              ),
              ProviderReading(
                vendor: AgentKind.codex,
                state: ProviderReadState.notHere,
              ),
            ],
          ),
        ),
      );

      expect(
        (words: footWords(tester).join(' '), lines: footLine.evaluate().length),
        (words: '48% 55% 87%', lines: 0),
      );
    },
  );

  testWidgets('Given no reading yet, '
      'when Home opens, '
      'then its foot reads – for CPU, RAM, Disk, Claude and Codex.', (
    tester,
  ) async {
    await showPhone(tester, FakeBackend());

    expect(footWords(tester), ['–', '–', '–', '–', '–']);
  });
}
