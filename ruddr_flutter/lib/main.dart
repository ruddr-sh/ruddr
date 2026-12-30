import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'src/app.dart';
import 'src/backend/backend.dart';
import 'src/backend/device_pictures.dart';
import 'src/backend/phone_copy.dart';
import 'src/backend/server_address.dart';
import 'src/backend/server_api.dart';
import 'src/backend/server_backend.dart';
import 'src/backend/token_keep.dart';
import 'src/licences.dart';
import 'src/model/phone_platform.dart';
import 'src/phone/phone_runtime.dart';
import 'src/shell/bar_windows.dart';
import 'src/shell/carried_server.dart';
import 'src/shell/server_service.dart';
import 'src/shell/server_setup.dart';
import 'src/shell/changes_state.dart';
import 'src/shell/decisions_state.dart';
import 'src/shell/desktop_roots.dart';
import 'src/shell/goes_on_closed.dart';
import 'src/shell/handed_view.dart';
import 'src/shell/here_keys.dart';
import 'src/shell/dialog_folders.dart';
import 'src/shell/kept_at_start.dart';
import 'src/shell/key_layout_reader.dart';
import 'src/shell/kept_sends.dart';
import 'src/shell/live_pages.dart';
import 'src/shell/mac_install.dart';
import 'src/shell/mac_next_version.dart';
import 'src/shell/next_versions.dart';
import 'src/shell/page_web.dart' show localhostHostOf, localhostHostProvider;
import 'src/shell/calls.dart' show inFront;
import 'src/shell/clock_icon.dart';
import 'src/shell/code_wrap.dart';
import 'src/shell/search_engine.dart';
import 'src/shell/open_chat.dart';
import 'src/shell/linux_clock_icon.dart';
import 'src/shell/linux_notifications.dart';
import 'src/shell/linux_presence.dart';
import 'src/shell/linux_web_kit.dart';
import 'src/shell/mac_notifications.dart';
import 'src/shell/mac_presence.dart';
import 'src/shell/out_of_reach.dart';
import 'src/shell/page_edits_kept.dart' show PageEditsFile;
import 'src/shell/page_reads.dart' show ReviewPagesFile;
import 'src/shell/network_marks.dart';
import 'src/shell/notifications_off.dart' show OffKeptFile;
import 'src/shell/pc_network.dart';
import 'src/shell/pc_presence.dart';
import 'src/shell/plan.dart' show PlanToldFile;
import 'src/shell/project_work.dart' show startCodeShowsProvider;
import 'src/shell/rail_choices.dart';
import 'src/shell/chat_terminals.dart' show startTerminalsProvider;
import 'src/shell/files_state.dart'
    show startFilesPlacesProvider, startFilesSpotsProvider;
import 'src/shell/list_spots.dart' show startChatsStandProvider;
import 'src/shell/rail_state.dart' show startRailProvider;
import 'src/shell/reopen.dart';
import 'src/shell/review_left.dart' show startReviewSpotsProvider;
import 'src/shell/review_state.dart' show startReviewPlacesProvider;
import 'src/shell/side_widths.dart';
import 'src/shell/sign_in_start.dart';
import 'src/shell/stays_awake.dart' show WindowsAwake, computerAwakeProvider;
import 'src/shell/startup.dart' show foundAtStart, serverFoundAtStartProvider;
import 'src/shell/system_drops.dart';
import 'src/shell/system_hours.dart';
import 'src/shell/system_notifications.dart';
import 'src/shell/theme_choice.dart';
import 'src/shell/view_keeper.dart' show startArgsProvider;
import 'src/shell/window_frame.dart';
import 'src/shell/wifi_firewall.dart';
import 'src/shell/wifi_forward.dart';
import 'src/shell/wifi_relay.dart';
import 'src/shell/trail.dart' show startTrailProvider;
import 'src/shell/window_place.dart';
import 'src/shell/windows_package.dart';
import 'src/shell/windows_processor.dart';
import 'src/shell/windows_store.dart';
import 'src/shell/windows_version.dart';
import 'src/shell/write_count.dart' show WriteCountFile;
import 'src/shell/wsl.dart';
import 'src/shell/wsl_set_up.dart';
import 'src/theme/reduced_motion.dart';

/// The server the build names with `--dart-define=RUDDR_SERVER=<url>`, or
/// none.
const definedServer = String.fromEnvironment('RUDDR_SERVER');

