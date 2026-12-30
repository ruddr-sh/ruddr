import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/phone_moves.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/local_servers.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/network_runner.dart';
import '../support/pair_with_pc.dart';
import '../support/pc_tls.dart';
import '../support/unreached_head.dart';

// What Home's foot says of a phone with no network (L673), through what
// decides it: its runner's channel, the phone's ways in to its PC, which
// look for it on real sockets, and the app's one reach. The foot says what a
// chat's head says then, and Scan again is for a phone that has a network
// and found nobody there.

/// A phone paired with Studio-PC, none of whose ways in answers, its ways
/// in listening to its runner as the app's do. What they do is real time's,
/// so a test's steps run outside its fake one.
final class PairedPhone {
  PairedPhone._(this._ways, this._port, this.runner, this.backend);

  /// One that has a network as it starts, unless it [hasNetwork] none.
  static Future<PairedPhone> make({required bool hasNetwork}) async {
    final [port] = await freePorts(1);
    final studio = PairedPc(
      addresses: const ['127.0.0.2', '127.0.0.1'],
      port: port,
      key: testPcKey,
      name: 'Studio-PC',
    );
    final runner = Runner.stand(
      TestWidgetsFlutterBinding.instance.defaultBinaryMessenger,
      hasNetwork: hasNetwork,
    );
    final ways = await PhoneWays.ready(
      keep: MemoryTokens('phone-token', studio),
      built: null,
    );
    addTearDown(ways.end);
    final backend = FakeBackend(
      chats: ChatState.atRest,
      machine: MachineDrawn.pc,
    )..pairedPc.value = studio;
    // As the server's backend says it, whose word this is.
    void answers() => backend.pcAnswers.value = ways.answers.value;
    ways.answers.addListener(answers);
    answers();
    return PairedPhone._(ways, port, runner, backend);
  }

  final PhoneWays _ways;
  final int _port;
  final Runner runner;
  final FakeBackend backend;

  /// The app starts: it listens to its runner, looks for its PC, and opens
  /// on Home.
  Future<void> starts(WidgetTester tester) async {
    await tester.runAsync(() async {
      _ways.hear(phoneMoves(), backend.reach);
      await _ways.begin();
      await pumpEventQueue();
    });
    await showPairingPhone(tester, backend, scanner: StillScanner());
  }

  /// The runner tells what [tells] has it tell, and the app shows it.
  Future<void> hears(WidgetTester tester, VoidCallback tells) async {
    await tester.runAsync(() async {
      tells();
      await pumpEventQueue();
    });
    await settle(tester);
  }

  /// Studio-PC is back at its address, so busy that it takes each connection
  /// and answers nothing on it, and the phone's next look waits for its answer.
  Future<void> looksAtBusyPc(WidgetTester tester) async {
    await tester.runAsync(() async {
      await fakeRuddr(_port, secure: testPcSecurity(), takes: () => _never);
      final said = Completer<void>();
      void answers() => said.isCompleted ? null : said.complete();
      _ways.answers.addListener(answers);
      unawaited(_ways.server.lookAgain());
      await said.future
          .timeout(const Duration(seconds: 8))
          .then((_) {}, onError: (Object _) {});
      _ways.answers.removeListener(answers);
    });
    await settle(tester);
  }

  /// A look for its PC ends, and the app shows what it found.
  Future<void> looks(WidgetTester tester) async {
    await tester.runAsync(_ways.server.lookAgain);
    await settle(tester);
  }
}

/// The answer of a PC that never gives one, held here: a connection nothing
/// holds is closed as the memory it stood in is swept.
final Future<bool> _never = Completer<bool>().future;

/// What Home's foot says of the server: that it can't be reached, and that
/// its PC isn't where it was, with Scan again.
({bool unreached, bool scanAgain}) footSays() => (
  unreached: onFoot(find.text("Can't reach your server")).evaluate().isNotEmpty,
  scanAgain: onFoot(find.text('Scan again')).evaluate().isNotEmpty,
);

void main() {
  const bothPhones = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  group(
    'Given a phone paired with Studio-PC that has no network, as on a plane,',
    () {
      late PairedPhone phone;

      setUp(() async => phone = await PairedPhone.make(hasNetwork: false));

      testWidgets(
        'when the app starts and its streams fail, '
        "then Home's foot says it can't reach your server, with no Scan again.",
        (tester) async {
          phone.backend.loseServer(after: const Duration(seconds: 5));
          await phone.starts(tester);

          expect(footSays(), (unreached: true, scanAgain: false));
        },
        variant: bothPhones,
      );

      testWidgets(
        'when the app starts, its streams fail, and it joins a Wi-Fi with nobody at Studio-PC\'s address, '
        "then Home's foot offers Scan again.",
        (tester) async {
          phone.backend.loseServer(after: const Duration(seconds: 5));
          await phone.starts(tester);
          await phone.hears(tester, phone.runner.networkChanges);
          await phone.looks(tester);

          expect(footSays(), (unreached: false, scanAgain: true));
        },
        variant: bothPhones,
      );
    },
  );

  group(
    'Given a phone paired with Studio-PC, nobody at its address as the app starts,',
    () {
      late PairedPhone phone;

      setUp(() async => phone = await PairedPhone.make(hasNetwork: true));

      testWidgets(
        'when Studio-PC is back there, so busy that it takes the connection of the next look and answers nothing yet, '
        "then Home's foot says it can't reach your server, where it offered Scan again (A726).",
        (tester) async {
          phone.backend.loseServer(after: const Duration(seconds: 5));
          await phone.starts(tester);
          final before = footSays();

          await phone.looksAtBusyPc(tester);

          expect(
            [before, footSays()],
            [
              (unreached: false, scanAgain: true),
              (unreached: true, scanAgain: false),
            ],
          );
        },
        variant: bothPhones,
      );
    },
  );

  group(
    'Given a phone paired with Studio-PC, its server reached, Home open,',
    () {
      late PairedPhone phone;

      setUp(() async => phone = await PairedPhone.make(hasNetwork: true));

      testWidgets(
        'when its network goes, no stream having noticed, '
        "then Home's foot says it can't reach your server, with no Scan again.",
        (tester) async {
          await phone.starts(tester);
          await phone.hears(tester, phone.runner.networkGoes);

          expect(footSays(), (unreached: true, scanAgain: false));
        },
        variant: bothPhones,
      );

      testWidgets(
        "when Search's chat opens and its network goes, no stream having noticed, "
        "then the chat's head says it can't reach your server.",
        (tester) async {
          await phone.starts(tester);
          openChat(tester, ChatState.search.id);
          await settle(tester);
          await phone.hears(tester, phone.runner.networkGoes);

          expect(
            saidIn(tester, headOf(find.byType(ChatScreen))),
            contains("Can't reach your server"),
          );
        },
        variant: bothPhones,
      );

      testWidgets(
        'when its network goes and comes back, no stream having dropped, '
        "then Home's foot says nothing of it.",
        (tester) async {
          await phone.starts(tester);
          await phone.hears(tester, phone.runner.networkGoes);
          await phone.hears(tester, phone.runner.networkChanges);

          expect(footSays(), (unreached: false, scanAgain: false));
        },
        variant: bothPhones,
      );
    },
  );
}
