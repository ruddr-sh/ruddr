import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/machine/machine_reading.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/scratch_files.dart' show takeAway;
import 'support/held_reader.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// This PC's processes read off the server's loop (S726), by the isolate
/// kept for it: the figures are what the loop's own reading gives, the
/// server answers meanwhile, what's asked meanwhile shares the next reading,
/// one that ends by itself starts again for the next, and the server's stop
/// ends one under way.
void main() {
  late MadeUpProc proc;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('proc.');
    addTearDown(() => takeAway(folder));
    proc = MadeUpProc(folder.path);
  });

  /// Reads by [reads] until the test ends (mechanics only).
  T kept<T extends ProcessReads>(T reads) {
    addTearDown(reads.close);
    return reads;
  }

  group(
    'Given a machine of 60 GiB, 47 available, whose processes are chat 5\'s shell, holding 100 pages, the tool it runs, 200, the server, 300, and one that ends as it\'s read, '
    'and its CPU busy 300 ticks of the 1000 between two readings, the tool 100 of them,',
    () {
      setUp(() {
        File(
          '${proc.folder}/meminfo',
        ).writeAsStringSync(meminfoOf(total: 60, available: 47));
        proc
          ..cpus(busy: 500, total: 1000)
          ..process(50, parent: 1, pages: 100)
          ..process(51, parent: 50, pages: 200, ticks: 40)
          ..process(60, parent: 1, pages: 300)
          ..process(70, parent: 60, pages: 400, ended: true);
      });

      group('when it is read twice, off the server\'s loop and on it,', () {
        late List<MachineFigures> off;
        late List<MachineFigures> on;

        setUp(() async {
          final isolate = kept(IsolateReads(proc.read));
          final loop = LoopReads(proc.read());
          final ask = _askOf(agents: {50: 5}, server: 60);
          off = [(await isolate.read(ask))!];
          on = [(await loop.read(ask))!];
          proc
            ..cpus(busy: 800, total: 2000)
            ..process(51, parent: 50, pages: 200, ticks: 140);
          off.add((await isolate.read(ask))!);
          on.add((await loop.read(ask))!);
        });

        test('then both give the same figures at each reading.', () {
          expect(off.map(_told), on.map(_told));
        });

        test(
          'then chat 5 holds its two processes\' 300 pages, and was busy 10% of the time between them.',
          () {
            final agent = off.last.holders!.singleWhere(
              (holder) => holder.chatId == 5,
            );

            expect(
              [agent.processes, agent.memory, agent.cpu],
              [2, 300 * 4096, 10.0],
            );
          },
        );

        test('then 13 of its 60 GiB are in use.', () {
          expect(
            [off.last.used, off.last.memoryTotal],
            [13 * gib, 60 * gib],
          );
        });
      });
    },
  );

  group('Given a reading of the processes that isn\'t done,', () {
    late ProcessReads reads;
    late Future<MachineFigures?> reading;

    setUp(() async {
      addTearDown(proc.letGo);
      reads = kept(IsolateReads(proc.held));
      reading = reads.read(_askOf());
      await proc.begun(1);
    });

    test(
      'when an app calls the server, '
      'then it is answered before the reading is done.',
      () async {
        var done = false;
        reading.whenComplete(() => done = true).ignore();

        final answer = await _called();

        expect(
          (answer: answer, readingDone: done),
          (
            answer: 'answered',
            readingDone: false,
          ),
        );
      },
    );

    group('when three more are asked before it is,', () {
      late List<MachineFigures?> given;

      setUp(() async {
        final asked = [
          reading,
          for (var ask = 0; ask < 3; ask++) reads.read(_askOf()),
        ];
        proc.letGo();
        given = await untilDone(Future.wait(asked), 'the four answers');
      });

      test('then each is given its figures.', () {
        expect(given, everyElement(isA<MachineFigures>()));
      });

      test('then the three shared the next reading.', () {
        expect(proc.readings, 2);
      });
    });

    test(
      'when the server stops, '
      'then neither it, one that waits, nor one asked after is given any.',
      () async {
        final waiting = reads.read(_askOf());

        reads.close();

        expect(
          await untilDone(
            Future.wait([reading, waiting, reads.read(_askOf())]),
            'their answers',
          ),
          [null, null, null],
        );
      },
    );
  });

  group(
    'Given what reads the processes ends in the middle of its first two readings,',
    () {
      late List<String> logged;
      late ProcessReads reads;

      setUp(() {
        logged = [];
        reads = kept(IsolateReads(proc.endsTwice, log: logged.add));
      });

      group('when they are read three times,', () {
        late List<MachineFigures?> given;

        setUp(() async {
          given = [
            for (var reading = 0; reading < 3; reading++)
              await untilDone(reads.read(_askOf()), 'reading $reading'),
          ];
        });

        test(
          'then the third gives their figures, as the first two can\'t.',
          () {
            expect(
              [for (final figures in given) figures?.read],
              [
                null,
                null,
                true,
              ],
            );
          },
        );

        test('then the journal says it ended once.', () {
          expect(logged, [
            'what reads the processes ended, and starts again for the next '
                'reading: it stopped',
          ]);
        });
      });
    },
  );
}

/// The ask of a machine of its own, no VM's, whose [agents]' processes are
/// their chats' and whose server's is [server].
MachineAsk _askOf({Map<int, int> agents = const {}, int server = 0}) =>
    MachineAsk(
      turn: true,
      startsOver: false,
      agents: agents,
      units: const {},
      lands: const {},
      languageServers: const {},
      reviews: const {},
      server: server,
      hc: const {},
      inVm: false,
      appName: 'ruddr',
      windows: null,
    );

/// All [figures] tell, to compare.
String _told(MachineFigures figures) => jsonEncode([
  figures.read,
  figures.memoryTotal,
  figures.uses,
  figures.used,
  figures.systemCpu,
  figures.holders,
]);

/// What a server on this isolate's loop, as Ruddr's is, answers a call over
/// the loopback (mechanics only).
Future<String> _called() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(server.close);
  server.listen((request) {
    request.response
      ..write('answered')
      ..close().ignore();
  });
  final client = HttpClient();
  addTearDown(client.close);
  final request = await client.get('127.0.0.1', server.port, '/');
  final response = await request.close();
  return utf8.decodeStream(response);
}
