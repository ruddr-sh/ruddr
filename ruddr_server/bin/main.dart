import 'dart:io';

import 'package:ruddr_server/server.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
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
/// ends. With `--land-run`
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
  await run(args);
}
