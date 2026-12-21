import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/backend/anywhere_way.dart';
import 'src/backend/backend.dart';
import 'src/backend/phone_ways.dart';
import 'src/backend/server_address.dart';
import 'src/backend/server_api.dart';
import 'src/backend/server_backend.dart';
import 'src/backend/token_keep.dart';
import 'src/licences.dart';
import 'src/phone/push.dart';
import 'src/shell/bar_windows.dart';
import 'src/shell/carried_server.dart';
import 'src/shell/server_setup.dart';
import 'src/shell/changes_state.dart';
import 'src/shell/decisions_state.dart';
import 'src/shell/live_pages.dart';
import 'src/shell/page_web.dart' show localhostHostOf, localhostHostProvider;
import 'src/shell/code_wrap.dart';
import 'src/shell/search_engine.dart';
import 'src/shell/open_chat.dart';
import 'src/shell/out_of_reach.dart';
import 'src/shell/pc_network.dart';
import 'src/shell/pc_presence.dart';
import 'src/shell/plan.dart'
    show PlanToldFile, planToldAtStartProvider, planToldFileProvider;
import 'src/shell/phone_decision.dart'
    show startPhoneDecisionProvider, startPhoneHistoryProvider;
import 'src/shell/project_work.dart' show startCodeShowsProvider;
import 'src/shell/rail_choices.dart';
import 'src/shell/chat_terminals.dart' show startTerminalsProvider;
import 'src/shell/files_state.dart' show startFilesPlacesProvider;
import 'src/shell/rail_state.dart' show startRailProvider;
import 'src/shell/reopen.dart';
import 'src/shell/review_state.dart' show startReviewPlacesProvider;
import 'src/shell/side_widths.dart';
import 'src/shell/sign_in_start.dart';
import 'src/shell/startup.dart' show serverFoundAtStartProvider;
import 'src/shell/system_notifications.dart';
import 'src/shell/theme_choice.dart';
import 'src/shell/window_frame.dart';
import 'src/shell/wifi_firewall.dart';
import 'src/shell/wifi_forward.dart';
import 'src/shell/wifi_relay.dart';
import 'src/shell/window_place.dart';
import 'src/shell/wsl.dart';

/// The server the build names with `--dart-define=RUDDR_SERVER=<url>`, or
/// none.
const definedServer = String.fromEnvironment('RUDDR_SERVER');

