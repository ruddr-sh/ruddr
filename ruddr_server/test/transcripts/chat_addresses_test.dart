import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_addresses.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, codexPrompt;
import '../chats/support/link_lines.dart';
import 'support/fixtures.dart' show appendLines, writeLines;
import 'support/look_alikes.dart';

/// The pull requests and issues a chat's words name (S1027): those whose address
/// you wrote, and those that its agent's calls which open some printed. Made-up
/// records, of made-up repositories.
void main() {
  late Directory folder;
  late ChatAddressReader reader;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('addresses.');
    addTearDown(() => folder.delete(recursive: true));
    reader = ChatAddressReader(directory: '${folder.path}/kept');
    addTearDown(reader.close);
  });

  /// Noon of [day], December 2026.
  DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

  /// What [reader] reads in chat 1, [kind]'s, whose record is at [path]: those you
  /// linked, each with its first time and its last, and those that a call which
  /// opens some printed, with when it ran (mechanics only).
  Future<List<Object>> namedIn(
    String path, {
    AgentKind kind = AgentKind.claude,
    ChatAddressReader? by,
  }) async {
    final (:linked, :printed) = await (by ?? reader).read(1, kind, [path]);
    return [
      for (final MapEntry(:key, value: link) in linked.entries)
        'you linked $key, ${link.first.day} to ${link.last.day}',
      for (final MapEntry(:key, value: thing) in printed.entries)
        'a call of the ${thing.since.day}th printed $key',
    ];
  }

  test(
    'Given a Claude record in which you wrote an issue\'s address on December 4 and 6, once with a comment\'s anchor, '
    'when it is read, '
    'then you linked it once, from the 4th to the 6th.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudePrompt(
          'first',
          'See https://github.com/harbor-dev/harbor/issues/7.',
          december(4),
        ),
        claudePrompt(
          'again',
          'And https://github.com/Harbor-Dev/harbor/issues/7#issuecomment-1',
          december(6),
        ),
      ]);

      expect(await namedIn(path), [
        'you linked harbor-dev/harbor#7, 4 to 6',
      ]);
    },
  );

  test(
    'Given a Claude record in which the agent wrote an address and a number, and you wrote a number, '
    'when it is read, '
    'then it names none.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudePrompt('asks', 'Is #7 done?', december(4)),
        claudeReply(
          'answers',
          '#7 is, https://github.com/harbor-dev/harbor/issues/7.',
          december(4),
          tokens: 20000,
        ),
      ]);

      expect(await namedIn(path), isEmpty);
    },
  );

  test(
    'Given a Claude record whose agent opened an issue and a pull request with gh, and read another issue, '
    'when it is read, '
    'then its calls that open one printed those two.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudeToolUse('issue', 'Bash', {
          'command': 'cd lib\ngh issue create --title Oil --body ""',
        }, december(4)),
        claudeOutput(
          'issue-made',
          'issue',
          'Creating issue in harbor-dev/harbor\n\n'
              'https://github.com/harbor-dev/harbor/issues/8',
          december(4),
        ),
        claudeToolUse('pull', 'Bash', {
          'command': 'gh pr create --fill',
        }, december(5)),
        claudeOutput(
          'pull-made',
          'pull',
          'https://github.com/harbor-dev/harbor/pull/13',
          december(5),
        ),
        claudeToolUse('reads', 'Bash', {
          'command': 'gh issue view 9 --json url -q .url',
        }, december(5)),
        claudeOutput(
          'read',
          'reads',
          'https://github.com/harbor-dev/harbor/issues/9',
          december(5),
        ),
      ]);

      expect(await namedIn(path), [
        'a call of the 4th printed harbor-dev/harbor#8',
        'a call of the 5th printed harbor-dev/harbor#13',
      ]);
    },
  );

  test(
    'Given a Codex record in which you wrote a pull request\'s address, and whose agent opened an issue with gh, '
    'when it is read, '
    'then you linked the one, and its call printed the other.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        codexPrompt(
          'links',
          'See https://github.com/harbor-dev/harbor/pull/12.',
          december(4),
        ),
        codexCommand(
          'made',
          'gh issue create --title Oil --body ""',
          'https://github.com/harbor-dev/harbor/issues/8\n',
          december(5),
        ),
      ]);

      expect(await namedIn(path, kind: AgentKind.codex), [
        'you linked harbor-dev/harbor#12, 4 to 4',
        'a call of the 5th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Codex record of a turn of December 4, in which a command that opened issue #8 with gh ran on, and another with gh issue create in it, begun on the 5th, ended first and printed #9, '
    'when it is read, '
    'then each is of that turn, as the record names neither\'s start.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        codexTurn(december(4)),
        codexCall(
          'opens',
          'gh issue create --title Oil --body ""',
          december(4),
        ),
        codexCall('fails', 'gh issue create; gh issue list', december(5)),
        codexCommand(
          'ended-first',
          'gh issue create; gh issue list',
          'https://github.com/harbor-dev/harbor/issues/9\n',
          december(5),
          session: '40102',
        ),
        codexCommand(
          'ended-last',
          'gh issue create --title Oil --body ""',
          'https://github.com/harbor-dev/harbor/issues/8\n',
          december(6),
          session: '40101',
        ),
      ]);

      expect(await namedIn(path, kind: AgentKind.codex), [
        'a call of the 4th printed harbor-dev/harbor#9',
        'a call of the 4th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Codex record in which a command that opened an issue with gh began on December 5, in a turn of the 4th, ran on as a session its call\'s answer names, and ended in a turn of the 6th, '
    'when it is read, '
    'then its call is of the 5th.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        codexTurn(december(4)),
        codexCall(
          'opens',
          'gh issue create --title Oil --body ""',
          december(5),
        ),
        codexRunsOn('opens', '40101', december(5)),
        codexTurn(december(6)),
        codexCommand(
          'ended',
          'gh issue create --title Oil --body ""',
          'https://github.com/harbor-dev/harbor/issues/8\n',
          december(6),
          session: '40101',
        ),
      ]);

      expect(await namedIn(path, kind: AgentKind.codex), [
        'a call of the 5th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Codex record of a turn of December 4, read and kept before a command of its that opened an issue with gh ended on the 5th, '
    'when another reader reads it on from what was kept, '
    'then its call is of the 4th.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        codexTurn(december(4)),
        codexCall(
          'opens',
          'gh issue create --title Oil --body ""',
          december(4),
        ),
      ]);
      await namedIn(path, kind: AgentKind.codex);
      await reader.close();
      await appendLines(path, [
        codexCommand(
          'ended',
          'gh issue create --title Oil --body ""',
          'https://github.com/harbor-dev/harbor/issues/8\n',
          december(5),
        ),
      ]);
      final next = ChatAddressReader(directory: '${folder.path}/kept');
      addTearDown(next.close);

      expect(await namedIn(path, kind: AgentKind.codex, by: next), [
        'a call of the 4th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Claude record whose agent opened an issue and printed another\'s address in one call, '
    'when it is read, '
    'then that call printed both.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudeToolUse('both', 'Bash', {
          'command':
              'gh issue create --title Oil --body "" && '
              'gh issue view 9 --json url -q .url',
        }, december(4)),
        claudeOutput(
          'printed',
          'both',
          'https://github.com/harbor-dev/harbor/issues/8\n'
              'https://github.com/harbor-dev/harbor/issues/9',
          december(4),
        ),
      ]);

      expect(await namedIn(path), [
        'a call of the 4th printed harbor-dev/harbor#8',
        'a call of the 4th printed harbor-dev/harbor#9',
      ]);
    },
  );

  test(
    'Given a Claude record whose agent opened two issues and a pull request in one call, '
    'when it is read, '
    'then that call printed the three.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudeToolUse('three', 'Bash', {
          'command':
              'gh issue create --title Oil --body ""\n'
              'gh issue create --title Tar --body ""\n'
              'gh pr create --fill',
        }, december(4)),
        claudeOutput(
          'printed',
          'three',
          'https://github.com/harbor-dev/harbor/issues/8\n'
              'https://github.com/harbor-dev/harbor/issues/9\n'
              'https://github.com/harbor-dev/harbor/pull/13',
          december(4),
        ),
      ]);

      expect(await namedIn(path), [
        'a call of the 4th printed harbor-dev/harbor#8',
        'a call of the 4th printed harbor-dev/harbor#9',
        'a call of the 4th printed harbor-dev/harbor#13',
      ]);
    },
  );

  test(
    'Given an Antigravity record whose agent opened an issue with gh, '
    'when it is read, '
    'then its call printed it.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        antigravityRuns(
          1,
          'gh issue create --title Oil --body ""',
          december(4),
        ),
        antigravityResult(
          2,
          december(4),
          printed: 'https://github.com/harbor-dev/harbor/issues/8',
        ),
      ]);

      expect(await namedIn(path, kind: AgentKind.antigravity), [
        'a call of the 4th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Claude record whose agent asked for an issue to be opened, read and kept before gh answered, '
    'when another reader reads it on from what was kept, gh\'s answer in, '
    'then its call printed it.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudeToolUse('issue', 'Bash', {
          'command': 'gh issue create --title Oil --body ""',
        }, december(4)),
      ]);
      await namedIn(path);
      await reader.close();
      await appendLines(path, [
        claudeOutput(
          'issue-made',
          'issue',
          'https://github.com/harbor-dev/harbor/issues/8',
          december(4),
        ),
      ]);
      final next = ChatAddressReader(directory: '${folder.path}/kept');
      addTearDown(next.close);

      expect(await namedIn(path, by: next), [
        'a call of the 4th printed harbor-dev/harbor#8',
      ]);
    },
  );

  group(
    'Given a long Claude record in which, each among many lines that look alike, you wrote issue #7\'s address on December 4, the agent opened #13 with gh pr create on the 5th, and wrote #9\'s address in its own words,',
    () {
      late String path;
      late List<String> upToTheCall;
      late List<String> fromItsAnswer;

      setUp(() {
        path = '${folder.path}/record.jsonl';
        upToTheCall = [
          ...claudeLookAlikes('before', december(3)),
          claudePrompt(
            'links',
            'See https://github.com/harbor-dev/harbor/issues/7.',
            december(4),
          ),
          ...claudeLookAlikes('amid', december(4)),
          claudeToolUse('pull', 'Bash', {
            'command': 'gh pr create --fill',
          }, december(5)),
        ];
        fromItsAnswer = [
          claudeOutput(
            'pull-made',
            'pull',
            'https://github.com/harbor-dev/harbor/pull/13',
            december(5),
          ),
          claudeReply(
            'answers',
            'Next is https://github.com/harbor-dev/harbor/issues/9.',
            december(5),
            tokens: 20000,
          ),
          ...claudeLookAlikes('after', december(6)),
        ];
      });

      test(
        'when it is read whole, '
        'then you linked #7, and its call printed #13.',
        () async {
          await writeLines(path, [...upToTheCall, ...fromItsAnswer]);

          expect(await namedIn(path), [
            'you linked harbor-dev/harbor#7, 4 to 4',
            'a call of the 5th printed harbor-dev/harbor#13',
          ]);
        },
      );

      test(
        'when it is read up to that call, and then on from there, '
        'then you linked #7, and its call printed #13.',
        () async {
          await writeLines(path, upToTheCall);
          await namedIn(path);
          await appendLines(path, fromItsAnswer);

          expect(await namedIn(path), [
            'you linked harbor-dev/harbor#7, 4 to 4',
            'a call of the 5th printed harbor-dev/harbor#13',
          ]);
        },
      );
    },
  );

  group(
    'Given a long Codex record in which, each among many lines that look alike, a command that opened issue #8 with gh began on December 5 in a turn of the 4th, ran on as a session, and ended in a turn of the 6th, and another of that turn opened #13 with gh pr create,',
    () {
      late String path;
      late List<String> upToItsSession;
      late List<String> fromTheNextTurn;

      setUp(() {
        path = '${folder.path}/record.jsonl';
        upToItsSession = [
          codexTurn(december(4)),
          ...codexLookAlikes('before', december(4)),
          codexCall(
            'opens',
            'gh issue create --title Oil --body ""',
            december(5),
          ),
          codexRunsOn('opens', '40101', december(5)),
        ];
        fromTheNextTurn = [
          ...codexLookAlikes('amid', december(5)),
          codexTurn(december(6)),
          ...codexLookAlikes('after', december(7)),
          codexCommand(
            'ended',
            'gh issue create --title Oil --body ""',
            'https://github.com/harbor-dev/harbor/issues/8\n',
            december(7),
            session: '40101',
          ),
          codexCommand(
            'pull',
            'gh pr create --fill',
            'https://github.com/harbor-dev/harbor/pull/13\n',
            december(7),
          ),
        ];
      });

      test(
        'when it is read whole, '
        'then the call of #8 is of the 5th, and that of #13 of its turn\'s start, the 6th.',
        () async {
          await writeLines(path, [...upToItsSession, ...fromTheNextTurn]);

          expect(await namedIn(path, kind: AgentKind.codex), [
            'a call of the 5th printed harbor-dev/harbor#8',
            'a call of the 6th printed harbor-dev/harbor#13',
          ]);
        },
      );

      test(
        'when it is read up to that session, and then on from there, '
        'then the call of #8 is of the 5th, and that of #13 of its turn\'s start, the 6th.',
        () async {
          await writeLines(path, upToItsSession);
          await namedIn(path, kind: AgentKind.codex);
          await appendLines(path, fromTheNextTurn);

          expect(await namedIn(path, kind: AgentKind.codex), [
            'a call of the 5th printed harbor-dev/harbor#8',
            'a call of the 6th printed harbor-dev/harbor#13',
          ]);
        },
      );
    },
  );

  test(
    'Given a long Claude record whose agent opened a pull request with gh, pr and create apart by a tab and a line\'s end, '
    'when it is read, '
    'then its call printed it.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        ...claudeLookAlikes('before', december(3)),
        claudeToolUse('pull', 'Bash', {
          'command': 'gh\tpr\ncreate --fill',
        }, december(5)),
        claudeOutput(
          'pull-made',
          'pull',
          'https://github.com/harbor-dev/harbor/pull/13',
          december(5),
        ),
      ]);

      expect(await namedIn(path), [
        'a call of the 5th printed harbor-dev/harbor#13',
      ]);
    },
  );

  test(
    'Given a long Codex record whose agent opened an issue on December 5 with gh, issue and create on a line each, a turn of the 6th begun before it ended, '
    'when it is read, '
    'then its call is of the 5th.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        ...codexLookAlikes('before', december(3)),
        codexCall('opens', 'gh\nissue\ncreate --title Oil', december(5)),
        codexRunsOn('opens', '40101', december(5)),
        codexTurn(december(6)),
        codexCommand(
          'ended',
          'gh\nissue\ncreate --title Oil',
          'https://github.com/harbor-dev/harbor/issues/8\n',
          december(6),
          session: '40101',
        ),
      ]);

      expect(await namedIn(path, kind: AgentKind.codex), [
        'a call of the 5th printed harbor-dev/harbor#8',
      ]);
    },
  );

  test(
    'Given a Claude record whose agent wrote the addresses of 60,000 repositories in one message, a line each, '
    'when it is read, '
    'then it names none, read in a moment.',
    () async {
      final path = '${folder.path}/record.jsonl';
      await writeLines(path, [
        claudeReply(
          'lists',
          [
            for (var n = 0; n < 60000; n++) 'https://github.com/harbor-dev/r$n',
          ].join('\n'),
          december(4),
          tokens: 20000,
        ),
      ]);
      final clock = Stopwatch()..start();

      final named = await namedIn(path);

      final took = clock.elapsed;
      // Far more than it takes on a busy computer, and far less than a look from
      // each address to the line's end does.
      const aMoment = Duration(seconds: 5);
      expect((named.join('\n'), took < aMoment), ('', true));
    },
  );
}
