import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;
import 'package:ruddr_flutter/src/shell/windows_processor.dart';
import 'package:ruddr_flutter/src/shell/windows_version.dart';
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/first_minutes.dart';
import '../support/links.dart';
import '../support/motion.dart'
    show eachFrame, fadesEachFrameAway, motionLimit, stepsEachFrameTo;
import '../support/wsl.dart' show footSays;
import '../support/wsl_pc.dart';
import 'first_minutes_test.dart'
    show goingOpacityOf, lineFilled, ruddrOnWindows, windows;

// WSL put in for you, on a PC that has none (A465; startup.md, *The first
// minutes*; design page 104, *With no WSL*): behind one permission of
// Windows', with no terminal and nothing of Ubuntu's asked, a restart only
// where Windows needs one, and by your click. Ruddr closed at any step goes
// on from there as it opens, and nothing goes in twice. A distro of yours is
// used as it is, and a tool's own is none of yours.

const needsWsl = [
  'Ruddr needs WSL',
  "It's Windows' own Linux, where your agents run. Windows asks for your "
      'permission, and may need a restart.',
  'Install WSL',
];

const asksYou = [
  'Ruddr needs WSL',
  "It's Windows' own Linux, where your agents run. Windows asks for your "
      'permission, and may need a restart.',
  'Windows is asking you…',
];

const installing = [
  'Installing WSL',
  "Windows' own Linux, about 800 MB from Microsoft. A few minutes on most "
      'connections.',
];

const restartIt = [
  'Restart your PC',
  'Windows finishes WSL as it starts. Ruddr opens again '
      'automatically, and continues.',
  'Restart',
];

const cannotRun = [
  "This PC can't run WSL yet",
  "Its virtualization is off. Microsoft's page shows how to turn it on, as "
      'the PC starts.',
  'Try again',
];

const notAllowed = [
  "This PC's rules don't allow it",
  'Whoever manages it can install WSL. Ruddr continues automatically once '
      "it's there.",
];

const onArm = [
  'This PC has an ARM processor',
  "Ruddr's server needs an Intel or AMD one for now. Its demo runs here, and "
      'shows what an agent asks and how you answer.',
];

const updateFirst = [
  'Update Windows first',
  'WSL needs a newer Windows than this one. Windows Update has it, and Ruddr '
      "continues from here once it's in.",
];

