/// Where Ruddr's server on this machine keeps its data and the port it
/// serves on (S137; platform.md, What every machine needs): the one rule the
/// server writes them by, and its agents' CLI and the app's local connection
/// read them by; and how the app finds the server where it can't read them
/// (A121). Apart from the client's main library, as it reads `dart:io`.
library;

import 'dart:async';
import 'dart:io';

import 'ruddr_client.dart';

/// The ports the server takes the first free one of: the API's, the
/// insights' and the web's (SPEC §14), on 127.0.0.1 alone. Serverpod's
/// defaults, 8080 to 8082, are other projects'.
const serverPorts = [8740, 8741, 8742];

/// The file in the data folder that holds the port the server serves on, a
/// number on one line.
const portFileName = 'port';

/// The file in the data folder that says, on one line, why the server there
/// couldn't start (S814); none once it has.
const notStartedFileName = 'not-started';

/// Why the server in [folder] couldn't start, as it last said there; null
/// when it has since, or never said.
String? whyNotStartedIn(String folder) {
  try {
    final why = File('$folder/$notStartedFileName').readAsStringSync().trim();
    return why.isEmpty ? null : why;
  } on FileSystemException {
    return null;
  }
}

/// The data folder an installed server keeps its database, its files and
/// its port in: `ruddr` in XDG's data folder on Linux, `$XDG_DATA_HOME`
/// when it's an absolute path, else `~/.local/share`; `Ruddr` in
/// `~/Library/Application Support` on macOS ([macOS], this machine's when
/// it isn't given). Null with no home in [environment] to start from.
String? installedDataFolder(Map<String, String> environment, {bool? macOS}) {
  final home = environment['HOME'] ?? '';
  if (macOS ?? Platform.isMacOS) {
    return home.isEmpty ? null : '$home/Library/Application Support/Ruddr';
  }
  // XDG's rule: a relative path in its variable is no path.
  final data = environment['XDG_DATA_HOME'] ?? '';
  if (data.startsWith('/')) return '$data/ruddr';
  return home.isEmpty ? null : '$home/.local/share/ruddr';
}

