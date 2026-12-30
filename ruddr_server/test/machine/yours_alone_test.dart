import 'dart:io';

import 'package:ruddr_server/src/machine/yours_alone.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart' show newScratch;

/// What Ruddr keeps is yours alone (S952; SPEC §15): its folders closed to
/// every other account of the computer as the server starts.
void main() {
  late List<String> logged;

  setUp(() => logged = []);

  /// Who may do what with what's at [path], as `chmod` writes it.
  String modeOf(String path) =>
      (FileStat.statSync(path).mode & 0x1ff).toRadixString(8);

  test(
    'Given a data folder from an install before, open to all, its chats\' database readable by all, '
    'when the server starts, '
    'then the folder is yours alone, and its database as it was.',
    () async {
      final folder = '${await newScratch('data')}/ruddr';
      await Directory(folder).create();
      await File('$folder/ruddr.db').writeAsString('chats');
      await Process.run('chmod', ['755', folder]);
      await Process.run('chmod', ['644', '$folder/ruddr.db']);

      await closeToOthers([folder], log: logged.add);

      expect([modeOf(folder), modeOf('$folder/ruddr.db')], ['700', '644']);
    },
  );

  test(
    'Given a folder that your group may write in, and one that is yours alone, '
    'when the server starts, '
    'then both are yours alone.',
    () async {
      final root = await newScratch('data');
      for (final name in ['shared', 'closed']) {
        await Directory('$root/$name').create();
      }
      await Process.run('chmod', ['775', '$root/shared']);
      await Process.run('chmod', ['700', '$root/closed']);

      await closeToOthers(['$root/shared', '$root/closed'], log: logged.add);

      expect(
        [modeOf('$root/shared'), modeOf('$root/closed')],
        ['700', '700'],
      );
    },
  );

  test(
    'Given a folder that isn\'t there, '
    'when the server starts, '
    'then none is made, and nothing is logged.',
    () async {
      final folder = '${await newScratch('data')}/none';

      await closeToOthers([folder], log: logged.add);

      expect([Directory(folder).existsSync(), logged], [false, isEmpty]);
    },
  );

  test(
    'Given a folder that nobody can close, as one of /proc, before one that you can, '
    'when the server starts, '
    'then the log says once that others can open the first, and the second is yours alone.',
    () async {
      final folder = '${await newScratch('data')}/ruddr';
      await Directory(folder).create();
      await Process.run('chmod', ['755', folder]);

      await closeToOthers(['/proc/self', folder], log: logged.add);

      expect(
        [logged, modeOf(folder)],
        [
          [
            'other accounts of this computer can open /proc/self: '
                'Operation not permitted',
          ],
          '700',
        ],
      );
    },
    testOn: 'linux',
  );
}
