import 'dart:io';

import 'package:ruddr_server/server.dart';
import 'package:ruddr_server/src/machine/machine_check.dart';
import 'package:ruddr_server/src/units/land_runner.dart';

/// Starts the server. `--mode development` (the default) serves on
/// 127.0.0.1:8740. With `--check`, it serves nothing: it prints the
/// installer's check (S139; [machineCheck]) and ends. With
/// `--land-run` first, it runs a land's command as its runner (S164;
/// [runLand]) and ends with its exit.
Future<void> main(List<String> args) async {
  if (args.firstOrNull == landRunArgument) exit(await runLand(args.sublist(1)));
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
