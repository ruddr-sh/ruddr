import 'dart:io';

import 'package:ruddr_server/src/grok/grok_program.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;

/// The how line of a Grok subscription's login check (S319, S351;
/// agents.md, Login): the command you paste to log it in again, its login
/// file's path one word, so it still names the file where Ruddr's folder
/// has a space, as a Mac's `Application Support` does.
void main() {
  group(
    'Given a subscription\'s login file in Ruddr\'s folder under "Application Support", '
    'and a stand-in grok that tells the file it was given,',
    () {
      late String file;
      late String told;
      late String bin;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        file =
            '$folder/Library/Application Support/ruddr/logins/grok/'
            '0123456789abcdef/auth.json';
        told = '$folder/told';
        bin = '$folder/bin';
        await Directory(bin).create();
        await File('$bin/grok').writeAsString(
          '#!/bin/sh\nprintf \'%s|%s\' "\$GROK_AUTH_PATH" "\$*" > "$told"\n',
        );
        await Process.run('chmod', ['+x', '$bin/grok']);
      });

      test(
        'when the command its how line names is pasted into a shell, '
        'then grok logs in with that file, whole.',
        () async {
          final how = const GrokProgram().loginHowWith(file);
          final command = RegExp('`([^`]*)`').firstMatch(how)!.group(1)!;

          await Process.run(
            '/bin/sh',
            [
              '-c',
              command,
            ],
            environment: {'PATH': '$bin:/usr/bin:/bin'},
          );

          expect(await File(told).readAsString(), '$file|login');
        },
      );
    },
  );
}
