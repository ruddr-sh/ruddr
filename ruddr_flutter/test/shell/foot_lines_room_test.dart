import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/shell/pairing_state.dart'
    show unpairedDetail, unpairedWords;
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart' show MiniBar;
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show deliver, mouseIn;
import '../support/disk_trouble.dart' show DiskState;
import '../support/keys.dart' show shownTip;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/phone.dart' show setWindowSize;
import '../support/system.dart' show setReducedMotion;

// What the window's foot says fits beside its figures, at any width (L629;
// loading.md, *Out of reach*): each line takes the room the figures leave,
// the figure whose panel is open never folds away for it, and a line that
// comes or goes glides the figures and leaves an open panel where it stands.

/// The foot's line as a test has it say, in place of what the server's
/// reach and WSL would.
final class SaidLine extends StartLine {
  @override
  FootLine? build() => null;

  void says(FootLine? line) => state = line;
}

/// The server out of reach since eight minutes before the figures were read.
final unreached = FootUnreached(
  ServerReach.lost(
    since: MachinePage.readAt.subtract(const Duration(minutes: 8)),
    nextTry: MachinePage.readAt.add(const Duration(seconds: 3)),
  ),
);

/// A reason of 400 characters.
final longReason =
    ('The distribution is being updated by another program. ' * 8).substring(
      0,
      400,
    );

/// Opens the app in a window [wide] points by 800, its foot saying what the
/// line it returns is told to.
Future<SaidLine> openFoot(WidgetTester tester, {required double wide}) async {
  final said = SaidLine();
  await showDesktop(
    tester,
    FakeBackend(machine: MachinePage.drawn),
    window: Size(wide, 800),
    overrides: [startLineProvider.overrideWith(() => said)],
  );
  await rest(tester);
  return said;
}

/// Lets what moves on the bar end, but for the face of a wait, which never
/// does: the figures' widths are read a frame after they're laid out, and
/// those that fold for them start then.
Future<void> rest(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

final footLine = find.byType(FootLineView);

/// The bar's figures at its left end, Claude's, Codex's and Providers'
/// button, that show.
List<GlyphData> startFigures() => [
  for (final mark in [claudeMark, codexMark, Glyphs.limit])
    if (barFigure(mark).evaluate().isNotEmpty) mark,
];

/// What is wrong on the bar with [open]'s panel open, none where null, each
/// in words; nothing where its line and figures stand beside each other, and
/// that figure is lit.
List<String> faultsNow(WidgetTester tester, GlyphData? open) {
  final line = tester.getRect(footLine);
  final machine = tester.getRect(barFigure(Glyphs.cpu)).left;
  final figures = [
    for (final mark in startFigures()) tester.getRect(barFigure(mark)),
  ];
  return [
    if (tester.takeException() case final error?) '$error'.split('\n').first,
    if (line.isEmpty) 'the line is gone',
    if (figures.isEmpty) 'no figure at the start',
    if (figures.any((figure) => figure.left < line.right))
      'the line runs over the figures',
    if (figures.any((figure) => figure.right > machine))
      "the figures run under the machine's",
    if (open != null && !litOnBar(tester).contains(open))
      'no figure is lit for the open panel',
    if (open != null &&
        providersPanel.evaluate().length + machinePanel.evaluate().length != 1)
      'the panel closed',
  ];
}

/// Says [line] on the foot of a window 1280 points wide with each of its
/// panels closed, then with Claude's, Codex's and Machine's open, and narrows
/// it to 900 and to 720 each time: each fault met, with where.
Future<List<String>> faultsAlong(
  WidgetTester tester,
  SaidLine said,
  FootLine line,
) async {
  final faults = <String>[];
  for (final (panel, open) in [
    ('no panel', null),
    ("Claude's", claudeMark),
    ("Codex's", codexMark),
    ("Machine's", Glyphs.cpu),
  ]) {
    said.says(null);
    setWindowSize(tester, const Size(1280, 800));
    await rest(tester);
    if (open != null) await openMachinePanel(tester, barFigure(open));
    said.says(line);
    for (final wide in [1280.0, 900.0, 720.0]) {
      setWindowSize(tester, Size(wide, 800));
      await rest(tester);
      faults.addAll([
        for (final fault in faultsNow(tester, open))
          '$panel open at $wide: $fault',
      ]);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await rest(tester);
  }
  return faults;
}

/// The machine's end of the bar: the shares it reads, in their order, and
/// how many of its bars show.
({String shares, int bars}) machineEnd(WidgetTester tester) {
  final from = tester.getRect(barFigure(Glyphs.cpu)).left;
  bool isAfter(Element each) =>
      tester.getRect(find.byElementPredicate((one) => one == each)).left > from;
  return (
    shares: barWords(tester).where((word) => word.endsWith('%')).join(' '),
    bars: onBar(find.byType(MiniBar)).evaluate().where(isAfter).length,
  );
}

/// Whether [words] stand whole on the foot's line.
bool wholeOnLine(WidgetTester tester, String words) => !tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: find.descendant(of: footLine, matching: find.text(words)),
        matching: find.byType(RichText),
      ),
    )
    .didExceedMaxLines;

