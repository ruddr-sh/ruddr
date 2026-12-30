import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart' show FadeTransition;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;
import 'package:ruddr_flutter/src/shell/copy_button.dart' show copiedFor;
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/first_minutes.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart'
    show eachFrame, fadesEachFrameAway, motionLimit, stepsEachFrameTo;
import '../support/registry.dart';
import '../support/scratch_ubuntu.dart';
import '../support/server_setup.dart';
import '../support/wsl.dart' show footSays;
import '../support/wsl_pc.dart';
import 'first_minutes_test.dart' show goingOpacityOf, ruddrOnWindows, windows;

// A distro of yours that can't run Ruddr's server yet (A510; startup.md, *The
// first minutes*), since systemd, which it runs by, isn't on there: Ruddr
// turns it on by your click, saying first what that ends; where WSL's version
// 1 is why, it gives you the command that converts it; and where there's no
// systemd to turn on, it waits for another Linux.

const turnItOn = [
  'Ruddr needs systemd in Ubuntu-22.04',
  "It keeps Ruddr's server running. Turning it on restarts Ubuntu-22.04 and "
      'ends what runs there: vim, node, python3 and 2 more.',
  'Turn it on',
];

const turnItOnAlone = [
  'Ruddr needs systemd in Ubuntu-22.04',
  "It keeps Ruddr's server running. Turning it on restarts Ubuntu-22.04, for "
      'a few seconds.',
  'Turn it on',
];

const turning = [
  'Turning on systemd',
  'Ubuntu-22.04 restarts, for a few seconds.',
];

const needsWsl2 = [
  'Ruddr needs WSL 2',
  'Ubuntu-22.04 runs on WSL 1. This command converts it, in a few minutes, '
      'and Ruddr continues automatically: wsl --set-version Ubuntu-22.04 2',
  'Copy the command',
];

const needsAnother = [
  'Ruddr needs a Linux with systemd',
  'Alpine has none. Once another is there, such as Ubuntu, Ruddr '
      'continues automatically.',
];

/// What Turn it on asks of the PC, in order, for Ubuntu-22.04.
const turnsItOn = [
  'turn systemd on in Ubuntu-22.04 as root',
  'end Ubuntu-22.04',
  'ask for systemd in Ubuntu-22.04',
];

/// How opaque [glyph] stands in the first minutes' button, while it's drawn.
double? opacityOfGlyph(WidgetTester tester, GlyphData glyph) {
  final drawn = find.descendant(
    of: firstMinutes,
    matching: find.byWidgetPredicate(
      (widget) => widget is Glyph && widget.data == glyph,
    ),
  );
  if (drawn.evaluate().isEmpty) return null;
  return tester
      .widgetList<FadeTransition>(
        find.ancestor(of: drawn, matching: find.byType(FadeTransition)),
      )
      .fold<double>(1, (opacity, fade) => opacity * fade.opacity.value);
}

