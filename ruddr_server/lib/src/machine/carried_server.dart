import 'dart:io';

import 'package:ruddr_client/local_server.dart';

import 'data_fill.dart';
import 'server_log.dart';

/// The server the Mac app carries, as its LaunchAgent starts it (S308;
/// platform.md, *The app sets up its own server at its first start*): the
/// bundle build_bundle.sh makes, in the app's `Contents/Resources/server`,
/// which the app registers through ServiceManagement. Its plist,
/// `sh.ruddr.server.plist` in the app, can name no folder of yours, as
/// it's the same for everyone, so the server, started with [argument],
/// finds them itself before anything else:
///
/// - **Its log**, `~/Library/Logs/Ruddr/server.log` ([logIn]): its output
///   and errors go there, rolled as S277's are (ServerLog).
/// - **Its data folder** (installedDataFolder), which it runs in, as S277's
///   plist made it, and which it fills from the build it is part of
///   (DataFill): the agents' CLI goes in `~/.local/bin/ruddr`.
///
/// Serverpod drops every argument when one of them is one it doesn't know,
/// `--mode production` with them, so [argument] is taken out first
/// ([serverpodArguments]).
abstract final class CarriedServer {
  /// The argument the Mac app's LaunchAgent starts the server with.
  static const argument = '--from-app';

  /// Whether [args] start the server the app carries.
  static bool startedBy(List<String> args) => args.contains(argument);

  /// [args] without [argument], for Serverpod.
  static List<String> serverpodArguments(List<String> args) => [
    for (final arg in args)
      if (arg != argument) arg,
  ];

  /// The build the server run as [executable] is part of: its
  /// `bundle/bin/main` is in it.
  static String buildOf(String executable) =>
      File(executable).parent.parent.parent.path;

  /// The LaunchAgent's job, as its plist names it.
  static const job = 'sh.ruddr.server';

  /// The agents' CLI in [home], which [start] puts there and which goes with
  /// the app (AppGone).
  static String cliIn(String home) => '$home/.local/bin/ruddr';

  /// The log in [home].
  static String logIn(String home) => '$home/Library/Logs/Ruddr/server.log';

  /// Starts the server the app carries, run as [executable] with
  /// [environment]: its output goes to its log, it runs in its data folder,
  /// and fills that from its build. Returns false when [environment] names
  /// no home, so there's no data folder, which [log] says.
  static Future<bool> start({
    required Map<String, String> environment,
    required String executable,
    required void Function(String message) log,
  }) async {
    final home = environment['HOME'] ?? '';
    final folder = installedDataFolder(environment);
    if (home.isEmpty || folder == null) {
      log('the app started the server with no HOME, so it has no data folder');
      return false;
    }
    final path = logIn(home);
    try {
      await Directory(File(path).parent.path).create(recursive: true);
      if (outputTo(path)) {
        ServerLog(path, log: (message) => log('log: $message')).start();
      }
    } on FileSystemException catch (error) {
      log('its log, $path, couldn\'t be made: ${error.message}');
    }
    await Directory(folder).create(recursive: true);
    Directory.current = folder;
    await DataFill(
      from: buildOf(executable),
      to: folder,
      cli: cliIn(home),
      log: (message) => log('fill: $message'),
    ).fill();
    return true;
  }
}
