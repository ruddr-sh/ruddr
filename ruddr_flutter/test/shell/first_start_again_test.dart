import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart' show SetupFailed;

import '../support/first_minutes.dart';
import '../support/server_setup.dart';
import '../support/wsl.dart' show footSays;
import '../support/wsl_pc.dart';
import 'first_list_test.dart' show linux, railShows, withNone;
import 'first_minutes_test.dart' show everyAgentMissing, pickOnWindows, windows;
import 'server_setup_flow_test.dart' show linuxCarrying;
import 'wsl_set_up_test.dart' show installing, needsWsl;

// A first start that couldn't be finished goes on from where it stopped
// (A523; startup.md, *The first minutes*): until a server of Ruddr's has
// answered on this computer, every start opens on the first minutes, the list
// says that there are no chats yet, and the foot leaves what failed to them.
// Once one has, none does.

/// What the window says of a start, each part's words in their order: the
/// first minutes', empty while none show, the list's, and the foot's, null
/// while it says nothing.
({String first, String list, String? foot}) startSays(WidgetTester tester) => (
  first: firstMinutes.evaluate().isEmpty ? '' : firstSays(tester).join('\n'),
  list: railShows(tester).join('\n'),
  foot: footSays(tester),
);

/// What the list says as with no chats.
final noChatsYet = withNone.join('\n');

/// Closes the app.
Future<void> closeRuddr(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox());

/// The words of Ruddr's stop once install.sh failed for want of a network.
const notSetUp =
    'Setting up Ruddr\n'
    "Ruddr's server couldn't be installed · curl: (6) Could not resolve host.\n"
    'Try again';

