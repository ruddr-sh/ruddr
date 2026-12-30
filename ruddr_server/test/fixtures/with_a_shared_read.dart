import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:ruddr_server/src/one_zone.dart';
import 'package:serverpod/serverpod.dart' show MethodConnector;

import 'whole_file.dart';

/// The server's own start, on the system `TEST_OS` names (on_a_system.dart), with
/// New project's folders one read that whoever asks for them shares, as a chat's
/// map is (S971): begun by who asks first, and under way until `fails` is in the
/// server's folder, or the server is told to stop, when it fails.
///
/// How many wait for it is in `joined`, written whole as each does. The server
/// itself, as one of its own services does, asks for it once `asks` is there, and
/// writes the kind of error it hears to `told`. `shared` is written once all that
/// stands.
Future<void> main(List<String> args) async {
  final pod = await server.run(
    args,
    os: MachineOs.values.byName(Platform.environment['TEST_OS']!),
    root: 'system',
  );
  final read = _SharedRead();
  // The Wi-Fi's server has the same connector as the API's.
  pod.endpoints.connectors['projects']!.methodConnectors['folders'] =
      MethodConnector(
        name: 'folders',
        params: const {},
        call: (_, _) => read.folders(),
      );
  serverZone.run(() => unawaited(_asks(read)));
  await writeWhole('shared', '');
}

/// Has the server itself ask for [read] once it's told to.
Future<void> _asks(_SharedRead read) async {
  await _there('asks');
  try {
    await read.folders();
  } on AgentException catch (error) {
    await writeWhole('told', error.kind.name);
  }
}

final class _SharedRead {
  Future<List<ProjectFolder>>? _reading;
  var _joined = 0;

  Future<List<ProjectFolder>> folders() {
    final reading = _reading ??= _fails();
    unawaited(writeWhole('joined', '${++_joined}'));
    return reading;
  }

  static Future<List<ProjectFolder>> _fails() async {
    await Future.any([_there('fails'), ProcessSignal.sigterm.watch().first]);
    throw AgentException(
      kind: AgentErrorKind.unavailable,
      message: 'the folders can\'t be read now',
    );
  }
}

/// Done once [file] is in the server's folder.
Future<void> _there(String file) async {
  while (!File(file).existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
