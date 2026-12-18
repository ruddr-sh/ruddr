import 'package:ruddr_server/src/agents/restart_words.dart';
import 'package:test/test.dart';

/// What a restart's pause line says stopped its agent's terminal (S233;
/// design page 41, section 4): hc's reason, in words, by where the server
/// runs. And the line a restart's try types into an agent whose commands
/// it ended (S452): those words, at its pause's time, what it ended, and
/// what that asks of the agent.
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
  });

  group('Given a restart whose pause came at 22:17,', () {
    final at = DateTime(2026, 12, 13, 22, 17);

    test(
      'when its words are WSL restarted and it ended the commands its agent left running, '
      'then its line asks to run again what was in flight.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            turn: false,
            commands: true,
          ),
          'WSL restarted at 22:17, ending the commands you had running: '
          'run again what was in flight.',
        );
      },
    );

    test(
      'when its words are WSL restarted and it ended its agent\'s turn and the commands it left running, '
      'then its line asks to run again what was in flight, then continue where it stopped.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            turn: true,
            commands: true,
          ),
          'WSL restarted at 22:17, ending your turn and the commands you had '
          'running: run again what was in flight, then continue where you '
          'stopped.',
        );
      },
    );

    test(
      'when it has no words, as for a terminal hc no longer listed, and it ended the commands its agent left running, '
      'then its line names a restart.',
      () {
        expect(
          restartLine(words: null, at: at, turn: false, commands: true),
          'A restart at 22:17 ended the commands you had running: run again '
          'what was in flight.',
        );
      },
    );

    test(
      'when its words are logged out or shut down and it ended the commands its agent left running, '
      'then its line starts with those words, capitalised.',
      () {
        expect(
          restartLine(
            words: 'logged out or shut down',
            at: at,
            turn: false,
            commands: true,
          ),
          'Logged out or shut down at 22:17, ending the commands you had '
          'running: run again what was in flight.',
        );
      },
    );

    test(
      'when its words are hc\'s holder stopped and it ended the commands its agent left running, '
      'then its line starts with hc as hc writes it.',
      () {
        expect(
          restartLine(
            words: "hc's holder stopped",
            at: at,
            turn: false,
            commands: true,
          ),
          "hc's holder stopped at 22:17, ending the commands you had running: "
          'run again what was in flight.',
        );
      },
    );

    test(
      'when its words are WSL restarted and it ended its agent\'s turn, the commands it left running and the wakes it set, '
      'then its line names all three, and asks it to run them again, set its wakes again, then continue.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            turn: true,
            commands: true,
            wakes: true,
          ),
          'WSL restarted at 22:17, ending your turn, the commands you had '
          'running and the wakes you had set: run again what was in flight, '
          'set those wakes again, then continue where you stopped.',
        );
      },
    );

    test(
      'when it has no words and it ended the wakes its agent set, '
      'then its line names a restart, and asks it to set its wakes again.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            turn: false,
            commands: false,
            wakes: true,
          ),
          'A restart at 22:17 ended the wakes you had set: set those wakes '
          'again.',
        );
      },
    );

    test(
      'when its words are WSL restarted and its agent had only its crons, '
      'then its line says they came back with its session, asking nothing of them.',
      () {
        expect(
          restartLine(
            words: 'WSL restarted',
            at: at,
            turn: false,
            commands: false,
            crons: true,
          ),
          'WSL restarted at 22:17. Your cron jobs came back with your session.',
        );
      },
    );

    test(
      'when it has no words and it ended the commands its agent left running, which had its crons too, '
      'then its line asks it to run them again, and says its crons came back.',
      () {
        expect(
          restartLine(
            words: null,
            at: at,
            turn: false,
            commands: true,
            crons: true,
          ),
          'A restart at 22:17 ended the commands you had running: run again '
          'what was in flight. Your cron jobs came back with your session.',
        );
      },
    );
  });
}
