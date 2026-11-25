// Records one recording of a live run's alone (S203): Claude's check of a
// token its login refuses (accounts.dart, recordTokenRefused), sanitized
// as the live run sanitizes every recording (into_kit.dart, hidesOf), into
// Claude's kit, stamped by the installed CLI's version and its SHA-256 as
// the live run stamps its own. A run of one turn of Haiku's that fails,
// for a kit that predates the recording, which a full live run makes
// again with the others.
//
//   dart run tool/live/record_token_refused.dart
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../test/contract/support/kit.dart';
import '../contract_live.dart' show hidesOf;
import 'accounts.dart';
import 'agents.dart';
import 'into_kit.dart';

Future<void> main() async {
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
    await recordTokenRefused(LiveAgent.claude, '$raw/accounts', cli: cli);
    final run = '${scratch.path}/run';
    final written = await intoKit(
      kit.kind,
      raw,
      run,
      hidesOf(home, raw, const {}),
    );
    const path = 'usage/token_refused.jsonl';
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
