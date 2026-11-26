@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// `ruddr page new` (S208): a page from the kit's template, which the server
// writes in the agent's folder. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given the server writing lands.html in /work/app, '
    'when page new lands is called, '
    'then its request carries the topic, and it prints the path the server gives.',
    () async {
      final result = await cli.run(
        ['page', 'new', 'lands'],
        replies: ['/work/app/lands.html'],
      );

      expect(result, {
        'code': 0,
        'out': '/work/app/lands.html\n',
        'err': '',
        'requests': [
          {
            'path': '/pages/create',
            'body': {'token': 'test-token', 'topic': 'lands'},
          },
        ],
      });
    },
  );
}
