import 'dart:io';

import 'package:ruddr_client/local_server.dart' show installedDataFolder;
import 'package:ruddr_server/server.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart'
    show agentHomesIn, leaveAgentHomes, leaveAgentsArgument;
import 'package:ruddr_server/src/backups/kept_once.dart';
import 'package:ruddr_server/src/backups/way_back.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/machine/carried_server.dart';
import 'package:ruddr_server/src/machine/data_fill.dart';
import 'package:ruddr_server/src/machine/machine_check.dart';
import 'package:ruddr_server/src/units/land_runner.dart';

/// Starts the server. `--mode development` (the default) serves on
/// 127.0.0.1:8740. With `--check`, it serves nothing: it prints the
/// installer's check (S139; [machineCheck]) and ends. With
/// `--fill-roles <data folder>`, run in a bundle's folder, it fills that
/// folder's roles and team.yaml from the bundle for install.sh (S282;
/// [fillRoles]), prints what it couldn't, and ends. With
/// `--keep-grok-sdk <data folder>`, it keeps the SDK an earlier install
/// holds there, for install.sh too (S575; [GrokSdk.keepInstalled]), and
/// ends. With `--answers <data folder>`, it ends well once the server there
/// answers, and with `--update-room <data folder>`, it prints why the disk has
/// no room for the copy an update keeps, both for install.sh too (S814;
/// [WayBack]). With `--put-kept <unpacked> <backups folder>`, it puts back
/// what a backup keeps beside it, for restore.sh (S841; [putKeptBack]). With
/// `--leave-agents`, it takes Ruddr's own lines out of the agents' files for
/// uninstall.sh (L709; [leaveAgentHomes]), prints what it did, and ends. With
/// `--land-run`
/// first, it runs a land's command as its runner (S164; [runLand]) and ends
/// with its exit. With `--starts` alone, [run] makes it the server's
/// spawner (S546), until its stdin ends.
Future<void> main(List<String> args) async {
  if (args.firstOrNull == landRunArgument) exit(await runLand(args.sublist(1)));
  if (args case [fillRolesArgument, final folder]) {
    final failed = await fillRoles(
      from: Directory.current.absolute.path,
      to: folder,
      log: (message) => stderr.writeln('fill: $message'),
    );
    failed.forEach(stdout.writeln);
    await stdout.flush();
    exit(0);
  }
  if (args case [keepGrokSdkArgument, final folder]) {
    await GrokSdk.keepInstalled(folder, log: stderr.writeln);
    await stderr.flush();
    exit(0);
  }
  if (args case [leaveAgentsArgument]) {
    final environment = Platform.environment;
    await leaveAgentHomes(
      agentHomesIn(environment, environment['HOME']),
      stdout.writeln,
    );
    await stdout.flush();
    exit(0);
  }
  if (args case [answersArgument, final folder]) {
    final within = answerWithinOf(Platform.environment);
    exit(await answersIn(folder, within: within) ? 0 : 1);
  }
  if (args case [updateRoomArgument, final folder]) {
    final why = await WayBack(
      database: '$folder/ruddr.db',
      server: Directory.current.absolute,
    ).room(installs: true);
    if (why != null) stdout.writeln(why);
    await stdout.flush();
    exit(0);
  }
  if (args case [backOnDataArgument, final build]) {
    final why = await whyNotBackOnData(build);
    if (why != null) stdout.writeln(why);
    await stdout.flush();
    exit(0);
  }
  if (args case [putKeptArgument, final unpacked, final backups]) {
    final why = await putKeptBack(unpacked: unpacked, backups: backups);
    if (why != null) stdout.writeln(why);
    await stdout.flush();
    exit(why == null ? 0 : 1);
  }
  if (args.contains(checkArgument)) {
    // Its server folder is where it runs, as the server's is: install.sh
    // enters the bundle's to run it.
    final lines = await machineCheck(
      environment: Platform.environment,
      serverFolder: Directory.current.absolute.path,
    );
    lines.forEach(stdout.writeln);
    await stdout.flush();
    exit(0);
  }
  try {
    await run(args);
  } on Object catch (error, stack) {
    // The Mac app can't tell its server that ended as it started from one
    // that's away, so the server says it (S814). Any other says it in its
    // log alone.
    final folder = installedDataFolder(Platform.environment);
    if (!CarriedServer.startedBy(args) || folder == null) rethrow;
    stderr.writeln('server: it ended as it started: $error\n$stack');
    await sayNotStarted(
      folder,
      'it ended as it started, and its log says why: '
      '${CarriedServer.logIn('~')}',
    );
    await stderr.flush();
    exit(1);
  }
}
