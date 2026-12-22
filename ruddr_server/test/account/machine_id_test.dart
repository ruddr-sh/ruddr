import 'dart:io';

import 'package:ruddr_server/src/account/machine_id.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:test/test.dart';

import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';

/// This machine's id for Ruddr's cloud (S418; payments.md, Signing in and
/// the plan): the hash of the system's own id, which never leaves the
/// machine, so it holds across Ruddr's reinstalls. macOS's IOPlatformUUID,
/// Windows' MachineGuid inside WSL, read with reg.exe, else Linux's
/// /etc/machine-id, which a WSL without interop reads, saying so once (S418
/// answer). Every system file is a scratch one, and ioreg and reg.exe are
/// stand-ins, run in these Linux tests alone (AGENTS.md).
void main() {
  group(
    'Given a Linux machine whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('machine-id');
        await writeFiles(root, {
          'etc/machine-id': '5d41402abc4b2a76b9719d911017c592\n',
        });
      });

      test(
        'when two readers read its id, '
        'then both give the SHA-256 of Ruddr\'s salt and that id, never the id itself.',
        () async {
          final ids = [
            await MachineId(os: MachineOs.linux, root: root).read(),
            await MachineId(os: MachineOs.linux, root: root).read(),
          ];

          expect(ids, [
            'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
            'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
          ]);
        },
      );
    },
  );

  group(
    'Given WSL whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, and Windows\' reg.exe telling MachineGuid 7c9e6679-7425-40de-944b-e07fc1f90ae7,',
    () {
      late String root;
      late String drive;

      setUp(() async {
        root = await newScratch('machine-id');
        drive = await newScratch('windows-c');
        await writeFiles(root, {
          'etc/machine-id': '5d41402abc4b2a76b9719d911017c592\n',
        });
        writeExecutable(
          '$drive/Windows/System32/reg.exe',
          '#!/bin/sh\n'
              '[ "\$*" = \'query HKLM\\SOFTWARE\\Microsoft\\Cryptography /v MachineGuid\' ] || exit 1\n'
              "printf '\\r\\nHKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Cryptography\\r\\n'\n"
              "printf '    MachineGuid    REG_SZ    7c9e6679-7425-40de-944b-e07fc1f90ae7\\r\\n\\r\\n'\n",
        );
      });

      test(
        'when its id is read, '
        'then it is MachineGuid\'s, as a new distro keeps it.',
        () async {
          final id = await MachineId(
            os: MachineOs.linux,
            vm: 'WSL',
            root: root,
            windowsDrive: () async => drive,
          ).read();

          expect(
            id,
            '436a08a550048a463f04e3f9e031e72e0fb8c7517a2fef649d7f65f99ad93460',
          );
        },
      );
    },
  );

  group(
    'Given WSL whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, its interop off, so Windows\' reg.exe can\'t run,',
    () {
      late String root;
      late String drive;

      setUp(() async {
        root = await newScratch('machine-id');
        drive = await newScratch('windows-c');
        await writeFiles(root, {
          'etc/machine-id': '5d41402abc4b2a76b9719d911017c592\n',
        });
        // A Windows program, which Linux can't run without interop.
        await writeFiles(drive, {'Windows/System32/reg.exe': 'MZ'});
      });

      group('when its id is read twice,', () {
        late List<String?> ids;
        late List<String> said;

        setUp(() async {
          said = [];
          final reader = MachineId(
            os: MachineOs.linux,
            vm: 'WSL',
            root: root,
            windowsDrive: () async => drive,
            log: said.add,
          );
          ids = [await reader.read(), await reader.read()];
        });

        test('then both are its /etc/machine-id\'s (S418 answer).', () {
          expect(ids, [
            'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
            'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
          ]);
        });

        test(
          'then the server\'s log says so once (S418 answer).',
          () {
            expect(said, [
              allOf(
                startsWith('Windows\' MachineGuid couldn\'t be read ('),
                endsWith(
                  '): this machine\'s id is WSL\'s own /etc/machine-id, which '
                  'a new distro changes',
                ),
              ),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a Mac whose ioreg tells IOPlatformUUID 3F2504E0-4F89-11D3-9A0C-0305E82C3301,',
    () {
      late String ioreg;

      setUp(() async {
        final folder = await newScratch('ioreg');
        ioreg = writeExecutable(
          '$folder/ioreg',
          '#!/bin/sh\n'
              '[ "\$*" = "-rd1 -c IOPlatformExpertDevice" ] || exit 1\n'
              "printf '+-o J314sAP  <class IOPlatformExpertDevice>\\n'\n"
              "printf '    \"IOPlatformUUID\" = \"3F2504E0-4F89-11D3-9A0C-0305E82C3301\"\\n'\n",
        ).path;
      });

      test(
        'when its id is read, '
        'then it is IOPlatformUUID\'s, whatever its case.',
        () async {
          final id = await MachineId(os: MachineOs.macOS, ioreg: ioreg).read();

          expect(
            id,
            '43be2750985a2ebbfcba836257b040e7f74e5e9c31b11fd48353aa877f360a09',
          );
        },
      );
    },
  );

  group('Given a Linux machine with no machine id of its own,', () {
    late String root;

    setUp(() async {
      root = await newScratch('machine-id');
      await Directory('$root/etc').create();
    });

    test(
      'when its id is read, '
      'then there is none, and the server\'s log says it can\'t sign in.',
      () async {
        final said = <String>[];

        final id = await MachineId(
          os: MachineOs.linux,
          root: root,
          log: said.add,
        ).read();

        expect(
          [id, said],
          [
            null,
            ['this machine\'s id couldn\'t be read, so it can\'t sign in'],
          ],
        );
      },
    );
  });
}
