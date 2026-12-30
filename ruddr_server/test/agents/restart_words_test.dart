import 'package:ruddr_server/src/agents/restart_words.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show ToolKind;
import 'package:test/test.dart';

/// What a restart's pause line says stopped its agent's terminal (S233;
/// design page 41, section 4): hc's reason, in words, by where the server
/// runs. And the line that tells an agent, as it comes back, what its
/// terminal's end took of its work (S452, S683): when it ended, those words
/// where a restart ended it, what ended with it, by name, and what that asks
/// of the agent.
void main() {
  group('Given a server in WSL,', () {
    test(
      'when hc kept its terminal finished for the reason stopped_by_restart, '
      'then its line says WSL restarted.',
      () {
        expect(
          restartWords('stopped_by_restart', onWsl: true),
          'WSL restarted',
        );
      },
    );

    test(
      'when hc kept its terminal finished for the reason host_shutdown, '
      'then its line says WSL shut down.',
      () {
        expect(restartWords('host_shutdown', onWsl: true), 'WSL shut down');
      },
    );

    test(
      'when hc told its terminal finished for the reason holder_lost, '
      "then its line says hc's holder stopped.",
      () {
        expect(
          restartWords('holder_lost', onWsl: true),
          "hc's holder stopped",
        );
      },
    );

    test(
      'when hc told its terminal finished for the reason server_stop, hc stopped by hand, '
      'then its line says hc was stopped.',
      () {
        expect(restartWords('server_stop', onWsl: true), 'hc was stopped');
      },
    );

    test(
      'when hc no longer listed its terminal, '
      'then its line says nothing of why.',
      () {
        expect(restartWords(null, onWsl: true), isNull);
      },
    );
  });

  group('Given a server outside WSL, on a Mac or Linux,', () {
    test(
      'when hc kept its terminal finished for the reason stopped_by_restart, '
      'then its line says hc restarted.',
      () {
        expect(
          restartWords('stopped_by_restart', onWsl: false),
          'hc restarted',
        );
      },
    );

    test(
      'when hc kept its terminal finished for the reason host_shutdown, '
      'then its line says logged out or shut down.',
      () {
        expect(
          restartWords('host_shutdown', onWsl: false),
          'logged out or shut down',
        );
      },
    );

    test(
      'when hc told its terminal finished for the reason holder_lost, '
      "then its line says hc's holder stopped.",
      () {
        expect(
          restartWords('holder_lost', onWsl: false),
          "hc's holder stopped",
        );
      },
    );

    test(
      'when hc told its terminal finished for the reason server_stop, hc stopped by hand, '
      'then its line says hc was stopped.',
      () {
        expect(restartWords('server_stop', onWsl: false), 'hc was stopped');
      },
    );
  });

  group('Given a terminal that ended at 22:17 today,', () {
    final at = DateTime(2026, 12, 13, 22, 17);
    final now = DateTime(2026, 12, 13, 22, 21);

    test(
      'when WSL restarted, ending `sleep 300`, '
      'then its line names both, and asks to look at what that command had done before it runs it again.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
          ),
          'WSL restarted at 22:17, ending the command you had running, `sleep '
          '300`: look at what it had done before you run it again, and go on '
          'from there.',
        );
      },
    );

    test(
      'when WSL restarted, ending its agent\'s turn and two commands, '
      'then its line asks to look at what they had done before it runs any of them again, then continue where it stopped.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            now: now,
            turn: true,
            commands: const ['sleep 300', 'dart test'],
          ),
          'WSL restarted at 22:17, ending your turn and the 2 commands you '
          'had running, `sleep 300` and `dart test`: look at what they had '
          'done before you run any of them again, then continue where you '
          'stopped.',
        );
      },
    );

    test(
      'when WSL restarted, ending its subagent "count_txt" alone, '
      'then its line calls it a subagent, and asks to look at what it had done before it starts it again (S977).',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            now: now,
            turn: false,
            commands: const [],
            subagents: const ['count_txt'],
          ),
          'WSL restarted at 22:17, ending the subagent you had at work, '
          '`count_txt`: look at what it had done before you start it again, and '
          'go on from there.',
        );
      },
    );

    test(
      'when WSL restarted, ending `sleep 300` and two subagents, '
      'then its line names the command and the subagents apart (S977).',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
            subagents: const ['Count the notes', 'Check the parser'],
          ),
          'WSL restarted at 22:17, ending the command you had running, `sleep '
          '300`, and the 2 subagents you had at work, `Count the notes` and '
          '`Check the parser`: look at what they had done before you start any '
          'of them again, and go on from there.',
        );
      },
    );

    test(
      'when a pause ended its turn there, and `sleep 600` with it, '
      'then its line says that it was paused, and what that ended (handbrake/p1 A).',
      () {
        expect(
          restartLine(
            words: pausedWords,
            at: at,
            now: now,
            turn: true,
            commands: const ['sleep 600'],
          ),
          'You were paused at 22:17, ending your turn and the command you had '
          'running, `sleep 600`: look at what it had done before you run it '
          'again, then continue where you stopped.',
        );
      },
    );

    test(
      'when a pause took its turn as it waited for `git push` to be allowed, '
      'then its line says so, and asks to continue (handbrake/p1 A).',
      () {
        expect(
          restartLine(
            words: pausedWords,
            at: at,
            now: now,
            turn: true,
            commands: const [],
            waited: '`git push`',
          ),
          'You were paused at 22:17, before `git push` was allowed: continue '
          'where you stopped.',
        );
      },
    );

    test(
      'when a pause took its turn as it waited for `git push` to be allowed, `sleep 600` running beside it, '
      'then its line names both, and asks to look at what `sleep 600` had done before it runs it again.',
      () {
        expect(
          restartLine(
            words: pausedWords,
            at: at,
            now: now,
            turn: true,
            commands: const ['sleep 600'],
            waited: '`git push`',
          ),
          'You were paused at 22:17, ending the command you had running, '
          '`sleep 600`, before `git push` was allowed: look at what that '
          'command had done before you run it again, then continue where you '
          'stopped.',
        );
      },
    );

    test(
      'when neither a restart nor a pause ended it, and `sleep 300` with it, '
      'then its line says that its terminal ended, and what with it.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
          ),
          'Your terminal ended at 22:17, and with it the command you had '
          'running, `sleep 300`: look at what it had done before you run it '
          'again, and go on from there.',
        );
      },
    );

    test(
      'when five commands ended with it, '
      'then its line names the first three, and how many more.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: false,
            commands: const ['a', 'b', 'c', 'd', 'e'],
          ),
          'Your terminal ended at 22:17, and with it the 5 commands you had '
          'running, `a`, `b`, `c` and 2 more: look at what they had done '
          'before you run any of them again, and go on from there.',
        );
      },
    );

    test(
      'when a command nothing names ended with it, beside `dart test`, '
      'then its line names `dart test`, and counts the other.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: false,
            commands: const ['', 'dart test'],
          ),
          'Your terminal ended at 22:17, and with it the 2 commands you had '
          'running, `dart test` and 1 more: look at what they had done before '
          'you run any of them again, and go on from there.',
        );
      },
    );

    test(
      'when a command nothing names ended with it, alone, '
      'then its line says a command did.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: false,
            commands: const [''],
          ),
          'Your terminal ended at 22:17, and with it the command you had '
          'running: look at what it had done before you run it again, and go '
          'on from there.',
        );
      },
    );

    test(
      'when its agent is told the next day, '
      'then its line says the day it ended.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: DateTime(2026, 12, 14, 0, 5),
            turn: false,
            commands: const ['sleep 300'],
          ),
          'Your terminal ended at 22:17 on 13 December, and with it the '
          'command you had running, `sleep 300`: look at what it had done '
          'before you run it again, and go on from there.',
        );
      },
    );

    test(
      'when its user logged out or shut down, ending `sleep 300`, '
      'then its line starts with those words, capitalised.',
      () {
        expect(
          restartLine(
            words: 'logged out or shut down',
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
          ),
          'Logged out or shut down at 22:17, ending the command you had '
          'running, `sleep 300`: look at what it had done before you run it '
          'again, and go on from there.',
        );
      },
    );

    test(
      "when hc's holder stopped, ending `sleep 300`, "
      'then its line starts with hc as hc writes it.',
      () {
        expect(
          restartLine(
            words: "hc's holder stopped",
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
          ),
          "hc's holder stopped at 22:17, ending the command you had running, "
          "`sleep 300`: look at what it had done before you run it again, and "
          "go on from there.",
        );
      },
    );

    test(
      'when it ended its agent\'s turn, the wakes it set left to Ruddr, which sets its loop again itself, '
      'then its line names its turn alone, and asks it to continue where it stopped (goals/p1 A).',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: true,
            commands: const [],
          ),
          'Your terminal ended at 22:17, and with it your turn: continue '
          'where you stopped.',
        );
      },
    );

    test(
      'when WSL restarted and its agent had only its crons, '
      'then its line says they came back with its session, asking nothing of them.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            now: now,
            turn: false,
            commands: const [],
            crons: true,
          ),
          'WSL restarted at 22:17. Your cron jobs came back with your session.',
        );
      },
    );

    test(
      'when `sleep 300` ended with it, and its agent had its crons too, '
      'then its line asks it to run that again, and says its crons came back.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            now: now,
            turn: false,
            commands: const ['sleep 300'],
            crons: true,
          ),
          'Your terminal ended at 22:17, and with it the command you had '
          'running, `sleep 300`: look at what it had done before you run it '
          'again, and go on from there. Your cron jobs came back with your '
          'session.',
        );
      },
    );
  });

  group('Given a chat that moved from Claude at 14:31 on 24 December,', () {
    final at = DateTime(2026, 12, 24, 14, 31);

    test(
      'when `npm run dev` and `sleep 300` ended with the move, '
      'then the note of it names both.',
      () {
        expect(
          movedEndingLine(
            from: 'Claude',
            at: at,
            now: at,
            commands: const ['npm run dev', 'sleep 300'],
            before: false,
          ),
          'As the chat moved at 14:31, `npm run dev` and `sleep 300` ended.',
        );
      },
    );

    test(
      'when a command nothing names ended with the move, '
      'then the note of it says it was the one Claude had running.',
      () {
        expect(
          movedEndingLine(
            from: 'Claude',
            at: at,
            now: at,
            commands: const [''],
            before: false,
          ),
          'As the chat moved at 14:31, the command Claude had running ended.',
        );
      },
    );

    test(
      'when `npm run dev` and `sleep 300` had ended with its terminal at 01:10 the day before, '
      'then the note of it says so, with that day.',
      () {
        expect(
          movedEndingLine(
            from: 'Claude',
            at: DateTime(2026, 12, 23, 1, 10),
            now: at,
            commands: const ['npm run dev', 'sleep 300'],
            before: true,
          ),
          'Claude\'s terminal ended at 01:10 on 23 December, and with it the '
          '2 commands it had running, `npm run dev` and `sleep 300`.',
        );
      },
    );

    test(
      'when Claude gets it back, whose `npm run dev` and `sleep 300` ended with that move, '
      'then the note of it names both as its own (S717).',
      () {
        expect(
          movedEndingLine(
            from: null,
            at: at,
            now: at,
            commands: const ['npm run dev', 'sleep 300'],
            before: false,
          ),
          'As the chat moved at 14:31, your `npm run dev` and `sleep 300` '
          'ended.',
        );
      },
    );

    test(
      'when Claude gets it back, whose command nothing names ended with that move, '
      'then the note of it says it was the one Claude had running, as its own (S717).',
      () {
        expect(
          movedEndingLine(
            from: null,
            at: at,
            now: at,
            commands: const [''],
            before: false,
          ),
          'As the chat moved at 14:31, the command you had running ended.',
        );
      },
    );
  });

  group('Given a command its restart ended,', () {
    /// The line of an agent whose [command] a restart of WSL ended at 22:17
    /// (mechanics only).
    String lineOf(String command) => restartLine(
      words: 'WSL restarted',
      at: DateTime(2026, 12, 23, 22, 17),
      now: DateTime(2026, 12, 23, 22, 20),
      turn: false,
      commands: [command],
    );

    test(
      'when it was a script of three lines, '
      'then its line names it by its first (S866).',
      () {
        expect(
          lineOf("cat > notes.md <<'MD'\nHarbor\nMD"),
          'WSL restarted at 22:17, ending the command you had running, '
          "`cat > notes.md <<'MD'`: look at what it had done before you run it "
          'again, and go on from there.',
        );
      },
    );

    test(
      'when it was a command of 100 characters, '
      'then its line names it by its first 79 and an ellipsis (S866).',
      () {
        expect(
          lineOf('echo ${'a' * 95}'),
          'WSL restarted at 22:17, ending the command you had running, '
          '`echo ${'a' * 74}…`: look at what it had done before you run it '
          'again, and go on from there.',
        );
      },
    );

    test(
      'when it was `API_TOKEN=made-up-1 dart run publish`, '
      'then its line names it without the token\'s value (S866).',
      () {
        expect(
          lineOf('API_TOKEN=made-up-1 dart run publish'),
          'WSL restarted at 22:17, ending the command you had running, '
          '`API_TOKEN=… dart run publish`: look at what it had done before you '
          'run it again, and go on from there.',
        );
      },
    );
  });

  group('Given what an agent asked you to allow,', () {
    test(
      'when it was the command `git push`, '
      'then its line names that command.',
      () {
        expect(
          waitedWords(tool: 'Bash', summary: 'git push', kind: ToolKind.run),
          '`git push`',
        );
      },
    );

    test(
      'when it was to edit lib/parser.dart, '
      'then its line names its edit of that file.',
      () {
        expect(
          waitedWords(
            tool: 'Edit',
            summary: 'lib/parser.dart',
            kind: ToolKind.edit,
          ),
          'your edit of `lib/parser.dart`',
        );
      },
    );

    test(
      'when it was WebFetch of https://dart.dev, '
      'then its line names that tool and that page.',
      () {
        expect(
          waitedWords(
            tool: 'WebFetch',
            summary: 'https://dart.dev',
            kind: ToolKind.other,
          ),
          '`WebFetch https://dart.dev`',
        );
      },
    );

    test(
      'when it was its plan, ExitPlanMode with nothing more, '
      'then its line names that tool.',
      () {
        expect(
          waitedWords(tool: 'ExitPlanMode', summary: '', kind: ToolKind.other),
          '`ExitPlanMode`',
        );
      },
    );

    test(
      'when nothing named it, '
      'then its line names nothing it waited for.',
      () {
        expect(
          waitedWords(tool: '', summary: '', kind: ToolKind.other),
          isNull,
        );
      },
    );
  });
}
