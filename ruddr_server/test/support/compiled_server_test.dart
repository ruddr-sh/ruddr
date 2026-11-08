@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'server_process.dart';

void main() {
  group(
    'Given a compiled server whose build was last started ten minutes ago,',
    () {
      late File mark;
      late DateTime aged;

      setUpAll(() async {
        final executable = await compiledServer();
        mark = File('${File(executable).parent.parent.parent.path}/used');
        aged = DateTime.now().subtract(const Duration(minutes: 10));
        await mark.setLastModified(aged);
      });

      group('when a test of the same run starts it again,', () {
        late DateTime renewed;

        setUpAll(() async {
          await compiledServer();
          renewed = await mark.lastModified();
        });

        test(
          "then its build's mark is renewed to that start, "
          'so the build is kept an hour from then.',
          () {
            expect(
              renewed.difference(aged),
              greaterThan(const Duration(minutes: 9)),
            );
          },
        );
      });
    },
  );
}