/// The commit an install built the app from, which it names with
/// `--dart-define=RUDDR_BUILD=<commit>`; empty for a build of your own.
const installedBuild = String.fromEnvironment('RUDDR_BUILD');

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerLicences();
  // A build whose server the app may not talk to stops here; an Android
  // one that names none has none built in, its phone going to the PC it
  // paired with (A314).
  final server = serverAddress(
    defined: definedServer,
    platform: defaultTargetPlatform,
    debug: kDebugMode,
  );
  // A desktop build that names none finds this machine's (A121).
  final local = await localServerFor(
    defined: definedServer,
    platform: defaultTargetPlatform,
    environment: Platform.environment,
  );
  final desktop = switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => true,
    _ => false,
  };
  final frame = desktop
      ? await DesktopFrame.start(
          places: PlaceFile.here(),
          widths: SideWidthsFile.here(),
        )
      : null;
  // The calls (calls.md, *A42's answers*): Windows reads the PC's presence
  // and shows its notifications, with the icon its build put beside the
  // executable; Android takes its push, when its build had Firebase's
  // settings.
  final windows = defaultTargetPlatform == TargetPlatform.windows;
  final notifications = windows
      ? await WindowsNotifications.start(
          icon: [
            File(Platform.resolvedExecutable).parent.path,
            'app_icon.ico',
          ].join(Platform.pathSeparator),
        )
      : null;
  // The distro its server last named, which Start the WSL starts, on
  // Windows, where this machine's server runs in WSL (startup.md); none for
  // a build that names its server.
  final wsl = windows && local != null;
  final wslFile = wsl ? WslFile.here() : null;
  final wslDistro = await wslFile?.read();
  // The app's entry in Startup apps, which starts WSL 3 minutes after you
  // sign in (platform.md, *The app sets up its own server*), which the
  // window rewrites as each installed build starts; a build of your own, as
  // a probe's, never writes it.
  final signInStart = wsl && installedBuild.isNotEmpty
      ? SignInStart(
          registry: WindowsRegistry(),
          executable: Platform.resolvedExecutable,
        )
      : null;
  // The server the app carries, for this machine's server: on a Mac, a
  // server running another build is asked, once a start, to restart from
  // the app's (S309); on Linux and Windows, a first start whose systemd has
  // none sets it up with the install.sh it carries, on Linux in place and
  // from Windows inside WSL, and a server older than it is updated (S282).
  // None for a build that names its server, or that carries none.
  final carried = desktop && local != null
      ? await carriedServerOf(
          Platform.resolvedExecutable,
          defaultTargetPlatform,
        )
      : null;
  final setup = switch ((carried?.folder, defaultTargetPlatform)) {
    (final folder?, TargetPlatform.linux) => LinuxServerSetup(folder),
    (final folder?, TargetPlatform.windows) => WslServerSetup(
      folder,
      wsl: const WslExe(),
    ),
    _ => null,
  };
  final push = defaultTargetPlatform == TargetPlatform.android
      ? await FirebasePush.start()
      : null;
  // The view the window Reopen replaced handed over, when it did.
  final start = startViewOf(args);
  // Each chat's live pages as the window before left them, asleep in their
  // places, on the desktop and on the phone (live.md; L105, A93).
  final livePages = LivePagesFile.here();
  final pagesAtStart = await livePages?.read() ?? const LivePages();
  // Your search engine as this device keeps it, the phone its own (L119).
  final searchEngine = SearchEngineFile.here();
  final engineAtStart = await searchEngine?.read();
  // Whether the code's long lines wrap on this device (review-speed/p4 n3).
  final codeWrap = CodeWrapFile.here();
  final codeWrapsAtStart = await codeWrap?.read();
  // The theme this device keeps, on the desktop: the phone follows the
  // system (navigation.md, *Ctrl+Shift+L turns the theme*).
  final themeKept = await keptTheme(desktop ? ThemeChoiceFile.here() : null);
  // How you left the list's filter and grouping on this device (L202).
  final railChoices = RailChoicesFile.here();
  final railChoicesAtStart = await railChoices?.read();
  // What your plan's toasts told on this machine, so each shows once
  // (payments.md, *Your plan, in the app*).
  final planTold = PlanToldFile.here();
  final planToldAtStart = await planTold?.read();
  // The windows whose figures you took off the status bar on this device
  // (other-agents.md, *Usage, read alike*).
  final barWindows = BarWindowsFile.here();
  final barWindowsHiddenAtStart = await barWindows?.read();
  // What the build brought that this device hadn't shown, for What's new to
  // show as the window does (design page 13).
  final builds = BuildsFile.here();
  final changes = await KnownChanges.load(
    build: installedBuild,
    asset: changesAsset(rootBundle),
    kept: builds,
    now: DateTime.now(),
    platform: defaultTargetPlatform,
  );
  final phone = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };
  final keep = KeychainTokens();
  // A phone goes to the PC it paired with on the Wi-Fi, at the first of
  // its ways in that answers, else through Anywhere (A332), its https
  // taking that PC's key alone; one paired before, at its build's address
  // (A309). Its way through Anywhere is lent to the push handler while the
  // app runs, so that the two dial once, and its window opens on the look
  // at its ways in, Anywhere's try going on behind it (A332's review).
  final ways = phone
      ? await PhoneWays.start(
          keep: keep,
          built: server,
          anywhere: IrohAnywhere(keep: keep, cloud: RuddrSh(RuddrSh.defined))
            ..lendBehind(),
          beforeAnywhere: true,
        )
      : null;
  final backend = ServerBackend(switch ((local, ways)) {
    (final local?, _) => ClientApi.local(local),
    (_, final ways?) => ClientApi.local(ways.server),
    // Away from the phone, a build always has its server's address.
    _ => ClientApi.at(server!),
  });
  // What you send in your voice carries the token this app was given at
  // pairing (S269): a desktop app takes the open claim after the update, a
  // phone the code its server pushes it, or its pairing on the Wi-Fi, and
  // each keeps its token in its own keychain.
  unawaited(
    backend.startPairing(
      keep: keep,
      platform: defaultTargetPlatform,
      phone: phone,
      ways: ways,
      pushTarget: push?.token,
      pushTargets: push?.tokens,
      // The phone's push handler pairs it behind the app, and says so.
      keptBehind: phone ? KeptBehind.heard() : null,
    ),
  );
  // This PC's addresses, and your Wi-Fi forwarded to the server in WSL from
  // Pair a phone's first Allow on, listening as the app starts (A310).
  final network = windows ? WindowsNetwork() : null;
  final forward = network == null
      ? null
      : WifiForward(
          network: network,
          firewall: WindowsFirewall(),
          relay: WifiRelay(),
          kept: WifiKeptFile.here(),
        );
  if (forward != null) unawaited(forward.start());
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend),
        // Where the server is, which says whether it is on a tailnet when
        // it can't be reached (loading.md).
        serverAddressProvider.overrideWithValue(local == null ? server : null),
        // Where the phone's web views reach its PC's localhost links: the
        // tailnet's way in alone (SPEC §14; A314).
        localhostHostProvider.overrideWith(
          (ref) => localhostHostOf(
            ref,
            local: local,
            kept: ways?.kept,
            built: server,
          ),
        ),
        windowFrameProvider.overrideWithValue(frame),
        pcPresenceProvider.overrideWithValue(
          windows ? WindowsPresence() : null,
        ),
        // This PC's addresses, which Pair a phone's QR carries: Windows'
        // alone, where the app forwards the phone's Wi-Fi (A308, A310).
        pcNetworkProvider.overrideWithValue(network),
        wifiForwardProvider.overrideWithValue(forward),
        systemNotificationsProvider.overrideWithValue(notifications),
        // WSL, which the foot asks whether it runs, and starts (A179).
        wslProvider.overrideWithValue(wsl ? const WslExe() : null),
        wslFileProvider.overrideWithValue(wslFile),
        wslDistroAtStartProvider.overrideWithValue(wslDistro),
        signInStartProvider.overrideWithValue(signInStart),
        carriedServerProvider.overrideWithValue(carried),
        serverSetupProvider.overrideWithValue(setup),
        // Whether the look as the app started found its server, which asks
        // WSL at once when it didn't (startup.md).
        serverFoundAtStartProvider.overrideWithValue(local?.trusted ?? true),
        pushProvider.overrideWithValue(push),
        // The executable as the app starts: an install renames it aside
        // and puts the new one in its place. None on macOS, where a .app
        // changed in place breaks its signature, until its installer comes
        // (platform.md, *macOS*; A123).
        installProvider.overrideWithValue(
          desktop && defaultTargetPlatform != TargetPlatform.macOS
              ? InstalledApp(Platform.resolvedExecutable)
              : null,
        ),
        startChatProvider.overrideWithValue(start.chat),
        startRailProvider.overrideWithValue(start.rail),
        startPhoneDecisionProvider.overrideWithValue(start.decision),
        startPhoneHistoryProvider.overrideWithValue(start.history),
        startCodeShowsProvider.overrideWithValue(start.code),
        startFilesPlacesProvider.overrideWithValue(start.files),
        startPanelsProvider.overrideWithValue(start.panels),
        startReviewPlacesProvider.overrideWithValue(start.places),
        startTerminalsProvider.overrideWithValue(start.terminals),
        changesAtStartProvider.overrideWithValue(changes),
        buildsFileProvider.overrideWithValue(builds),
        livePagesFileProvider.overrideWithValue(livePages),
        livePagesAtStartProvider.overrideWithValue(pagesAtStart),
        searchEngineFileProvider.overrideWithValue(searchEngine),
        searchEngineAtStartProvider.overrideWithValue(engineAtStart),
        codeWrapFileProvider.overrideWithValue(codeWrap),
        codeWrapsAtStartProvider.overrideWithValue(codeWrapsAtStart ?? true),
        ...themeKept,
        // A Mac's window, whose appearance its web views draw their pages
        // in, takes the theme too (A374).
        macAppearanceProvider.overrideWithValue(
          defaultTargetPlatform == TargetPlatform.macOS
              ? const MacAppearance()
              : null,
        ),
        railChoicesFileProvider.overrideWithValue(railChoices),
        railChoicesAtStartProvider.overrideWithValue(
          railChoicesAtStart ?? const RailChoices(),
        ),
        planToldFileProvider.overrideWithValue(planTold),
        planToldAtStartProvider.overrideWithValue(
          planToldAtStart ?? PlanToldFile.nothingTold,
        ),
        barWindowsFileProvider.overrideWithValue(barWindows),
        barWindowsHiddenAtStartProvider.overrideWithValue(
          barWindowsHiddenAtStart ?? const {},
        ),
      ],
      child: const RuddrApp(),
    ),
  );
  // The runner leaves the window hidden for the app to show, where it
  // opens, once its first frame is drawn.
  if (frame != null) {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await frame.show();
  }
}
