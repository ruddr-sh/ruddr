@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr team report` (S357), `ruddr team check` and the role files
// `ruddr agent ls` names (agents-cli/p1 2): each command's request and its
// printed lines, against a fake server. All data is synthetic.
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

  test(
    "Given a coordinator's team, when team check is called, then its request carries the token and the server's lines are printed.",
    () async {
      final result = await cli.run(
        ["team", "check"],
        replies: [
          "read team.yaml and 2 roles\n"
              "server-implementer   standard · reviewed by server-reviewer   from its role",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "read team.yaml and 2 roles\n"
            "server-implementer   standard · reviewed by server-reviewer   from its role\n",
        "err": "",
        "requests": [
          {
            "path": "/team/check",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a member in a role read from its project's file and its coordinator in none, when agent ls is called, then the member's line names its role and that file.",
    () async {
      final result = await cli.run(
        ["agent", "ls"],
        replies: [
          [
            {
              "__className__": "TeamMemberView",
              "name": "server-implementer",
              "chatId": 11,
              "role": "implementer",
              "roleFile": ".agents/roles/implementer.md",
              "agentKind": "claude",
              "state": "idle",
            },
            {
              "__className__": "TeamMemberView",
              "name": "coordinator",
              "chatId": 5,
              "agentKind": "claude",
              "state": "idle",
            },
          ],
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "server-implementer implementer (.agents/roles/implementer.md) claude idle\n"
            "coordinator - claude idle\n",
        "err": "",
        "requests": [
          {
            "path": "/team/list",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a member pinned to Second by its coordinator, one pinned to Main by the owner, and one on Main moving to Second, when agent ls is called, then each line names its subscription, its move and whose pin holds it, before its message.",
    () async {
      final result = await cli.run(
        ["agent", "ls"],
        replies: [
          [
            {
              "__className__": "TeamMemberView",
              "name": "server-implementer",
              "chatId": 11,
              "agentKind": "claude",
              "state": "working",
              "contextTokens": 182400,
              "message": "Writing tests",
              "subscription": "Second",
              "pinnedAt": "2026-11-27T09:00:00.000Z",
              "pinnedBy": "coordinator",
            },
            {
              "__className__": "TeamMemberView",
              "name": "reviewer",
              "chatId": 12,
              "agentKind": "claude",
              "state": "idle",
              "subscription": "Main",
              "pinnedAt": "2026-11-27T09:00:00.000Z",
            },
            {
              "__className__": "TeamMemberView",
              "name": "scribe",
              "chatId": 13,
              "agentKind": "claude",
              "state": "working",
              "subscription": "Main",
              "subscriptionPick": "Second",
            },
          ],
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "server-implementer - claude working context:182k "
            "subscription:Second pinned:coordinator Writing tests\n"
            "reviewer - claude idle subscription:Main pinned:owner\n"
            "scribe - claude working subscription:Main moves:Second\n",
        "err": "",
        "requests": [
          {
            "path": "/team/list",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );
}
