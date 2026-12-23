import 'dart:io';

import 'package:ruddr_server/src/codex/codex_program.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;

/// The how line of a Codex subscription's login check (S572; agents.md,
/// Login): the command you paste to log it in again, in its own home, its
/// path one word, so it still names the home where Ruddr's folder has a
/// space, as a Mac's `Application Support` does, and wins over a
/// `CODEX_HOME` your shell exports.
void main() {
  group(
    'Given a subscription\'s home in Ruddr\'s folder under "Application Support", a shell that exports CODEX_HOME as Main\'s, '
    'and a stand-in codex that tells the home it was given,',
    () {
      late String home;
      late String told;
      late String bin;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        home =
            '$folder/Library/Application Support/ruddr/logins/codex/'
            '0123456789abcdef';
        told = '$folder/told';
        bin = '$folder/bin';
        await Directory(bin).create();
        await File('$bin/codex').writeAsString(
          '#!/bin/sh\nprintf \'%s|%s\' "\$CODEX_HOME" "\$*" > "$told"\n',
        );
        await Process.run('chmod', ['+x', '$bin/codex']);
      });

      test(
        'when the command its how line names is pasted into that shell, '
        'then codex logs in in that home, whole.',
        () async {
          final how = const CodexProgram().loginHowWith('$home/auth.json');
          final command = RegExp('`([^`]*)`').firstMatch(how)!.group(1)!;

          await Process.run(
            '/bin/sh',
            ['-c', 'export CODEX_HOME="\$HOME/.codex"; $command'],
            environment: {'PATH': '$bin:/usr/bin:/bin', 'HOME': bin},
            includeParentEnvironment: false,
          );

          expect(await File(told).readAsString(), '$home|login');
        },
      );
    },
  );
}
