import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import 'support/land_gates.dart';

/// The land gates' clean-up (S251): a process that ends while `/proc` is
/// listed has gone, never an error, so the land the test started is still
/// found and killed. The kernel's race can't be timed, so `/proc`'s
/// listing is the one it gives then: the error of the entry that went,
/// before those that run.
void main() {
  group(
    'Given a land runner running in a process group of its own, its command naming a land, the group noted in check.pgid, and /proc\'s listing failing on process 2147483647, which ended as it was listed, before it lists the runner,',
    () {
      late Process runner;
      late String noted;
      late Directory proc;

      setUp(() async {
        runner = await Process.start('setsid', [
          'bash',
          '-c',
          r'printf "%s\n" "$$"; read -r line',
          'land',
        ]);
        addTearDown(() async {
          runner.kill(ProcessSignal.sigkill);
          await runner.exitCode;
        });
        final group = await runner.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first;
        noted = '${await scratchFolder('land')}/check.pgid';
        await File(noted).writeAsString('$group\n');
        proc = _ListingAfterAnEnded(
          ended: PathNotFoundException(
            '/proc/2147483647',
            const OSError('No such file or directory', 2),
            'Directory listing failed',
          ),
          running: Directory('/proc/${runner.pid}'),
        );
      });

      test(
        'when the land gates kill the group check.pgid notes if a land still runs in it, '
        'then the runner was killed.',
        () async {
          final outside = Zone.current;
          await IOOverrides.runZoned(
            () => killGroupIfRunning(noted),
            createDirectory: (path) =>
                path == '/proc' ? proc : outside.run(() => Directory(path)),
          );
          final exit = await untilDone(runner.exitCode, 'the runner\'s end');

          expect(exit, -ProcessSignal.sigkill.signalNumber);
        },
      );
    },
  );
}

/// `/proc` as its listing reads when a process ends while it's listed: the
/// error of [ended]'s entry, then [running]'s.
final class _ListingAfterAnEnded implements Directory {
  _ListingAfterAnEnded({required this.ended, required this.running});

  final FileSystemException ended;
  final Directory running;

  @override
  String get path => '/proc';

  @override
  Future<bool> exists() async => true;

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    final listing = StreamController<FileSystemEntity>()
      ..addError(ended)
      ..add(running);
    unawaited(listing.close());
    return listing.stream;
  }

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) => throw ended;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