/// The port the server in [folder] wrote it serves on; null when it wrote
/// none there, or what's there is no port.
int? portIn(String folder) {
  final String text;
  try {
    text = File('$folder/$portFileName').readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final port = int.tryParse(text.trim());
  return port != null && port > 0 && port < 65536 ? port : null;
}

/// The file in an installed server's data folder that holds the key it wrote
/// as it started (S956), which you alone can read.
const hereKeyFileName = 'here.key';

/// The key the server in [folder] wrote as it started, by which it knows a
/// call of the account it runs in from another's of this computer (S956):
/// what a call that takes no other token from here carries as its own. Null
/// where there's none, as a server's from before it, or one that can't be
/// read.
String? hereKeyIn(String folder) {
  try {
    final key = File('$folder/$hereKeyFileName').readAsStringSync().trim();
    return key.isEmpty ? null : key;
  } on FileSystemException {
    return null;
  }
}

/// The address of Ruddr's server for a caller with [environment], ending in
/// `/`: `RUDDR_SERVER` when it's set; else the server installed on this
/// machine, at the port it wrote in its data folder
/// ([installedDataFolder]); else `http://localhost:8740/`.
String localServerAddress(Map<String, String> environment, {bool? macOS}) {
  final named = environment['RUDDR_SERVER'] ?? '';
  if (named.isNotEmpty) return named.endsWith('/') ? named : '$named/';
  final folder = installedDataFolder(environment, macOS: macOS);
  final port = (folder == null ? null : portIn(folder)) ?? serverPorts.first;
  return 'http://localhost:$port/';
}

/// How long an ask of a server waits for its answer, where nothing says that
/// anybody is there: one that isn't busy answers within a few milliseconds.
const findWithin = Duration(seconds: 2);

/// How long [findLocalServer] waits for each port to answer (S942): as long as
/// the app gives a server that says nothing before it tells you it can't reach
/// it (`Reach.lostAfter`), since a busy one can take many seconds. A port with
/// nobody on it holds the look no longer than its refusal takes: at once on
/// Linux and macOS, and some 2 s on Windows.
const lookWithin = Duration(seconds: 10);

/// Whether the server at [address] answers as Ruddr's within [within]: its
/// `ruddr.identify` names it `ruddr` (A121). One that answers otherwise,
/// fails or doesn't answer in time is another, or none. A port with no server
/// on it refuses at once, however long [within] is, so one ask that waits
/// tells a busy server from none (S942). It ends early, with no answer, once
/// [unless] is done.
Future<bool> answersAsRuddr(
  Uri address, {
  Duration within = findWithin,
  Future<void>? unless,
}) async {
  final client = Client('$address', connectionTimeout: within);
  try {
    final name = await Future.any<String?>([
      client.ruddr.identify(),
      if (unless != null) unless.then((_) => null),
    ]).timeout(within);
    return name == 'ruddr';
  } catch (_) {
    return false;
  } finally {
    client.close();
  }
}

/// Ruddr's server on this machine, for an app that names none (A121):
/// localhost at the port the server wrote in its data folder
/// ([installedDataFolder]), when [readsFolder] and it wrote one there; else
/// at the first of [ports], in their order, that answers as Ruddr's
/// ([answersAsRuddr]), all of them asked at once; null when none does. Once a
/// later one answered, those before it have [findWithin] more, at most.
Future<Uri?> findLocalServer(
  Map<String, String> environment, {
  bool readsFolder = true,
  bool? macOS,
  List<int> ports = serverPorts,
  Duration within = lookWithin,
}) async {
  Uri at(int port) => Uri.parse('http://localhost:$port/');
  if (readsFolder) {
    final folder = installedDataFolder(environment, macOS: macOS);
    if (folder != null) {
      if (portIn(folder) case final port?) return at(port);
    }
  }
  return firstAnswering(
    [for (final port in ports) at(port)],
    within: within,
    ahead: findWithin,
  );
}

/// The first of [addresses], in their order, that answers as Ruddr's
/// ([answersAsRuddr], or as [answers] tells) within [within], all of them
/// asked at once; null when none does: this machine's ports (A121), or a
/// phone's ways into its PC, the Wi-Fi's then the tailnet's (A309). With
/// [ahead], once a later one answered, it waits that long at most for
/// those before it, then takes the first that answered by then: a phone
/// away from its Wi-Fi takes the tailnet's without waiting out the Wi-Fi's
/// [within] (A315).
Future<Uri?> firstAnswering(
  List<Uri> addresses, {
  Duration within = findWithin,
  Duration? ahead,
  Future<bool> Function(Uri address, {Duration within}) answers =
      answersAsRuddr,
}) {
  final heard = List<bool?>.filled(addresses.length, null);
  final look = Completer<Uri?>();
  Timer? waitingAhead;
  Uri? firstHeard() => [
    for (final (index, answered) in heard.indexed)
      if (answered == true) addresses[index],
  ].firstOrNull;
  void take(Uri? address) {
    if (look.isCompleted) return;
    waitingAhead?.cancel();
    look.complete(address);
  }

  void weigh() {
    final unheard = heard.indexOf(null);
    final first = firstHeard();
    if (first != null &&
        (unheard == -1 || addresses.indexOf(first) < unheard)) {
      return take(first);
    }
    if (unheard == -1) return take(null);
    if (first != null && ahead != null) {
      waitingAhead ??= Timer(ahead, () => take(firstHeard()));
    }
  }

  for (final (index, address) in addresses.indexed) {
    unawaited(
      answers(address, within: within).then((answered) {
        heard[index] = answered;
        weigh();
      }),
    );
  }
  weigh();
  return look.future;
}
