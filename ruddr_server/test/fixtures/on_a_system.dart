import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/machine/this_machine.dart';

/// The server's own start on the system a test gives (S573), so that what it
/// does on a Mac, on a Linux PC and in WSL alone, as answering your network
/// itself, runs on any of them, through the server's own wiring: `TEST_OS`,
/// `macOS` or `linux`, its system's own files under its folder's `system`.
Future<void> main(List<String> args) => server.run(
  args,
  os: MachineOs.values.byName(Platform.environment['TEST_OS']!),
  root: 'system',
);
