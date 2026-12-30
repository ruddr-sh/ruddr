import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// A repository over HTTP on this machine, as git asks one, that wants the
/// password "sled" of "mia" and holds one commit on main, [tip]; gone after the
/// test or group that made it.
final class PasswordRemote {
  PasswordRemote._(this._server);

  static Future<PasswordRemote> start() async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => server.close(force: true));
    final remote = PasswordRemote._(server);
    unawaited(server.forEach(remote._answer));
    return remote;
  }

  final HttpServer _server;

  /// The commit its main is at.
  static final tip = '1' * 40;

  /// Its host, as git asks its password for.
  String get host => 'http://127.0.0.1:${_server.port}';

  String get url => '$host/app.git';

  /// Each request it was asked, in order.
  var asked = 0;

  Future<void> _answer(HttpRequest request) async {
    asked++;
    final response = request.response;
    final taken = 'Basic ${base64.encode(utf8.encode('mia:sled'))}';
    if (request.headers.value('authorization') == taken) {
      String line(String text) =>
          '${(utf8.encode(text).length + 4).toRadixString(16).padLeft(4, '0')}'
          '$text';
      response
        ..headers.contentType = ContentType(
          'application',
          'x-git-upload-pack-advertisement',
        )
        ..write(line('# service=git-upload-pack\n'))
        ..write('0000')
        ..write(line('$tip refs/heads/main\x00 agent=sled\n'))
        ..write('0000');
    } else {
      response
        ..statusCode = HttpStatus.unauthorized
        ..headers.set('www-authenticate', 'Basic realm="app"');
    }
    await response.close();
  }
}

/// The address of a repository on this machine that takes what it's asked and
/// never answers, gone after the test or group that made it.
Future<String> silentRemote() async {
  final server = await ServerSocket.bind('127.0.0.1', 0);
  final open = <Socket>[];
  addTearDown(() async {
    for (final each in open) {
      each.destroy();
    }
    await server.close();
  });
  server.listen((socket) {
    open.add(socket);
    socket.listen((_) {}, onError: (Object _) {});
  });
  return 'http://127.0.0.1:${server.port}/app.git';
}