/// The commit an install built the app from, which it names with
/// `--dart-define=RUDDR_BUILD=<commit>`; empty for a build of your own.
const installedBuild = String.fromEnvironment('RUDDR_BUILD');

/// That build's version, as `1.0.0`, which the install names beside it with
/// `--dart-define=RUDDR_VERSION=<version>`; empty for a build of your own.
const installedVersion = String.fromEnvironment('RUDDR_VERSION');

/// That build's number, which the install names beside it with
/// `--dart-define=RUDDR_BUILD_NUMBER=<count>`; none for a build of your own.
final installedBuildNumber = int.tryParse(
  const String.fromEnvironment('RUDDR_BUILD_NUMBER'),
);

/// Starts the app once what it keeps here is yours alone (S952).
Future<void> main(List<String> given) =>
    onceYoursAlone(ownFoldersHere, () => _starts(given));

Future<void> _starts(List<String> given) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Started in the place of a Ruddr whose window was closed, by itself, this
  // one's stays closed too (A546).
  final closed = given.contains(InstalledApp.startsClosed);
  final args = viewIn(given);
  registerLicences();
  // A build whose server the app may not talk to stops here; a phone's
  // that names none has none built in, the phone going to the PC it paired
  // with (A314).
  final server = serverAddress(
    defined: definedServer,
    platform: defaultTargetPlatform,
    debug: kDebugMode,
  );
  // A desktop build that names none looks for this machine's (A121), behind
  // its window, as Windows waits out its look while WSL is off (A614).
  final local = localServerFor(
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
  // Whether Windows or a Mac asks for less motion, and how the system writes
  // the time of day, as each does and as that changes.
  final (motion, hours) = await (
    SystemMotion.start(),
    SystemHours.start(),
  ).wait;
  // Android's or an iPhone's: the phone, with its layout and behaviour
  // (S548).
  final phone = isPhone(defaultTargetPlatform);
  // The calls (calls.md, *A42's answers*): each desktop tells whether you're
  // at it and shows its own notifications, Windows with the icon its build
  // put beside the executable; the phone takes its push, when its build had
  // Firebase's settings.
  final windows = defaultTargetPlatform == TargetPlatform.windows;
  // The package of Windows' own it runs from, as the Microsoft Store
  // installs it (platform.md, *How people get it*); none for any other.
  final package = WindowsPackage.here;
  final presence = switch (defaultTargetPlatform) {
    TargetPlatform.windows => WindowsPresence(),
    TargetPlatform.macOS => MacPresence(),
    TargetPlatform.linux => LinuxPresence(),
    _ => null,
  };
  final SystemNotifications? notifications = switch (defaultTargetPlatform) {
    TargetPlatform.windows => await WindowsNotifications.start(
      icon: [
        File(Platform.resolvedExecutable).parent.path,
        'app_icon.ico',
      ].join(Platform.pathSeparator),
      package: package,
    ),
    TargetPlatform.macOS => await MacNotifications.start(
      front: () => frame != null && inFront(frame, presence),
    ),
    TargetPlatform.linux => LinuxNotifications(startedWith: given),
    _ => null,
  };
  // Its icon by the clock, where Ruddr waits with its window closed, and the
  // notification that says so the first time (A546); a Mac keeps it in the
  // Dock.
  final clockIcon = switch (defaultTargetPlatform) {
    TargetPlatform.windows => WindowsClockIcon(),
    TargetPlatform.linux => LinuxClockIcon(
      pictures: () => iconPicturesOf(
        File('${File(Platform.resolvedExecutable).parent.path}/ruddr.png'),
      ),
    ),
    _ => null,
  };
  // Windows, which the app holds awake while your agents work, for the server
  // of this computer alone (A667).
  final computerAwake = windows && local != null
      ? await WindowsAwake.start()
      : null;
  // The WebKit beside the executable, which draws pages and sites on Linux
  // where a page's sandbox holds (A485).
  final webKit = defaultTargetPlatform == TargetPlatform.linux
      ? LinuxWebKit(
          executable: Platform.resolvedExecutable,
          keeps:
              keptFileHere('pages')?.path ??
              '${Directory.systemTemp.path}/ruddr-pages',
          home: Platform.environment['HOME'],
        )
      : null;
  // The distro its server last named, which Start the WSL starts, on
  // Windows, where this machine's server runs in WSL (startup.md); none for
  // a build that names its server.
  final wsl = windows && local != null
      ? WslExe(
          registry: WindowsRegistry(),
          folder: switch (keptFileHere('wsl-check')) {
            final file? => Directory(file.path),
            null => null,
          },
        )
      : null;
  final wslFile = wsl == null ? null : WslFile.here();
  final wslDistro = await wslFile?.read();
  // The app's entry in Startup apps, which starts WSL 3 minutes after you
  // sign in (platform.md, *The app sets up its own server*), which the
  // window rewrites as each installed build starts; none for a build of
  // your own, as a probe's, or in a package, which has its startup task.
  final signInStart = wsl == null
      ? null
      : SignInStart.forStart(
          build: installedBuild,
          package: package,
          registry: WindowsRegistry(),
          executable: Platform.resolvedExecutable,
        );
  // On a Mac, Ruddr opened from anywhere but Applications offers to install
  // itself there, and does nothing else that stays: no login item, no ask
  // of a server that runs, no build kept as run, so that the one in
  // Applications starts as the first (A408).
  final offer = defaultTargetPlatform == TargetPlatform.macOS
      ? MacInstall.starting(
          executable: Platform.resolvedExecutable,
          build: installedBuild,
          number: installedBuildNumber,
          home: Platform.environment['HOME'],
        )
      : null;
  // The server the app carries, for this machine's server: on a Mac, a
  // server running another build is asked, once a start, to restart from
  // the app's (S309); on Linux and Windows, a first start whose systemd has
  // none sets it up with the install.sh it carries, on Linux in place and
  // from Windows inside WSL, through its input, and a server older than it
  // is updated (S282). None for a build that names its server, or that
  // carries none.
  final carried = desktop && local != null && offer == null
      ? await carriedServerOf(
          Platform.resolvedExecutable,
          defaultTargetPlatform,
        )
      : null;
  // It tells that server whose it is, so that it leaves this computer with
  // the app (A554).
  final named = await appNameOf(
    Platform.resolvedExecutable,
    defaultTargetPlatform,
    package: package,
  );
  final setup = switch ((carried?.folder, defaultTargetPlatform)) {
    (final folder?, TargetPlatform.linux) => LinuxServerSetup(
      folder,
      app: named,
    ),
    (final folder?, TargetPlatform.windows) => WslServerSetup(
      folder,
      wsl: wsl!,
      app: named,
    ),
    _ => null,
  };
  // The service manager that runs this machine's server, asked to start it
  // whenever it has ended (A539).
  final service = local == null || offer != null
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.macOS => const MacServerService(),
          TargetPlatform.linux => const LinuxServerService(),
          TargetPlatform.windows => WslServerService(wsl!),
          _ => null,
        };
  // Where you left Ruddr on this computer (A490): the view a Reopen passed in
  // the app's arguments, or else the one the last window kept as it changed.
  // The phone opens on its list.
  final handedView = desktop && offer == null ? HandedView.here() : null;
  final startArgs = await HandedView.startOf(args, handedView);
  final start = startViewOf(startArgs);
  // Each chat's live pages as the window before left them, asleep in their
  // places, on the desktop and on the phone (live.md; L105, A93).
  final livePages = LivePagesFile.here();
  // Your search engine as this device keeps it, the phone its own (L119).
  final searchEngine = SearchEngineFile.here();
  // Whether the code's long lines wrap on this device (review-speed/p4 n3).
  final codeWrap = CodeWrapFile.here();
  // How a review reads a Markdown file on this device (A705).
  final reviewPages = ReviewPagesFile.here();
  // Where its server's WSL isn't here yet, the app puts it in, with your
  // permission, and opens again by itself after a restart it asks for: from
  // a package, by a mark its startup task finds (A465).
  final again = wsl == null
      ? null
      : OpensAgain(
          registry: WindowsRegistry(),
          executable: Platform.resolvedExecutable,
          mark: package == null ? null : keptFileHere(OpensAgain.markName),
        );
  if (again != null) unawaited(again.opened());
  final wslSetUp = wsl == null || setup == null
      ? null
      : WslSetUp(
          wsl: wsl,
          installer: const WindowsInstaller(),
          registry: WindowsRegistry(),
          again: again!,
          kept: WslSetUpFile.here(),
          person: Platform.environment['USERNAME'] ?? '',
          machine: WindowsProcessor.here(),
          windows: WindowsVersion.here(),
          started: windowsStarted(),
          installScript: File('${carried!.folder}/install.sh').openRead,
          named: wslFile?.read,
        );
  // The theme this device keeps, on the desktop: the phone follows the
  // system (navigation.md, *Ctrl+Shift+L turns the theme*).
  final themeKept = await keptTheme(desktop ? ThemeChoiceFile.here() : null);
  // How you left the list's filter and grouping on this device (L202).
  final railChoices = RailChoicesFile.here();
  // What your plan's toasts told on this machine, so each shows once
  // (payments.md, *Your plan, in the app*).
  final planTold = PlanToldFile.here();
  // The windows whose figures you took off the status bar on this device
  // (other-agents.md, *Usage, read alike*).
  final barWindows = BarWindowsFile.here();
  // What the build brought that this device hadn't shown, for What's new to
  // show as the window does (design page 13). A Mac's Ruddr that offers to
  // install itself keeps none, and only reads whether one ran here (L561).
  final builds = BuildsFile.here();
  // What you sent that waits for the server, for the next start to send
  // where this one ends before it's back (chat.md, *Your message shows as
  // you send it*).
  final sends = KeptSendsFile.here();
  // On Linux, where a desktop's keyring may be none, or locked, a file you
  // alone can read stands in for it (A537).
  final keep = switch (defaultTargetPlatform) {
    TargetPlatform.linux => switch (keptFileHere('pairing.json')) {
      final file? => KeychainTokens.onLinux(file),
      null => KeychainTokens(),
    },
    _ => KeychainTokens(),
  };
  // Your chats as you last saw them, on the phone alone (A619).
  final copy = phone ? PhoneCopy.here(build: installedBuild, keep: keep) : null;
  // The pictures this device has, those you sent from it and those it read,
  // so that none crosses your connection twice (A585): sealed on the phone,
  // as all it keeps of your chats is (A619).
  final pictures = DevicePictures(
    folder: cacheFolderHere('pictures'),
    seal: phone ? () async => Seal(await keep.copyKey()) : null,
  );
  // Reopen's new version starts while the one it takes the place of is there
  // still, which ends once this one is up (A665).
  final beforeGone = Completer<void>();
  // What each of those files holds, read as a root starts: the desktop's
  // one, or each of the phone's, which a pairing or a reset makes after
  // the launch (A387).
  final kept = KeptAtStart(
    before: InstalledApp.takesPlace(given) ? beforeGone.future : null,
    livePages: livePages,
    searchEngine: searchEngine,
    codeWrap: codeWrap,
    reviewPages: reviewPages,
    railChoices: railChoices,
    planTold: planTold,
    barWindows: barWindows,
    builds: offer == null ? builds : null,
    handedView: handedView,
    sends: sends,
    // Which of its own writes of your boxes it made later, through a restart.
    counts: WriteCountFile.here(),
    dialogFolders: desktop ? DialogFoldersFile.here() : null,
    // Your changes to Markdown pages that wait for Save (A758).
    pageEdits: desktop ? PageEditsFile.here() : null,
    // What this device says of its notifications being off (A599).
    notificationsOff: OffKeptFile.here(),
    changes: () => KnownChanges.load(
      build: installedBuild,
      asset: changesAsset(rootBundle),
      kept: builds,
      now: DateTime.now(),
      platform: defaultTargetPlatform,
      keeps: offer == null,
    ),
  );
  // What the launch read and keeps, which every root takes but the demo's,
  // which starts from none of it, its values at their defaults, and writes
  // none of the device's files, which [kept] gives the others (A382's map,
  // §4; A391): the server the build names, where you left Ruddr, and the
  // theme.
  final launched = [
    // Where the server is, which says whether it is on a tailnet when
    // it can't be reached (loading.md).
    serverAddressProvider.overrideWithValue(local == null ? server : null),
    startArgsProvider.overrideWithValue(startArgs),
    // The keyboard's layout, by which the shortcuts are named (L637).
    keyLayoutReaderProvider.overrideWithValue(
      desktop ? KeyLayoutReader.here() : null,
    ),
    startChatProvider.overrideWithValue(start.chat),
    startChatArchivedProvider.overrideWithValue(start.archived),
    startNewChatProvider.overrideWithValue(start.newChat),
    startRailProvider.overrideWithValue(start.rail),
    startChatsStandProvider.overrideWithValue(start.list),
    startCodeShowsProvider.overrideWithValue(start.code),
    startFilesPlacesProvider.overrideWithValue(start.files),
    startPanelsProvider.overrideWithValue(start.panels),
    startReviewPlacesProvider.overrideWithValue(start.places),
    startReviewSpotsProvider.overrideWithValue(start.spots),
    startFilesSpotsProvider.overrideWithValue(start.fileSpots),
    startTerminalsProvider.overrideWithValue(start.terminals),
    startTrailProvider.overrideWithValue(start.trail),
    ...themeKept,
  ];
  // The phone starts what reaches outside it only from a pairing or a
  // paired launch, its paired runtime (A382's map, §4; A387). A launch that
  // finds its token starts it: its push, its ways in to the PC it paired
  // with, else Anywhere (A332), or its build's address (A309), and its
  // watch, all of it going on behind its window, which waits for what the
  // phone itself holds alone (A614). One that finds none starts
  // nothing outside the phone, the PC it kept read to name it, until Scan
  // or Type it starts a pairing, or Try a demo opens the demo (A391).
  final runtimes = phone
      ? await PhoneRuntimes.launch(
          keep: keep,
          built: server,
          platform: defaultTargetPlatform,
          kept: () async => [...launched, ...await kept.read()],
          unpaired: () {
            sends?.forget();
            pictures.forget();
            copy?.forget();
          },
          pictures: pictures,
          copy: copy,
        )
      : null;
  // What you send in your voice carries the token this app was given at
  // pairing (S269): a desktop app takes the open claim after the update,
  // and keeps its token in its keychain, as a phone does its own.
  final backend = runtimes == null
      ? ServerBackend(switch (local) {
          final local? => ClientApi.local(local),
          // Away from the phone, a build always has its server's address.
          null => ClientApi.at(server!),
        }, pictures: pictures)
      : null;
  if (backend != null) {
    unawaited(
      backend.startPairing(
        keep: keep,
        platform: defaultTargetPlatform,
        phone: false,
        // Its own computer's server knows by it the account it runs in (S956).
        hereKeys: local == null
            ? null
            : wsl == null
            ? hereKeysHere(Platform.environment)
            : hereKeysInWsl(wsl, named: () async => wslFile?.read()),
      ),
    );
  }
  // This PC's addresses, or this Mac's; and on Windows, your Wi-Fi forwarded
  // to the server in WSL from Pair a phone's first Allow on, listening as the
  // app starts (A310), its opening the Allow in a package, which holds the
  // firewall's rule (A410) for networks marked Private alone (A444). A Mac's
  // server and a Linux PC's answer your network themselves (S573).
  final network = switch (defaultTargetPlatform) {
    TargetPlatform.windows => WindowsNetwork(),
    TargetPlatform.macOS => MacNetwork(),
    TargetPlatform.linux => LinuxNetwork(),
    _ => null,
  };
  final forward = windows && network != null
      ? WifiForward(
          network: network,
          firewall: WindowsFirewall(),
          relay: WifiRelay(),
          kept: WifiKeptFile.here(),
          marks: package == null ? null : const WindowsNetworkMarks(),
        )
      : null;
  if (forward != null) unawaited(forward.start());
  // Where the next version comes: in a package, from the Microsoft Store,
  // which the app asks as it starts and every 6 hours (A456); on a Mac,
  // where a .app changed in place breaks its signature, by Sparkle, which
  // looks as often (A409), but never for a build of your own, or one not in
  // Applications yet; else beside the executable as the app starts, which an
  // install renames aside and puts the new one in its place.
  final fromStore = package != null
      ? (StoreInstall(running: installedVersion)..lookFromNow())
      : null;
  final bySparkle =
      defaultTargetPlatform == TargetPlatform.macOS &&
          installedBuild.isNotEmpty &&
          offer == null
      ? (SparkleInstall()..lookFromNow())
      : null;
  final install =
      desktop &&
          package == null &&
          defaultTargetPlatform != TargetPlatform.macOS
      ? InstalledApp(Platform.resolvedExecutable)
      : null;
  // On Linux, an installed app looks for its next version as it starts and
  // every 6 hours, and brings it in by the install.sh beside it (S585); a
  // build of your own, with none, never does.
  if (install != null && defaultTargetPlatform == TargetPlatform.linux) {
    final folder = File(install.executable).parent.path;
    if (installedBuildNumber case final number?
        when installedBuild.isNotEmpty &&
            await File('$folder/install.sh').exists()) {
      NextVersions(
        install: install,
        number: number,
        releases: LinuxReleases(folder),
      ).start();
    }
  }
  // What every root of the app takes, what the device is, the phone's
  // demo's included: the phone's roots each add their backend, their push,
  // their localhost links' way and what the device keeps as each starts, as
  // the desktop's window's root does below. The desktop's demo takes none
  // of it, as it reaches nothing outside the window, and both its roots
  // their window ([DesktopRoots]).
  final shared = [
    pcPresenceProvider.overrideWithValue(presence),
    // This PC's addresses, which Pair a phone's QR carries: Windows',
    // where the app forwards the phone's Wi-Fi (A308, A310), a Mac's
    // and a Linux PC's (S573).
    pcNetworkProvider.overrideWithValue(network),
    wifiForwardProvider.overrideWithValue(forward),
    systemNotificationsProvider.overrideWithValue(notifications),
    clockIconProvider.overrideWithValue(clockIcon),
    computerAwakeProvider.overrideWithValue(computerAwake),
    closedNoteProvider.overrideWithValue(switch (notifications) {
      final ClosedNote note => note,
      _ => null,
    }),
    closedToldFileProvider.overrideWithValue(ClosedToldFile.here()),
    linuxWebKitProvider.overrideWithValue(webKit),
    // WSL, which the foot asks whether it runs, and starts (A179).
    wslProvider.overrideWithValue(wsl),
    wslSetUpProvider.overrideWithValue(wslSetUp),
    wslFileProvider.overrideWithValue(wslFile),
    wslDistroAtStartProvider.overrideWithValue(wslDistro),
    signInStartProvider.overrideWithValue(signInStart),
    carriedServerProvider.overrideWithValue(carried),
    serverSetupProvider.overrideWithValue(setup),
    serverServiceProvider.overrideWithValue(service),
    // Whether the look as the app started found its server, which asks
    // WSL at once when it didn't (startup.md).
    serverFoundAtStartProvider.overrideWith((ref) => foundAtStart(ref, local)),
    installProvider.overrideWithValue(fromStore ?? bySparkle ?? install),
    installOfferProvider.overrideWithValue(offer),
    // A Mac's window, whose appearance its web views draw their pages
    // in, takes the theme too (A374).
    macAppearanceProvider.overrideWithValue(
      defaultTargetPlatform == TargetPlatform.macOS
          ? const MacAppearance()
          : null,
    ),
    // What's dragged from another app over a desktop's window (A541).
    systemDropsProvider.overrideWithValue(desktop ? ChannelDrops() : null),
  ];
  if (desktop) unawaited(clearOldDrops(DateTime.now()));
  final desktopKept = runtimes == null ? await kept.read() : null;
  runApp(
    FollowsHours(
      system: hours,
      child: ReducedMotion(
        system: motion,
        child: runtimes != null
            ? PhoneRoots(
                runtimes: runtimes,
                overrides: shared,
                child: const RuddrApp(),
              )
            // The window's root, and the demo's, which Try a demo opens from
            // a first start's stops (A402).
            : DesktopRoots(
                frame: frame,
                overrides: [
                  backendProvider.overrideWithValue(backend!),
                  // A desktop's web views reach its own localhost links, or,
                  // for a build that names its server, that server's (SPEC §14).
                  localhostHostProvider.overrideWith(
                    (ref) => localhostHostOf(ref, local: local, built: server),
                  ),
                  ...shared,
                  ...launched,
                  ...?desktopKept,
                ],
                child: const RuddrApp(),
              ),
      ),
    ),
  );
  // The runner leaves the window hidden for the app to show, where it
  // opens, once its first frame is drawn; or to leave closed.
  if (frame != null) {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await (closed ? frame.startClosed() : frame.show());
    // The Ruddr it takes the place of goes now, and leaves this one what waits
    // for the server, and the port it had your Wi-Fi's phones on.
    if (InstalledApp.takesPlace(given)) {
      await InstalledApp.tellUp(given);
      beforeGone.complete();
      await forward?.listenNow();
    }
  }
}
