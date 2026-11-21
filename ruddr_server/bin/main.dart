import 'dart:io';

import 'package:ruddr_server/server.dart';
import 'package:ruddr_server/src/machine/machine_check.dart';

/// Starts the server. `--mode development` (the default) serves on
/// 127.0.0.1:8740. With `--check`, it serves nothing: it prints the
/// installer's check (S139; [machineCheck]) and ends.
Future<void> main(List<String> args) async {
  if (args.contains(checkArgument)) {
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
