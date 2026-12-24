import 'dart:convert';
import 'dart:io';

import '../../server_start_test.dart' show StartedServer;

/// What the app read of the machine ([appReadsMachine]).
typedef MachineRead = ({
  bool? coreAnswers,
  String? coreFailure,
  String? adding,
  String? failed,
  List<String> missing,
});

/// What the app reads of [server]'s machine once a reading holds [until]
/// (S580): `core` for hc's core answering and nothing being added,
/// `coreSilent` for hc here, its core not answering and nothing being added,
/// `failed` for an add that failed, `adding` for one under way, `any` for
/// the first reading. Read through its `machine.watch`, from a process of
/// its own with no variable of this test's but the app's token, as the
/// app, on the client this package resolves: its core's answer, why
/// it didn't start, what's being added, and what's missing, by name. Its token is [token], as a
/// server started again keeps it, else [server]'s app's.
Future<MachineRead> appReadsMachine(
  StartedServer server, {
  required String until,
  String? token,
}) async {
  final read =
      jsonDecode(await _run(server, ['read', until], token: token)) as Map;
  return (
    coreAnswers: read['coreAnswers'] as bool?,
    coreFailure: read['coreFailure'] as String?,
    adding: read['adding'] as String?,
    failed: read['failed'] as String?,
    missing: (read['missing'] as List).cast<String>(),
  );
}

/// Has the app add [what] to [server]'s machine (S580; `machine.add`), as
/// [appReadsMachine] reads it: `ok`, or the refusal's kind and words.
Future<String> appAdds(StartedServer server, String what) =>
    _run(server, ['add', what]);

Future<String> _run(
  StartedServer server,
  List<String> arguments, {
  String? token,
}) async {
  final script = File('${server.folder}/first_minutes_app.dart');
  if (!await script.exists()) await script.writeAsString(_app);
  final packages = '${Directory.current.path}/.dart_tool/package_config.json';
  final run = await Process.run(
    Platform.resolvedExecutable,
    [
      '--packages=$packages',
      script.path,
      'http://127.0.0.1:${server.port}/',
      ...arguments,
    ],
    environment: {'APP_TOKEN': token ?? await server.appToken},
    includeParentEnvironment: false,
  );
  final said = '${run.stdout}'.trim();
  if (run.exitCode != 0) {
    throw StateError('the app read nothing: $said ${run.stderr}');
  }
  return said;
}

/// The app's side: `add <what>`, or `read <until>`, the first reading of
/// its watch that holds it, as JSON, failing once 90 s pass first.
const _app = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final client = Client(args[0])
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    if (args[1] == 'add') {
      try {
        await client.machine.add(args[2]);
        print('ok');
      } on AgentException catch (error) {
        print('${error.kind.name}: ${error.message}');
      }
      return;
    }
    final until = args[2];
    bool holds(Machine machine) => switch (until) {
      'core' => machine.coreAnswers == true && machine.adding == null,
      'coreSilent' => machine.coreAnswers == false && machine.adding == null
          && !(machine.missing ?? []).any((gap) => gap.what == 'hc'),
      'failed' => machine.adding?.failed != null,
      'adding' => machine.adding != null && machine.adding?.failed == null,
      _ => true,
    };
    final read = await client.machine
        .watch()
        .map((event) => event.machine)
        .where((machine) => machine != null)
        .cast<Machine>()
        .firstWhere(holds)
        .timeout(const Duration(seconds: 90));
    print(jsonEncode({
      'coreAnswers': read.coreAnswers,
      'coreFailure': read.coreFailure,
      'adding': read.adding?.what,
      'failed': read.adding?.failed,
      'missing': [for (final gap in read.missing ?? <MachineGap>[]) gap.what],
    }));
  } finally {
    client.close();
  }
  exit(0);
}
''';
