@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr team report` (S357): its request and its printed lines, against a
// fake server. All data is synthetic.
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
    "Given a team, when team report runs with no --since, then its request asks for the last day's and the server's lines are printed.",
    () async {
      final result = await cli.run(
        ["team", "report"],
        replies: [
          "S79 · passed, round 1 · 1 round · blocker 0 · fix 1 · nit 0 · flag 0\n"
              "  r1 · fix 1 · server-implementer 8,000 · server-reviewer 2,000",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "S79 · passed, round 1 · 1 round · blocker 0 · fix 1 · nit 0 · flag 0\n"
            "  r1 · fix 1 · server-implementer 8,000 · server-reviewer 2,000\n",
        "err": "",
        "requests": [
          {
            "path": "/units/report",
            "body": {"token": "test-token", "since": null},
          },
        ],
      });
    },
  );

  test(
    "Given a team, when team report runs with --since 11-28, then its request carries it.",
    () async {
      final result = await cli.run(
        ["team", "report", "--since", "11-28"],
        replies: [
          "S78 · landed · 1 round · blocker 0 · fix 0 · nit 0 · flag 0",
        ],
      );

      expect(result, {
        "code": 0,
        "out": "S78 · landed · 1 round · blocker 0 · fix 0 · nit 0 · flag 0\n",
        "err": "",
        "requests": [
          {
            "path": "/units/report",
            "body": {"token": "test-token", "since": "11-28"},
          },
        ],
      });
    },
  );

  test(
    "Given a unit named after it, when team report is called with it, then the help of team report is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["team", "report", "S79"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("team", "report"),
        "requests": [],
      });
    },
  );
}