/// Where Claude's figure stands across the window.
double claudeAt(WidgetTester tester) =>
    tester.getRect(barFigure(claudeMark)).left;

void main() {
  testWidgets(
    "Given a foot that says nothing, "
    "when it says Can't reach the server, since when and when it tries again, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(tester, said, unreached);

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says WSL isn't running, beside Start the WSL, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(tester, said, const FootWslOff());

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says Starting the server…, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        const FootOnItsWay(StartStep.server),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says Couldn't start WSL, for a reason of 400 characters, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(tester, said, FootWslFailed(longReason));

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says Couldn't update the server, for a reason of 400 characters, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        FootSetupFailed(longReason, update: true),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says hc's core isn't running, start it, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(tester, said, const FootCoreMissing());

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says that this app isn't paired any more, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(tester, said, const FootUnpaired());

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says that your PC's disk takes no writes, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        FootDisk(DiskState.refuses),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says that this PC's notifications are off, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        const FootCalledWhileOff(),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    'when it says that Ruddr stops when you sign out, with each panel closed and open, at 1280, 900 and 720 points, '
    'then its line stands before the figures, and the figure whose panel is open stays lit (S953).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        const FootStopsAtSignOut('sudo loginctl enable-linger mia'),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets(
    "Given a foot that says nothing, "
    "when it says the theme Ctrl+Shift+L turned to, with each panel closed and open, at 1280, 900 and 720 points, "
    'then its line stands before the figures, and the figure whose panel is open stays lit (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);

      final faults = await faultsAlong(
        tester,
        said,
        const FootTheme(ThemeChoice.dark),
      );

      expect(faults, isEmpty);
    },
  );

  testWidgets("Given Providers open from Claude's figure, "
      'when the server is lost, then answers again, '
      'then Providers stands where it opened in every frame (L629).', (
    tester,
  ) async {
    final backend = FakeBackend(machine: MachinePage.drawn);
    await showDesktop(tester, backend, window: const Size(1280, 800));
    await openProvidersPanel(tester, claudeMark);
    final opened = tester.getRect(providersPanel);
    final stood = <Rect>{};
    Future<void> frames() async {
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        stood.add(tester.getRect(providersPanel));
      }
    }

    backend.loseServer(after: const Duration(seconds: 3));
    await deliver(tester);
    await frames();
    backend.reachServer();
    await deliver(tester);
    await frames();

    expect(stood, {opened});
  });

  testWidgets(
    'Given a foot that says nothing in a window 1280 points wide, '
    "when it says Can't reach the server, "
    'then the figures are on their way half through, and stand after the line at its end (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      final before = claudeAt(tester);

      said.says(unreached);
      await tester.pump();
      await tester.pump(midMotion);
      final half = claudeAt(tester);
      await rest(tester);
      final after = claudeAt(tester);

      expect(after, greaterThan(tester.getRect(footLine).right));
      expect(half, inExclusiveRange(before, after));
    },
  );

  testWidgets(
    "Given a foot that says Can't reach the server in a window 1280 points wide, "
    'when it says nothing more, '
    'then the figures are on their way back half through, and stand where they did before it (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      final before = claudeAt(tester);
      said.says(unreached);
      await rest(tester);
      final beside = claudeAt(tester);

      said.says(null);
      await tester.pump();
      await tester.pump(midMotion);
      final half = claudeAt(tester);
      await rest(tester);

      expect(half, inExclusiveRange(before, beside));
      expect(claudeAt(tester), before);
    },
  );

  testWidgets(
    'Given a foot that says Starting the server… in a window 1280 points wide, '
    "when it says Can't reach the server, a longer line, "
    'then the figures glide from beside the one to beside the other (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      said.says(const FootOnItsWay(StartStep.server));
      await rest(tester);
      final before = claudeAt(tester);

      said.says(unreached);
      await tester.pump();
      await tester.pump(midMotion);
      final half = claudeAt(tester);
      await rest(tester);

      expect(half, inExclusiveRange(before, claudeAt(tester)));
    },
  );

  testWidgets(
    'Given reduced motion, and a foot that says nothing in a window 1280 points wide, '
    "when it says Can't reach the server, "
    'then the figures stand after the line at once (L629).',
    (tester) async {
      setReducedMotion(tester);
      final said = await openFoot(tester, wide: 1280);

      said.says(unreached);
      await tester.pump();
      await tester.pump();
      final atOnce = claudeAt(tester);
      await rest(tester);

      expect(atOnce, claudeAt(tester));
      expect(atOnce, greaterThan(tester.getRect(footLine).right));
    },
  );

  testWidgets(
    "Given Providers open from its own button beside Can't reach the server at 720 points, Codex folded behind it, "
    'when the foot says nothing more, '
    'then the button stays, lit, while its panel is open (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 720);
      said.says(unreached);
      await rest(tester);
      await openMachinePanel(tester, barFigure(Glyphs.limit));

      said.says(null);
      await rest(tester);

      expect(providersPanel, findsOneWidget);
      expect(litOnBar(tester), [Glyphs.limit]);
    },
  );

  testWidgets(
    "Given a foot that says Can't reach the server at 900 points, "
    'when the window narrows to 720 points, '
    "then the machine's bars fold away, its shares staying in their order, and those words stand whole (the coordinator on L629).",
    (tester) async {
      final said = await openFoot(tester, wide: 900);
      said.says(unreached);
      await rest(tester);
      final before = machineEnd(tester);

      setWindowSize(tester, const Size(720, 800));
      await rest(tester);

      expect(before, (shares: '48% 55% 87%', bars: 3));
      expect(machineEnd(tester), (shares: '48% 55% 87%', bars: 0));
      expect(wholeOnLine(tester, "Can't reach the server"), isTrue);
    },
  );

  testWidgets(
    "Given Providers open from Codex's figure at 720 points, WSL off, and only its mark on the bar, "
    'when the window widens to 900 points, where only its mark fits still, '
    'then no more of it shows in any frame as the bars come back (the coordinator on L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      await openProvidersPanel(tester, codexMark);
      said.says(const FootWslOff());
      setWindowSize(tester, const Size(720, 800));
      await rest(tester);
      final shares = <int>{};

      setWindowSize(tester, const Size(900, 800));
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        shares.add(barText('28%').evaluate().length);
      }

      expect(machineEnd(tester).bars, 3);
      expect(shares, {0});
    },
  );

  testWidgets(
    "Given a foot that says Can't reach the server at 720 points, the machine's bars folded away, "
    'when it says nothing more, '
    'then all three are on their way back half through, and stand again at its end (the coordinator on L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 720);
      final whole = tester.getRect(barFigure(Glyphs.cpu)).left;
      said.says(unreached);
      await rest(tester);
      final folded = tester.getRect(barFigure(Glyphs.cpu)).left;

      said.says(null);
      await tester.pump();
      // The bars start in the frame after the line's.
      await tester.pump();
      await tester.pump(midMotion);
      final half = tester.getRect(barFigure(Glyphs.cpu)).left;
      await rest(tester);

      expect(half, inExclusiveRange(whole, folded));
      expect(tester.getRect(barFigure(Glyphs.cpu)).left, whole);
      expect(machineEnd(tester).bars, 3);
    },
  );

  testWidgets(
    "Given Providers open from Claude's figure at 720 points, only its mark beside Can't reach the server, "
    'when the window widens to 1280 points, '
    'then its figure has its share again (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      await openProvidersPanel(tester, claudeMark);
      said.says(unreached);
      setWindowSize(tester, const Size(720, 800));
      await rest(tester);
      final narrow = barText('39%').evaluate().length;

      setWindowSize(tester, const Size(1280, 800));
      await rest(tester);

      expect((narrow, barText('39%').evaluate().length), (0, 1));
    },
  );

  testWidgets(
    "Given Providers open from Claude's figure at 640 points, WSL off, and room for Start the WSL alone, "
    'when the pointer rests on it, '
    "then its tip says WSL isn't running (L629).",
    (tester) async {
      final said = await openFoot(tester, wide: 1280);
      await openProvidersPanel(tester, claudeMark);
      said.says(const FootWslOff());
      setWindowSize(tester, const Size(640, 800));
      await rest(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(find.text('Start the WSL')));
      await rest(tester);

      expect(tipSaid(tester), "WSL isn't running");
    },
  );

  testWidgets(
    "Given a foot that says Can't reach the server, cut at 600 points, "
    'when the pointer rests on it, '
    'then its tip has its words whole, since when and when it tries again, then Try again now (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 600);
      said.says(unreached);
      await rest(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(footLine));
      await rest(tester);

      expect(
        tipSaid(tester),
        matches(
          RegExp(
            r"^Can't reach the server · since .+ · trying again in \d s\nTry again now$",
          ),
        ),
      );
    },
  );

  testWidgets(
    "Given a foot that says this app isn't paired any more, cut at 720 points, "
    'when the pointer rests on it, '
    'then its tip has its words whole (L629).',
    (tester) async {
      final said = await openFoot(tester, wide: 720);
      said.says(const FootUnpaired());
      await rest(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(footLine));
      await rest(tester);

      expect(tipSaid(tester), '$unpairedWords · $unpairedDetail');
    },
  );
}

/// What the shown tip says.
String tipSaid(WidgetTester tester) => tester
    .widget<RichText>(
      find.descendant(of: shownTip, matching: find.byType(RichText)),
    )
    .text
    .toPlainText();
