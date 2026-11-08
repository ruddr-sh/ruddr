import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/branches.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// The item a Claude Bash call of [command] reads as.
ChatItem itemOf(String command) =>
    (const ClaudeAdapter().parse(
              jsonEncode({
                'type': 'assistant',
                'uuid': 'team-branch',
                'timestamp': '2026-11-08T12:00:00.000Z',
                'message': {
                  'id': 'branch-message',
                  'content': [
                    {
                      'type': 'tool_use',
                      'id': 'branch-call',
                      'name': 'Bash',
                      'input': {'command': command},
                    },
                  ],
                },
              }),
            )
            as ItemEntry)
        .item;

/// A branch is read by git's own rule, on the word a shell passes on (SPEC
/// §20).
void main() {
  group('Given a fixed corpus of branch names accepted and refused by git,', () {
    late List<String> names;
    late Directory outside;

    setUpAll(() async {
      names = [
        'fix/café',
        'parser',
        'fix/parser-1.2',
        'a;b',
        'a{b,c}',
        '#x',
        'a!b',
        'a@b',
        '@',
        'x/HEAD',
        'a..b',
        '.x',
        'x/.y',
        'x.lock',
        'x.lock/y',
        'x/',
        '/x',
        'a//b',
        'x.',
        'HEAD',
        '-x',
        'a@{b',
        '@{-1}',
        'a b',
        'a~b',
        'a^b',
        'a:b',
        'a?b',
        'a*b',
        'a[b',
        'a\\b',
        'a\tb',
        'a\x7fb',
      ];
      outside = await Directory.systemTemp.createTemp('no-repository.');
      addTearDown(() => outside.delete(recursive: true));
    });

    group('when git and the server check that corpus,', () {
      late Map<String, bool> gits;
      late Map<String, bool> checked;

      setUpAll(() async {
        gits = {};
        for (final name in names) {
          final result = await Process.run(
            'git',
            ['check-ref-format', '--branch', name],
            workingDirectory: outside.path,
            environment: {
              'GIT_CEILING_DIRECTORIES': outside.parent.path,
              'GIT_CONFIG_NOSYSTEM': '1',
              'GIT_CONFIG_GLOBAL': '/dev/null',
            },
          );
          gits[name] = result.exitCode == 0;
        }
        checked = {for (final name in names) name: isBranchName(name)};
      });

      test(
        'then the server agrees with git check-ref-format --branch for every name.',
        () {
          expect(checked, gits);
        },
      );
    });
  });

  test(
    'Given a start whose worktree is a branch with letters beyond ASCII, '
    'when the transcript line is read, '
    'then it is a start.',
    () {
      final item = itemOf(
        "ruddr agent start implementer --worktree fix/café <<'MD'\nFix it\nMD",
      );

      expect(item.kind, ChatItemKind.startedAgent);
    },
  );

  test(
    'Given a worktree call whose branch git refuses, '
    'when the transcript line is read, '
    'then it stays a tool call.',
    () {
      expect(
        itemOf('ruddr worktree add fix..parser').kind,
        ChatItemKind.toolCall,
      );
    },
  );

  test(
    'Given a worktree call whose branch a shell expands into two words, '
    'when the transcript line is read, '
    'then it stays a tool call.',
    () {
      expect(itemOf('ruddr worktree add fix{a,b}').kind, ChatItemKind.toolCall);
    },
  );

  test(
    'Given a worktree call whose branch a shell reads as a comment, '
    'when the transcript line is read, '
    'then it stays a tool call.',
    () {
      expect(itemOf('ruddr worktree add #parser').kind, ChatItemKind.toolCall);
    },
  );

  test(
    'Given a worktree call whose branch a shell expands a variable in, '
    'when the transcript line is read, '
    'then it stays a tool call.',
    () {
      expect(
        itemOf(r'ruddr worktree add fix$HOME').kind,
        ChatItemKind.toolCall,
      );
    },
  );
}
