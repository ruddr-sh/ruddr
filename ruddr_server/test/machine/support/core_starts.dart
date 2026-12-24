import 'dart:io';

import '../../server_start_test.dart' show StartedServer;
import '../../support/executables.dart' show writeExecutable;
import 'scratch_session.dart';

/// The start of hc's core as it ships, `hooks/start-core.sh`.
String get shippedStart => '${Directory.current.path}/hooks/start-core.sh';

/// Writes, at [path], a start of hc's core that runs the one that ships
/// with `--without-unit` (S232): a test's scratch core, which no systemd
/// user manager serves, is started anyway. The server never passes it.
Future<String> startWithoutUnit(String path) async {
  writeExecutable(
    path,
    '#!/bin/sh\n'
    "exec '$shippedStart' --without-unit \"\$@\"\n",
  );
  return path;
}

/// The development server ([StartedServer]) for [session] (S232), with
/// [start] as its hooks' `start-core.sh`, [files] in its folder, each a
/// text by its path there, and [environment] besides, in a
/// test's environment (`serverEnvironment`) with the session's home,
/// runtime and XDG folders, and its HC_SESSION, sh as its login shell, hc
/// named by RUDDR_HC, and none of this test's variables, nor HC_SOCKET: it
/// asks the session's socket, and starts a core there as the service
/// would.
Future<StartedServer> serverFor(
  ScratchSession session, {
  required String start,
  Map<String, String> environment = const {},
  Map<String, String> files = const {},
}) => StartedServer.start(
  carrying: const {},
  hcSession: session.environment,
  hooks: {'start-core.sh': start},
  files: files,
  environment: {
    'RUDDR_SHELL': '/bin/sh',
    'RUDDR_HC': ScratchSession.hc!,
    ...environment,
  },
);

/// What the app reads of [server]'s `coreAnswers` once it reads [wanted],
/// or the first it reads when [wanted] is null: through its
/// `machine.watch`, from a process of its own with no variable of this
/// test's but the app's token, as the app, on the client this package
/// resolves.
Future<bool?> appReadsCoreAnswers(StartedServer server, {bool? wanted}) async {
  final script = File('${server.folder}/core_answers.dart');
  if (!await script.exists()) await script.writeAsString(_coreAnswers);
  final packages = '${Directory.current.path}/.dart_tool/package_config.json';
  final run = await Process.run(
    Platform.resolvedExecutable,
    [
      '--packages=$packages',
      script.path,
      'http://127.0.0.1:${server.port}/',
      '${wanted ?? 'any'}',
    ],
    environment: {'APP_TOKEN': await server.appToken},
    includeParentEnvironment: false,
  );
  final read = '${run.stdout}'.trim();
  if (run.exitCode != 0) {
    throw StateError('the app read nothing: $read ${run.stderr}');
  }
  return switch (read) {
    'true' => true,
    'false' => false,
    _ => throw StateError('the app read "$read"'),
  };
}

/// The app's read of `coreAnswers`: the first value its watch gives that
/// is the one wanted, or any but null; "none" when 60 s pass first.
const _coreAnswers = r'''
import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final client = Client(args[0])
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  final wanted = args[1];
  try {
    final read = await client.machine
        .watch()
        .map((event) => event.machine?.coreAnswers)
        .firstWhere((value) => value != null && (wanted == 'any' || '$value' == wanted))
        .timeout(const Duration(seconds: 60), onTimeout: () => null);
    print(read ?? 'none');
  } finally {
    client.close();
  }
  exit(0);
}
''';
