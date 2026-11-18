@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr review open` (S115): its request and printed line, against a fake
// server. All data is synthetic.
void main() {
  late CliHarness cli;
  final help = HelpGoldens();

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    "Given a PR's URL, "
    "when review open is called with it, "
    "then its request carries it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["review", "open", "https://github.com/acme/rocket-sled/pull/7"],
        replies: ["pr-rocket-sled-7 · review"],
      );

      expect(result, {
        "code": 0,
        "out": "pr-rocket-sled-7 · review\n",
        "err": "",
        "requests": [
          {
            "path": "/reviews/openFor",
            "body": {
              "token": "test-token",
              "url": "https://github.com/acme/rocket-sled/pull/7",
            },
          },
        ],
      });
    },
  );

  test(
    "Given no URL, "
    "when review open is called, "
    "then its request carries none, for the caller's branch, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["review", "open"],
        replies: ["review-picker · review · moved here"],
      );

      expect(result, {
        "code": 0,
        "out": "review-picker · review · moved here\n",
        "err": "",
        "requests": [
          {
            "path": "/reviews/openFor",
            "body": {"token": "test-token", "url": null},
          },
        ],
      });
    },
  );

  test(
    "Given two URLs, "
    "when review open is called, "
    "then the help of review open is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "review",
        "open",
        "https://github.com/acme/rocket-sled/pull/7",
        "https://github.com/acme/rocket-sled/pull/8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("review", "open"),
        "requests": [],
      });
    },
  );
}
