@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart'
    show Client, DevicePlatform, RolesEventKind;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/server_process.dart';

/// The server reads its roles from the roles/ folder beside its hooks, in
/// the folder it runs from: the checkout's, or the service's (SPEC §19).
void main() {
  group('Given a server run from a folder whose roles/ holds a reviewer,', () {
    late Directory scratch;
    late _Server server;

    setUpAll(() async {
      scratch = await Directory.systemTemp.createTemp('server_roles.');
      addTearDown(() => scratch.delete(recursive: true));
      await Directory('${scratch.path}/roles').create();
      await File('${scratch.path}/roles/reviewer.md').writeAsString(
        '---\nagent: codex\nmodel: gpt-6-astra\neffort: xhigh\n---\n'
        'You review the change named below.\n',
      );
      server = await _Server.start(scratch.path);
      addTearDown(server.stop);
    });

    test(
      'when the app lists the roles for New chat\'s chip, '
      'then it gets that reviewer, with what it runs.',
      () async {
        final listed = await server.call('roles', 'list');

        expect(
          [
            for (final role in listed as List<Object?>)
              if (role case {
                'name': final name,
                'agent': final agent,
                'model': final model,
                'effort': final effort,
              })
                (name, agent, model, effort),
          ],
          [('reviewer', 'codex', 'gpt-6-astra', 'xhigh')],
          reason: server.output,
        );
      },
    );

    test(
      'when the app watches the roles and an agent then writes the reviewer\'s instructions, '
      'then the app is told to read them, as it starts and again (A569).',
      () async {
        final app = Client(server.address)
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(app.close);
        final told = <RolesEventKind>[];
        final watch = app.roles.watch().listen((event) => told.add(event.kind));
        addTearDown(watch.cancel);
        await until(() => told.isNotEmpty, what: 'the watch\'s start');

        await File('${scratch.path}/roles/reviewer.md').writeAsString(
          '---\nagent: codex\nmodel: gpt-6-astra\neffort: xhigh\n---\n'
          'You review the change named below, twice.\n',
        );
        await until(() => told.length > 1, what: 'the write');

        expect(told, [RolesEventKind.changed, RolesEventKind.changed]);
      },
    );
  });
}

/// The compiled server ([compiledServer]) run from [directory], with the
/// package's development configuration and migrations, a fresh database,
/// a scratch HOME, no hc core and no Codex, on a port it bound itself.
final class _Server {
  _Server._(this._process, this._port, this._output);

  final Process _process;
  final int _port;
  final StringBuffer _output;

  /// Where the app's client reaches it.
  String get address => 'http://127.0.0.1:$_port/';

  /// What the server printed so far, for failure messages.
  String get output => '$_output';

  static Future<_Server> start(String directory) async {
    final package = Directory.current.path;
    await Directory('$directory/config').create();
    await File(
      '$package/config/development.yaml',
    ).copy('$directory/config/development.yaml');
    await Link('$directory/migrations').create('$package/migrations');
    final process = await Process.start(
      await compiledServer(),
      ['--mode', 'development', '--apply-migrations'],
      workingDirectory: directory,
      environment: {
        ...serverEnvironment(directory),
        // Nor any Codex: the role's model is named as its file names it,
        // never by a list this machine's Codex gives, read while the app
        // claims its token (S446).
        'RUDDR_CODEX': '$directory/no-codex',
      },
      includeParentEnvironment: false,
    );
    final output = StringBuffer();
    process.stdout.transform(systemEncoding.decoder).listen(output.write);
    process.stderr.transform(systemEncoding.decoder).listen(output.write);
    try {
      final port = (await untilListening(
        process,
        output: output.toString,
      )).single;
      final server = _Server._(process, port, output);
      await server._untilReady();
      return server;
    } on Object {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      rethrow;
    }
  }

  Future<void> _untilReady() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 1);
    try {
      final deadline = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(deadline)) {
        try {
          final request = await client.get('127.0.0.1', _port, '/readyz');
          final response = await request.close();
          await response.drain<void>();
          if (response.statusCode == HttpStatus.ok) return;
        } on SocketException {
          // Not serving yet.
        } on HttpException {
          // A server still starting can take the connection and close it
          // before it answers.
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      throw StateError('The server was not ready in 60 s:\n$output');
    } finally {
      client.close(force: true);
    }
  }

  Future<String>? _appToken;

  /// The token of the app paired with it as yours is (S269): the open
  /// claim, taken at the first call, which every call carries (S446).
  Future<String> get appToken => _appToken ??= () async {
    final client = Client(address);
    try {
      return (await client.pairing.claimWithKeys(
        DevicePlatform.windows,
        null,
      )).token;
    } finally {
      client.close();
    }
  }();

  /// Calls [endpoint]'s [method] with no arguments, as the app's client
  /// does, with its token, and returns the decoded answer.
  Future<Object?> call(String endpoint, String method) async {
    final client = HttpClient();
    try {
      final request = await client.post(
        '127.0.0.1',
        _port,
        '/$endpoint/$method',
      );
      request.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${await appToken}');
      request.write('{}');
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          '$endpoint.$method answered ${response.statusCode}: '
          '$body\n$output',
        );
      }
      return jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }

  Future<void> stop() async {
    _process.kill(ProcessSignal.sigterm);
    await _process.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _process.kill(ProcessSignal.sigkill);
        return _process.exitCode;
      },
    );
  }
}
