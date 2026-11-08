import 'package:command_server/server.dart';

/// Starts the server. `--mode development` (the default) serves on
/// 127.0.0.1:8740.
Future<void> main(List<String> args) async {
  await run(args);
}
