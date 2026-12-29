import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/shell/bar_windows.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart'
    show BuildsFile, installedBuildNumberProvider;
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';
import 'package:ruddr_flutter/src/shell/kept_at_start.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/plan.dart'
    show PlanToldFile, planToldAtStartProvider;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart' show startViewOf;
import 'package:ruddr_flutter/src/shell/search_engine.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/shell/wifi_firewall.dart'
    show WifiFirewallRead, WifiLet;
import 'package:ruddr_flutter/src/shell/wifi_forward.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart' show WslFile;
import 'package:ruddr_flutter/src/widgets/first_click.dart'
    show Clicks, FirstClickOnly;

import '../backend/server_backend_test.dart' show backendOver;
import '../support/app.dart' show deliver, drawingClock, pumpApp;
import '../support/captures.dart' show desktopDrawing;
import '../support/cut_off.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/local_servers.dart' show reachLoopback;
import '../support/motion.dart' show settle;
import '../support/paired_runtime.dart';
import '../support/phone.dart' show setWindowSize;
import 'queue_test.dart' show inThread, showChat;

// Today's app starts on what each release kept on a device, as that release
// wrote it (A610): nothing you wrote is lost or sent twice by an update, and
// you never pair again. `test/fixtures/kept/README.md` says what a later
// release adds.

/// The file [name] as Ruddr [release] kept it.
File keptBy(String release, String name) =>
    File('test/fixtures/kept/$release/$name');

/// What Ruddr [release] kept in the device's keychain, by its keys.
Map<String, String> keychainOf(String release) =>
    (jsonDecode(keptBy(release, 'keychain.json').readAsStringSync()) as Map)
        .cast();

/// A device that holds what Ruddr [release] kept of what waits in [name]: a
/// copy of that file, which the app reads and writes.
Future<File> deviceWith(String release, String name) async {
  final folder = await Directory.systemTemp.createTemp('kept-');
  addTearDown(() => folder.delete(recursive: true));
  final file = File('${folder.path}/unsent/sends.json');
  await file.parent.create();
  return keptBy(release, name).copy(file.path);
}

/// The numbers of the server's build: the app's own, 7, and one before it,
/// which may take one send twice.
const _asNew = 7;
const _older = 6;

/// Search, the chat of what waits in the fixtures, at rest, on a server.
CutOff searchAtRest() => CutOff(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: ChatState.searchThread},
  clock: drawingClock(),
);

/// Starts the app on [device]'s file as `main` does, by [KeptAtStart], on
/// [backend], its server's build numbered [server], opens Search, and lets
/// what waits go or stand, and be written. Gives what keeps the file.
Future<KeptSendsFile> startOn(
  WidgetTester tester,
  File device,
  CutOff backend, {
  required int server,
}) async {
  backend.serverRuns = ServerChanges(
    build: 'build-$server',
    buildNumber: server,
    changes: const [],
  );
  final sends = KeptSendsFile(device);
  final read = await tester.runAsync(KeptAtStart(sends: sends).read);
  setWindowSize(tester, desktopDrawing);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [
      installedBuildNumberProvider.overrideWithValue(_asNew),
      ...read!,
    ],
  );
  await showChat(tester, ChatState.search.id);
  await comeBack(tester, backend);
  await untilWritten(tester, sends);
  return sends;
}

/// Waits until [sends] wrote to its file all it was given to keep: the disk
/// answers outside the test's clock, and the app hears it as a frame comes.
Future<void> untilWritten(WidgetTester tester, KeptSendsFile sends) async {
  var written = false;
  unawaited(sends.written.then((_) => written = true));
  while (!written) {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }
}

/// Presses Send again under your message that reads [words]: the first below
/// it in the thread. A press at the place of the last one waits until it's no
/// double click's second, which sends nothing ([FirstClickOnly]; L639).
Future<void> sendAgain(WidgetTester tester, String words) async {
  await tester.pump(Clicks.within);
  final foot = tester.getBottomLeft(inThread(words)).dy;
  final all = inThread('Send again');
  final below = [
    for (var at = 0; at < all.evaluate().length; at++)
      if (tester.getCenter(all.at(at)) case final each when each.dy > foot)
        each,
  ];
  await tester.tapAt(below.reduce((a, b) => a.dy < b.dy ? a : b));
  await deliver(tester);
  await settle(tester);
}

