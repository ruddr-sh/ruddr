import 'package:ruddr_server/src/agents/restart_words.dart';
import 'package:test/test.dart';

/// What a restart's pause line says stopped its agent's terminal (S233;
/// design page 41, section 4): hc's reason, in words, by where the server
/// runs.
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
}
