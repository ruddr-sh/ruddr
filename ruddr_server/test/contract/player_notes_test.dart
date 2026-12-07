import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/kit.dart';
import 'support/player.dart';

/// The player's notes (L353; play_process.dart): where a player ran, for a
/// test of where the server runs its programs. Players run at once with
/// the same notes leave one run's notes, whole, never two runs' bytes.
void main() {
  group(
    'Given sixteen players of Codex\'s recorded account, logged in, each in a folder of its own whose name is a length of its own, all given the same notes,',
    () {
      late Directory scratch;
      late String notes;
      late List<String> folders;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('player-notes.');
        addTearDown(() => scratch.delete(recursive: true));
        notes = '${scratch.path}/ran.json';
        folders = [
          for (var length = 1; length <= 16; length++)
            (await Directory(
              '${scratch.path}/${'f' * length}',
            ).create()).resolveSymbolicLinksSync(),
        ];
      });

      group('when they start at once and end,', () {
        late List<(String, int)> ran;
        late String read;
        late List<String> beside;

        setUpAll(() async {
          final command = Player(
            Kit.named('codex'),
          ).program('usage/logged_in.jsonl', notes: notes);
          final players = await Future.wait([
            for (final folder in folders)
              Process.start(
                command.first,
                command.skip(1).toList(),
                workingDirectory: folder,
              ),
          ]);
          for (final player in players) {
            await player.stdin.close();
          }
          await Future.wait([
            for (final player in players) ...[
              player.stdout.drain<void>(),
              player.stderr.drain<void>(),
              player.exitCode,
            ],
          ]);
          ran = [
            for (var at = 0; at < players.length; at++)
              (folders[at], players[at].pid),
          ];
          read = await File(notes).readAsString();
          beside = [
            for (final entry in scratch.listSync())
              if (entry is File) entry.path,
          ];
        });

        test(
          'then the notes are one player\'s, whole: its folder and its pid.',
          () {
            final json = jsonDecode(read) as Map<String, Object?>;

            expect(ran, contains((json['folder'], json['pid'])));
          },
        );

        test('then no file of a player\'s own is left beside them.', () {
          expect(beside, [notes]);
        });
      });
    },
  );
}
