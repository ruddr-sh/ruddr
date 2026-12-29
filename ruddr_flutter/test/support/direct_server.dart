import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' show addTearDown;

import 'iroh.dart';

/// A server's endpoint that phones here reach directly, at no relay
/// (mechanics only): in a process of its own
/// (`test/fixtures/direct_server.dart`), so that it can fall silent on each
/// of the paths iroh finds to it at once ([fallsSilent]). It ends as the test
/// ends.
final class DirectServer {
  DirectServer._(this._process, {required this.id, required this.at});

  final Process _process;

  /// Its EndpointId, as its QR names it.
  final String id;

  /// Its direct address, as a phone here keeps it.
  final String at;

  static Future<DirectServer> start() async {
    final process = await Process.start(
      Platform.environment['DART_BIN'] ?? 'dart',
      ['test/fixtures/direct_server.dart', irohLibrary()],
    );
    addTearDown(() async {
      process.kill(ProcessSignal.sigcont);
      await process.stdin.close();
      await process.exitCode;
    });
    final failed = StringBuffer();
    process.stderr.transform(utf8.decoder).listen(failed.write);
    final told = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        // iroh's library writes lines of its own there.
        .firstWhere(
          (line) => line.startsWith('{'),
          orElse: () => throw StateError('It ended: $failed'),
        );
    final {'id': String id, 'at': String at} =
        jsonDecode(told) as Map<String, dynamic>;
    return DirectServer._(process, id: id, at: at);
  }

  /// It stands still from now on, answering nothing, as one whose network
  /// went.
  void fallsSilent() => _process.kill(ProcessSignal.sigstop);
}