void main() {
  test(
    "Given startup.md's table of the first minutes, "
    "when WSL's states are read beside it, "
    "then each says the table's words and offers its button, and one that failed says why after its own.",
    () {
      expect(
        {
          for (final stop in WslStop.values)
            stop.name: switch (WslStopped.about('Ubuntu-22.04', stop)) {
              final at => (at.heading, at.sentence, stop.press),
            },
        },
        {
          'asked': (needsWsl[0], needsWsl[1], 'Install WSL'),
          'asking': (needsWsl[0], needsWsl[1], null),
          'installing': (installing[0], installing[1], null),
          'restart': (restartIt[0], restartIt[1], 'Restart'),
          'restarting': (restartIt[0], restartIt[1], null),
          'virtualizationOff': (cannotRun[0], cannotRun[1], 'Try again'),
          'notAllowed': (notAllowed[0], notAllowed[1], null),
          'oldWindows': (updateFirst[0], updateFirst[1], null),
          'armProcessor': (onArm[0], onArm[1], null),
          'failed': (
            'Installing WSL',
            "WSL couldn't be installed · ",
            'Try again',
          ),
          'noSystemd': (
            'Ruddr needs systemd in Ubuntu-22.04',
            "It keeps Ruddr's server running. Turning it on restarts "
                'Ubuntu-22.04',
            'Turn it on',
          ),
          'turningOn': (
            'Turning on systemd',
            'Ubuntu-22.04 restarts, for a few seconds.',
            null,
          ),
          'notTurnedOn': ('Turning on systemd', '', 'Try again'),
          'version1': (
            'Ruddr needs WSL 2',
            'Ubuntu-22.04 runs on WSL 1. This command converts it, in a few '
                'minutes, and Ruddr continues automatically: wsl --set-version '
                'Ubuntu-22.04 2',
            'Copy the command',
          ),
          'withoutSystemd': (
            'Ruddr needs a Linux with systemd',
            'Ubuntu-22.04 has none. Once another is there, such as Ubuntu, '
                'Ruddr continues automatically.',
            null,
          ),
        },
      );
    },
  );

  group(
    'Given a PC with no WSL, whose Windows 10 has had no update since November 2022,',
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          withWsl: false,
          defaultName: null,
          version: const WindowsVersion(19045, 2006),
        ),
      );

      testWidgets('when Ruddr opens there for the first time, '
          'then it says to update Windows first, with no Install WSL (A508).', (
        tester,
      ) async {
        await openOn(tester, pc);

        expect(firstSays(tester), updateFirst);
      }, variant: windows);

      testWidgets('when Windows Update is clicked, '
          "then Windows' own page of it opens (A508).", (tester) async {
        final links = OpenedLinks();
        await openOn(tester, pc, overrides: [links.override]);

        await tester.tapOnText(find.textRange.ofSubstring('Windows Update'));
        await letItMove(tester);

        expect(links.opened, [
          (
            Uri.parse('ms-settings:windowsupdate'),
            LaunchMode.externalApplication,
          ),
        ]);
      }, variant: windows);

      testWidgets('when Windows is updated, and Ruddr opens again, '
          'then it says that it needs WSL, with Install WSL (A508).', (
        tester,
      ) async {
        await openOn(tester, pc);
        await closeOn(tester, pc);
        pc.version = const WindowsVersion(19045, 6456);

        await openOn(tester, pc, later: true);

        expect(firstSays(tester), needsWsl);
      }, variant: windows);
    },
  );

  testWidgets(
    'Given a PC with WSL and a Debian of yours, whose Windows 10 has had no update since November 2022, '
    'when Ruddr opens there for the first time, '
    "then its server is set up there, in WSL's default, with no word of Windows Update (A508).",
    (tester) async {
      final pc = WslPc(
        defaultName: 'Debian',
        running: {'Debian'},
        version: const WindowsVersion(19045, 2006),
      );

      final setup = await openOn(tester, pc);

      expect(
        [firstSays(tester), setup.installs],
        [
          ruddrOnWindows,
          [null],
        ],
      );
    },
    variant: windows,
  );

  group('Given a PC with an ARM processor and no WSL,', () {
    late WslPc pc;

    setUp(
      () => pc = WslPc(
        withWsl: false,
        defaultName: null,
        machine: WindowsProcessor.arm64,
      ),
    );

    testWidgets(
      'when Ruddr opens there for the first time, '
      "then it says that its server doesn't run there yet, with no Install WSL.",
      (tester) async {
        await openOn(tester, pc);

        expect(firstSays(tester), onArm);
      },
      variant: windows,
    );

    testWidgets('when Ruddr opens there for the first time, '
        'then its line stands at WSL, with nothing begun.', (tester) async {
      await openOn(tester, pc);

      expect(
        (stands: lineStands(tester).first, filled: lineFilled(tester)),
        (stands: 'WSL ●', filled: 0),
      );
    }, variant: windows);

    testWidgets('when Ruddr opens there for the first time, '
        'then nothing is asked of the PC, and no server is set up.', (
      tester,
    ) async {
      final setup = await openOn(tester, pc);

      expect([pc.asked, setup.asks], [isEmpty, isEmpty]);
    }, variant: windows);

    testWidgets('when Ruddr opens there and Try a demo is clicked, '
        'then the demo is asked for.', (tester) async {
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
    "Given a PC with an ARM processor, WSL and an Ubuntu of yours running,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          defaultName: 'Ubuntu',
          running: {'Ubuntu'},
          machine: WindowsProcessor.arm64,
        ),
      );

      testWidgets(
        'when Ruddr opens there for the first time, '
        "then it says that its server doesn't run there yet, and sets none up.",
        (tester) async {
          final setup = await openOn(tester, pc);

          expect(
            [firstSays(tester), pc.asked, setup.asks],
            [onArm, isEmpty, isEmpty],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Ruddr opens there again, a server of its having named that Ubuntu before, '
        "then it says that its server doesn't run there yet, and sets none up.",
        (tester) async {
          pc.named.distro = 'Ubuntu';

          final setup = await openOn(tester, pc, later: true);

          expect(
            [firstSays(tester), pc.asked, setup.asks],
            [onArm, isEmpty, isEmpty],
          );
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a PC with no WSL, of whose processor Windows says nothing, "
    'when Ruddr opens there for the first time, '
    'then it says it needs WSL, with Install WSL.',
    (tester) async {
      final pc = WslPc(withWsl: false, defaultName: null, machine: null);

      await openOn(tester, pc);

      expect(firstSays(tester), needsWsl);
    },
    variant: windows,
  );

  group('Given a PC with no WSL,', () {
    late WslPc pc;

    setUp(() => pc = WslPc(withWsl: false, defaultName: null));

    testWidgets('when Ruddr opens there for the first time, '
        'then it says it needs WSL, with Install WSL.', (tester) async {
      await openOn(tester, pc);

      expect(firstSays(tester), needsWsl);
    }, variant: windows);

    testWidgets(
      'when Ruddr opens there for the first time, '
      "then its line stands at WSL, Ruddr, An agent and Your first chat after it.",
      (tester) async {
        await openOn(tester, pc);

        expect(lineStands(tester), [
          'WSL ●',
          'Ruddr',
          'An agent',
          'Your first chat',
        ]);
      },
      variant: windows,
    );

    testWidgets('when Ruddr opens there for the first time, '
        'then it asks nothing of the PC, and its foot says nothing.', (
      tester,
    ) async {
      final setup = await openOn(tester, pc);

      expect(
        [pc.asked, setup.asks, footSays(tester)],
        [isEmpty, isEmpty, isNull],
      );
    }, variant: windows);

    testWidgets(
      'when Ruddr opens there again, closed the first time at Install WSL, '
      'then it says it needs WSL, with Install WSL.',
      (tester) async {
        await openOn(tester, pc);
        await closeOn(tester, pc);

        await openOn(tester, pc, later: true);

        expect(firstSays(tester), needsWsl);
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked, '
      "then Windows is asked for it once, and Windows is asking you… stands in the button's place.",
      (tester) async {
        await openOn(tester, pc);

        await press(tester, 'Install WSL');

        expect(
          [pc.asked, firstSays(tester)],
          [
            ['ask Windows for WSL'],
            asksYou,
          ],
        );
      },
      variant: windows,
    );

    testWidgets('when Install WSL is clicked and you say No to Windows, '
        'then the button is back, and nothing else is said.', (tester) async {
      await openOn(tester, pc);
      await press(tester, 'Install WSL');

      pc.refuses(yourNo);
      await letItMove(tester);

      expect(firstSays(tester), needsWsl);
    }, variant: windows);

    testWidgets('when you put WSL in yourself, with Debian, '
        'then Ruddr goes on by itself, and sets its server up there.', (
      tester,
    ) async {
      final setup = await openOn(tester, pc);

      pc
        ..someonePutsIn('Debian')
        ..aMomentPasses();
      await letItMove(tester);

      expect(
        [firstSays(tester), setup.installs],
        [
          ruddrOnWindows,
          [null],
        ],
      );
    }, variant: windows);

    testWidgets(
      'when Install WSL is clicked, you say No to Windows, and put WSL in yourself, with Debian, '
      'then Ruddr goes on by itself, and sets its server up there.',
      (tester) async {
        final setup = await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.refuses(yourNo);
        await letItMove(tester);

        pc
          ..someonePutsIn('Debian')
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [firstSays(tester), setup.installs],
          [
            ruddrOnWindows,
            [null],
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Install WSL is clicked and Windows' prompt ends some other way, with error 1, "
      'then the button is back, and nothing else is said.',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');

        pc.refuses(1);
        await letItMove(tester);

        expect(firstSays(tester), needsWsl);
      },
      variant: windows,
    );

    testWidgets("when Install WSL is clicked and the PC's rules refuse it, "
        'then it says so, with nothing to press.', (tester) async {
      await openOn(tester, pc);
      await press(tester, 'Install WSL');

      pc.refuses(theRulesNo);
      await letItMove(tester);

      expect(firstSays(tester), notAllowed);
    }, variant: windows);

    testWidgets(
      "when the PC's rules refuse it, and whoever manages it puts WSL in with Debian, "
      'then Ruddr goes on by itself, and sets its server up there.',
      (tester) async {
        final setup = await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.refuses(theRulesNo);
        await letItMove(tester);

        pc
          ..someonePutsIn('Debian')
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [firstSays(tester), setup.installs],
          [
            ruddrOnWindows,
            [null],
          ],
        );
      },
      variant: windows,
    );

    testWidgets('when Install WSL is clicked and you say Yes to Windows, '
        'then it says Installing WSL, with nothing to press.', (tester) async {
      await openOn(tester, pc);
      await press(tester, 'Install WSL');

      pc.youSayYes();
      await letItMove(tester);

      expect(firstSays(tester), installing);
    }, variant: windows);

    testWidgets(
      "when you say Yes to Windows, its installer ends, and Ubuntu is in, "
      'then Ruddr made its user of your Windows name, started it anew and set its server up there, with nothing more to press.',
      (tester) async {
        final setup = await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);

        pc.installerEnds();
        await letItMove(tester);
        pc.ubuntuIsIn();
        await letItMove(tester);

        expect(
          [pc.asked, setup.installs.length, firstSays(tester)],
          [
            [
              'ask Windows for WSL',
              'try its machine',
              'download Ubuntu',
              'ask whose Ubuntu is',
              'make the user zoe in Ubuntu',
              'end Ubuntu',
              'ask for systemd in Ubuntu',
            ],
            1,
            ruddrOnWindows,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when WSL freezes as Ubuntu's download ends, "
      "then it says Installing WSL still, and the foot that WSL isn't answering (A683).",
      (tester) async {
        await openAndInstall(tester, pc);
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds();
        await letItMove(tester);

        pc
          ..silent = true
          ..ubuntuIsIn();
        await letItMove(tester);

        expect(
          [firstSays(tester), footSays(tester)],
          [installing, "WSL isn't answering"],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when WSL freezes as Ubuntu's download ends, and answers again, "
      'then Ruddr goes on in that Ubuntu, downloaded once, and sets its server up there (A683).',
      (tester) async {
        final setup = await openAndInstall(tester, pc);
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds();
        await letItMove(tester);
        pc
          ..silent = true
          ..ubuntuIsIn();
        await letItMove(tester);

        pc.silent = false;
        await tester.pump(const Duration(seconds: 10));
        await letItMove(tester);

        expect(
          [pc.asked, setup.installs.length, footSays(tester)],
          [
            [
              'ask Windows for WSL',
              'try its machine',
              'download Ubuntu',
              'ask whose Ubuntu is',
              'make the user zoe in Ubuntu',
              'end Ubuntu',
              'ask for systemd in Ubuntu',
            ],
            1,
            null,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when you say Yes to Windows, and its installer ends with 1603, "
      "then it says WSL couldn't be installed, and how it ended, with Try again.",
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);

        pc.installerEnds(code: 1603);
        await letItMove(tester);

        expect(firstSays(tester), [
          'Installing WSL',
          "WSL couldn't be installed · Windows couldn't finish installing WSL (code 1603).",
          'Try again',
        ]);
      },
      variant: windows,
    );

    testWidgets(
      "when Windows' installer ends with 1603, and Try again is clicked, "
      'then Windows is asked for it again.',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds(code: 1603);
        await letItMove(tester);

        await press(tester, 'Try again');

        expect(pc.asked, ['ask Windows for WSL', 'ask Windows for WSL']);
      },
      variant: windows,
    );

    testWidgets(
      "when Ruddr is closed while Windows' installer runs, and opened again, "
      'then it says Installing WSL, and Windows is asked nothing more.',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        await closeOn(tester, pc);

        await openOn(tester, pc, later: true);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            ['ask Windows for WSL'],
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Ruddr is closed while Windows' installer runs, opened again, and the installer ends, "
      "then it goes on to Ubuntu's download.",
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        await closeOn(tester, pc);
        await openOn(tester, pc, later: true);

        pc
          ..installerEnds()
          ..aMomentPasses();
        await letItMove(tester);

        expect(pc.asked, [
          'ask Windows for WSL',
          'try its machine',
          'download Ubuntu',
        ]);
      },
      variant: windows,
    );

    testWidgets('when Install WSL is clicked and you say Yes to Windows, '
        "then Ruddr needs WSL's words fade out a frame at a time.", (
      tester,
    ) async {
      await openOn(tester, pc);
      await press(tester, 'Install WSL');

      pc.youSayYes();
      final seen = await eachFrame(
        tester,
        motionLimit,
        () => goingOpacityOf(tester, 'Ruddr needs WSL'),
      );

      expect(seen, fadesEachFrameAway);
    }, variant: windows);

    testWidgets('when Install WSL is clicked, '
        'then the line fills halfway on to Ruddr, a frame at a time.', (
      tester,
    ) async {
      await openOn(tester, pc);

      await tester.tap(firstButton('Install WSL'));
      final seen = await eachFrame(
        tester,
        motionLimit,
        () => lineFilled(tester),
      );

      expect(seen, stepsEachFrameTo(.5 / 3));
    }, variant: windows);
  });

  testWidgets(
    'Given a PC whose server ran in Ubuntu-24.04, and whose WSL was taken out since, '
    'when Ruddr opens, Install WSL is clicked, you say Yes to Windows, and Ubuntu is in, '
    'then the server is set up in Ubuntu, never in the one that went.',
    (tester) async {
      final pc = WslPc(withWsl: false, defaultName: null)
        ..named.distro = 'Ubuntu-24.04';
      final setup = await openOn(tester, pc, later: true);

      await press(tester, 'Install WSL');
      pc.youSayYes();
      await letItMove(tester);
      pc.installerEnds();
      await letItMove(tester);
      pc.ubuntuIsIn();
      await letItMove(tester);

      expect(setup.installs, ['Ubuntu']);
    },
    variant: windows,
  );

  group(
    "Given a PC with no WSL, whose Windows hasn't the part WSL's machine runs on,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(withWsl: false, defaultName: null, hasPart: false),
      );

      testWidgets(
        "when you say Yes to Windows, and its installer ends, "
        'then it says Restart your PC, with Restart, and downloads nothing more.',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);

          pc.installerEnds();
          await letItMove(tester);

          expect(
            [firstSays(tester), pc.asked],
            [
              restartIt,
              ['ask Windows for WSL'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets('when a restart is due, and Restart is clicked, '
          'then the PC restarts, with Ruddr to open again by itself.', (
        tester,
      ) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds();
        await letItMove(tester);

        await press(tester, 'Restart');

        expect(
          [firstSays(tester).last, pc.asked.last, pc.opensAgain],
          ['Restarting…', 'restart', r'"C:\Apps\ruddr\ruddr.exe"'],
        );
      }, variant: windows);

      testWidgets(
        "when a restart is due, Restart is clicked, and Windows won't restart, "
        'then Restart is back.',
        (tester) async {
          pc.restarts = false;
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);

          await press(tester, 'Restart');

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets(
        'when a restart is due, Restart is clicked, and you cancel it where another program holds it, '
        'then Restart is back, once the app has stood for a while.',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);

          await press(tester, 'Restart');
          pc.aMomentPasses();
          await letItMove(tester);
          final first = firstSays(tester).last;
          for (var passed = 1; passed < 8; passed++) {
            pc.aMomentPasses();
            await letItMove(tester);
          }

          expect([first, firstSays(tester)], ['Restarting…', restartIt]);
        },
        variant: windows,
      );

      testWidgets(
        'when a restart is due, and Ruddr is closed and opened again before it, '
        'then it says Restart your PC, with Restart.',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);
          await closeOn(tester, pc);

          await openOn(tester, pc, later: true);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets(
        'when Windows has started again, and Ruddr opens, '
        "then it goes on by itself to Ubuntu's download, and asks Windows for nothing.",
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);
          await press(tester, 'Restart');
          await closeOn(tester, pc);
          pc
            ..startsAgain()
            ..asked.clear();

          await openOn(tester, pc, later: true);

          expect(
            [firstSays(tester), pc.asked],
            [
              installing,
              ['try its machine', 'download Ubuntu'],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  group(
    "Given a Windows 10 PC with no WSL, whose own part of Windows it needs there,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          withWsl: false,
          defaultName: null,
          hasPart: false,
          before11: true,
        ),
      );

      testWidgets(
        "when you say Yes to Windows, and its installer ends, WSL answering nothing until Windows starts again, "
        'then it says Restart your PC, with Restart (A508).',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);

          pc.installerEnds();
          await letItMove(tester);

          expect(
            [firstSays(tester), pc.asked],
            [
              restartIt,
              ['ask Windows for WSL'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when a restart is due, and Ruddr is closed and opened again before it, '
        'then it says Restart your PC, with Restart (A508).',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);
          await closeOn(tester, pc);

          await openOn(tester, pc, later: true);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets(
        'when Windows has started again, and Ruddr opens, '
        "then it goes on by itself to Ubuntu's download, and asks Windows for nothing (A508).",
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);
          await press(tester, 'Restart');
          await closeOn(tester, pc);
          pc
            ..startsAgain()
            ..asked.clear();

          await openOn(tester, pc, later: true);

          expect(
            [firstSays(tester), pc.asked],
            [
              installing,
              ['try its machine', 'download Ubuntu'],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a Windows 10 PC with no WSL, whose Windows has the part WSL's machine runs on, and another administrator's Yes, whose registry keeps the restart's mark, "
    "when Windows' installer ends, "
    'then it says Restart your PC, with Restart (A508).',
    (tester) async {
      final pc = WslPc(withWsl: false, defaultName: null, before11: true)
        ..anotherGives = true;
      await openOn(tester, pc);
      await press(tester, 'Install WSL');
      pc.youSayYes();
      await letItMove(tester);

      pc.installerEnds();
      await letItMove(tester);

      expect(firstSays(tester), restartIt);
    },
    variant: windows,
  );

  group(
    "Given a Windows 10 PC whose WSL someone put in without its own part of Windows,",
    () {
      late WslPc pc;

      setUp(() => pc = WslPc(defaultName: null, before11: true));

      testWidgets('when Ruddr opens, '
          'then it says that it needs WSL, with Install WSL (A508).', (
        tester,
      ) async {
        await openOn(tester, pc);

        expect(firstSays(tester), needsWsl);
      }, variant: windows);

      testWidgets(
        'when Install WSL is clicked, '
        "then Windows is asked for it, whose install turns that part on (A508).",
        (tester) async {
          await openOn(tester, pc);

          await press(tester, 'Install WSL');

          expect(
            [firstSays(tester), pc.asked],
            [
              asksYou,
              ['ask Windows for WSL'],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  group(
    "Given a Windows 10 PC with Windows' old WSL on, and no distro in it,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          withWsl: false,
          defaultName: null,
          before11: true,
          oldWsl: true,
        ),
      );

      testWidgets('when Install WSL is clicked, '
          'then Windows is asked to update its WSL (A508).', (tester) async {
        await openOn(tester, pc);

        await press(tester, 'Install WSL');

        expect(
          [firstSays(tester), pc.asked],
          [
            asksYou,
            ['ask Windows to update its WSL'],
          ],
        );
      }, variant: windows);

      testWidgets("when the update ends, and WSL's own files aren't in yet, "
          'then it says Installing WSL still (A508).', (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);

        pc.installerEnds();
        await letItMove(tester);

        expect(firstSays(tester), installing);
      }, variant: windows);

      testWidgets(
        "when WSL's own files aren't in 3 minutes after the update ended, "
        "then it says WSL couldn't be installed, with Try again (A508).",
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);

          await minutesPass(tester, pc, 3);

          expect(firstSays(tester), [
            'Installing WSL',
            "WSL couldn't be installed · Windows couldn't finish installing WSL (code 0).",
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets("when WSL's own files come in after the update, "
          "then it goes on by itself to Ubuntu's download (A508).", (
        tester,
      ) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds();
        await letItMove(tester);

        pc
          ..itsFilesComeIn()
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            [
              'ask Windows to update its WSL',
              'try its machine',
              'download Ubuntu',
            ],
          ],
        );
      }, variant: windows);
    },
  );

  group(
    "Given a Windows 10 PC whose old WSL was turned on, with the restart it needs still due,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          withWsl: false,
          defaultName: null,
          before11: true,
          oldWsl: true,
          partsWait: true,
        ),
      );

      testWidgets('when Windows says Yes, and the update ends with -1, '
          'then it says Restart your PC, with Restart (A508).', (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);

        pc.installerEnds(code: -1);
        await letItMove(tester);

        expect(firstSays(tester), restartIt);
      }, variant: windows);

      testWidgets(
        'when the update ended with -1, and Ruddr is closed and opened again, '
        'then it says Restart your PC still (A508).',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds(code: -1);
          await letItMove(tester);
          await closeOn(tester, pc);

          await openOn(tester, pc, later: true);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets('when the update ended with -1, and Windows starts again, '
          'then it says that it needs WSL, with Install WSL (A508).', (
        tester,
      ) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);
        pc.installerEnds(code: -1);
        await letItMove(tester);
        await closeOn(tester, pc);
        pc.startsAgain();

        await openOn(tester, pc, later: true);

        expect(firstSays(tester), needsWsl);
      }, variant: windows);

      testWidgets(
        "when the update ended with -1, Windows starts again, and an update of Windows' own waits before Ruddr opens, "
        'then it says that it needs WSL, with Install WSL (A508).',
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds(code: -1);
          await letItMove(tester);
          await closeOn(tester, pc);
          pc
            ..startsAgain()
            ..anotherUpdateWaits();

          await openOn(tester, pc, later: true);

          expect(firstSays(tester), needsWsl);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given a Windows 10 PC with Windows' old WSL on, no distro in it, and an update of Windows' own that waits for a restart,",
    () {
      late WslPc pc;

      setUp(
        () => pc = WslPc(
          withWsl: false,
          defaultName: null,
          before11: true,
          oldWsl: true,
        )..anotherUpdateWaits(),
      );

      testWidgets("when WSL's update ends well, and its own files come in, "
          "then it goes on by itself to Ubuntu's download (A508).", (
        tester,
      ) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.youSayYes();
        await letItMove(tester);

        pc
          ..installerEnds()
          ..itsFilesComeIn();
        await letItMove(tester);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            [
              'ask Windows to update its WSL',
              'try its machine',
              'download Ubuntu',
            ],
          ],
        );
      }, variant: windows);

      testWidgets(
        "when WSL's update ended well, Ruddr is closed and opened again before WSL's own files are in, and they come in, "
        "then it goes on by itself to Ubuntu's download (A508).",
        (tester) async {
          await openOn(tester, pc);
          await press(tester, 'Install WSL');
          pc.youSayYes();
          await letItMove(tester);
          pc.installerEnds();
          await letItMove(tester);
          await closeOn(tester, pc);
          await openOn(tester, pc, later: true);
          pc.asked.clear();

          pc
            ..itsFilesComeIn()
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [firstSays(tester), pc.asked],
            [
              installing,
              ['try its machine', 'download Ubuntu'],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a Windows 10 PC with Windows' old WSL on, and not the part WSL's machine runs on, as where it ran version 1 alone, "
    "when WSL's own files come in after the update, "
    'then Windows is asked for WSL too, whose install turns that part on (A508).',
    (tester) async {
      final pc = WslPc(
        withWsl: false,
        defaultName: null,
        hasPart: false,
        before11: true,
        oldWsl: true,
      );
      await openOn(tester, pc);
      await press(tester, 'Install WSL');
      pc.youSayYes();
      await letItMove(tester);
      pc.installerEnds();
      await letItMove(tester);

      pc
        ..itsFilesComeIn()
        ..aMomentPasses();
      await letItMove(tester);

      expect(
        [firstSays(tester), pc.asked],
        [
          asksYou,
          ['ask Windows to update its WSL', 'ask Windows for WSL'],
        ],
      );
    },
    variant: windows,
  );

  group(
    "Given a PC with WSL and no distro in it, whose Windows has Hyper-V, and not the part WSL needs beside it,",
    () {
      late WslPc pc;

      setUp(() => pc = WslPc(defaultName: null));

      testWidgets(
        'when Install WSL is clicked, and WSL turns that part on and puts no Ubuntu in, '
        'then it says Restart your PC, with Restart (A508).',
        (tester) async {
          await openAndInstall(tester, pc);

          pc.ubuntuWaitsForRestart();
          await letItMove(tester);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets(
        'when Install WSL is clicked, and WSL turns that part on and ends with an error, '
        'then it says Restart your PC, with Restart (A508).',
        (tester) async {
          await openAndInstall(tester, pc);

          pc.ubuntuWaitsForRestart(code: -1);
          await letItMove(tester);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets(
        'when WSL has turned that part on, and Ruddr is closed and opened again, '
        'then it says Restart your PC still (A508).',
        (tester) async {
          await openAndInstall(tester, pc);
          pc.ubuntuWaitsForRestart();
          await letItMove(tester);
          await closeOn(tester, pc);

          await openOn(tester, pc, later: true);

          expect(firstSays(tester), restartIt);
        },
        variant: windows,
      );

      testWidgets('when WSL has turned that part on, and Windows starts again, '
          "then it goes on by itself to Ubuntu's download (A508).", (
        tester,
      ) async {
        await openAndInstall(tester, pc);
        pc.ubuntuWaitsForRestart();
        await letItMove(tester);
        await closeOn(tester, pc);
        pc
          ..startsAgain()
          ..asked.clear();

        await openOn(tester, pc, later: true);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            ['try its machine', 'download Ubuntu'],
          ],
        );
      }, variant: windows);
    },
  );

  testWidgets(
    "Given a PC with WSL and no distro in it, where WSL can't start a distro, "
    "when Ubuntu is in, and WSL says why, its error's name and where to report it, "
    'then it says why, in the first of those words (A508).',
    (tester) async {
      final pc = WslPc(defaultName: null)
        ..cannotRun =
            'The file system is in use by another program.\r\n'
            'Error code: Wsl/Service/CreateInstance/ERROR_SHARING_VIOLATION\r\n'
            'If this error was unexpected, please consider searching for '
            'existing issues.\r\n';
      await openAndInstall(tester, pc);

      pc.ubuntuIsIn();
      await letItMove(tester);

      expect(firstSays(tester), [
        'Installing WSL',
        "WSL couldn't be installed · The file system is in use by another "
            'program.',
        'Try again',
      ]);
    },
    variant: windows,
  );

  testWidgets(
    "Given a PC with WSL and no distro in it, whose new Ubuntu goes in as WSL's version 1, "
    'when Install WSL is clicked and Ubuntu is in, '
    'then it says at once that Ruddr needs WSL 2, with Copy the command, and no wait for its systemd (A508, L700).',
    (tester) async {
      final pc = WslPc(defaultName: null)..ofVersion1.add('Ubuntu');
      await openAndInstall(tester, pc);

      pc.ubuntuIsIn();
      await letItMove(tester);

      expect(
        [firstSays(tester), pc.asked],
        [
          [
            'Ruddr needs WSL 2',
            'Ubuntu runs on WSL 1. This command converts it, in a few '
                'minutes, and Ruddr continues automatically: wsl --set-version '
                'Ubuntu 2',
            'Copy the command',
          ],
          ['try its machine', 'download Ubuntu', 'ask whose Ubuntu is'],
        ],
      );
    },
    variant: windows,
  );

  testWidgets(
    "Given a PC whose new Ubuntu went in as WSL's version 1, its stop asking for the command, "
    'when the command has converted Ubuntu, '
    "then Ruddr continues by itself, and makes Ubuntu's user (L700).",
    (tester) async {
      final pc = WslPc(defaultName: null)..ofVersion1.add('Ubuntu');
      await openAndInstall(tester, pc);
      pc.ubuntuIsIn();
      await letItMove(tester);

      pc
        ..ofVersion1.remove('Ubuntu')
        ..aMomentPasses();
      await letItMove(tester);

      expect(
        (
          made: pc.asked.where((ask) => ask.startsWith('make the user')).length,
          stops: firstSays(tester).contains('Copy the command'),
        ),
        (made: 1, stops: false),
      );
    },
    variant: windows,
  );

  group('Given a PC with WSL and no distro in it, where you clicked Install WSL,', () {
    late WslPc pc;

    setUp(() => pc = WslPc(defaultName: null));

    testWidgets(
      'when it goes on, '
      "then Ubuntu's download starts under Installing WSL, and Windows is asked for nothing.",
      (tester) async {
        await openAndInstall(tester, pc);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            ['try its machine', 'download Ubuntu'],
          ],
        );
      },
      variant: windows,
    );

    testWidgets('when Ubuntu is in, '
        "then WSL has opened no window of its own over Ruddr's (A466).", (
      tester,
    ) async {
      await openAndInstall(tester, pc);

      pc.ubuntuIsIn();
      await letItMove(tester);

      expect(pc.windows, isEmpty);
    }, variant: windows);

    testWidgets(
      "when Ruddr is closed while Ubuntu downloads, and opened again, "
      'then it says Installing WSL, and downloads nothing twice.',
      (tester) async {
        await openAndInstall(tester, pc);
        await closeOn(tester, pc);

        await openOn(tester, pc, later: true);

        expect(
          [firstSays(tester), pc.asked],
          [
            installing,
            ['try its machine', 'download Ubuntu'],
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Ruddr is closed while Ubuntu downloads, opened again, and Ubuntu is in, "
      'then it makes its user, and sets its server up there.',
      (tester) async {
        await openAndInstall(tester, pc);
        await closeOn(tester, pc);
        final setup = await openOn(tester, pc, later: true);

        pc
          ..ubuntuIsIn()
          ..aMomentPasses();
        await letItMove(tester);

        expect(
          [pc.asked.skip(2), setup.installs.length],
          [
            [
              'ask whose Ubuntu is',
              'make the user zoe in Ubuntu',
              'end Ubuntu',
              'ask for systemd in Ubuntu',
            ],
            1,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Ruddr is closed as its server goes in, Ubuntu stops as idle, and Ruddr is opened again, "
      'then it starts Ubuntu and sets its server up by itself, under Setting up Ruddr.',
      (tester) async {
        await openAndInstall(tester, pc);
        pc.ubuntuIsIn();
        await letItMove(tester);
        await closeOn(tester, pc);
        pc
          ..runningNow.clear()
          ..asked.clear();

        final setup = await openOn(tester, pc, later: true);

        expect(
          [pc.asked, setup.installs.length, firstSays(tester)],
          [
            ['start the default'],
            1,
            ruddrOnWindows,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Ubuntu is in, the server answers, Ruddr is closed, Ubuntu shut down, and Ruddr opened again, "
      "then the foot offers Start the WSL, as on any later start.",
      (tester) async {
        final backend = notAnsweringYet();
        await openAndInstall(tester, pc, backend: backend);
        pc.ubuntuIsIn();
        await letItMove(tester);
        await answerWith(tester, backend, readingWith(wslDistro: 'Ubuntu'));
        await letItMove(tester);
        await closeOn(tester, pc);
        pc.runningNow.clear();

        await openOn(tester, pc, later: true);

        expect(
          [firstMinutes.evaluate().length, footSays(tester)],
          [0, "WSL isn't running · Start the WSL"],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Ubuntu's download fails, WSL saying that the server name couldn't be resolved, "
      "then it says WSL couldn't be installed, in those words, with Try again.",
      (tester) async {
        await openAndInstall(tester, pc);

        pc.ubuntuFails(
          'Downloading: Ubuntu\r\n'
          "The server name or address couldn't be resolved.\r\n"
          'Error code: Wsl/InstallDistro/WININET_E_NAME_NOT_RESOLVED\r\n',
        );
        await letItMove(tester);

        expect(firstSays(tester), [
          'Installing WSL',
          "WSL couldn't be installed · The server name or address couldn't be "
              'resolved.',
          'Try again',
        ]);
      },
      variant: windows,
    );

    testWidgets("when Ubuntu's download fails, and Try again is clicked, "
        'then it is downloaded again.', (tester) async {
      await openAndInstall(tester, pc);
      pc.ubuntuFails("The server name or address couldn't be resolved.\r\n");
      await letItMove(tester);
      pc.asked.clear();

      await press(tester, 'Try again');

      expect(pc.asked, ['try its machine', 'download Ubuntu']);
    }, variant: windows);

    testWidgets(
      "when Ubuntu's download fails, Ruddr is closed, you put an Ubuntu in yourself, and Ruddr is opened again while it runs, "
      'then the server is set up there, and nothing is done to it.',
      (tester) async {
        await openAndInstall(tester, pc);
        pc.ubuntuFails("The server name or address couldn't be resolved.\r\n");
        await letItMove(tester);
        await closeOn(tester, pc);
        pc
          ..someonePutsIn('Ubuntu')
          ..runningNow.add('Ubuntu')
          ..asked.clear();

        final setup = await openOn(tester, pc, later: true);

        expect([pc.asked, setup.installs.length], [isEmpty, 1]);
      },
      variant: windows,
    );

    testWidgets(
      'when Ruddr is closed while Ubuntu downloads, the download fails, you put an Ubuntu in yourself, and Ruddr is opened again, '
      'then the server is set up there, and that Ubuntu is asked whose it is and nothing more.',
      (tester) async {
        await openAndInstall(tester, pc);
        await closeOn(tester, pc);
        pc
          ..ubuntuFails("The server name or address couldn't be resolved.\r\n")
          ..someonePutsIn('Ubuntu')
          ..asked.clear();

        final setup = await openOn(tester, pc, later: true);

        expect(
          [pc.asked, setup.installs.length],
          [
            ['ask whose Ubuntu is'],
            1,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      'when Windows blocks the download, saying Access is denied., '
      "then it says WSL couldn't be installed, in those words, with Try again.",
      (tester) async {
        pc.blocks = 'Access is denied.';

        await openAndInstall(tester, pc);

        expect(firstSays(tester), [
          'Installing WSL',
          "WSL couldn't be installed · Access is denied.",
          'Try again',
        ]);
      },
      variant: windows,
    );

    testWidgets(
      "when the new Ubuntu's first start comes up with no systemd for its user, "
      'then it is ended and started again, and the server set up once it has one.',
      (tester) async {
        pc.startsWithNoSystemd = 1;
        final setup = await openAndInstall(tester, pc);

        pc.ubuntuIsIn();
        await letItMove(tester);

        expect(
          [pc.asked.skip(4), setup.installs.length],
          [
            [
              'end Ubuntu',
              'ask for systemd in Ubuntu',
              'end Ubuntu',
              'ask for systemd in Ubuntu',
            ],
            1,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when no start of the new Ubuntu has a systemd for its user, "
      "then it says Ubuntu's systemd didn't start, with Try again, and sets up no server.",
      (tester) async {
        pc.startsWithNoSystemd = 99;
        final setup = await openAndInstall(tester, pc);

        pc.ubuntuIsIn();
        await letItMove(tester);

        expect(
          [firstSays(tester), setup.installs],
          [
            [
              'Installing WSL',
              "WSL couldn't be installed · Ubuntu's systemd didn't start",
              'Try again',
            ],
            isEmpty,
          ],
        );
      },
      variant: windows,
    );
  });

  group(
    'Given a PC with WSL and no distro in it, its virtualization off, where you clicked Install WSL,',
    () {
      late WslPc pc;

      setUp(() => pc = WslPc(defaultName: null, virtualization: false));

      testWidgets(
        "when WSL's machine can't start, "
        "then it says this PC can't run WSL yet, with Try again, and Ubuntu's download never started.",
        (tester) async {
          await openAndInstall(tester, pc);

          expect(
            [firstSays(tester), pc.asked],
            [
              cannotRun,
              ['try its machine'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets("when Microsoft's page is clicked, "
          'then it opens in your browser.', (tester) async {
        final links = OpenedLinks();
        await openAndInstall(tester, pc, overrides: [links.override]);

        await tester.tapOnText(find.textRange.ofSubstring("Microsoft's page"));
        await letItMove(tester);

        expect(links.opened, [
          (
            Uri.parse('https://aka.ms/enablevirtualization'),
            LaunchMode.externalApplication,
          ),
        ]);
      }, variant: windows);

      testWidgets('when virtualization is on, and Try again is clicked, '
          "then it goes on to Ubuntu's download.", (tester) async {
        await openAndInstall(tester, pc);
        pc.virtualization = true;

        await press(tester, 'Try again');

        expect(pc.asked, [
          'try its machine',
          'try its machine',
          'download Ubuntu',
        ]);
      }, variant: windows);
    },
  );

  testWidgets(
    'Given a PC with WSL and no distro in it, '
    'when Ruddr opens, '
    'then it says it needs WSL, with Install WSL, and puts nothing in (A486).',
    (tester) async {
      final pc = WslPc(defaultName: null);

      await openOn(tester, pc);

      expect([firstSays(tester), pc.asked], [needsWsl, isEmpty]);
    },
    variant: windows,
  );

  group(
    'Given Ruddr at Install WSL, and wsl --install run in a terminal beside it,',
    () {
      late WslPc pc;

      setUp(() => pc = WslPc(withWsl: false, defaultName: null));

      testWidgets('when WSL is in, and its Ubuntu still downloads, '
          'then Install WSL stays, and Ruddr puts nothing in (A486).', (
        tester,
      ) async {
        await openOn(tester, pc);

        pc
          ..someonesWslIsIn()
          ..aMomentPasses();
        await letItMove(tester);

        expect([firstSays(tester), pc.asked], [needsWsl, isEmpty]);
      }, variant: windows);

      testWidgets('when its Ubuntu asks there for a name, '
          'then Install WSL stays, and no server is set up in it (A486).', (
        tester,
      ) async {
        final setup = await openOn(tester, pc);

        pc
          ..someonesGoesIn('Ubuntu')
          ..aMomentPasses();
        await letItMove(tester);
        pc
          ..someonesAsks('Ubuntu')
          ..aMomentPasses();
        await letItMove(tester);

        expect([firstSays(tester), setup.installs], [needsWsl, isEmpty]);
      }, variant: windows);

      testWidgets(
        'when its Ubuntu asks there for a name, in an older WSL that runs commands in it meanwhile, '
        'then Install WSL stays, and no server is set up in it (A486).',
        (tester) async {
          final setup = await openOn(tester, pc..holdsBack = false);

          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          expect([firstSays(tester), setup.installs], [needsWsl, isEmpty]);
        },
        variant: windows,
      );

      testWidgets(
        'when its Ubuntu asks there for a name for longer than Ruddr waits on it, '
        'then Install WSL stays, and no server is set up in it (A506).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          pc.theyTakeTheirTime();
          await letItMove(tester);

          expect([firstSays(tester), setup.installs], [needsWsl, isEmpty]);
        },
        variant: windows,
      );

      testWidgets(
        'when its Ubuntu asks there for a name for longer than Ruddr waits on it, and they then give one, '
        'then Ruddr goes on by itself, and sets its server up there (A506).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);
          pc.theyTakeTheirTime();
          await letItMove(tester);

          pc
            ..theyAnswer('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [firstSays(tester), setup.installs.length],
            [ruddrOnWindows, 1],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when its Ubuntu asks there for a name, and they give one, '
        'then Ruddr goes on by itself, and sets its server up there (A486).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          pc
            ..theyAnswer('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [firstSays(tester), setup.installs.length, pc.asked],
            [
              ruddrOnWindows,
              1,
              ['ask whether Ubuntu has a person'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Install WSL is clicked while its Ubuntu asks there for a name, '
        'then it says Installing WSL, opens no window, and puts nothing in (A486).',
        (tester) async {
          await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);
          pc.asked.clear();

          await press(tester, 'Install WSL');

          expect(
            [firstSays(tester), pc.asked],
            [
              installing,
              ['ask whether Ubuntu has a person'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Install WSL is clicked while its Ubuntu asks there for a name, and they give one, '
        'then the server is set up there, once (A506).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);
          await press(tester, 'Install WSL');

          pc.theyAnswer('Ubuntu');
          await letItMove(tester);

          expect(
            [firstSays(tester), setup.installs.length],
            [ruddrOnWindows, 1],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Install WSL is clicked while its Ubuntu asks there for a name, and they close it with none, '
        'then Ubuntu opens in one window, for its questions (A506).',
        (tester) async {
          await openOn(tester, pc);
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);
          await press(tester, 'Install WSL');
          pc.asked.clear();

          pc.theyClose('Ubuntu');
          await letItMove(tester);

          expect(pc.asked, ['open Ubuntu in a window']);
        },
        variant: windows,
      );

      testWidgets(
        'when Install WSL is clicked while its Ubuntu goes in, and they give it a name, '
        'then the server is set up there, and Ruddr puts nothing in (A486).',
        (tester) async {
          final setup = await openOn(tester, pc);
          pc
            ..someonesGoesIn('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);
          await press(tester, 'Install WSL');
          pc
            ..someonesAsks('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          pc
            ..theyAnswer('Ubuntu')
            ..aMomentPasses();
          await letItMove(tester);

          expect(
            [setup.installs.length, pc.asked],
            [
              1,
              ['ask whether Ubuntu has a person'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        "when Install WSL is clicked, and its Ubuntu goes in just before Ruddr's would, "
        'then Ruddr puts nothing in, and waits for theirs (A486).',
        (tester) async {
          await openOn(tester, pc);
          pc
            ..someonesWslIsIn()
            ..aMomentPasses();
          await letItMove(tester);
          pc.whileTried = () => pc.someonesGoesIn('Ubuntu');

          await press(tester, 'Install WSL');

          expect(
            [firstSays(tester), pc.asked],
            [
              installing,
              ['try its machine'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        "when Install WSL is clicked, and its Ubuntu goes in while Ruddr's downloads, which then fails, "
        'then Ruddr waits for theirs, and says nothing failed (A486).',
        (tester) async {
          await openOn(tester, pc);
          pc
            ..someonesWslIsIn()
            ..aMomentPasses();
          await letItMove(tester);
          await press(tester, 'Install WSL');

          pc
            ..someonesGoesIn('Ubuntu')
            ..ubuntuFails(
              'A distribution with the supplied name already exists.\r\n',
            );
          await letItMove(tester);

          expect(firstSays(tester), installing);
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a PC whose server ran in Debian, and an Ubuntu beside it, WSL's default, never opened, "
    'when Ruddr opens again with WSL off, '
    'then the foot offers Start the WSL, and nothing is asked of either (A486).',
    (tester) async {
      final pc = WslPc(defaultName: null)
        ..someoneLeaves('Ubuntu')
        ..someonePutsIn('Debian')
        ..named.distro = 'Debian';

      await openOn(tester, pc, later: true);

      expect(
        [footSays(tester), pc.asked],
        ["WSL isn't running · Start the WSL", isEmpty],
      );
    },
    variant: windows,
  );

  group('Given a PC whose Ubuntu was put in with --no-launch, and never opened,', () {
    late WslPc pc;

    setUp(() => pc = WslPc(defaultName: null)..someoneLeaves('Ubuntu'));

    testWidgets(
      'when Ruddr opens, '
      'then it says it needs WSL, with Install WSL, and opens no window (A486).',
      (tester) async {
        await openOn(tester, pc);

        expect(
          [firstSays(tester), pc.asked],
          [
            needsWsl,
            ['ask whether Ubuntu has a person'],
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked, '
      'then Ubuntu opens in a window, for its questions, under Installing WSL (A486).',
      (tester) async {
        await openOn(tester, pc);

        await press(tester, 'Install WSL');

        expect(
          [firstSays(tester), pc.asked.last],
          [installing, 'open Ubuntu in a window'],
        );
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked, and a name is given in the window, '
      'then the server is set up there, and nothing of Ubuntu is written (A486).',
      (tester) async {
        final setup = await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc.asked.clear();

        pc
          ..theyAnswer('Ubuntu')
          ..aMomentPasses();
        await letItMove(tester);

        expect([setup.installs.length, pc.asked], [1, isEmpty]);
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked, and the window is closed with no name given, '
      'then Install WSL is back (A486).',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');

        pc
          ..theyClose('Ubuntu')
          ..aMomentPasses();
        await letItMove(tester);

        expect(firstSays(tester), needsWsl);
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked again, the window closed with no name given, '
      'then Ubuntu opens in a window again (A486).',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        pc
          ..theyClose('Ubuntu')
          ..aMomentPasses();
        await letItMove(tester);
        pc.asked.clear();

        await press(tester, 'Install WSL');

        expect(pc.asked.last, 'open Ubuntu in a window');
      },
      variant: windows,
    );

    testWidgets(
      'when Install WSL is clicked, and Ruddr is closed and opened again once Ubuntu stopped, '
      'then no window opens by itself (A486).',
      (tester) async {
        await openOn(tester, pc);
        await press(tester, 'Install WSL');
        await closeOn(tester, pc);
        pc
          ..theyClose('Ubuntu')
          ..asked.clear();

        await openOn(tester, pc, later: true);

        expect(pc.asked, ['ask whether Ubuntu has a person']);
      },
      variant: windows,
    );
  });

  testWidgets(
    'Given a PC with WSL and Debian in it, stopped, '
    'when Ruddr opens there for the first time, '
    'then Debian is started and the server set up there, and nothing else is done to it.',
    (tester) async {
      final pc = WslPc(defaultName: 'Debian');

      final setup = await openOn(tester, pc);

      expect(
        [pc.asked, setup.installs.length],
        [
          ['start the default'],
          1,
        ],
      );
    },
    variant: windows,
  );

  testWidgets(
    "Given a PC with WSL and Docker Desktop's own distro alone, WSL's default, "
    'when Install WSL is clicked, and Ubuntu is in, '
    'then the server is set up in Ubuntu, never in Docker\'s.',
    (tester) async {
      final pc = WslPc(defaultName: 'docker-desktop');
      final setup = await openAndInstall(tester, pc);

      pc.ubuntuIsIn();
      await letItMove(tester);

      expect(
        [pc.asked, setup.installs],
        [
          contains('download Ubuntu'),
          ['Ubuntu'],
        ],
      );
    },
    variant: windows,
  );

  testWidgets(
    "Given a PC with WSL, Podman's machine its default, and Ubuntu-24.04 of yours beside it, "
    'when Ruddr opens there for the first time, '
    'then Ubuntu-24.04 is started, and the server set up there.',
    (tester) async {
      final pc = WslPc(
        defaultName: 'podman-machine-default',
        others: ['Ubuntu-24.04'],
      );

      final setup = await openOn(tester, pc);

      expect(
        [pc.asked, setup.installs],
        [
          ['start Ubuntu-24.04'],
          ['Ubuntu-24.04'],
        ],
      );
    },
    variant: windows,
  );
}
