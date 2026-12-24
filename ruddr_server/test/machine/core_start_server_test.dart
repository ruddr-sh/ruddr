@Tags(['hc'])
library;

import 'dart:io';

import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/core_starts.dart';
import 'support/first_minutes_app.dart';
import 'support/scratch_session.dart';

/// The server starts hc's core when none answers (S232; startup.md, The
/// server starts hc's default core): at its start, before its gateway
/// connects, for the session its environment names, through the script
/// beside its hooks, in a clean login shell, and only where hc gives the
/// core a unit of its own; a core that answers is left as it is. Its socket
/// is where hc's start puts it, as your login profile names its folders
/// (S277). Each runs the compiled server on a scratch session of its own,
/// never your core.
void main() {
  group(
    'Given hc\'s core silent for the server\'s session, its start told to start one without a unit of its own, and S232_SERVER_ONLY set for the server alone,',
    () {
      late ScratchSession session;
      late String start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => folder.delete(recursive: true));
        start = await startWithoutUnit('${folder.path}/start-core.sh');
      });

      group('when the server starts,', () {
        late StartedServer server;
        late bool? read;
        late Map<String, String> coreVariables;

        setUpAll(() async {
          server = await serverFor(
            session,
            start: start,
            environment: {'S232_SERVER_ONLY': '1'},
          );
          addTearDown(server.stop);
          read = await appReadsCoreAnswers(server, wanted: true);
          coreVariables = await ScratchSession.environmentOf(
            (await session.corePid())!,
          );
        });

        test('then the app reads that hc\'s core answers.', () {
          expect(read, isTrue);
        });

        test(
          'then its log says it started hc\'s core for its session, on its socket.',
          () {
            expect(
              server.output,
              contains(
                'hc: no core answered on ${session.socketPath}: started hc\'s '
                'core for session ${ScratchSession.session} in ',
              ),
            );
          },
        );

        test(
          'then the core runs for its session, with none of the server\'s own variables.',
          () {
            expect(
              [
                coreVariables['HC_SESSION'],
                coreVariables.containsKey('S232_SERVER_ONLY'),
              ],
              [ScratchSession.session, isFalse],
            );
          },
        );
      });
    },
  );

  group(
    'Given hc\'s core silent for the server\'s session, your login profile naming the session\'s runtime folder, the server\'s environment naming another, and its start told to start one without a unit of its own,',
    () {
      late ScratchSession session;
      late String start;
      late String other;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        await File('${session.root}/home/.profile').writeAsString(
          'export XDG_RUNTIME_DIR="${session.runtime}"\n',
          mode: FileMode.append,
        );
        other = (await Directory('${session.root}/other-run').create()).path;
        final folder = await Directory.systemTemp.createTemp('s277.');
        addTearDown(() => folder.delete(recursive: true));
        start = await startWithoutUnit('${folder.path}/start-core.sh');
      });

      group('when the server starts,', () {
        late StartedServer server;
        late bool? read;

        setUpAll(() async {
          server = await serverFor(
            session,
            start: start,
            environment: {'XDG_RUNTIME_DIR': other},
          );
          addTearDown(server.stop);
          read = await appReadsCoreAnswers(server, wanted: true);
        });

        test('then the app reads that hc\'s core answers.', () {
          expect(read, isTrue);
        });

        test(
          'then its log says it started hc\'s core on the socket in the profile\'s runtime folder.',
          () {
            expect(
              server.output,
              contains(
                'hc: no core answered on ${session.socketPath}: started hc\'s '
                'core for session ${ScratchSession.session} in ',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given hc\'s core silent for the server\'s session, your login profile making its runtime folder `run` inside the one it\'s given, the server\'s environment giving the session\'s folder, and its start told to start one without a unit of its own,',
    () {
      late ScratchSession session;
      late String start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        await File('${session.root}/home/.profile').writeAsString(
          'export XDG_RUNTIME_DIR="\$XDG_RUNTIME_DIR/run"\n',
          mode: FileMode.append,
        );
        final folder = await Directory.systemTemp.createTemp('s277.');
        addTearDown(() => folder.delete(recursive: true));
        start = await startWithoutUnit('${folder.path}/start-core.sh');
      });

      group('when the server starts,', () {
        late StartedServer server;
        late bool? read;

        setUpAll(() async {
          server = await serverFor(
            session,
            start: start,
            environment: {'XDG_RUNTIME_DIR': session.root},
          );
          addTearDown(server.stop);
          read = await appReadsCoreAnswers(server, wanted: true);
        });

        test('then the app reads that hc\'s core answers.', () {
          expect(read, isTrue);
        });

        test(
          'then its log says it started hc\'s core on the socket in `run`, made once.',
          () {
            expect(
              server.output,
              contains(
                'hc: no core answered on ${session.socketPath}: started hc\'s '
                'core for session ${ScratchSession.session} in ',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given hc\'s core answering for the server\'s session, started by the test, and its start told to start one without a unit of its own,',
    () {
      late ScratchSession session;
      late int first;
      late String start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        first = await session.startCore();
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => folder.delete(recursive: true));
        start = await startWithoutUnit('${folder.path}/start-core.sh');
      });

      group(
        'when the server starts, and the app reads that the core answers,',
        () {
          late int? now;

          setUpAll(() async {
            final server = await serverFor(session, start: start);
            addTearDown(server.stop);
            await appReadsCoreAnswers(server, wanted: true);
            now = await session.corePid();
          });

          test('then the core is the one that answered: the same pid.', () {
            expect(now, first);
          });
        },
      );
    },
  );

  group(
    'Given hc\'s core silent for the server\'s session, and its start as it ships, with no systemd user manager answering for the session,',
    () {
      late ScratchSession session;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
      });

      group('when the server starts, and says it started no core,', () {
        late StartedServer server;
        late bool answers;
        late MachineRead read;

        setUpAll(() async {
          server = await serverFor(session, start: shippedStart);
          addTearDown(server.stop);
          await server.untilSaid('hc: no core started: ');
          answers = await coreAnswers(session.socketPath);
          read = await appReadsMachine(server, until: 'coreSilent');
        });

        test(
          'then its log says why: no user manager answers, so nothing started.',
          () {
            expect(
              server.output,
              contains(
                'hc: no core started: start-core.sh: no systemd user manager '
                'answers here, so hc can\'t give its core a unit of its own, '
                'and the core would end with whatever started it: nothing '
                'started',
              ),
            );
          },
        );

        test('then no core answers on its session\'s socket.', () {
          expect(answers, isFalse);
        });

        test('then the app reads that hc\'s core doesn\'t answer.', () {
          expect(read.coreAnswers, isFalse);
        });

        test('then the app reads why, as its log says it.', () {
          expect(
            read.coreFailure,
            'start-core.sh: no systemd user manager answers here, so hc '
            'can\'t give its core a unit of its own, and the core would end '
            'with whatever started it: nothing started',
          );
        });
      });
    },
  );
}
