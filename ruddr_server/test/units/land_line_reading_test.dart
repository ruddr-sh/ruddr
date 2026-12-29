import 'package:test/test.dart';

import 'support/laid_units.dart';

/// How a line of units is read (S806; lands.md, *A line of units*): each
/// commit against the patch its unit passed with, as git alone places it
/// there; and, once its checks fail, whose commits touch what a failed test
/// reads. One whose migration was made again is
/// land_line_migration_test.dart's.
void main() {
  group(
    'Given a line of 102 units on main, S1 to S102, a commit each, S101 built over S100,',
    () {
      late LaidUnits laid;

      setUpAll(() async {
        laid = await LaidUnits.start();
        for (var n = 1; n <= 102; n++) {
          await laid.commit('S$n: Adds it', {'s$n.txt': 'S$n\n'});
        }
      });

      test(
        'when it\'s read, '
        'then it holds more than GitHub merges, its first part to end on S99, as S101 needs S100 beside it.',
        () async {
          final line = await laid.read(over: {'S101': 'S100'});

          expect(line.lacks, [
            'the line holds 102 commits, and GitHub merges 100 of a pull '
                'request at most: end its first part on S99',
          ]);
        },
      );
    },
  );

  group(
    'Given S81\'s passed patch, which adds a line after "two" in notes.txt, '
    'and a line on main where S80 changes "one", the line before "two", and S81 stands over it,',
    () {
      late LaidUnits laid;

      setUpAll(() async {
        laid = await LaidUnits.start({'notes.txt': 'one\ntwo\nthree\n'});
        await laid.pass('S81', {'notes.txt': 'one\ntwo\nS81\nthree\n'});
        await laid.commit('S80: Changes it', {
          'notes.txt': 'one, by S80\ntwo\nthree\n',
        });
        await laid.commit('S81: Adds it', {
          'notes.txt': 'one, by S80\ntwo\nS81\nthree\n',
        });
      });

      test(
        'when it\'s read, '
        'then S81 stands as it passed, as git alone places its patch there.',
        () async {
          final line = await laid.read();

          expect(line.commits.last.lacks, isEmpty);
          expect(line.commits.last.reader, isNull);
        },
      );
    },
  );

  group(
    'Given S81\'s passed patch, which adds a dock that reads \'on hold\', '
    'and a line on main where S81\'s reads \'onhold\',',
    () {
      late LaidUnits laid;

      setUpAll(() async {
        laid = await LaidUnits.start();
        await laid.pass('S81', {
          'dock.dart': "const dock = 'on hold';\n",
        });
        await laid.commit('S81: Adds a dock', {
          'dock.dart': "const dock = 'onhold';\n",
        });
      });

      test(
        'when it\'s read, '
        'then S81 isn\'t as it passed, though git gives the two patches one id.',
        () async {
          final line = await laid.read();

          expect(line.commits.single.lacks, [
            'isn\'t as it passed, and nobody read it so: its patch in the '
                'line is ${line.commits.single.id}',
          ]);
        },
      );
    },
  );

  group(
    'Given a line on main whose S80 changes nothing and whose S81 is a merge,',
    () {
      late LaidUnits laid;

      setUpAll(() async {
        laid = await LaidUnits.start();
        final main = await laid.at();
        await laid.commit('S79: Adds it', {'s79.txt': 'S79\n'});
        await laid.commit('S80: Adds nothing', {});
        await laid.merge('S81: Merges', main);
      });

      test(
        'when it\'s read, '
        'then S80\'s commit is one GitHub leaves out, and S81\'s no unit\'s own.',
        () async {
          final line = await laid.read();

          final s80 = line.commits.singleWhere((each) => each.name == 'S80');
          expect(s80.lacks, [
            allOf(
              startsWith('changes nothing, as '),
              endsWith(', and GitHub leaves such a commit out'),
            ),
          ]);
          expect(line.commits.last.lacks, [startsWith('is a merge, ')]);
        },
      );
    },
  );

  group(
    'Given a line of a Dart package: S80 its test\'s helper, S81 what lib/page.dart exports, S82 what lib/page.dart imports, and S83 the test itself, which imports that helper, which imports lib/page.dart,',
    () {
      late LaidUnits laid;

      setUpAll(() async {
        laid = await LaidUnits.start({
          'app/pubspec.yaml': 'name: pages\n',
          'app/lib/page.dart':
              "import 'store.dart';\nexport 'src/title.dart';\n",
          'app/lib/store.dart': 'int store = 0;\n',
          'app/lib/src/title.dart': 'int title = 0;\n',
          'app/test/support/open.dart':
              "import 'package:pages/page.dart';\nvoid open() => title;\n",
          'app/test/page_test.dart':
              "import 'support/open.dart';\nvoid main() => open();\n",
        });
        await laid.commit('S80: Its helper', {
          'app/test/support/open.dart':
              "import 'package:pages/page.dart';\nvoid open() => title + 1;\n",
        });
        await laid.commit('S81: Its title', {
          'app/lib/src/title.dart': 'int title = 1;\n',
        });
        await laid.commit('S82: Its store', {
          'app/lib/store.dart': 'int store = 1;\n',
        });
        await laid.commit('S83: Its test', {
          'app/test/page_test.dart':
              "import 'support/open.dart';\nvoid main() => open() ?? open();\n",
        });
      });

      test(
        'when test/page_test.dart fails, '
        'then it names S83, which changes it, and S80 and S81, which change what it imports, and never S82, behind a file of lib.',
        () async {
          final said = await laid.failing([
            (job: 'app 1 of 1', file: 'test/page_test.dart', name: 'Opens.'),
          ]);

          expect(said, [
            'app/test/page_test.dart · S83 changes it · S80 and S81 change '
                'what it imports',
            '  Opens.',
          ]);
        },
      );
    },
  );
}
