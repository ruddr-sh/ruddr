import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart' show LaunchPaths;
import 'package:ruddr_server/src/agents/live_terminal.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_program.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show AccountException, LoginStatus;
import 'package:ruddr_server/src/machine/sign_ins.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/terminal_watch.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';

/// A server's sign-ins of new subscriptions (S351), on a fake hc whose
/// terminals the test ends, with the login folders in a scratch folder of
/// its own. Made before its server starts ([make]), so a test can leave
/// what a server before left; its server starts with [serverStarts].
final class SignInWorld {
  SignInWorld._(this.folder, this.core, this.terminals, this.gateway)
    : folders = LoginFolders('$folder/logins'),
      own = LoginFolders('$folder/sign-ins');

  /// A world whose server hasn't started: hc holds no terminal, and its
  /// gateway isn't connected. Its folders go after the test or group
  /// that made it.
  static Future<SignInWorld> make() async {
    final folder = await Directory.systemTemp.createTemp('sign-ins.');
    addTearDown(() => folder.delete(recursive: true));
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core);
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    addTearDown(gateway.stop);
    final world = SignInWorld._(folder.path, core, terminals, gateway);
    terminals.onRun = world.ran.add;
    return world;
  }

  /// Its scratch folder, the login folders' ([folders]) in it.
  final String folder;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final HcGateway gateway;

  /// Where its sign-ins make their folders: `logins` in [folder].
  final LoginFolders folders;

  /// Where its agents' own sign-ins make theirs (S580): `sign-ins` in
  /// [folder].
  final LoginFolders own;

  /// Whether each agent's own login reads in, by its kind, as its program
  /// would read it now (S580); one not named reads out. A test changes it
  /// as a login signs in.
  final ownIn = <AgentKind, bool>{};

  /// The agents whose own login's read fails now, as a read that timed
  /// out (S580): [ownIn] isn't read for them. A test changes it as the
  /// read works again.
  final ownFails = <AgentKind>{};

  /// How each of [ownFails]' reads fails.
  AccountException ownFailure = const AccountException('its read timed out');

  /// Its sign-ins, from [serverStarts].
  late final SignIns signIns;

  /// The subscriptions its server read as it started.
  late final Subscriptions subscriptions;

  /// Each terminal hc ran, by its address, in order.
  final ran = <String>[];

  /// Each file Grok's whoami was asked to read, in order, null for Main's.
  final whoamiAsked = <String?>[];

  /// Starts its server on [subscriptions], as they were read as it started,
  /// Grok's whoami reading a new login file in as the account [readsAs],
  /// or out for none, once [readsAfter] is done when given; Main's in as
  /// [mainReadsAs], or out for none; and each file of [filesReadAs] in as
  /// its account; each sign-in's launch through [paths], each agent's
  /// Main's home in [homes]: its sign-ins sweep what a stop left, then hc's
  /// gateway connects, and this waits for hc to have told it its
  /// terminals. Its sign-ins close after the test or group that started
  /// it.
  ///
  /// Its agents' own sign-ins (S580) sign in each agent [here], found as
  /// [paths] finds it, its own login read as [ownIn] and [ownFails] say,
  /// once [ownAfter] is done when given, those not read in read again
  /// [outEvery] after, its browser the hooks' `sign-in-page.sh`, and on a
  /// Mac when [onMac] says; how long one waits goes by [now], the wall's
  /// clock unless given.
  Future<void> serverStarts(
    Subscriptions subscriptions, {
    required String? readsAs,
    Future<void>? readsAfter,
    String? mainReadsAs,
    Map<String, String> filesReadAs = const {},
    LaunchPaths paths = const LaunchPaths(),
    Map<AgentKind, String> homes = const {},
    Set<AgentKind> here = const {},
    Future<void>? ownAfter,
    Duration outEvery = const Duration(seconds: 15),
    bool onMac = false,
    DateTime Function()? now,
  }) async {
    this.subscriptions = subscriptions;
    signIns = SignIns(
      gateway: gateway,
      subscriptions: subscriptions,
      folders: folders,
      status: (kind, {file}) async {
        whoamiAsked.add(file);
        final known = file == null || filesReadAs.containsKey(file);
        if (!known && readsAfter != null) await readsAfter;
        final account = file == null
            ? mainReadsAs
            : filesReadAs[file] ?? readsAs;
        return LoginStatus(loggedIn: account != null, account: account);
      },
      sizes: TerminalSizes(gateway),
      stopWait: const Duration(milliseconds: 200),
      paths: paths,
      homes: homes,
      own: own,
      opener: '${Directory.current.path}/hooks/sign-in-page.sh',
      signedIn: (kind) async {
        if (ownAfter != null) await ownAfter;
        if (ownFails.contains(kind)) {
          throw ownFailure;
        }
        return ownIn[kind] ?? false;
      },
      isHere: here.contains,
      onMac: onMac,
      outEvery: outEvery,
      signingEvery: const Duration(milliseconds: 20),
      screenEvery: const Duration(milliseconds: 10),
      now: now,
    );
    addTearDown(signIns.close);
    await signIns.sweep();
    gateway.start();
    await until(() => gateway.synced, what: 'hc\'s terminals');
  }

  /// Has hc tell each view that attaches a terminal its size, [cols] ×
  /// [rows], as hc does once a view sized it: hc's own terminals here
  /// never change their size.
  void hcTellsSize(int cols, int rows) => core.afterReply['terminal.attach'] = [
    HcFrame(
      FakeTerminals.attachChannel,
      HcFrameKind.resize,
      (ByteData(4)
            ..setUint16(0, cols, Endian.little)
            ..setUint16(2, rows, Endian.little))
          .buffer
          .asUint8List(),
    ),
  ];

  /// Opens a sign-in of Grok's in a view of [cols] × [rows], 120 × 40
  /// unless given, closed after the test or group that opened it, and
  /// waits for hc to run its terminal and the view to watch it: the view
  /// and that terminal's address. It opens [through] the endpoint when
  /// given, else through the server's sign-ins.
  Future<({TerminalWatch view, String address})> opens({
    Stream<TerminalEvent> Function(Stream<TerminalView> view)? through,
    int cols = 120,
    int rows = 40,
  }) async {
    final before = ran.length;
    final view = TerminalWatch.sized(
      through ?? (view) => signIns.signIn(AgentKind.grok, view),
    )..size(cols, rows);
    addTearDown(view.close);
    await until(() => ran.length > before, what: 'the sign-in\'s terminal');
    final address = ran[before];
    await until(
      () => core.calls.any(
        (call) =>
            call.$1 == 'terminal.attach' &&
            call.$2['terminal'] == address &&
            call.$2['observe'] == true,
      ),
      what: 'the view watching $address',
    );
    return (view: view, address: address);
  }

  /// The `terminal.run` hc ran [address] by.
  Map<String, Object?> runOf(String address) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.run') params,
  ][ran.indexOf(address)];

  /// The login file [address]'s run named in Grok's variable.
  String loginOf(String address) =>
      (runOf(address)['env']! as Map)[GrokProgram.loginFileVariable] as String;

  /// Has [address]'s login write as `grok login` does once you signed in
  /// (grok/c3): its file where Grok's variable names, its two locks and a
  /// sign-in page beside it, each made up.
  Future<void> loginWrites(String address) async {
    final file = loginOf(address);
    await File(file).writeAsString('{"made":"up"}');
    await File('$file.lock').writeAsString('{"pid":4242}');
    await File('$file.commit.lock').writeAsString('');
    await File(
      '${File(file).parent.path}/sign-in-page.json',
    ).writeAsString('{"page":"made-up"}');
  }

  /// Ends [address]'s program, as `grok login` exits: hc tells its end, to
  /// its server and to its viewers.
  void programEnds(String address) {
    terminals.exit(address, exitCode: 0);
    final end = Uint8List.fromList(
      utf8.encode(jsonEncode({'reason': 'exited', 'exit_code': 0})),
    );
    core.subscribers.single.pushFrames([
      HcFrame(FakeTerminals.attachChannel, HcFrameKind.close, end),
      HcFrame(FakeTerminals.sizingChannel, HcFrameKind.close, end),
    ]);
  }

  /// Grok's subscription folders: those [folders] made, each by its path.
  List<String> get grokFolders {
    final grok = Directory(folders.of(AgentKind.grok));
    if (!grok.existsSync()) return const [];
    return [for (final entry in grok.listSync()) entry.path]..sort();
  }

  /// Leaves in hc, before its server starts, the terminal at [address]
  /// that hc made at [createdMs], running [argv] with [labels].
  void leftRunning(
    String address, {
    required List<String> argv,
    required Map<String, String> labels,
    required int createdMs,
  }) {
    terminals.records[address] = {
      ...terminalRecord(address, labels: labels),
      'argv': argv,
      'created_ms': createdMs,
    };
    core.terminals = terminals.records.values.toList();
  }

  /// Has [address]'s own login open its page [page] through [door], as an
  /// agent's login does, `BROWSER` or `xdg-open`, with its run's
  /// environment (S580's probe): the browser it was given runs.
  Future<void> loginOpens(
    String address,
    String page, {
    required String door,
  }) async {
    final env = (runOf(address)['env']! as Map).cast<String, String>();
    final browser = door == 'BROWSER'
        ? env['BROWSER']!
        : '${env[SignIns.binVariable]}/$door';
    final opened = await Process.run(browser, [page], environment: env);
    if (opened.exitCode != 0) {
      throw StateError('$door didn\'t take $page: ${opened.stderr}');
    }
  }

  /// The files under the agents' own sign-ins' folder, each by its path
  /// there: none once each sign-in ended.
  List<String> get ownFiles {
    final root = Directory(own.root);
    if (!root.existsSync()) return const [];
    return [
      for (final entry in root.listSync(recursive: true, followLinks: false))
        if (entry is! Directory) entry.path.substring(root.path.length + 1),
    ]..sort();
  }

  /// The hc calls the server made of [address], by their method, in order.
  List<String> callsOf(String address) => [
    for (final (method, params) in core.calls)
      if (params['terminal'] == address) method,
  ];
}