/// The words of each message your agent has from you, in order.
String typed(CutOff backend) =>
    [for (final (_, words) in backend.sent) words].join(' / ');

/// The pictures your agent has from you, in order.
String pictures(CutOff backend) => [
  for (final (_, picture) in backend.sentImages)
    '${picture.name}, ${picture.bytes.length} bytes',
].join(' / ');

/// How many times [api] was asked for a pairing.
int claims(FakeApi api) => api.calls
    .where((call) => '${call.first}'.startsWith('claimPairing'))
    .length;

void main() {
  group(
    'Given a device that Ruddr 1.0.0 kept its pairing and your choices on,',
    () {
      late KeychainTokens keychain;
      late KeptAtStart choices;

      setUpAll(() {
        FlutterSecureStorage.setMockInitialValues(keychainOf('1.0.0'));
        keychain = KeychainTokens();
        choices = KeptAtStart(
          livePages: LivePagesFile(keptBy('1.0.0', 'live_pages.json')),
          searchEngine: SearchEngineFile(keptBy('1.0.0', 'search_engine.json')),
          codeWrap: CodeWrapFile(keptBy('1.0.0', 'code_wrap.json')),
          railChoices: RailChoicesFile(keptBy('1.0.0', 'rail.json')),
          planTold: PlanToldFile(keptBy('1.0.0', 'plan_told.json')),
          barWindows: BarWindowsFile(keptBy('1.0.0', 'bar_models.json')),
        );
      });

      group('when this build starts on it,', () {
        late String? token;
        late String? pc;
        late WindowPlace? window;
        late SideWidths? widths;
        late ThemeChoice theme;
        late ProviderContainer started;
        late List<String> builds;
        late String? distro;
        late ({bool allowed, WifiFirewallRead? last})? wifi;

        setUpAll(() async {
          token = await keychain.read();
          pc = (await keychain.readPc())?.name;
          window = await PlaceFile(keptBy('1.0.0', 'window.json')).read();
          widths = await SideWidthsFile(keptBy('1.0.0', 'widths.json')).read();
          theme = await ThemeChoiceFile(keptBy('1.0.0', 'theme.json')).read();
          started = ProviderContainer(overrides: await choices.read());
          final ran = await BuildsFile(keptBy('1.0.0', 'builds.json')).read();
          builds = [for (final build in ran.builds) build.build];
          distro = await WslFile(keptBy('1.0.0', 'wsl.json')).read();
          wifi = await WifiKeptFile(keptBy('1.0.0', 'wifi.json')).read();
        });

        tearDownAll(() => started.dispose());

        test(
          'then it is paired with Studio-PC still, by the token it had.',
          () {
            expect((token, pc), ('token-of-studio', 'Studio-PC'));
          },
        );

        test(
          'then its window, its panes and its theme are as you left them.',
          () {
            expect(
              (window?.bounds, window?.maximized, widths, theme),
              (
                const Rect.fromLTWH(-1920, 40, 1480, 980),
                true,
                const SideWidths(
                  rail: 312,
                  panel: 640,
                  margin: 280,
                  reviewList: 330,
                ),
                ThemeChoice.dark,
              ),
            );
          },
        );

        test('then your chats are filtered and grouped as you chose.', () {
          expect(
            started.read(railChoicesAtStartProvider),
            const RailChoices(
              hidden: {ProjectId(3), ProjectId(5)},
              grouped: true,
              folded: false,
              lens: ChatsLens.focus,
            ),
          );
        });

        test("then code doesn't wrap, and Brave searches, as you chose.", () {
          expect(
            (
              started.read(codeWrapsAtStartProvider),
              started.read(searchEngineAtStartProvider),
            ),
            (false, SearchEngine.brave),
          );
        });

        test('then the windows you took off the status bar stay off it.', () {
          expect(started.read(barWindowsHiddenAtStartProvider), {
            (AgentKind.claude, 'Fable · week'),
            (AgentKind.codex, '5 h'),
          });
        });

        test(
          'then each web page you had open is there, the pinned one still pinned.',
          () {
            expect(
              [
                for (final page in started.read(livePagesAtStartProvider).pages)
                  (page.chat, '${page.url}', page.pinned),
              ],
              const [
                (ChatId(4), 'https://harbor.example/docs?q=a%20b', true),
                (ChatId(4), 'http://localhost:3000/', false),
                (null, 'https://atlas.example/', false),
              ],
            );
          },
        );

        test("then what your plan's toasts told is not told again.", () {
          expect(started.read(planToldAtStartProvider), {
            'acc-1': (declined: DateTime.utc(2026, 12, 20, 9), trialEnds: null),
            '': (declined: null, trialEnds: DateTime.utc(2027, 1, 3)),
          });
        });

        test("then the build What's new showed last is known.", () {
          expect(builds, ['aaaa']);
        });

        test(
          'then it finds its server in Ubuntu-24.04, with your Wi-Fi allowed and blocked by Windows.',
          () {
            expect(
              (distro, wifi),
              (
                'Ubuntu-24.04',
                (allowed: true, last: (let: WifiLet.blocked, public: true)),
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given two messages you sent with no connection, which Ruddr 1.1.0-50 kept as it closed,',
    () {
      late File device;
      late CutOff backend;

      setUp(() async {
        device = await deviceWith('1.1.0-50', 'two-messages/unsent/sends.json');
        backend = searchAtRest();
      });

      testWidgets(
        'when this build starts on them, its server as new, '
        'then each reaches your agent once, in the order you sent them, and the device keeps neither.',
        (tester) async {
          await startOn(tester, device, backend, server: _asNew);

          expect(
            (typed(backend), device.existsSync()),
            ('B it is. / Then the dark theme.', false),
          );
        },
      );

      testWidgets(
        'when this build starts on them, its server older, closes and starts again, '
        'then neither went by itself, and each stands Not sent still.',
        (tester) async {
          await startOn(tester, device, backend, server: _older);
          await closeWindow(tester);
          await startOn(tester, device, backend, server: _older);

          expect(
            (
              backend.reached.length,
              inThread('B it is.').evaluate().length,
              inThread('Then the dark theme.').evaluate().length,
              linesSaying('Not sent'),
            ),
            (0, 1, 1, 2),
          );
        },
      );

      testWidgets(
        'when this build starts on them, its server older, closes and starts again, and you press Send again on each, '
        'then each reaches your agent once, and the device keeps neither.',
        (tester) async {
          await startOn(tester, device, backend, server: _older);
          await closeWindow(tester);
          final sends = await startOn(tester, device, backend, server: _older);
          await sendAgain(tester, 'B it is.');
          await sendAgain(tester, 'Then the dark theme.');
          await untilWritten(tester, sends);

          expect(
            (typed(backend), device.existsSync()),
            ('B it is. / Then the dark theme.', false),
          );
        },
      );
    },
  );

  group(
    'Given two messages you sent as the connection went, the first taken by your server, its answer lost, which Ruddr 1.1.0-50 kept as it closed,',
    () {
      late File device;
      late CutOff backend;

      setUp(() async {
        device = await deviceWith('1.1.0-50', 'two-messages/unsent/sends.json');
        backend = searchAtRest();
        await backend.send(
          ChatState.search.id,
          'B it is.',
          // The first's id in what 1.1.0-50 kept.
          sendId: '7tbal814ox2hh17o19pit592rp-1',
        );
      });

      testWidgets('when this build starts on them, its server as new, '
          'then your agent has each once.', (tester) async {
        await startOn(tester, device, backend, server: _asNew);

        expect(
          (typed(backend), inThread('B it is.').evaluate().length),
          ('B it is. / Then the dark theme.', 1),
        );
      });

      testWidgets(
        'when this build starts on them, its server older, '
        'then your agent has the first once, and the second alone stands Not sent.',
        (tester) async {
          await startOn(tester, device, backend, server: _older);

          expect(
            (
              typed(backend),
              inThread('B it is.').evaluate().length,
              linesSaying('Not sent'),
            ),
            ('B it is.', 1, 1),
          );
        },
      );
    },
  );

  group(
    'Given a message with a picture you sent with no connection, which Ruddr 1.1.0-50 kept as it closed,',
    () {
      late File device;
      late CutOff backend;

      setUp(() async {
        device = await deviceWith('1.1.0-50', 'a-picture/unsent/sends.json');
        backend = searchAtRest();
      });

      testWidgets('when this build starts on it, its server as new, '
          'then it reaches your agent once, with its picture.', (tester) async {
        await startOn(tester, device, backend, server: _asNew);

        expect(
          (typed(backend), pictures(backend)),
          ('Look at this [image 1] ', 'pasted-1432.png, 70 bytes'),
        );
      });

      testWidgets(
        'when this build starts on it, its server older, closes and starts again, and you press Send again, '
        'then it reaches your agent once, with its picture.',
        (tester) async {
          await startOn(tester, device, backend, server: _older);
          await closeWindow(tester);
          await startOn(tester, device, backend, server: _older);
          await tester.tap(inThread('Send again'));
          await deliver(tester);
          await settle(tester);

          expect(
            (typed(backend), pictures(backend)),
            ('Look at this [image 1] ', 'pasted-1432.png, 70 bytes'),
          );
        },
      );
    },
  );

  group('Given a desktop that Ruddr 1.1.0-50 kept its pairing on,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues(keychainOf('1.1.0-50'));
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when this build starts on it, and its server says it is paired, '
        'then it goes on by the token it had, and claims no other.', () async {
      await backend.startPairing(
        keep: KeychainTokens(),
        platform: TargetPlatform.windows,
        phone: false,
      );
      await pumpEventQueue();
      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.paired),
      );
      await pumpEventQueue();

      expect(
        (backend.pairing.value, api.pairingWatches.last.token, claims(api)),
        (AppPairing.paired, 'token-of-studio', 0),
      );
    });
  });

  group('Given an Android phone that Ruddr 1.1.0-27 paired with Studio-PC,', () {
    late Map<String, String> kept;
    late Outside outside;

    setUp(() async {
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      reachLoopback();
      standPhone(TargetPlatform.android, messenger);
      outside = await Outside.stand(messenger);
      kept = keychainOf('1.1.0-27');
      FlutterSecureStorage.setMockInitialValues({...kept});
    });

    group('when this build launches on it, and Studio-PC says it is paired,', () {
      late PhoneRuntimes launched;

      setUp(() async {
        launched = await launchRoots(KeychainTokens(), outside.starts);
        await pumpEventQueue();
        outside.api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.paired),
        );
        await pumpEventQueue();
      });

      test(
        'then it goes on with Studio-PC by the token it had, and claims no other.',
        () {
          final backend = launched.root.runtime!.backend;

          expect(
            (
              backend.pairing.value,
              backend.pairedPc.value?.name,
              outside.api.pairingWatches.last.token,
              claims(outside.api),
            ),
            (AppPairing.paired, 'Studio-PC', 'token-of-studio', 0),
          );
        },
      );

      test(
        'then its keychain holds what it held, its own key and the one your notes open by among it.',
        () async {
          expect(await const FlutterSecureStorage().readAll(), kept);
        },
      );
    });
  });

  test(
    'Given a window that Ruddr 1.1.0-50 closed on the thread of decision 8, over chat 4, '
    'when this build opens where it was, '
    'then it opens on that thread, at the version it showed.',
    () async {
      final closedOn = HandedView(keptBy('1.1.0-50', 'handed_view.json'));

      final view = startViewOf(await HandedView.startOf(const [], closedOn));

      final panel = view.panels.values.single;
      expect(
        (view.chat, panel.decision, panel.version, panel.thread),
        (const ChatId(4), const DecisionId(8), 2, true),
      );
    },
  );
}
