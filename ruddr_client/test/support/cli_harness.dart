import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Runs the same native entry points the install builds, in a clean process.
/// Every invocation gets a loopback fake on a free port and its own requests.
final class CliHarness {
  CliHarness._(this.folder, this._bin);

  /// A scratch folder of the test file's own, gone at [close].
  final Directory folder;

  /// The folder of the compiled CLI.
  final String _bin;

  /// EPIPE: the process closed its end of the pipe.
  static const _brokenPipe = 32;

  /// The CLI compiled from the current sources, by the repository's
  /// tool/test_build.sh: one build for every test file, however many start
  /// at once, reused until the sources change (S486).
  static Future<CliHarness> build() async {
    final package = Directory.current.path;
    final built = await Process.run(
      'sh',
      [
        '${Directory.current.parent.path}/tool/test_build.sh',
        package,
        'bin/ruddr.dart',
      ],
      environment: {'DART_BIN': Platform.resolvedExecutable},
    );
    if (built.exitCode != 0) {
      throw StateError('Building ruddr: ${built.stdout}${built.stderr}');
    }
    final executable = (built.stdout as String).trim();
    final folder = await Directory.systemTemp.createTemp('ruddr-cli.');
    return CliHarness._(folder, File(executable).parent.path);
  }

  Future<void> close() => folder.delete(recursive: true);

  /// Runs [entry] with [args] against a fake answering [replies]. The CLI
  /// finds the fake by RUDDR_SERVER; with a [dataHome], by the port the
  /// fake writes in its `ruddr/port`, as the server writes its own (S137),
  /// with that folder as XDG_DATA_HOME and no RUDDR_SERVER. [environment]
  /// adds to the CLI's, as an agent's launch gives it. With [bearers], the
  /// result holds each request's `Authorization` too, in order, null for
  /// none (S446). [refusing] refuses each request whose body it's true of,
  /// with the words it gives, in place of its reply, whatever order they
  /// come in, as calls made at once do (S810).
  Future<Map<String, Object?>> run(
    List<String> args, {
    required List<Object?> replies,
    String input = '',
    String? token = 'test-token',
    int status = HttpStatus.ok,
    String entry = 'ruddr',
    bool trailingSlash = true,
    String? workingDirectory,
    String? dataHome,
    Map<String, String> environment = const {},
    bool bearers = false,
    String? Function(Map<String, Object?> body)? refusing,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <Map<String, Object?>>[];
    final authorizations = <String?>[];
    final handlers = <Future<void>>[];
    final errors = <Object>[];
    // The OS chooses the port; reserve the owner's and Serverpod's ports too.
    if ({8080, 8081, 8082, 8740, 8741, 8742}.contains(server.port)) {
      await server.close(force: true);
      return run(
        args,
        replies: replies,
        input: input,
        token: token,
        status: status,
        entry: entry,
        trailingSlash: trailingSlash,
        workingDirectory: workingDirectory,
        dataHome: dataHome,
        environment: environment,
        bearers: bearers,
        refusing: refusing,
      );
    }
    if (dataHome != null) {
      await Directory('$dataHome/ruddr').create(recursive: true);
      await File('$dataHome/ruddr/port').writeAsString('${server.port}\n');
    }
    final listener = server.listen((request) {
      handlers.add(() async {
        try {
          final body = jsonDecode(await utf8.decoder.bind(request).join());
          final index = requests.length;
          requests.add({'path': request.uri.path, 'body': body});
          authorizations.add(
            request.headers.value(HttpHeaders.authorizationHeader),
          );
          request.response.statusCode = status;
          request.response.headers.contentType = ContentType.json;
          if (index >= replies.length) {
            throw StateError('Unexpected request: ${requests.last}');
          }
          if (refusing?.call(body as Map<String, Object?>) case final words?) {
            request.response.statusCode = HttpStatus.badRequest;
            request.response.write(
              jsonEncode({
                'className': 'AgentException',
                'data': {
                  '__className__': 'AgentException',
                  'kind': 'invalid',
                  'message': words,
                },
              }),
            );
            return;
          }
          final reply = replies[index];
          request.response.write(
            jsonEncode(
              status != HttpStatus.ok && reply is Map
                  ? {'className': reply['__className__'], 'data': reply}
                  : reply,
            ),
          );
        } catch (error) {
          errors.add(error);
          request.response.statusCode = HttpStatus.internalServerError;
        } finally {
          await request.response.close();
        }
      }());
    });
    Process? process;
    try {
      process = await Process.start(
        '$_bin/$entry',
        args,
        environment: {
          if (dataHome == null)
            'RUDDR_SERVER':
                'http://127.0.0.1:${server.port}${trailingSlash ? '/' : ''}'
          else
            'XDG_DATA_HOME': dataHome,
          if (token != null) 'RUDDR_TOKEN': token,
          ...environment,
        },
        includeParentEnvironment: false,
        workingDirectory: workingDirectory,
      );
      final output = utf8.decoder.bind(process.stdout).join();
      final error = utf8.decoder.bind(process.stderr).join();
      // A CLI that stops on its usage exits without reading its input, and
      // its pipe may close before the input is all in: its exit code and
      // output tell what it did.
      try {
        process.stdin.write(input);
        await process.stdin.close();
      } on SocketException catch (error) {
        if (error.osError?.errorCode != _brokenPipe) rethrow;
      }
      final code = await process.exitCode;
      await Future.wait(handlers);
      if (errors.isNotEmpty) throw StateError('$errors');
      return {
        'code': code,
        'out': await output,
        'err': await error,
        'requests': requests,
        if (bearers) 'bearers': authorizations,
      };
    } finally {
      // Only this invocation's process and socket belong to the harness.
      process?.kill();
      await listener.cancel();
      await server.close(force: true);
    }
  }
}