void main() {
  group(
    'Given a computer new to Ruddr, whose Ubuntu-22.04 runs without systemd, with vim, node, python3, ruby and bash in it,',
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
          ..systemdOff.add('Ubuntu-22.04')
          ..itRuns['Ubuntu-22.04'] = ['vim', 'node', 'bash', 'python3', 'ruby'],
      );

      testWidgets(
        'when Ruddr opens, '
        'then it says that it needs systemd there and what turning it on ends, three by name, with Turn it on (A510).',
        (tester) async {
          await openOn(tester, pc);

          expect(firstSays(tester), turnItOn);
        },
        variant: windows,
      );

      testWidgets('when Ruddr opens, '
          'then no server is set up, and nothing there ends (A510).', (
        tester,
      ) async {
        final setup = await openOn(tester, pc);

        expect([setup.installs, pc.asked], [isEmpty, isEmpty]);
      }, variant: windows);

      testWidgets('when Turn it on is clicked, and its settings are written, '
          'then it says that Ubuntu-22.04 restarts (A510).', (tester) async {
        pc.writes = Completer();
        await openOn(tester, pc);

        await press(tester, 'Turn it on');

        expect(firstSays(tester), turning);
      }, variant: windows);

      testWidgets('when Turn it on is clicked, '
          'then its words fade out a frame at a time (A510).', (tester) async {
        pc.writes = Completer();
        await openOn(tester, pc);

        await tester.tap(firstButton('Turn it on'));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => goingOpacityOf(tester, 'Ruddr needs systemd in Ubuntu-22.04'),
        );

        expect(seen, fadesEachFrameAway);
      }, variant: windows);

      testWidgets(
        'when Turn it on is clicked, '
        'then Ubuntu-22.04 alone restarts with it, and the server goes in there (A510).',
        (tester) async {
          final setup = FakeServerSetup()..held = Completer();
          await openOn(tester, pc, setup: setup);

          await press(tester, 'Turn it on');

          expect(
            [pc.asked, setup.installs, firstSays(tester)],
            [
              turnsItOn,
              [null],
              ruddrOnWindows,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when htop starts there meanwhile, and Turn it on is clicked, '
        'then it says anew what that ends, htop first, and nothing there ends (A510).',
        (tester) async {
          await openOn(tester, pc);
          pc.itRuns['Ubuntu-22.04'] = ['vim', 'htop'];

          await press(tester, 'Turn it on');

          expect(
            [firstSays(tester)[1], pc.asked],
            [
              "It keeps Ruddr's server running. Turning it on restarts "
                  'Ubuntu-22.04 and ends what runs there: htop and vim.',
              isEmpty,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when htop starts there meanwhile, and Turn it on is clicked twice, '
        'then Ubuntu-22.04 restarts with it (A510).',
        (tester) async {
          await openOn(tester, pc);
          pc.itRuns['Ubuntu-22.04'] = ['vim', 'htop'];
          await press(tester, 'Turn it on');

          await press(tester, 'Turn it on');

          expect(pc.asked, turnsItOn);
        },
        variant: windows,
      );

      testWidgets(
        'when ruby ends and htop starts there meanwhile, and Turn it on is clicked, '
        'then it names htop first, and nothing there ends (A510).',
        (tester) async {
          await openOn(tester, pc);
          pc.itRuns['Ubuntu-22.04'] = [
            'vim',
            'node',
            'bash',
            'python3',
            'htop',
          ];

          await press(tester, 'Turn it on');

          expect(
            [firstSays(tester)[1], pc.asked],
            [
              "It keeps Ruddr's server running. Turning it on restarts "
                  'Ubuntu-22.04 and ends what runs there: htop, vim, node and 2 '
                  'more.',
              isEmpty,
            ],
          );
        },
        variant: windows,
      );

      testWidgets('when you close vim and node there, and click Turn it on, '
          'then Ubuntu-22.04 restarts with it (A510).', (tester) async {
        await openOn(tester, pc);
        pc.itRuns['Ubuntu-22.04'] = ['bash', 'python3', 'ruby'];

        await press(tester, 'Turn it on');

        expect(pc.asked, turnsItOn);
      }, variant: windows);

      testWidgets(
        'when node starts there again, after vim now, and Turn it on is clicked, '
        'then Ubuntu-22.04 restarts with it (A510).',
        (tester) async {
          await openOn(tester, pc);
          pc.itRuns['Ubuntu-22.04'] = [
            'ruby',
            'python3',
            'bash',
            'node',
            'vim',
          ];

          await press(tester, 'Turn it on');

          expect(pc.asked, turnsItOn);
        },
        variant: windows,
      );

      testWidgets(
        "when Turn it on is clicked, and its settings can't be written, "
        'then it says why, with Try again, and nothing there ends (A510).',
        (tester) async {
          pc.writeFails = 'install.sh: writing /etc/wsl.conf failed\n';
          await openOn(tester, pc);

          await press(tester, 'Turn it on');

          expect(
            [firstSays(tester), pc.asked],
            [
              [
                'Turning on systemd',
                "systemd couldn't be turned on · Writing /etc/wsl.conf failed.",
                'Try again',
              ],
              ['turn systemd on in Ubuntu-22.04 as root'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when WSL freezes while it says so, '
        "then it says so still, and the foot that WSL isn't answering (A683).",
        (tester) async {
          await openOn(tester, pc);

          pc
            ..silent = true
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [firstSays(tester), footSays(tester)],
            [turnItOn, "WSL isn't answering"],
          );
        },
        variant: windows,
      );

      testWidgets('when WSL freezes while it says so, and answers again, '
          'then it says so still, and the foot nothing (A683).', (
        tester,
      ) async {
        await openOn(tester, pc);
        pc
          ..silent = true
          ..aMomentPasses();
        await letItMove(tester);

        pc
          ..silent = false
          ..aMomentPasses();
        await letItMove(tester);

        expect([firstSays(tester), footSays(tester)], [turnItOn, null]);
      }, variant: windows);

      testWidgets(
        'when Ubuntu-22.04 itself freezes, and Turn it on is clicked, '
        "then the foot says that WSL isn't answering, and nothing there ends (A683).",
        (tester) async {
          await openOn(tester, pc);
          pc.distroFrozen = true;

          await press(tester, 'Turn it on');

          expect(
            [firstSays(tester), footSays(tester), pc.asked],
            [turnItOn, "WSL isn't answering", isEmpty],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Ubuntu-22.04 itself freezes, Turn it on is clicked, it answers again, and Turn it on is clicked once more, '
        'then it restarts with systemd, and the server goes in there (A683).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc.distroFrozen = true;
          await press(tester, 'Turn it on');
          pc
            ..distroFrozen = false
            ..aMomentPasses();
          await letItMove(tester);

          await press(tester, 'Turn it on');

          expect(
            [pc.asked, setup.installs, footSays(tester)],
            [
              turnsItOn,
              [null],
              null,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Ruddr opens with Ubuntu-22.04 itself frozen, '
        "then the foot says that WSL isn't answering, and no server is set up (A683).",
        (tester) async {
          pc.distroFrozen = true;

          final setup = await openOn(tester, pc);

          expect(
            [footSays(tester), setup.installs],
            ["WSL isn't answering", isEmpty],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Ruddr opens with Ubuntu-22.04 itself frozen, and it answers again, '
        'then it says that it needs systemd there, with Turn it on (A683).',
        (tester) async {
          pc.distroFrozen = true;
          await openOn(tester, pc);

          pc.distroFrozen = false;
          await tester.pump(const Duration(seconds: 10));
          await letItMove(tester);

          expect([firstSays(tester), footSays(tester)], [turnItOn, null]);
        },
        variant: windows,
      );

      testWidgets(
        'when Turn it on is clicked, and WSL freezes before Ubuntu-22.04 restarts, '
        "then it says that WSL isn't answering, with Try again (A683).",
        (tester) async {
          final writes = pc.writes = Completer<void>();
          await openOn(tester, pc);
          await press(tester, 'Turn it on');

          pc.silent = true;
          writes.complete();
          await letItMove(tester);

          expect(firstSays(tester), [
            'Turning on systemd',
            "systemd couldn't be turned on · WSL isn't answering.",
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        "when Turn it on is clicked, its settings can't be written once, and Try again is clicked, "
        'then Ubuntu-22.04 restarts with it, and the server goes in there (A510).',
        (tester) async {
          pc.writeFails = 'install.sh: writing /etc/wsl.conf failed\n';
          final setup = await openOn(tester, pc);
          await press(tester, 'Turn it on');
          pc
            ..writeFails = null
            ..asked.clear();

          await press(tester, 'Try again');

          expect(
            [pc.asked, setup.installs],
            [
              turnsItOn,
              [null],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Turn it on is clicked, and its systemd answers at none of three starts, '
        "then it says that it didn't start, with Try again, and no server is set up (A510).",
        (tester) async {
          pc.startsWithNoSystemd = 3;
          final setup = await openOn(tester, pc);

          await press(tester, 'Turn it on');

          expect(
            [firstSays(tester), setup.installs],
            [
              [
                'Turning on systemd',
                "Ubuntu-22.04's systemd didn't start",
                'Try again',
              ],
              isEmpty,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when you turn it on there yourself, and start Ubuntu-22.04 again, '
        'then the server goes in there by itself (A510).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc.runningNow.clear();
          pc.aMomentPasses();
          await letItMove(tester);

          pc
            ..systemdOff.clear()
            ..runningNow.add('Ubuntu-22.04')
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [setup.installs, pc.asked],
            [
              [null],
              isEmpty,
            ],
          );
        },
        variant: windows,
      );

      testWidgets('when you close Ubuntu-22.04, and a moment passes, '
          'then Ruddr leaves it closed, and says what it said (A510).', (
        tester,
      ) async {
        await openOn(tester, pc);
        pc.runningNow.clear();

        pc.aMomentPasses();
        await letItMove(tester);

        expect(
          [pc.runningNow, pc.asked, firstSays(tester)],
          [isEmpty, isEmpty, turnItOn],
        );
      }, variant: windows);

      testWidgets(
        'when 20 s pass, '
        'then nothing of Ruddr has run in it since, so that WSL can stop it once you close it (A510).',
        (tester) async {
          await openOn(tester, pc);
          pc.looksInside = 0;

          for (var look = 0; look < 10; look++) {
            pc.aMomentPasses();
            await letItMove(tester);
          }

          expect(pc.looksInside, 0);
        },
        variant: windows,
      );

      testWidgets(
        'when you turn it on there yourself, and start Ubuntu-22.04 again between two of its looks, '
        'then the server goes in there within a minute (A510).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc.systemdOff.clear();

          await minutesPass(tester, pc, 1);

          expect(setup.installs, [null]);
        },
        variant: windows,
      );

      testWidgets(
        'when Turn it on is clicked, and Try a demo while it restarts, '
        'then the demo is asked for (A510).',
        (tester) async {
          var asked = 0;
          pc.writes = Completer();
          await openOn(
            tester,
            pc,
            overrides: [tryDemoProvider.overrideWithValue(() => asked++)],
          );
          await press(tester, 'Turn it on');

          await press(tester, 'Try a demo');

          expect(asked, 1);
        },
        variant: windows,
      );

      testWidgets(
        "when Turn it on is clicked, its settings can't be written, and Try a demo is clicked, "
        'then the demo is asked for (A510).',
        (tester) async {
          var asked = 0;
          pc.writeFails = 'install.sh: writing /etc/wsl.conf failed\n';
          await openOn(
            tester,
            pc,
            overrides: [tryDemoProvider.overrideWithValue(() => asked++)],
          );
          await press(tester, 'Turn it on');

          await press(tester, 'Try a demo');

          expect(asked, 1);
        },
        variant: windows,
      );

      testWidgets('when Ruddr opens there and Try a demo is clicked, '
          'then the demo is asked for (A510).', (tester) async {
        var asked = 0;
        await openOn(
          tester,
          pc,
          overrides: [tryDemoProvider.overrideWithValue(() => asked++)],
        );

        await press(tester, 'Try a demo');

        expect(asked, 1);
      }, variant: windows);
    },
  );

  group('Given an Ubuntu-22.04 that runs without systemd,', () {
    late WslPc pc;

    setUp(
      () =>
          pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
            ..systemdOff.add('Ubuntu-22.04'),
    );

    testWidgets(
      'when Ruddr opens, with nothing running there, '
      'then it says that turning it on restarts it for a few seconds (A510).',
      (tester) async {
        await openOn(tester, pc);

        expect(firstSays(tester), turnItOnAlone);
      },
      variant: windows,
    );

    testWidgets('when Ruddr opens, with vim alone running there, '
        'then it says that turning it on ends vim (A510).', (tester) async {
      pc.itRuns['Ubuntu-22.04'] = ['vim'];

      await openOn(tester, pc);

      expect(
        firstSays(tester)[1],
        "It keeps Ruddr's server running. Turning it on restarts "
        'Ubuntu-22.04 and ends what runs there: vim.',
      );
    }, variant: windows);

    testWidgets('when Ruddr opens, with vim, node and ruby running there, '
        'then it says that turning it on ends the three (A510).', (
      tester,
    ) async {
      pc.itRuns['Ubuntu-22.04'] = ['vim', 'node', 'ruby'];

      await openOn(tester, pc);

      expect(
        firstSays(tester)[1],
        "It keeps Ruddr's server running. Turning it on restarts "
        'Ubuntu-22.04 and ends what runs there: vim, node and ruby.',
      );
    }, variant: windows);

    testWidgets(
      "when Ruddr opens there on a later start, and Turn it on is clicked, the server's service there already, "
      'then the server is waited for, and none is put over it (A510).',
      (tester) async {
        final setup = await openOn(tester, pc, later: true);
        setup.hasUnit = true;

        await press(tester, 'Turn it on');

        expect([pc.asked, setup.installs], [turnsItOn, isEmpty]);
      },
      variant: windows,
    );
  });

  testWidgets(
    "Given a computer whose Ubuntu can't be asked for its systemd, "
    'when Ruddr opens for the first time, '
    'then the server is set up in it, whose install says what is wrong (A510).',
    (tester) async {
      final pc = WslPc(running: {'Ubuntu'})..looksFail = true;

      final setup = await openOn(tester, pc);

      expect(setup.installs, [null]);
    },
    variant: windows,
  );

  group("Given an Ubuntu-22.04 of WSL's version 1,", () {
    late WslPc pc;

    setUp(
      () => pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..ofVersion1.add('Ubuntu-22.04')
        ..systemdOff.add('Ubuntu-22.04'),
    );

    testWidgets(
      'when Ruddr opens, '
      'then it says that it needs WSL 2, with the command that converts it (A510).',
      (tester) async {
        await openOn(tester, pc);

        expect(firstSays(tester), needsWsl2);
      },
      variant: windows,
    );

    testWidgets('when Copy the command is clicked, '
        'then the clipboard holds the command alone (A510).', (tester) async {
      final clipboard = fakeClipboard(tester);
      await openOn(tester, pc);

      await press(tester, 'Copy the command');

      expect(clipboard.text, 'wsl --set-version Ubuntu-22.04 2');
    }, variant: windows);

    testWidgets(
      'when Copy the command is clicked, '
      'then a check fades in where its glyph was, a frame at a time (A510).',
      (tester) async {
        fakeClipboard(tester);
        await openOn(tester, pc);

        await tester.tap(firstButton('Copy the command'));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => opacityOfGlyph(tester, Glyphs.check) ?? 0,
        );

        expect(seen, stepsEachFrameTo(1));
      },
      variant: windows,
    );

    testWidgets(
      "when Copy the command is clicked, and its check's moment passes, "
      'then its glyph is back (A510).',
      (tester) async {
        fakeClipboard(tester);
        await openOn(tester, pc);
        await press(tester, 'Copy the command');

        await tester.pump(copiedFor);
        await letItMove(tester);

        expect(
          [
            opacityOfGlyph(tester, Glyphs.copy),
            opacityOfGlyph(tester, Glyphs.check),
          ],
          [1, null],
        );
      },
      variant: windows,
    );

    testWidgets('when you convert it, and it still runs without systemd, '
        'then Ruddr goes on by itself to Turn it on (A510).', (tester) async {
      await openOn(tester, pc);
      pc.ofVersion1.clear();

      pc.aMomentPasses();
      await letItMove(tester);

      expect(firstSays(tester), turnItOnAlone);
    }, variant: windows);

    testWidgets('when Ruddr opens there and Try a demo is clicked, '
        'then the demo is asked for (A510).', (tester) async {
      var asked = 0;
      await openOn(
        tester,
        pc,
        overrides: [tryDemoProvider.overrideWithValue(() => asked++)],
      );

      await press(tester, 'Try a demo');

      expect(asked, 1);
    }, variant: windows);
  });

  group(
    "Given an Ubuntu-22.04 of WSL's version 1, taken out as Ruddr's stop on it stands,",
    () {
      late WslPc pc;

      setUp(
        () =>
            pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
              ..ofVersion1.add('Ubuntu-22.04'),
      );

      /// Opens Ruddr on its stop, then takes it out.
      Future<FakeServerSetup> takeItOut(WidgetTester tester) async {
        final setup = await openOn(tester, pc);
        pc
          ..here.clear()
          ..runningNow.clear()
          ..ofVersion1.clear()
          ..aMomentPasses();
        await letItMove(tester);
        return setup;
      }

      testWidgets('when you put it in again, and it still goes in, '
          'then Ruddr waits, and no server is set up (A510).', (tester) async {
        final setup = await takeItOut(tester);

        pc
          ..someonesGoesIn('Ubuntu-22.04')
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [setup.installs, pc.looksInside, firstSays(tester)],
          [isEmpty, 0, needsWsl2],
        );
      }, variant: windows);

      testWidgets("when you put it in again, and it asks for a user's name, "
          'then Ruddr waits, and no server is set up (A510).', (tester) async {
        final setup = await takeItOut(tester);

        pc
          ..someonesAsks('Ubuntu-22.04')
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [setup.installs, pc.looksInside, firstSays(tester)],
          [isEmpty, 0, needsWsl2],
        );
      }, variant: windows);

      testWidgets('when you put it in again, and give it its name, '
          'then the server goes in there by itself (A510).', (tester) async {
        final setup = await takeItOut(tester);
        pc
          ..someonesAsks('Ubuntu-22.04')
          ..aMomentPasses();
        await letItMove(tester);

        pc
          ..theyAnswer('Ubuntu-22.04')
          ..aMomentPasses();
        await letItMove(tester);

        expect(setup.installs, [null]);
      }, variant: windows);
    },
  );

  group('Given an Alpine, which has no systemd, alone in WSL,', () {
    late WslPc pc;

    setUp(
      () =>
          pc = WslPc(defaultName: 'Alpine', running: {'Alpine'})
            ..withoutSystemd.add('Alpine'),
    );

    testWidgets(
      'when Ruddr opens, '
      'then it says that it needs a Linux with systemd, with nothing to press (A510).',
      (tester) async {
        await openOn(tester, pc);

        expect(firstSays(tester), needsAnother);
      },
      variant: windows,
    );

    testWidgets('when you put an Ubuntu in, '
        'then the server goes in there by itself (A510).', (tester) async {
      final setup = await openOn(tester, pc);
      pc.someonePutsIn('Ubuntu');

      pc.aMomentPasses();
      await letItMove(tester);

      expect(setup.installs, ['Ubuntu']);
    }, variant: windows);
  });

  testWidgets(
    "Given an Alpine, which has no systemd, WSL's default before Docker's own, "
    'when you take it out, and put an Ubuntu in, '
    "then the server goes in the Ubuntu, never in Docker's (A510).",
    (tester) async {
      final pc = WslPc(
        defaultName: 'Alpine',
        others: ['docker-desktop'],
        running: {'Alpine'},
      )..withoutSystemd.add('Alpine');
      final setup = await openOn(tester, pc);

      pc
        ..here.remove('Alpine')
        ..someonePutsIn('Ubuntu')
        ..aMomentPasses();
      await letItMove(tester);

      expect(setup.installs, ['Ubuntu']);
    },
    variant: windows,
  );

  testWidgets('Given an Alpine, which has no systemd, alone in WSL, '
      'when Ruddr opens there and Try a demo is clicked, '
      'then the demo is asked for (A510).', (tester) async {
    final pc = WslPc(defaultName: 'Alpine', running: {'Alpine'})
      ..withoutSystemd.add('Alpine');
    var asked = 0;
    await openOn(
      tester,
      pc,
      overrides: [tryDemoProvider.overrideWithValue(() => asked++)],
    );

    await press(tester, 'Try a demo');

    expect(asked, 1);
  }, variant: windows);

  testWidgets(
    'Given an Alpine, which has no systemd, beside an Ubuntu that runs it, '
    'when Ruddr opens, '
    'then the server goes in the Ubuntu (A510).',
    (tester) async {
      final pc = WslPc(
        defaultName: 'Alpine',
        others: ['Ubuntu'],
        running: {'Alpine', 'Ubuntu'},
      )..withoutSystemd.add('Alpine');

      final setup = await openOn(tester, pc);

      expect(setup.installs, ['Ubuntu']);
    },
    variant: windows,
  );

  testWidgets(
    'Given an Alpine, which has no systemd, beside an Ubuntu-22.04 that runs without it, '
    'when Ruddr opens and Turn it on is clicked, '
    'then Ubuntu-22.04 alone restarts with it, and the server goes in there (A510).',
    (tester) async {
      final pc =
          WslPc(
              defaultName: 'Alpine',
              others: ['Ubuntu-22.04'],
              running: {'Alpine', 'Ubuntu-22.04'},
            )
            ..withoutSystemd.add('Alpine')
            ..systemdOff.add('Ubuntu-22.04');
      final setup = await openOn(tester, pc);

      await press(tester, 'Turn it on');

      expect(
        [pc.asked, setup.installs],
        [
          turnsItOn,
          ['Ubuntu-22.04'],
        ],
      );
    },
    variant: windows,
  );

  group("Given an Ubuntu whose own files Ruddr's lines read,", () {
    late ScratchUbuntu ubuntu;

    /// Where it stands at Ruddr's first look at its systemd.
    Future<WslStand> look() {
      final registry = MemoryRegistry();
      return WslSetUp(
        wsl: ubuntu,
        installer: WslPc(),
        registry: registry,
        again: OpensAgain(registry: registry, executable: WslPc.ruddrHere),
        kept: KeptWslSetUp(),
        person: 'Zoë',
      ).needsSystemd(null).first.timeout(const Duration(seconds: 30));
    }

    setUp(
      () async =>
          ubuntu = await ScratchUbuntu.scratch(person: 'zoe', ownSystem: true),
    );

    test('when it runs with systemd, '
        'then the server can go in (A510).', () async {
      await ubuntu.hasSystemd(on: true);

      final stand = await look();

      expect(stand, isA<WslRunsSystemd>());
    });

    test('when it has no systemd, '
        'then Ruddr needs another Linux (A510).', () async {
      final stand = await look();

      expect(stand, const WslStopped.about('Ubuntu', WslStop.withoutSystemd));
    });

    test(
      "when it runs without systemd, WSL's own programs, a login shell, a node, two vims, a server that names itself and Ruddr's own hold there, "
      'then what it ends is named as it was started, each once, the shell last (A510).',
      () async {
        await ubuntu.hasSystemd(on: false);
        await ubuntu.runs(1, exe: '/init', words: ['/init']);
        await ubuntu.runs(8, exe: '/usr/bin/bash', words: ['-bash']);
        await ubuntu.runs(
          30,
          exe: '/usr/bin/node',
          words: ['/usr/bin/node', 'server.js'],
        );
        await ubuntu.runs(41, exe: '/usr/bin/vim.basic', words: ['vim', 'a']);
        await ubuntu.runs(42, exe: '/usr/bin/vim.basic', words: ['vim', 'b']);
        await ubuntu.runs(
          50,
          exe: '/usr/sbin/nginx',
          words: ['nginx: master process /usr/sbin/nginx'],
        );
        await ubuntu.runs(60, exe: '/usr/bin/sleep', words: ['sleep', '600']);

        final stand = await look();

        expect(
          (stand as WslStopped).sentence,
          "It keeps Ruddr's server running. Turning it on restarts Ubuntu and "
          'ends what runs there: node, vim, nginx and 1 more.',
        );
      },
    );

    test(
      "when Postgres's checkpointer, php-fpm and an ssh session run there under titles of their own, "
      "then each is named by its title's first word (A510).",
      () async {
        await ubuntu.hasSystemd(on: false);
        await ubuntu.runs(
          31,
          exe: '/usr/lib/postgresql/14/bin/postgres',
          words: ['postgres: 14/main: checkpointer '],
        );
        await ubuntu.runs(
          40,
          exe: '/usr/sbin/php-fpm8.1',
          words: ['php-fpm: master process (/etc/php/8.1/fpm/php-fpm.conf)'],
        );
        await ubuntu.runs(50, exe: '/usr/sbin/sshd', words: ['sshd: me@pts/0']);

        final stand = await look();

        expect(
          (stand as WslStopped).sentence,
          "It keeps Ruddr's server running. Turning it on restarts Ubuntu and "
          'ends what runs there: postgres, php-fpm and sshd.',
        );
      },
    );

    test(
      'when a program whose folder has a space in its name runs there, and one that says nothing of how it was started, '
      'then the first is named by its file, and the other as Linux names it (A510).',
      () async {
        final tools = await Directory.systemTemp.createTemp('my tools');
        addTearDown(() => tools.delete(recursive: true));
        final serve = await File('${tools.path}/serve all').create();
        await ubuntu.hasSystemd(on: false);
        await ubuntu.runs(30, exe: serve.path, words: [serve.path]);
        await ubuntu.runs(40, exe: '/opt/quiet', words: [], comm: 'quiet');

        final stand = await look();

        expect(
          (stand as WslStopped).sentence,
          "It keeps Ruddr's server running. Turning it on restarts Ubuntu and "
          'ends what runs there: serve all and quiet.',
        );
      },
    );
  });
}
