// Records one recording of a live run's alone: Claude's check of a token
// its login refuses (S203; accounts.dart, recordTokenRefused), or of one it
// takes, whose turn reports the account's windows (L222;
// recordTokenTaken), sanitized as the live run sanitizes every recording
// (into_kit.dart, hidesOf), into Claude's kit, stamped by the installed
// CLI's version and its SHA-256 as the live run stamps its own. A run of
// one turn of Haiku's, for a kit that predates the recording, which a full
// live run makes again with the others.
//
//   dart run tool/live/record_token.dart refused|taken
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../test/contract/support/kit.dart';
import '../contract_live.dart' show hidesOf;
import 'accounts.dart';
import 'agents.dart';
import 'into_kit.dart';

Future<void> main(List<String> args) async {
  final record = switch (args) {
    ['refused'] => recordTokenRefused,
    ['taken'] => recordTokenTaken,
    _ => null,
  };
  if (record == null) {
    stderr.writeln('usage: dart run tool/live/record_token.dart refused|taken');
    exitCode = 64;
    return;
  }
  final kit = Kit.named('claude');
  final home = Platform.environment['HOME']!;
  final cli =
      Kit.resolve(kit.program, home: home) ??
      (throw StateError('no ${kit.program} to record'));
  final installed =
      kit.installed(cli: cli, home: home) ??
      (throw StateError('$cli names no version'));
  final scratch = await Directory.systemTemp.createTemp('ruddr-live-token.');
  try {
    final raw = '${scratch.path}/raw';
    await record(LiveAgent.claude, '$raw/accounts', cli: cli);
    final run = '${scratch.path}/run';
    final written = await intoKit(
      kit.kind,
      raw,
      run,
      hidesOf(home, raw, const {}),
    );
    final path = 'usage/token_${args.single}.jsonl';
    if (!written.contains(path)) {
      throw StateError('the run recorded no $path');
    }
    final into = File('${kit.folder}/$path');
    await into.parent.create(recursive: true);
    await File('$run/$path').copy(into.path);
    final sha = sha256.convert(await into.readAsBytes());
    final yaml = File('${kit.folder}/kit.yaml');
    final lines = (await yaml.readAsLines())
      ..removeWhere((line) => line.startsWith('  $path: '));
    final at = lines.indexOf('recordings:');
    final stamps = [
      ...lines.sublist(at + 1),
      '  $path: {cli: $installed, sha256: $sha}',
    ]..sort();
    await yaml.writeAsString(
      [...lines.sublist(0, at + 1), ...stamps, ''].join('\n'),
    );
    stdout.writeln('$path recorded by Claude $installed');
  } finally {
    await scratch.delete(recursive: true);
  }
}
