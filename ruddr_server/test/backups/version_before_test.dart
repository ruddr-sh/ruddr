import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/backups/way_back.dart';
import 'package:test/test.dart';

import 'support/backup_world.dart' show scratchFolder, writeFiles;

/// How long the version before an update stays (S862; [WayBack.stands]), and
/// which one may go back on your data as it is today ([whyNotBackOnData]).
void main() {
  group('Given a server an update put in, the version before it kept,', () {
    late String folder;

    setUp(() async {
      folder = await scratchFolder('version-before');
      await writeFiles(folder, {'build.before/bundle/version': 'old'});
    });

    test(
      'when it has run for an hour, '
      'then the version before goes.',
      () => fakeAsync((clock) {
        _serverIn(folder).stands();
        clock.elapse(const Duration(hours: 1));

        expect(_keptIn(folder), isFalse);
      }),
    );

    test(
      'when it stops after 40 minutes, and has run for 40 more since it started again, '
      'then the version before stays.',
      () => fakeAsync((clock) {
        _serverIn(folder)
          ..stands()
          ..close();
        clock.elapse(const Duration(minutes: 40));
        _serverIn(folder).stands();
        clock.elapse(const Duration(minutes: 40));

        expect(_keptIn(folder), isTrue);
      }),
    );

    test(
      'when it stops after 40 minutes, and has run for an hour since it started again, '
      'then the version before goes.',
      () => fakeAsync((clock) {
        final first = _serverIn(folder)..stands();
        clock.elapse(const Duration(minutes: 40));
        first.close();
        _serverIn(folder).stands();
        clock.elapse(const Duration(hours: 1));

        expect(_keptIn(folder), isFalse);
      }),
    );
  });

  test(
    'Given build 49, whose server was started on data this one wrote, '
    'when it\'s asked whether that one can go back on it, '
    'then it can.',
    () async {
      final build = await _build(number: 49);

      final why = await whyNotBackOnData(build, started: {49});

      expect(why, isNull);
    },
  );

  test(
    'Given build 48, and build 49 alone started on data this one wrote, '
    'when it\'s asked whether build 48 can go back on it, '
    'then it says why not.',
    () async {
      final build = await _build(number: 48);

      final why = await whyNotBackOnData(build, started: {49});

      expect(
        why,
        'its server was never started on data that the one after it wrote',
      );
    },
  );

  test(
    'Given a build with no number, as one made with no git, '
    'when it\'s asked whether that one can go back on data this one wrote, '
    'then it says why not.',
    () async {
      final build = await scratchFolder('build');

      final why = await whyNotBackOnData(build, started: {49});

      expect(
        why,
        'its server was never started on data that the one after it wrote',
      );
    },
  );
}

/// The server that runs on the data in [folder], whose install.sh, run with
/// `--stood`, lets the version before go.
WayBack _serverIn(String folder) => WayBack(
  database: '$folder/ruddr.db',
  server: Directory(folder),
  run: (program, arguments) async {
    if ('$arguments' == '[$folder/install.sh, --stood]') {
      Directory('$folder/build.before').deleteSync(recursive: true);
    }
    return ProcessResult(0, 0, '', '');
  },
);

bool _keptIn(String folder) => Directory('$folder/build.before').existsSync();

/// The folder of the build numbered [number].
Future<String> _build({required int number}) async {
  final build = await scratchFolder('build');
  await writeFiles(build, {
    'config/changes.json':
        '{"build": "build-$number", "buildNumber": $number, "changes": []}\n',
  });
  return build;
}
