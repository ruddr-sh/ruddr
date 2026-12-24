import 'dart:io';

import 'package:test/test.dart';

import '../support/executables.dart' show writeExecutable;
import 'support/core_starts.dart';
import 'support/scratch_session.dart';

/// hc's update through the start of hc's core (S602):
/// `start-core.sh --update <version>` runs hc's own
/// `hc update --version <version>`, in
/// your login shell with the clean environment a start gets, so the core
/// hc restarts takes none of its caller's variables. An hc that stands in
/// writes down how it ran; no hc updates here.
void main() {
  group(
    'Given a scratch session whose login profile names its folders, an hc that writes down how it ran, and a caller whose environment holds S602_CALLER,',
    () {
      late ScratchSession session;
      late String hc;
      late String ran;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        ran = '${session.root}/hc-ran';
        hc = writeExecutable(
          '${session.root}/stand-in/hc',
          '#!/bin/sh\n'
              'printf "%s\\n" "\$*" >> \'$ran.args\'\n'
              'env > \'$ran.env\'\n',
        ).path;
      });

      group(
        'when the shipped start is asked to update hc to 0.1.23 for that session,',
        () {
          late ProcessResult result;
          late List<String> arguments;
          late Map<String, String> variables;

          setUpAll(() async {
            result = await Process.run(
              shippedStart,
              ['--update', '0.1.23', hc, '/bin/sh', ScratchSession.session],
              environment: {...session.environment, 'S602_CALLER': '1'},
              includeParentEnvironment: false,
            );
            arguments = await File('$ran.args').readAsLines();
            variables = {
              for (final line in await File('$ran.env').readAsLines())
                if (line.indexOf('=') case final at when at > 0)
                  line.substring(0, at): line.substring(at + 1),
            };
          });

          test('then it ends as hc\'s update ends.', () {
            expect([result.exitCode, result.stderr], [0, '']);
          });

          test(
            'then it runs hc once, as hc update --version 0.1.23, and starts no core.',
            () {
              expect(arguments, ['update --version 0.1.23']);
            },
          );

          test(
            'then hc runs for the session, with the folders the login profile names.',
            () {
              expect(
                [variables['HC_SESSION'], variables['XDG_STATE_HOME']],
                [ScratchSession.session, session.environment['XDG_STATE_HOME']],
              );
            },
          );

          test('then hc runs with none of the caller\'s variables.', () {
            expect(variables.containsKey('S602_CALLER'), isFalse);
          });
        },
      );
    },
  );

  group(
    'Given a scratch session, and an hc whose update fails with 7, saying why,',
    () {
      late ScratchSession session;
      late String hc;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        hc = writeExecutable(
          '${session.root}/stand-in/hc',
          '#!/bin/sh\n'
              'echo "hc: the download of 0.1.23 failed" >&2\n'
              'exit 7\n',
        ).path;
      });

      test(
        'when the shipped start is asked to update hc to 0.1.23 for that session, '
        'then it ends with 7, saying what hc said.',
        () async {
          final result = await Process.run(
            shippedStart,
            ['--update', '0.1.23', hc, '/bin/sh', ScratchSession.session],
            environment: session.environment,
            includeParentEnvironment: false,
          );

          expect(
            [result.exitCode, result.stderr],
            [7, contains('hc: the download of 0.1.23 failed')],
          );
        },
      );
    },
  );

  group(
    'Given the shipped start, and an hc that writes down how it ran,',
    () {
      late String hc;
      late String ran;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('s602-update.');
        addTearDown(() => folder.delete(recursive: true));
        ran = '${folder.path}/hc-ran';
        hc = writeExecutable(
          '${folder.path}/hc',
          '#!/bin/sh\nprintf "%s\\n" "\$*" >> \'$ran\'\n',
        ).path;
      });

      test(
        'when it\'s asked to update beside --where, then it refuses with its usage and runs nothing.',
        () async {
          final result = await Process.run(
            shippedStart,
            ['--where', '--update', '0.1.23', hc],
            environment: {'PATH': '/usr/bin:/bin'},
            includeParentEnvironment: false,
          );

          expect(
            [result.exitCode, result.stderr, File(ran).existsSync()],
            [2, contains('start-core.sh --update <version> <hc>'), false],
          );
        },
      );

      test(
        'when it\'s asked to update beside --without-unit, then it refuses with its usage and runs nothing.',
        () async {
          final result = await Process.run(
            shippedStart,
            ['--without-unit', '--update', '0.1.23', hc],
            environment: {'PATH': '/usr/bin:/bin'},
            includeParentEnvironment: false,
          );

          expect(
            [result.exitCode, result.stderr, File(ran).existsSync()],
            [2, contains('start-core.sh --update <version> <hc>'), false],
          );
        },
      );
    },
  );

  test(
    'Given the shipped start, when it\'s asked to update with no version, then it refuses with its usage and runs nothing.',
    () async {
      final result = await Process.run(
        shippedStart,
        ['--update'],
        environment: {'PATH': '/usr/bin:/bin'},
        includeParentEnvironment: false,
      );

      expect(
        [result.exitCode, result.stderr],
        [2, contains('start-core.sh --update <version> <hc>')],
      );
    },
  );
}