void main() {
  group('Given a computer new to Ruddr, with no WSL,', () {
    late NewComputer computer;
    late WslPc pc;

    setUp(() {
      computer = NewComputer();
      pc = WslPc(withWsl: false, defaultName: null);
    });

    testWidgets(
      'when you say No to Windows, and Ruddr is closed and opened again, '
      'then it needs WSL still, with Install WSL (A523).',
      (tester) async {
        await openOn(tester, pc, computer: computer);
        await press(tester, 'Install WSL');
        pc.refuses(yourNo);
        await letItMove(tester);
        await closeOn(tester, pc);

        await openOn(tester, pc, computer: computer);

        expect(startSays(tester), (
          first: needsWsl.join('\n'),
          list: noChatsYet,
          foot: null,
        ));
      },
      variant: windows,
    );
  });

  group('Given a computer new to Ruddr, with WSL and no distro in it,', () {
    late NewComputer computer;
    late WslPc pc;

    setUp(() {
      computer = NewComputer();
      pc = WslPc(defaultName: null);
    });

    /// Has Ubuntu's download fail after Install WSL is clicked, closes Ruddr
    /// and opens it again, all that was asked of the PC before forgotten.
    Future<void> failsAndOpensAgain(WidgetTester tester) async {
      await openOn(tester, pc, computer: computer);
      await press(tester, 'Install WSL');
      pc.ubuntuFails("The server name or address couldn't be resolved.\r\n");
      await letItMove(tester);
      await closeOn(tester, pc);
      pc.asked.clear();
      await openOn(tester, pc, computer: computer);
    }

    testWidgets(
      "when Ubuntu's download fails, and Ruddr is closed and opened again, "
      'then it downloads again by itself, and Windows is asked for nothing (A523).',
      (tester) async {
        await failsAndOpensAgain(tester);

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
      "when Ubuntu's download fails, Ruddr is closed and opened again, and it fails again, "
      'then it says why in the first minutes alone, with Try again (A523).',
      (tester) async {
        await failsAndOpensAgain(tester);

        pc.ubuntuFails("The server name or address couldn't be resolved.\r\n");
        await letItMove(tester);

        expect(startSays(tester), (
          first:
              'Installing WSL\n'
              "WSL couldn't be installed · The server name or address couldn't "
              'be resolved.\n'
              'Try again',
          list: noChatsYet,
          foot: null,
        ));
      },
      variant: windows,
    );
  });

  group(
    "Given a computer new to Ruddr, with an Ubuntu that runs in WSL, where the server can't be installed with no network,",
    () {
      late NewComputer computer;
      late WslPc pc;
      late FakeServerSetup setup;

      setUp(() {
        computer = NewComputer();
        pc = WslPc(defaultName: 'Ubuntu', running: {'Ubuntu'});
        setup = FakeServerSetup()
          ..failure = const SetupFailed('curl: (6) Could not resolve host');
      });

      testWidgets(
        'when Ruddr is closed and opened again, '
        'then it says why in the first minutes alone, with Try again (A523).',
        (tester) async {
          await openOn(tester, pc, computer: computer, setup: setup);
          await closeOn(tester, pc);

          await openOn(tester, pc, computer: computer, setup: setup);

          expect(startSays(tester), (
            first: notSetUp,
            list: noChatsYet,
            foot: null,
          ));
        },
        variant: windows,
      );

      testWidgets('when Ruddr is closed, WSL stops, and Ruddr is opened again, '
          'then it starts WSL by itself, and offers no Start the WSL (A523).', (
        tester,
      ) async {
        await openOn(tester, pc, computer: computer, setup: setup);
        await closeOn(tester, pc);
        pc
          ..runningNow.clear()
          ..asked.clear();

        await openOn(tester, pc, computer: computer, setup: setup);

        expect(
          [pc.asked, startSays(tester).first],
          [
            ['start the default'],
            notSetUp,
          ],
        );
      }, variant: windows);

      testWidgets(
        'when Ruddr is closed and opened again with the network back, and the server answers with no agent there, '
        'then it goes on to which agent you use (A523).',
        (tester) async {
          await openOn(tester, pc, computer: computer, setup: setup);
          await closeOn(tester, pc);
          final backend = notAnsweringYet();
          setup.failure = null;
          await openOn(
            tester,
            pc,
            computer: computer,
            setup: setup,
            backend: backend,
          );

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), pickOnWindows);
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a Linux PC new to Ruddr, where the server can't be installed with no network, "
    'when Ruddr is closed and opened again, '
    'then it says why in the first minutes alone, with Try again (A523).',
    (tester) async {
      final computer = NewComputer();
      final setup = FakeServerSetup()
        ..failure = const SetupFailed('curl: (6) Could not resolve host');
      Future<void> opens() async {
        await startFirst(
          tester,
          notAnsweringYet(),
          computer: computer,
          overrides: linuxCarrying('b7', setup: setup, found: false),
        );
        await letItMove(tester);
      }

      await opens();
      await closeRuddr(tester);

      await opens();

      expect(startSays(tester), (
        first: notSetUp,
        list: noChatsYet,
        foot: null,
      ));
    },
    variant: linux,
  );

  testWidgets(
    "Given a computer new to Ruddr, whose server answered, and couldn't install hc, "
    'when Ruddr is closed and opened again, '
    "then it says why hc couldn't be installed, with Try again (A523).",
    (tester) async {
      final computer = NewComputer();
      final noHc = readingWith(
        missing: [hcGap],
        adding: const MachineAdding(
          MachineGap.hc,
          failed: 'curl: (6) Could not resolve host',
        ),
      );
      Future<void> opens() async {
        final backend = notAnsweringYet();
        await startFirst(tester, backend, computer: computer);
        await answerWith(tester, backend, noHc);
        await letItMove(tester);
      }

      await opens();
      await closeRuddr(tester);

      await opens();

      expect(firstSays(tester), [
        'Setting up Ruddr',
        "hc couldn't be installed · curl: (6) Could not resolve host.",
        'Try again',
      ]);
    },
    variant: windows,
  );

  group('Given a computer whose server answered once, with no agent there,', () {
    late NewComputer computer;
    late WslPc pc;

    setUp(() {
      computer = NewComputer();
      pc = WslPc(defaultName: 'Ubuntu', running: {'Ubuntu'});
    });

    /// Opens Ruddr there, has its server answer, and closes it.
    Future<void> answeredOnce(WidgetTester tester) async {
      final backend = notAnsweringYet();
      await openOn(tester, pc, computer: computer, backend: backend);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);
      await closeOn(tester, pc);
    }

    testWidgets(
      'when Ruddr is opened again, its server down, '
      'then no first minutes show, and the list never says that there are no chats (A523).',
      (tester) async {
        await answeredOnce(tester);

        await openOn(
          tester,
          pc,
          computer: computer,
          setup: FakeServerSetup(hasUnit: true),
        );

        expect(
          (
            first: startSays(tester).first,
            saysNone: railShows(tester).contains(withNone.last),
          ),
          (first: '', saysNone: false),
        );
      },
      variant: windows,
    );

    testWidgets(
      'when Ruddr is opened again, WSL off, '
      'then the foot offers Start the WSL, and no first minutes show (A523).',
      (tester) async {
        await answeredOnce(tester);
        pc.runningNow.clear();

        await openOn(tester, pc, computer: computer);

        expect(
          (first: startSays(tester).first, foot: footSays(tester)),
          (first: '', foot: "WSL isn't running · Start the WSL"),
        );
      },
      variant: windows,
    );
  });
}
