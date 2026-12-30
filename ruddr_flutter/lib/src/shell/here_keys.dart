import 'package:ruddr_client/local_server.dart'
    show hereKeyFileName, hereKeyIn, installedDataFolder;

import 'programs.dart' show answersWithin;
import 'wsl.dart';

/// Where the key may be by which this computer's server knows a call of the
/// account it runs in from another account's (S956), the likeliest first: each
/// is read by its call, as the server wrote it at its last start, and gives
/// null where there's none, as for a server from before it, or none that can
/// be read. One after another is read only once those before it gave none, or
/// one that's refused.
typedef HereKeys = Future<List<Future<String?> Function()>> Function();

/// The key a Mac's or a Linux PC's server keeps, in the data folder of an
/// installed one, which [environment] names.
HereKeys hereKeysHere(Map<String, String> environment, {bool? macOS}) =>
    () async => [
      if (installedDataFolder(environment, macOS: macOS) case final folder?)
        () async => hereKeyIn(folder),
    ];

/// The key a Windows PC's server keeps in its Linux, read through [wsl], which
/// no other account of Windows has yours by: in the distro [named], the one
/// its server last named, first, then in each other that runs. None is started
/// for it: the server that asks for the key runs. One that doesn't answer has
/// none.
HereKeys hereKeysInWsl(Wsl wsl, {required Future<String?> Function() named}) =>
    () async {
      final last = await named();
      final Set<String> running;
      try {
        running = await wsl.running();
      } on WslFailed {
        return const [];
      }
      return [
        for (final distro in [
          if (running.contains(last)) last!,
          ...running.where((distro) => distro != last),
        ])
          () => _keyIn(wsl, distro),
      ];
    };

Future<String?> _keyIn(Wsl wsl, String distro) async {
  try {
    final ran = await wsl.exec(distro, const [
      'sh',
      '-c',
      'cat "\${XDG_DATA_HOME:-\$HOME/.local/share}/ruddr/$hereKeyFileName"',
    ], within: answersWithin);
    return ran == null || ran.code != 0 ? null : firstLineOf(ran.out);
  } on WslFailed {
    return null;
  }
}
