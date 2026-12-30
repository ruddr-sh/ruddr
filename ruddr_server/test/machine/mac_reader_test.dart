import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/machine/mac_reader.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

/// macOS's reader (S271; platform.md, macOS: libproc, `ps` and `lsof`):
/// what it reads of `ps`, `lsof`, `KERN_PROCARGS2` and the VM's pages, from
/// what the Mac probe recorded on macOS 27 (2026-11-30), and, on a Mac,
/// what it reads of processes the test starts.
void main() {
  test(
    'Given what ps -o lstart= printed of a process, padded with spaces, '
    'when its start is read, '
    'then it is the start alone, as Claude keeps it.',
    () {
      expect(
        MacReader.lstartIn('Mon Nov 30 14:23:16 2026    \n'),
        'Mon Nov 30 14:23:16 2026',
      );
    },
  );

  test(
    'Given what lsof -F pn +d printed of /private/tmp/sled/locks, process 22215 holding a thread\'s lock and notes.txt there, '
    'when the files held in /tmp/sled/locks, a link to it, are read, '
    'then each is held by 22215.',
    () {
      const recorded =
          'p22215\n'
          'f3\n'
          'n/private/tmp/sled/locks/0b0e5d9c-1111-4a1a-8a1a-000000000001.lock\n'
          'f4\n'
          'n/private/tmp/sled/locks/notes.txt\n';

      final held = MacReader.heldIn(recorded, {
        '/tmp/sled/locks',
        '/private/tmp/sled/locks',
      });

      expect(held, {
        '0b0e5d9c-1111-4a1a-8a1a-000000000001.lock': [22215],
        'notes.txt': [22215],
      });
    },
  );

  test(
    'Given what lsof -F pn +d printed of a folder 41 holds as its working folder, and a file in a folder inside it held by 40, '
    'when the files held right in that folder are read, '
    'then none is.',
    () {
      const recorded =
          'p40\n'
          'f5\n'
          'n/Users/me/sled/locks/old/a.lock\n'
          'p41\n'
          'fcwd\n'
          'n/Users/me/sled/locks\n';

      expect(MacReader.heldIn(recorded, {'/Users/me/sled/locks'}), isEmpty);
    },
  );

  test(
    'Given what KERN_PROCARGS2 gave of a process run as dart, "test", "a b" and an empty argument, after its path and its padding, then its environment, '
    'when its arguments are read, '
    'then they are those four, each whole.',
    () {
      final bytes = BytesBuilder()
        ..add((ByteData(4)..setInt32(0, 4, Endian.host)).buffer.asUint8List())
        ..add(utf8.encode('/sdk/bin/dart'))
        ..add([0, 0, 0, 0])
        ..add(utf8.encode('dart'))
        ..addByte(0)
        ..add(utf8.encode('test'))
        ..addByte(0)
        ..add(utf8.encode('a b'))
        ..addByte(0)
        ..addByte(0)
        ..add(utf8.encode('HOME=/Users/me'))
        ..addByte(0);

      expect(MacReader.argumentsIn(bytes.takeBytes()), [
        'dart',
        'test',
        'a b',
        '',
      ]);
    },
  );

  test(
    'Given what KERN_PROCARGS2 gave of a process run as dart and "HC_SCOPE=x", after its path and its padding, then its environment, HOME=/Users/me and HC_SCOPE=4417-a1b2, '
    'when its HC_SCOPE is read, '
    'then it is 4417-a1b2, from its environment, not its argument.',
    () {
      final bytes = BytesBuilder()
        ..add((ByteData(4)..setInt32(0, 2, Endian.host)).buffer.asUint8List())
        ..add(utf8.encode('/sdk/bin/dart'))
        ..add([0, 0, 0, 0])
        ..add(utf8.encode('dart'))
        ..addByte(0)
        ..add(utf8.encode('HC_SCOPE=x'))
        ..addByte(0)
        ..add(utf8.encode('HOME=/Users/me'))
        ..addByte(0)
        ..add(utf8.encode('HC_SCOPE=4417-a1b2'))
        ..addByte(0);

      expect(
        MacReader.variableOfIn(bytes.takeBytes(), 'HC_SCOPE'),
        '4417-a1b2',
      );
    },
  );

  test(
    'Given 8 GiB of RAM in pages of 16 KiB, 149982 of them anonymous, 703 of those purgeable, 93143 wired and 125163 in the compressor, '
    'when the RAM available is worked out, '
    'then it is the 8 GiB less the anonymous ones not purgeable, the wired ones and the compressor\'s.',
    () {
      expect(
        MacReader.availableOf(
          total: 8 * 1024 * 1024 * 1024,
          pageSize: 16384,
          pages: (
            internal: 149982,
            purgeable: 703,
            wired: 93143,
            compressor: 125163,
          ),
        ),
        8 * 1024 * 1024 * 1024 - (149982 - 703 + 93143 + 125163) * 16384,
      );
    },
  );

  group(
    'Given a Mac, bash, which the test starts in a scratch folder whose name holds a space, holding a lock there and running sleep 1800,',
    () {
      late Directory folder;
      late Process shell;
      late int sleeper;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp('mac reader.');
        addTearDown(() => folder.delete(recursive: true));
        await Directory('${folder.path}/locks').create();
        shell = await Process.start('/bin/bash', [
          '-c',
          r'exec 3> "$0/locks/sled.lock"; /bin/sleep 1800 3>&- & echo $!; wait',
          folder.path,
        ]);
        addTearDown(() async {
          Process.killPid(sleeper);
          shell.kill();
          await shell.exitCode;
        });
        sleeper = int.parse(
          (await untilDone(
            shell.stdout.transform(utf8.decoder).first,
            'the sleep\'s pid',
          )).trim(),
        );
      });

      group('when the Mac\'s reader reads it,', () {
        late SystemReading reading;
        late List<String>? command;
        late String? start;
        late Map<String, List<int>> held;
        late int? user;
        late String psStart;
        late int idUser;

        setUpAll(() async {
          final reader = MacReader();
          reading = (await reader.read())!;
          command = reader.commandOf(shell.pid);
          start = reader.startOf(shell.pid);
          held = reader.holding('${folder.path}/locks');
          user = reader.userId;
          // What the system's own tools say of them.
          psStart =
              '${Process.runSync('/bin/ps', ['-o', 'lstart=', '-p', '${shell.pid}'], environment: {'LC_ALL': 'C', 'TZ': 'UTC'}).stdout}'
                  .trim();
          idUser = int.parse(
            '${Process.runSync('/usr/bin/id', ['-u']).stdout}'.trim(),
          );
        });

        test(
          'then the sleep runs under bash, and bash under the test.',
          () {
            expect(
              [
                reading.processes![sleeper]!.parent,
                reading.processes![shell.pid]!.parent,
              ],
              [shell.pid, pid],
            );
          },
        );

        test(
          'then bash\'s command line is whole, its folder\'s space and all, as the reading and the reader both read it.',
          () {
            final whole = [
              '/bin/bash',
              '-c',
              r'exec 3> "$0/locks/sled.lock"; /bin/sleep 1800 3>&- & echo $!; wait',
              folder.path,
            ];

            expect(
              [reading.processes![shell.pid]!.command, command],
              [
                whole,
                whole,
              ],
            );
          },
        );

        test('then bash holds some memory, as its footprint.', () {
          expect(reading.processes![shell.pid]!.memory, greaterThan(0));
        });

        test(
          'then the system tells its CPUs, their busy time within their whole time, and its RAM with some available.',
          () {
            expect(
              [
                reading.cpus! > 0,
                reading.busy! < reading.total!,
                reading.memoryAvailable! < reading.memoryTotal!,
              ],
              [true, true, true],
            );
          },
        );

        test(
          'then bash\'s start is what ps says of it, as Claude keeps it.',
          () {
            expect(start, psStart);
          },
        );

        test('then bash alone holds the lock.', () {
          expect(held, {
            'sled.lock': [shell.pid],
          });
        });

        test('then the server runs as the user id says.', () {
          expect(user, idUser);
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a Mac, and /bin/sleep, a program of the system\'s own, which the test starts with S628=one in its environment,',
    () {
      late Process sleeper;

      setUp(() async {
        sleeper = await Process.start(
          '/bin/sleep',
          [
            '600',
          ],
          environment: {'S628': 'one'},
        );
        addTearDown(() async {
          sleeper.kill(ProcessSignal.sigkill);
          await untilDone(sleeper.exitCode, 'sleep\'s end');
        });
      });

      test(
        'when the Mac\'s reader reads HOME of the test\'s own process and S628 of sleep, '
        'then it reads the test\'s HOME as the test has it, and none of sleep\'s, as macOS shows another\'s process none of its own programs\' environment.',
        () {
          final reader = MacReader();

          expect(
            [
              reader.variableOf(pid, 'HOME'),
              reader.variableOf(sleeper.pid, 'S628'),
            ],
            [Platform.environment['HOME'], isNull],
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given a Mac, and its reader having read the machine once,',
    () {
      late MacReader reader;

      setUpAll(() async {
        reader = MacReader();
        await reader.read();
      });

      test(
        'when it reads the machine five times more, '
        'then this process holds as many references to its host as before.',
        () async {
          final before = _hostReferences();
          for (var reading = 0; reading < 5; reading++) {
            await reader.read();
          }

          expect(_hostReferences(), before);
        },
      );
    },
    testOn: 'mac-os',
  );
}

/// How many references this process holds to its send right to its host,
/// as Mach counts them (`mach_port_get_refs`), less the one asking its
/// name adds, which it gives back.
int _hostReferences() {
  final system = DynamicLibrary.process();
  final task = system.lookup<Uint32>('mach_task_self_').value;
  final host = system.lookupFunction<Uint32 Function(), int Function()>(
    'mach_host_self',
  )();
  final references = system
      .lookupFunction<
        Int32 Function(Uint32, Uint32, Uint32, Pointer<Uint32>),
        int Function(int, int, int, Pointer<Uint32>)
      >('mach_port_get_refs');
  final allocate = system
      .lookupFunction<
        Pointer<Uint32> Function(IntPtr),
        Pointer<Uint32> Function(int)
      >(
        'malloc',
      );
  final free = system
      .lookupFunction<
        Void Function(Pointer<Uint32>),
        void Function(Pointer<Uint32>)
      >(
        'free',
      );
  final release = system
      .lookupFunction<Int32 Function(Uint32, Uint32), int Function(int, int)>(
        'mach_port_deallocate',
      );
  final count = allocate(4);
  try {
    // MACH_PORT_RIGHT_SEND is 0.
    if (references(task, host, 0, count) != 0) {
      throw StateError('mach_port_get_refs failed');
    }
    // Less the one this ask added.
    return count.value - 1;
  } finally {
    release(task, host);
    free(count);
  }
}
