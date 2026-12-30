@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// Frozen against the pre-S92 executable. These contract expectations stay
// unchanged when the dispatcher moves to cli_tools, but for help: since
// S122 a wrong command line prints the help of what it names, and
// `--help` that help, by form (test/goldens/help). All data is synthetic.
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
    "Given a role to start, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "start", "reviewer"],
        replies: ["started reviewer, chat 12"],
        input: "Read this patch.\n",
      );

      expect(result, {
        "code": 0,
        "out": "started reviewer, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/start",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": null,
              "worktree": null,
              "task": "Read this patch.",
              "model": null,
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a role to start, when it is started with --model astra and --effort xhigh, then its request carries both.",
    () async {
      final result = await cli.run(
        ["agent", "start", "reviewer", "--model", "astra", "--effort", "xhigh"],
        replies: ["started reviewer, chat 12"],
        input: "Read this patch.\n",
      );

      expect(result, {
        "code": 0,
        "out": "started reviewer, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/start",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": null,
              "worktree": null,
              "task": "Read this patch.",
              "model": "astra",
              "effort": "xhigh",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a role to start, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "start", "reviewer"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Read this patch.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/start",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": null,
              "worktree": null,
              "task": "Read this patch.",
              "model": null,
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a named member in a worktree, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--worktree",
          "topic",
          "--name",
          "review",
        ],
        replies: ["started review, chat 12"],
        input: "First line\n\n\n",
      );

      expect(result, {
        "code": 0,
        "out": "started review, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/start",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "worktree": "topic",
              "task": "First line\n\n",
              "model": null,
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a named member in a worktree, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--worktree",
          "topic",
          "--name",
          "review",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "First line\n\n\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/start",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "worktree": "topic",
              "task": "First line\n\n",
              "model": null,
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a Claude session to bring in, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--name",
          "review",
          "--session",
          "scratch-session",
        ],
        replies: ["brought in review, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "brought in review, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/bringIn",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "sessionId": "scratch-session",
              "kind": "claude",
              "stop": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a Claude session to bring in, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--name",
          "review",
          "--session",
          "scratch-session",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/bringIn",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "sessionId": "scratch-session",
              "kind": "claude",
              "stop": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a Codex session with stop requested, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--stop",
          "--session",
          "scratch-session",
          "--codex",
          "--name",
          "review",
        ],
        replies: ["review is in already, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "review is in already, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/bringIn",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "sessionId": "scratch-session",
              "kind": "codex",
              "stop": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a Codex session with stop requested, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "agent",
          "start",
          "reviewer",
          "--stop",
          "--session",
          "scratch-session",
          "--codex",
          "--name",
          "review",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/bringIn",
            "body": {
              "token": "test-token",
              "role": "reviewer",
              "name": "review",
              "sessionId": "scratch-session",
              "kind": "codex",
              "stop": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member message, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "send", "review"],
        replies: ["sent to review, chat 12"],
        input: "Hello\nworld\n",
      );

      expect(result, {
        "code": 0,
        "out": "sent to review, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {
              "token": "test-token",
              "name": "review",
              "text": "Hello\nworld",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member message, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "send", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Hello\nworld\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {
              "token": "test-token",
              "name": "review",
              "text": "Hello\nworld",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a message to another chat, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "send", "chat:5"],
        replies: ["sent to chat:5, chat 5"],
        input: "Hello",
      );

      expect(result, {
        "code": 0,
        "out": "sent to chat:5, chat 5\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {"token": "test-token", "name": "chat:5", "text": "Hello"},
          },
        ],
      });
    },
  );

  test(
    "Given a message to another chat, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "send", "chat:5"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Hello",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {"token": "test-token", "name": "chat:5", "text": "Hello"},
          },
        ],
      });
    },
  );

  test(
    "Given a denial reason, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "deny", "review", "a1"],
        replies: ["denied review's a1"],
        input: "Keep it local.\n",
      );

      expect(result, {
        "code": 0,
        "out": "denied review's a1\n",
        "err": "",
        "requests": [
          {
            "path": "/team/deny",
            "body": {
              "token": "test-token",
              "name": "review",
              "approvalId": "a1",
              "reason": "Keep it local.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a denial reason, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "deny", "review", "a1"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Keep it local.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/deny",
            "body": {
              "token": "test-token",
              "name": "review",
              "approvalId": "a1",
              "reason": "Keep it local.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a forwarded stop, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "forward", "review", "s1"],
        replies: ["forwarded review's s1"],
        input: "Needs the owner.\n",
      );

      expect(result, {
        "code": 0,
        "out": "forwarded review's s1\n",
        "err": "",
        "requests": [
          {
            "path": "/team/forward",
            "body": {
              "token": "test-token",
              "name": "review",
              "item": "s1",
              "note": "Needs the owner.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a forwarded stop, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "forward", "review", "s1"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Needs the owner.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/forward",
            "body": {
              "token": "test-token",
              "name": "review",
              "item": "s1",
              "note": "Needs the owner.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given an empty team, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(["agent", "ls"], replies: [[]]);

      expect(result, {
        "code": 0,
        "out": "no members\n",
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
    "Given an empty team, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "ls"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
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
    "Given members with multiline and absent messages, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "ls"],
        replies: [
          [
            {
              "__className__": "TeamMemberView",
              "name": "review",
              "chatId": 12,
              "role": "reviewer",
              "agentKind": "codex",
              "state": "working",
              "message": "  Reading\n the\tpatch  ",
            },
            {
              "__className__": "TeamMemberView",
              "name": "coordinator",
              "chatId": 8,
              "agentKind": "claude",
              "state": "idle",
            },
            {
              "__className__": "TeamMemberView",
              "name": "helper",
              "chatId": 13,
              "role": "helper",
              "agentKind": "codex",
              "state": "done",
              "message": "",
            },
          ],
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "review reviewer codex working Reading the patch\ncoordinator - claude idle\nhelper helper codex done\n",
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
    "Given members with multiline and absent messages, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "ls"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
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
    "Given a member working on S79, when its coordinator peeks at it, then the request names it and the server's lines are printed.",
    () async {
      final result = await cli.run(
        ["agent", "peek", "review"],
        replies: ["review · working · S79\n  ⎿  run 2 of 3"],
      );

      expect(result, {
        "code": 0,
        "out": "review · working · S79\n  ⎿  run 2 of 3\n",
        "err": "",
        "requests": [
          {
            "path": "/team/peek",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a running member, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "stop", "review"],
        replies: [true],
      );

      expect(result, {
        "code": 0,
        "out": "stopped review\n",
        "err": "",
        "requests": [
          {
            "path": "/team/stop",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a running member, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "stop", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/stop",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given an ended member, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "stop", "review"],
        replies: [false],
      );

      expect(result, {
        "code": 0,
        "out": "review had ended\n",
        "err": "",
        "requests": [
          {
            "path": "/team/stop",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given an ended member, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "stop", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/stop",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a member to detach, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "detach", "review"],
        replies: ["detached review, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "detached review, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/detach",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a member to detach, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "detach", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/detach",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a member to start fresh, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "fresh", "review"],
        replies: ["started review fresh, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "started review fresh, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/fresh",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given agent fresh with no name, when the command line is invalid, then the help of agent fresh is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "fresh"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "fresh"),
        "requests": [],
      });
    },
  );

  test(
    "Given a member to give the reviewer role, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "role", "parser", "reviewer"],
        replies: ["parser takes reviewer at its next idle moment, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "parser takes reviewer at its next idle moment, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/role",
            "body": {
              "token": "test-token",
              "name": "parser",
              "role": "reviewer",
            },
          },
        ],
      });
    },
  );

  test(
    "Given agent role with a name and no role, when the command line is invalid, then the help of agent role is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "role", "parser"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "role"),
        "requests": [],
      });
    },
  );

  test(
    "Given a member to run on sol at xhigh, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol", "xhigh"],
        replies: [
          "reviewer runs on sol · xhigh from its next idle moment, chat 12",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "reviewer runs on sol · xhigh from its next idle moment, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pick",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "model": "sol",
              "effort": "xhigh",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member to run on sol with no effort, when its command succeeds, then its request carries no effort, and its printed result matches the golden.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol"],
        replies: [
          "reviewer runs on sol · high from its next idle moment, chat 12",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "reviewer runs on sol · high from its next idle moment, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pick",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "model": "sol",
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given agent pick with a name, a model, an effort and one word more, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol", "xhigh", "now"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with a name and no model, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "pick", "reviewer"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given a pick of a model its member's agent doesn't list, when the server refuses it, then the refusal, with the agent's models, is printed with exit code 1.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sonnet"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "sonnet isn't one of codex's models: luna, terra, sol",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out":
            "refused: sonnet isn't one of codex's models: luna, terra, sol\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pick",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "model": "sonnet",
              "effort": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member to move to the Second subscription, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--subscription", "Second"],
        replies: ["reviewer moves to Second at its next rest, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "reviewer moves to Second at its next rest, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pickSubscription",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "subscription": "Second",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member to move to the Second subscription and be pinned there, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--subscription", "Second", "--pin"],
        replies: [
          "reviewer moves to Second at its next rest, pinned there, chat 12",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "reviewer moves to Second at its next rest, pinned there, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pinSubscription",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "subscription": "Second",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member whose pin its coordinator takes off, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--no-pin"],
        replies: ["reviewer is unpinned from Second, chat 12"],
      );

      expect(result, {
        "code": 0,
        "out": "reviewer is unpinned from Second, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/unpinSubscription",
            "body": {"token": "test-token", "name": "reviewer"},
          },
        ],
      });
    },
  );

  test(
    "Given agent pick with a pin and no subscription, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--pin"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with a model and a pin, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol", "--pin"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with a subscription and no pin on it, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--subscription", "Second", "--no-pin"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with another agent and no pin, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--agent", "codex", "--no-pin"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with a model and no pin, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol", "--no-pin"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent pick with a model and a subscription, when the command line is invalid, then the help of agent pick is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "sol", "--subscription", "Second"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "pick"),
        "requests": [],
      });
    },
  );

  test(
    "Given a pick of a subscription with no week left, when the server refuses it, then the refusal, with when it resets, is printed with exit code 1.",
    () async {
      final result = await cli.run(
        ["agent", "pick", "reviewer", "--subscription", "Second"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Second has no week left until 2026-11-30T09:00:00.000Z",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out":
            "refused: Second has no week left until 2026-11-30T09:00:00.000Z\n",
        "err": "",
        "requests": [
          {
            "path": "/team/pickSubscription",
            "body": {
              "token": "test-token",
              "name": "reviewer",
              "subscription": "Second",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a worktree branch, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["worktree", "add", "topic"],
        replies: ["/scratch/topic"],
      );

      expect(result, {
        "code": 0,
        "out": "/scratch/topic\n",
        "err": "",
        "requests": [
          {
            "path": "/team/addWorktree",
            "body": {"token": "test-token", "branch": "topic"},
          },
        ],
      });
    },
  );

  test(
    "Given a worktree branch, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["worktree", "add", "topic"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/addWorktree",
            "body": {"token": "test-token", "branch": "topic"},
          },
        ],
      });
    },
  );

  test(
    "Given a decision without scheduling flags, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell"],
        replies: ["shell/p8 · not blocking · v1"],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · not blocking · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": false,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a decision without scheduling flags, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": false,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a waiting decision, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--waits", "--topic", "shell"],
        replies: ["shell/p8 · waiting · v1"],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · waiting · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": true,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a waiting decision, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--waits", "--topic", "shell"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": true,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a decision that goes on with A, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell", "--goes-on-with", "A"],
        replies: ["shell/p8 · not blocking · v1"],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · not blocking · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": false,
              "goesOnWith": "A",
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a decision that goes on with A, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell", "--goes-on-with", "A"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "one",
              "waits": false,
              "goesOnWith": "A",
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given several choices on a page note, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--topic",
          "shell",
          "--several",
          "--waits",
          "--at",
          "#card",
          "--on",
          ".choice",
          "--from",
          "n3",
        ],
        replies: ["shell/p8 · waiting · v1"],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · waiting · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "several",
              "waits": true,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": "#card",
              "pageOn": ".choice",
              "fromNote": "n3",
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given several choices on a page note, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--topic",
          "shell",
          "--several",
          "--waits",
          "--at",
          "#card",
          "--on",
          ".choice",
          "--from",
          "n3",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input:
            "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "several",
              "waits": true,
              "goesOnWith": null,
              "markdown":
                  "# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
              "pageAt": "#card",
              "pageOn": ".choice",
              "fromNote": "n3",
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a check with its default answer, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell", "--check"],
        replies: ["shell/c2 · not blocking"],
        input: "# Check the window\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/c2 · not blocking · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "check",
              "waits": false,
              "goesOnWith": null,
              "markdown": "# Check the window",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a check with its default answer, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell", "--check"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "# Check the window\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "check",
              "waits": false,
              "goesOnWith": null,
              "markdown": "# Check the window",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a check asking approval, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--check",
          "--waits",
          "--answer",
          "Approve",
          "--topic",
          "shell",
        ],
        replies: ["shell/c2 · waiting"],
        input: "# Publish the window\n",
      );

      expect(result, {
        "code": 0,
        "out": "shell/c2 · waiting · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "check",
              "waits": true,
              "goesOnWith": null,
              "markdown": "# Publish the window",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": "Approve",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a check asking approval, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--check",
          "--waits",
          "--answer",
          "Approve",
          "--topic",
          "shell",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "# Publish the window\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "shell",
              "kind": "check",
              "waits": true,
              "goesOnWith": null,
              "markdown": "# Publish the window",
              "pageAt": null,
              "pageOn": null,
              "fromNote": null,
              "checkAnswer": "Approve",
            },
          },
        ],
      });
    },
  );

  test(
    "Given the latest decision version, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "show", "shell/p8"],
        replies: [
          "shell/p8 · waiting · v2\n# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · waiting · v2\n# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/show",
            "body": {"token": "test-token", "id": "shell/p8", "version": null},
          },
        ],
      });
    },
  );

  test(
    "Given the latest decision version, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "show", "shell/p8"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/show",
            "body": {"token": "test-token", "id": "shell/p8", "version": null},
          },
        ],
      });
    },
  );

  test(
    "Given a numbered decision version, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "show", "shell/p8", "--version", "2"],
        replies: [
          "shell/p8 · waiting · v2\n# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · waiting · v2\n# Choose a window\n## A. Docked {rec}\nIn the panel.\n## B. Separate\nIn a window.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/show",
            "body": {"token": "test-token", "id": "shell/p8", "version": 2},
          },
        ],
      });
    },
  );

  test(
    "Given a numbered decision version, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "show", "shell/p8", "--version", "2"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/show",
            "body": {"token": "test-token", "id": "shell/p8", "version": 2},
          },
        ],
      });
    },
  );

  test(
    "Given open decisions, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "list", "--open"],
        replies: [
          "shell/p8 · waiting · Choose a window\nshell/c2 · not blocking · Check the window",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "shell/p8 · waiting · Choose a window\nshell/c2 · not blocking · Check the window\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/listOpen",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given open decisions, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "list", "--open"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/listOpen",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given search words, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "find", "window", "layout"],
        replies: ["shell/p8\nshell/p4"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8\nshell/p4\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/find",
            "body": {"token": "test-token", "text": "window layout"},
          },
        ],
      });
    },
  );

  test(
    "Given search words, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "find", "window", "layout"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/find",
            "body": {"token": "test-token", "text": "window layout"},
          },
        ],
      });
    },
  );

  test(
    "Given a replacement block, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "patch", "shell/p8", "ctx"],
        replies: ["shell/p8 · v3 · block ctx"],
        input: "New context\n",
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · v3 · block ctx\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/patch",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "block": "ctx",
              "markdown": "New context",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a replacement block, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "patch", "shell/p8", "ctx"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "New context\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/patch",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "block": "ctx",
              "markdown": "New context",
            },
          },
        ],
      });
    },
  );

  test(
    "Given two capture paths, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "capture",
          "shell/p8",
          "a.rest.1280.light.png",
          "b.rest.1280.dark.png",
        ],
        replies: ["shell/p8 · 2 captures added"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · 2 captures added\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/addCaptures",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "paths": [
                File("a.rest.1280.light.png").absolute.path,
                File("b.rest.1280.dark.png").absolute.path,
              ],
            },
          },
        ],
      });
    },
  );

  test(
    "Given two capture paths, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "capture",
          "shell/p8",
          "a.rest.1280.light.png",
          "b.rest.1280.dark.png",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/addCaptures",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "paths": [
                File("a.rest.1280.light.png").absolute.path,
                File("b.rest.1280.dark.png").absolute.path,
              ],
            },
          },
        ],
      });
    },
  );

  test(
    "Given a decision to wait on, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "wait", "shell/p8"],
        replies: ["shell/p8 · waiting"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · waiting\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/wait",
            "body": {"token": "test-token", "id": "shell/p8"},
          },
        ],
      });
    },
  );

  test(
    "Given a decision to wait on, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "wait", "shell/p8"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/wait",
            "body": {"token": "test-token", "id": "shell/p8"},
          },
        ],
      });
    },
  );

  test(
    "Given an answered decision, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "settle", "shell/p8", "A", "B"],
        replies: ["shell/p8 · settled A B"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · settled A B\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/settle",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "options": ["A", "B"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given an answered decision, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "settle", "shell/p8", "A", "B"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/settle",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "options": ["A", "B"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given an answered check, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "settle", "shell/c2"],
        replies: ["shell/c2 · settled"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/c2 · settled\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/settle",
            "body": {"token": "test-token", "id": "shell/c2", "options": []},
          },
        ],
      });
    },
  );

  test(
    "Given an answered check, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "settle", "shell/c2"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/settle",
            "body": {"token": "test-token", "id": "shell/c2", "options": []},
          },
        ],
      });
    },
  );

  test(
    "Given a mistaken decision, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "withdraw", "shell/p8"],
        replies: ["shell/p8 · withdrawn"],
        input: "Asked twice.\n",
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · withdrawn\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/withdraw",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "reason": "Asked twice.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a mistaken decision, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "withdraw", "shell/p8"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Asked twice.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/withdraw",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "reason": "Asked twice.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given two commits to link, when its command succeeds, then its request, the folder it ran in with it (S702), and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "link", "shell/p8", "abc123", "def456"],
        replies: ["shell/p8 · linked abc123 def456"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · linked abc123 def456\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/link",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "commits": ["abc123", "def456"],
              "folder": Directory.current.path,
            },
          },
        ],
      });
    },
  );

  test(
    "Given two commits to link, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "link", "shell/p8", "abc123", "def456"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/link",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "commits": ["abc123", "def456"],
              "folder": Directory.current.path,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a decision note, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "reply", "shell/p8", "n1"],
        replies: ["shell/p8 · n2"],
        input: "Done.\n",
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8 · n2\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/reply",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "note": "n1",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a decision note, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["decision", "reply", "shell/p8", "n1"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Done.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/reply",
            "body": {
              "token": "test-token",
              "id": "shell/p8",
              "note": "n1",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a hook question, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["hook", "ask"],
        replies: ["Questions opened."],
        input: "{\"questions\":[]}\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\","
            "\"permissionDecision\":\"deny\","
            "\"permissionDecisionReason\":\"Questions opened.\"}}\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/ask",
            "body": {"token": "test-token", "input": "{\"questions\":[]}\n"},
          },
        ],
      });
    },
  );

  test(
    "Given a hook question, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["hook", "ask"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "{\"questions\":[]}\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/ask",
            "body": {"token": "test-token", "input": "{\"questions\":[]}\n"},
          },
        ],
      });
    },
  );

  test(
    "Given an HTML page, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["page", "open", "design/team/index.html", "--topic", "team"],
        replies: ["team · page · v1"],
      );

      expect(result, {
        "code": 0,
        "out": "team · page · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/open",
            "body": {
              "token": "test-token",
              "file": File("design/team/index.html").absolute.path,
              "topic": "team",
            },
          },
        ],
      });
    },
  );

  test(
    "Given an HTML page, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["page", "open", "design/team/index.html", "--topic", "team"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/open",
            "body": {
              "token": "test-token",
              "file": File("design/team/index.html").absolute.path,
              "topic": "team",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a topic before its page file, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["page", "open", "--topic", "team", "design/team/index.html"],
        replies: ["team · page · v1"],
      );

      expect(result, {
        "code": 0,
        "out": "team · page · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/open",
            "body": {
              "token": "test-token",
              "file": File("design/team/index.html").absolute.path,
              "topic": "team",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a topic before its page file, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["page", "open", "--topic", "team", "design/team/index.html"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/open",
            "body": {
              "token": "test-token",
              "file": File("design/team/index.html").absolute.path,
              "topic": "team",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page round with no answers, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["page", "publish", "team"],
        replies: ["team · v2"],
      );

      expect(result, {
        "code": 0,
        "out": "team · v2 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {"token": "test-token", "topic": "team", "answers": []},
          },
        ],
      });
    },
  );

  test(
    "Given a page round with no answers, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["page", "publish", "team"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {"token": "test-token", "topic": "team", "answers": []},
          },
        ],
      });
    },
  );

  test(
    "Given a page round answering two notes, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["page", "publish", "team", "--answers", "n3", "n5"],
        replies: ["team · v2 · resolved n3 n5 · opened p9"],
      );

      expect(result, {
        "code": 0,
        "out":
            "team · v2 · resolved n3 n5 · opened p9 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {
              "token": "test-token",
              "topic": "team",
              "answers": ["n3", "n5"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page round answering two notes, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["page", "publish", "team", "--answers", "n3", "n5"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {
              "token": "test-token",
              "topic": "team",
              "answers": ["n3", "n5"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page opened by mistake, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["page", "drop", "team"],
        replies: ["team · dropped · withdrew p1 p2"],
      );

      expect(result, {
        "code": 0,
        "out": "team · dropped · withdrew p1 p2\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/drop",
            "body": {"token": "test-token", "topic": "team"},
          },
        ],
      });
    },
  );

  test(
    "Given a page opened by mistake, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["page", "drop", "team"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/drop",
            "body": {"token": "test-token", "topic": "team"},
          },
        ],
      });
    },
  );

  test(
    "Given your own note on a review's lines at a commit, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "note",
          "open",
          "review-picker",
          "--on",
          "lib/picker.dart:58-60",
          "--at",
          "74271bd",
        ],
        replies: ["review-picker/n5"],
        input: "Is 58 the picker's first line?\n",
      );

      expect(result, {
        "code": 0,
        "out": "review-picker/n5\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/openNote",
            "body": {
              "token": "test-token",
              "topic": "review-picker",
              "on": "lib/picker.dart:58-60",
              "markdown": "Is 58 the picker's first line?",
              "at": "74271bd",
            },
          },
        ],
      });
    },
  );

  test(
    "Given your own note on a review itself, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "open", "review-picker", "--on", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Is the picker all of it?\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/openNote",
            "body": {
              "token": "test-token",
              "topic": "review-picker",
              "on": "review",
              "markdown": "Is the picker all of it?",
              "at": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page note to read back, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["note", "show", "team/n3"],
        replies: ["team/n3 · on you · on #rules"],
      );

      expect(result, {
        "code": 0,
        "out": "team/n3 · on you · on #rules\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/showNote",
            "body": {"token": "test-token", "note": "team/n3"},
          },
        ],
      });
    },
  );

  test(
    "Given a page note to read back, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "show", "team/n3"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/showNote",
            "body": {"token": "test-token", "note": "team/n3"},
          },
        ],
      });
    },
  );

  test(
    "Given a page's threads to list, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["note", "ls", "team"],
        replies: ["team/n3 · on #rules · on you"],
      );

      expect(result, {
        "code": 0,
        "out": "team/n3 · on #rules · on you\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/listNotes",
            "body": {"token": "test-token", "topic": "team"},
          },
        ],
      });
    },
  );

  test(
    "Given a page's threads to list, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "ls", "team"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/listNotes",
            "body": {"token": "test-token", "topic": "team"},
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a page note, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["note", "reply", "team/n3"],
        replies: ["team · n4"],
        input: "Done.\n",
      );

      expect(result, {
        "code": 0,
        "out": "team · n4\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/reply",
            "body": {
              "token": "test-token",
              "note": "team/n3",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a page note, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "reply", "team/n3"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Done.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/reply",
            "body": {
              "token": "test-token",
              "note": "team/n3",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a draft for GitHub in a page note's thread, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["note", "draft", "pr-rocket-sled-7/n1"],
        replies: ["pr-rocket-sled-7/n2"],
        input: "Thanks, fixed.\n",
      );

      expect(result, {
        "code": 0,
        "out": "pr-rocket-sled-7/n2\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/draft",
            "body": {
              "token": "test-token",
              "note": "pr-rocket-sled-7/n1",
              "markdown": "Thanks, fixed.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a draft for GitHub in a page note's thread, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "draft", "pr-rocket-sled-7/n1"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Thanks, fixed.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/draft",
            "body": {
              "token": "test-token",
              "note": "pr-rocket-sled-7/n1",
              "markdown": "Thanks, fixed.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page note to resolve, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["note", "resolve", "team/n3"],
        replies: ["team · resolved n3"],
      );

      expect(result, {
        "code": 0,
        "out": "team · resolved n3\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/resolve",
            "body": {"token": "test-token", "note": "team/n3"},
          },
        ],
      });
    },
  );

  test(
    "Given a page note to resolve, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["note", "resolve", "team/n3"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/resolve",
            "body": {"token": "test-token", "note": "team/n3"},
          },
        ],
      });
    },
  );

  test(
    "Given a chat headline, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "set", "now"],
        replies: ["now · v1"],
        input: "Building the window\n",
      );

      expect(result, {
        "code": 0,
        "out": "now · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "now",
              "title": null,
              "who": null,
              "markdown": "Building the window",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a chat headline, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "set", "now"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Building the window\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "now",
              "title": null,
              "who": null,
              "markdown": "Building the window",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a titled block with two members, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "state",
          "set",
          "s24",
          "--who",
          "review",
          "builder",
          "--title",
          "Window",
        ],
        replies: ["s24 · v2"],
        input: "Building\nThe panel\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v2 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": "Window",
              "who": ["review", "builder"],
              "markdown": "Building\nThe panel",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a titled block with two members, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "state",
          "set",
          "s24",
          "--who",
          "review",
          "builder",
          "--title",
          "Window",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Building\nThe panel\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": "Window",
              "who": ["review", "builder"],
              "markdown": "Building\nThe panel",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a block whose members are cleared, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "set", "s24", "--who"],
        replies: ["s24 · v3"],
        input: "Done\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v3 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": null,
              "who": [],
              "markdown": "Done",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a block whose members are cleared, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "set", "s24", "--who"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Done\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": null,
              "who": [],
              "markdown": "Done",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state item with no kind, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "item", "s24"],
        replies: ["s24 · v1"],
        input: "Building\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": null,
              "title": null,
              "who": null,
              "waits": null,
              "markdown": "Building",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state item with no kind, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "item", "s24"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Building\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": null,
              "title": null,
              "who": null,
              "waits": null,
              "markdown": "Building",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a feature item waiting on a decision, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        [
          "state",
          "item",
          "s24",
          "--feature",
          "Window",
          "--who",
          "builder",
          "--waits",
          "shell/p8",
        ],
        replies: ["s24 · v1"],
        input: "Building\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "feature",
              "title": "Window",
              "who": ["builder"],
              "waits": "shell/p8",
              "markdown": "Building",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a feature item waiting on a decision, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        [
          "state",
          "item",
          "s24",
          "--feature",
          "Window",
          "--who",
          "builder",
          "--waits",
          "shell/p8",
        ],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Building\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "feature",
              "title": "Window",
              "who": ["builder"],
              "waits": "shell/p8",
              "markdown": "Building",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a fix item with no members, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "item", "s24", "--fix", "Window", "--who"],
        replies: ["s24 · v1"],
        input: "Fixing\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "fix",
              "title": "Window",
              "who": [],
              "waits": null,
              "markdown": "Fixing",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a fix item with no members, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "item", "s24", "--fix", "Window", "--who"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Fixing\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/item",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "fix",
              "title": "Window",
              "who": [],
              "waits": null,
              "markdown": "Fixing",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a completed item, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "done", "s24", "Window", "built"],
        replies: ["s24 · done"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · done\n",
        "err": "",
        "requests": [
          {
            "path": "/state/done",
            "body": {
              "token": "test-token",
              "block": "s24",
              "line": "Window built",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a completed item, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "done", "s24", "Window", "built"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/done",
            "body": {
              "token": "test-token",
              "block": "s24",
              "line": "Window built",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a next feature, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "next", "s24", "--feature", "Window", "Build", "next"],
        replies: ["s24 · v2"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v2\n",
        "err": "",
        "requests": [
          {
            "path": "/state/next",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "feature",
              "title": "Window",
              "line": "Build next",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a next feature, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "next", "s24", "--feature", "Window", "Build", "next"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/next",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "feature",
              "title": "Window",
              "line": "Build next",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a next fix, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "next", "s24", "--fix", "Window", "Fix", "next"],
        replies: ["s24 · v2"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v2\n",
        "err": "",
        "requests": [
          {
            "path": "/state/next",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "fix",
              "title": "Window",
              "line": "Fix next",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a next fix, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "next", "s24", "--fix", "Window", "Fix", "next"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/next",
            "body": {
              "token": "test-token",
              "block": "s24",
              "kind": "fix",
              "title": "Window",
              "line": "Fix next",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state fact, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "fact", "s24", "Branch", "topic", "branch"],
        replies: ["s24 · v1"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v1\n",
        "err": "",
        "requests": [
          {
            "path": "/state/fact",
            "body": {
              "token": "test-token",
              "block": "s24",
              "label": "Branch",
              "value": "topic branch",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state fact, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "fact", "s24", "Branch", "topic", "branch"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/fact",
            "body": {
              "token": "test-token",
              "block": "s24",
              "label": "Branch",
              "value": "topic branch",
            },
          },
        ],
      });
    },
  );

  test(
    "Given flags retired, when a state flag is called, then its request and the server's refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "flag", "s24", "Waiting", "Owner", "answer"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message":
                "flags are retired: an edge the owner would meet in normal "
                "use becomes a unit at its land, and any other stays in its "
                "unit's record",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out":
            "refused: flags are retired: an edge the owner would meet in "
            "normal use becomes a unit at its land, and any other stays in "
            "its unit's record\n",
        "err": "",
        "requests": [
          {
            "path": "/state/flag",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": "Waiting",
              "line": "Owner answer",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state flag, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "flag", "s24", "Waiting", "Owner", "answer"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/flag",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": "Waiting",
              "line": "Owner answer",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a dropped block with its last line, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "drop", "s24", "Window", "built"],
        replies: ["s24 · dropped"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · dropped\n",
        "err": "",
        "requests": [
          {
            "path": "/state/drop",
            "body": {
              "token": "test-token",
              "block": "s24",
              "line": "Window built",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a dropped block with its last line, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "drop", "s24", "Window", "built"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/drop",
            "body": {
              "token": "test-token",
              "block": "s24",
              "line": "Window built",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a dropped block with no last line, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "drop", "s24"],
        replies: ["s24 · dropped"],
      );

      expect(result, {
        "code": 0,
        "out": "s24 · dropped\n",
        "err": "",
        "requests": [
          {
            "path": "/state/drop",
            "body": {"token": "test-token", "block": "s24", "line": null},
          },
        ],
      });
    },
  );

  test(
    "Given a dropped block with no last line, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "drop", "s24"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/drop",
            "body": {"token": "test-token", "block": "s24", "line": null},
          },
        ],
      });
    },
  );

  test(
    "Given a chat state, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "show"],
        replies: ["Window\ns24 · v2 · Building\nThe panel"],
      );

      expect(result, {
        "code": 0,
        "out": "Window\ns24 · v2 · Building\nThe panel\n",
        "err": "",
        "requests": [
          {
            "path": "/state/show",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a chat state, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "show"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/show",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a state question, when its command succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["state", "reply", "s24", "q1"],
        replies: ["s24 · q2"],
        input: "Done.\n",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · q2\n",
        "err": "",
        "requests": [
          {
            "path": "/state/reply",
            "body": {
              "token": "test-token",
              "block": "s24",
              "question": "q1",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a reply to a state question, when its command is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["state", "reply", "s24", "q1"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Done.\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/state/reply",
            "body": {
              "token": "test-token",
              "block": "s24",
              "question": "q1",
              "markdown": "Done.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given no arguments, when the command line is invalid, then the top list is printed with exit code 2.",
    () async {
      final result = await cli.run([], replies: []);

      expect(result, {"code": 2, "out": "", "err": help.top, "requests": []});
    },
  );

  test(
    "Given an unknown family, when the command line is invalid, then one line says the command is unknown and where the help is, with exit code 2.",
    () async {
      final result = await cli.run(["unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownGroup("unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given root help, when it runs, then the top list is printed with exit code 0.",
    () async {
      final result = await cli.run(["--help"], replies: []);

      expect(result, {"code": 0, "out": help.top, "err": "", "requests": []});
    },
  );

  test(
    "Given a help command, when the command line is invalid, then one line says the command is unknown and where the help is, with exit code 2.",
    () async {
      final result = await cli.run(["help"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownGroup("help"),
        "requests": [],
      });
    },
  );

  test(
    "Given root short help, when it runs, then the top list is printed with exit code 0.",
    () async {
      final result = await cli.run(["-h"], replies: []);

      expect(result, {"code": 0, "out": help.top, "err": "", "requests": []});
    },
  );

  test(
    "Given agent start, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "start"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent bring-in missing name, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--session",
        "s",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent send, when the command line is invalid, then the help of agent send is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "send"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "send"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent deny, when the command line is invalid, then the help of agent deny is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "deny", "review"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "deny"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent forward, when the command line is invalid, then the help of agent forward is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "forward", "review"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "forward"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent list extra operand, when the command line is invalid, then the help of agent ls is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "ls", "extra"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "ls"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent stop, when the command line is invalid, then the help of agent stop is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "stop"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "stop"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent detach, when the command line is invalid, then the help of agent detach is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent", "detach"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "detach"),
        "requests": [],
      });
    },
  );

  test(
    "Given worktree add, when the command line is invalid, then the help of worktree add is printed with exit code 2.",
    () async {
      final result = await cli.run(["worktree", "add"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("worktree", "add"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision open, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "open"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision show, when the command line is invalid, then the help of decision show is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "show"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision list, when the command line is invalid, then the help of decision list is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "list"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "list"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision find, when the command line is invalid, then the help of decision find is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "find"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "find"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision patch, when the command line is invalid, then the help of decision patch is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "patch",
        "shell/p8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "patch"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision capture, when the command line is invalid, then the help of decision capture is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "capture",
        "shell/p8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "capture"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision wait, when the command line is invalid, then the help of decision wait is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "wait"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "wait"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision settle, when the command line is invalid, then the help of decision settle is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "settle"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "settle"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision withdraw, when the command line is invalid, then the help of decision withdraw is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision", "withdraw"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "withdraw"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision link, when the command line is invalid, then the help of decision link is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "link",
        "shell/p8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "link"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision reply, when the command line is invalid, then the help of decision reply is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "reply",
        "shell/p8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "reply"),
        "requests": [],
      });
    },
  );

  test(
    "Given hook ask extra operand, when the command line is invalid, then the top list is printed with exit code 2, as it has no help.",
    () async {
      final result = await cli.run(["hook", "ask", "extra"], replies: []);

      expect(result, {"code": 2, "out": "", "err": help.top, "requests": []});
    },
  );

  test(
    "Given page open, when the command line is invalid, then the help of page open is printed with exit code 2.",
    () async {
      final result = await cli.run(["page", "open"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given page publish, when the command line is invalid, then the help of page publish is printed with exit code 2.",
    () async {
      final result = await cli.run(["page", "publish"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "publish"),
        "requests": [],
      });
    },
  );

  test(
    "Given page drop, when the command line is invalid, then the help of page drop is printed with exit code 2.",
    () async {
      final result = await cli.run(["page", "drop"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "drop"),
        "requests": [],
      });
    },
  );

  test(
    "Given note show, when the command line is invalid, then the help of note show is printed with exit code 2.",
    () async {
      final result = await cli.run(["note", "show"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("note", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given note ls, when the command line is invalid, then the help of note ls is printed with exit code 2.",
    () async {
      final result = await cli.run(["note", "ls"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("note", "ls"),
        "requests": [],
      });
    },
  );

  test(
    "Given note reply, when the command line is invalid, then the help of note reply is printed with exit code 2.",
    () async {
      final result = await cli.run(["note", "reply"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("note", "reply"),
        "requests": [],
      });
    },
  );

  test(
    "Given note resolve, when the command line is invalid, then the help of note resolve is printed with exit code 2.",
    () async {
      final result = await cli.run(["note", "resolve"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("note", "resolve"),
        "requests": [],
      });
    },
  );

  test(
    "Given state set, when the command line is invalid, then the help of state set is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "set"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given state item, when the command line is invalid, then the help of state item is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "item"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "item"),
        "requests": [],
      });
    },
  );

  test(
    "Given state done, when the command line is invalid, then the help of state done is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "done", "s24"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "done"),
        "requests": [],
      });
    },
  );

  test(
    "Given state next, when the command line is invalid, then the help of state next is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "next",
        "s24",
        "--feature",
        "Window",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "next"),
        "requests": [],
      });
    },
  );

  test(
    "Given state fact, when the command line is invalid, then the help of state fact is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "fact",
        "s24",
        "Branch",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "fact"),
        "requests": [],
      });
    },
  );

  test(
    "Given state flag, retired, with no help of its own, when the command line is invalid, then the top list is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "flag",
        "s24",
        "Waiting",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.top,
        "requests": [],
      });
    },
  );

  test(
    "Given state drop, when the command line is invalid, then the help of state drop is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "drop"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "drop"),
        "requests": [],
      });
    },
  );

  test(
    "Given state show extra operand, when the command line is invalid, then the help of state show is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "show", "extra"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given state reply, when the command line is invalid, then the help of state reply is printed with exit code 2.",
    () async {
      final result = await cli.run(["state", "reply", "s24"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "reply"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent without a subcommand, when the command line is invalid, then the agent group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["agent"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("agent"),
        "requests": [],
      });
    },
  );

  test(
    "Given agent help, when it runs, then the agent group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["agent", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("agent"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given agent unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["agent", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("agent", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given worktree without a subcommand, when the command line is invalid, then the worktree group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["worktree"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("worktree"),
        "requests": [],
      });
    },
  );

  test(
    "Given worktree help, when it runs, then the worktree group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["worktree", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("worktree"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given worktree unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["worktree", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("worktree", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision without a subcommand, when the command line is invalid, then the decision group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["decision"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("decision"),
        "requests": [],
      });
    },
  );

  test(
    "Given decision help, when it runs, then the decision group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["decision", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("decision"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given decision unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["decision", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("decision", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given page without a subcommand, when the command line is invalid, then the page group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["page"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("page"),
        "requests": [],
      });
    },
  );

  test(
    "Given page help, when it runs, then the page group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["page", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("page"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given page unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["page", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("page", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given note without a subcommand, when the command line is invalid, then the note group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["note"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("note"),
        "requests": [],
      });
    },
  );

  test(
    "Given note help, when it runs, then the note group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["note", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("note"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given a unit to wait for, when wake land succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "land", "S154"],
        replies: ["w3 · wakes you once S154's land ends"],
      );

      expect(result, {
        "code": 0,
        "out": "w3 · wakes you once S154's land ends\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/land",
            "body": {"token": "test-token", "unit": "S154"},
          },
        ],
      });
    },
  );

  test(
    "Given a unit to wait for, when wake land is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "land", "S999"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "notFound",
            "message": "no unit S999 in your team",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: no unit S999 in your team\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/land",
            "body": {"token": "test-token", "unit": "S999"},
          },
        ],
      });
    },
  );

  test(
    "Given an agent to wait for, when wake rest succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "rest", "chat:12"],
        replies: ["w4 · wakes you once chat:12 rests"],
      );

      expect(result, {
        "code": 0,
        "out": "w4 · wakes you once chat:12 rests\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/rest",
            "body": {"token": "test-token", "name": "chat:12"},
          },
        ],
      });
    },
  );

  test(
    "Given a time to wait for, when wake at succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "at", "11:00"],
        replies: ["w5 · wakes you at 11:00"],
      );

      expect(result, {
        "code": 0,
        "out": "w5 · wakes you at 11:00\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/at",
            "body": {"token": "test-token", "time": "11:00"},
          },
        ],
      });
    },
  );

  test(
    "Given wake at without its time, when the command line is invalid, then the help of wake at is printed with exit code 2.",
    () async {
      final result = await cli.run(["wake", "at"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("wake", "at"),
        "requests": [],
      });
    },
  );

  test(
    "Given wakes that wait, when wake list succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "list"],
        replies: [
          "w3 · wakes you once S154's land ends\n"
              "w4 · wakes you once chat:12 rests",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "w3 · wakes you once S154's land ends\n"
            "w4 · wakes you once chat:12 rests\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/list",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a wake that waits, when wake drop succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["wake", "drop", "w3"],
        replies: ["w3 · dropped"],
      );

      expect(result, {
        "code": 0,
        "out": "w3 · dropped\n",
        "err": "",
        "requests": [
          {
            "path": "/wakes/drop",
            "body": {"token": "test-token", "wake": "w3"},
          },
        ],
      });
    },
  );

  test(
    "Given instructions piped in, when routine set succeeds, then its request carries its name, its cron and them, and its printed result matches the golden.",
    () async {
      final result = await cli.run(
        ["routine", "set", "The week's posts", "--cron", "0 10 * * 0"],
        replies: ["The week's posts · Sundays at 10:00, next on 27 December"],
        input: "Write the week's posts.\n",
      );

      expect(result, {
        "code": 0,
        "out": "The week's posts · Sundays at 10:00, next on 27 December\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/set",
            "body": {
              "token": "test-token",
              "name": "The week's posts",
              "cron": "0 10 * * 0",
              "instructions": "Write the week's posts.",
              "startsFresh": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given instructions piped in, when routine set --fresh succeeds, then its request carries that it starts fresh, and its printed result matches the golden (S705).",
    () async {
      final result = await cli.run(
        ["routine", "set", "The numbers", "--cron", "0 8 * * *", "--fresh"],
        replies: [
          "The numbers · Every day at 08:00, next on 25 December · starts fresh",
        ],
        input: "Read the numbers.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "The numbers · Every day at 08:00, next on 25 December · starts fresh\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/set",
            "body": {
              "token": "test-token",
              "name": "The numbers",
              "cron": "0 8 * * *",
              "instructions": "Read the numbers.",
              "startsFresh": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given routine set without its cron, when the command line is invalid, then the help of routine set is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["routine", "set", "The week's posts"],
        replies: [],
        input: "Write the week's posts.\n",
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("routine", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given routines set, when routine ls succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["routine", "ls"],
        replies: [
          "The week's posts · Sundays at 10:00, next on 27 December\n"
              "The inbox · Every day at 08:00, off",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "The week's posts · Sundays at 10:00, next on 27 December\n"
            "The inbox · Every day at 08:00, off\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/list",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a routine that runs, when routine off succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["routine", "off", "The inbox"],
        replies: ["The inbox · Every day at 08:00, off"],
      );

      expect(result, {
        "code": 0,
        "out": "The inbox · Every day at 08:00, off\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/turn",
            "body": {"token": "test-token", "name": "The inbox", "on": false},
          },
        ],
      });
    },
  );

  test(
    "Given a routine turned off, when routine on succeeds, then its request and printed result match the golden.",
    () async {
      final result = await cli.run(
        ["routine", "on", "The inbox"],
        replies: ["The inbox · Every day at 08:00, next on 25 December"],
      );

      expect(result, {
        "code": 0,
        "out": "The inbox · Every day at 08:00, next on 25 December\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/turn",
            "body": {"token": "test-token", "name": "The inbox", "on": true},
          },
        ],
      });
    },
  );

  test(
    "Given another chat's routine, when routine drop is refused, then its request and refusal match the golden.",
    () async {
      final result = await cli.run(
        ["routine", "drop", "The inbox"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "notFound",
            "message": "you have no routine \"The inbox\"",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: you have no routine \"The inbox\"\n",
        "err": "",
        "requests": [
          {
            "path": "/routines/drop",
            "body": {"token": "test-token", "name": "The inbox"},
          },
        ],
      });
    },
  );

  test(
    "Given routine without a subcommand, when the command line is invalid, then the routine group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["routine"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("routine"),
        "requests": [],
      });
    },
  );

  test(
    "Given wake land without its unit, when the command line is invalid, then the help of wake land is printed with exit code 2.",
    () async {
      final result = await cli.run(["wake", "land"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("wake", "land"),
        "requests": [],
      });
    },
  );

  test(
    "Given wake without a subcommand, when the command line is invalid, then the wake group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["wake"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("wake"),
        "requests": [],
      });
    },
  );

  test(
    "Given wake help, when it runs, then the wake group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["wake", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("wake"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given note unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["note", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("note", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given state without a subcommand, when the command line is invalid, then the state group's help is printed with exit code 2.",
    () async {
      final result = await cli.run(["state"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.group("state"),
        "requests": [],
      });
    },
  );

  test(
    "Given state help, when it runs, then the state group's help is printed with exit code 0.",
    () async {
      final result = await cli.run(["state", "--help"], replies: []);

      expect(result, {
        "code": 0,
        "out": help.group("state"),
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given state unknown subcommand, when the command line is invalid, then one line says the command is unknown and where its group's help is, with exit code 2.",
    () async {
      final result = await cli.run(["state", "unknown"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.unknownCommand("state", "unknown"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate start name, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
        "a",
        "--name",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given a missing start value, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given an unknown start flag, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--codex",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate worktree, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--worktree",
        "a",
        "--worktree",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate session, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
        "a",
        "--session",
        "s",
        "--session",
        "t",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate codex, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
        "a",
        "--session",
        "s",
        "--codex",
        "--codex",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate stop, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
        "a",
        "--session",
        "s",
        "--stop",
        "--stop",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given bring-in worktree, when the command line is invalid, then the help of agent start is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "start",
        "reviewer",
        "--name",
        "a",
        "--session",
        "s",
        "--worktree",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "start"),
        "requests": [],
      });
    },
  );

  test(
    "Given a zero version, when the command line is invalid, then the help of decision show is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "show",
        "shell/p8",
        "--version",
        "0",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given a nonnumeric version, when the command line is invalid, then the help of decision show is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "show",
        "shell/p8",
        "--version",
        "new",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given a misplaced version, when the command line is invalid, then the help of decision show is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "show",
        "--version",
        "2",
        "shell/p8",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "show"),
        "requests": [],
      });
    },
  );

  test(
    "Given an empty answers flag, when the command line is invalid, then the help of page publish is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "page",
        "publish",
        "team",
        "--answers",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "publish"),
        "requests": [],
      });
    },
  );

  test(
    "Given two page files, when the command line is invalid, then the help of page open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "page",
        "open",
        "one.html",
        "two.html",
        "--topic",
        "team",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a missing page topic, when the command line is invalid, then the help of page open is printed with exit code 2.",
    () async {
      final result = await cli.run(["page", "open", "one.html"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a duplicate page topic, when the command line is invalid, then the help of page open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "page",
        "open",
        "one.html",
        "--topic",
        "a",
        "--topic",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a long option as a page file, when the command line is invalid, then the help of page open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "page",
        "open",
        "--file",
        "--topic",
        "team",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a conflicting decision kind, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "open",
        "--topic",
        "shell",
        "--check",
        "--several",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate decision topic, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "open",
        "--topic",
        "shell",
        "--topic",
        "other",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate waits, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "open",
        "--topic",
        "shell",
        "--waits",
        "--waits",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a missing decision option value, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "open",
        "--topic",
        "shell",
        "--on",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given an unknown decision option, when the command line is invalid, then the help of decision open is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "decision",
        "open",
        "--topic",
        "shell",
        "--unknown",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("decision", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a duplicate block title, when the command line is invalid, then the help of state set is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "set",
        "s24",
        "--title",
        "a",
        "--title",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given a missing block title, when the command line is invalid, then the help of state set is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "set",
        "s24",
        "--title",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate block members, when the command line is invalid, then the help of state set is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "set",
        "s24",
        "--who",
        "a",
        "--who",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given an unknown block flag, when the command line is invalid, then the help of state set is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "set",
        "s24",
        "--unknown",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "set"),
        "requests": [],
      });
    },
  );

  test(
    "Given a conflicting state item kind, when the command line is invalid, then the help of state item is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "item",
        "s24",
        "--feature",
        "a",
        "--fix",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "item"),
        "requests": [],
      });
    },
  );

  test(
    "Given a missing state item title, when the command line is invalid, then the help of state item is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "item",
        "s24",
        "--fix",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "item"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate state waits, when the command line is invalid, then the help of state item is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "item",
        "s24",
        "--waits",
        "a",
        "--waits",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "item"),
        "requests": [],
      });
    },
  );

  test(
    "Given duplicate item members, when the command line is invalid, then the help of state item is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "item",
        "s24",
        "--who",
        "a",
        "--who",
        "b",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "item"),
        "requests": [],
      });
    },
  );

  test(
    "Given an unknown next kind, when the command line is invalid, then the help of state next is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "state",
        "next",
        "s24",
        "--unknown",
        "Title",
        "Line",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("state", "next"),
        "requests": [],
      });
    },
  );

  test(
    "Given a name beginning with dashes, when its command runs, then its original arguments and output are preserved.",
    () async {
      final result = await cli.run(
        ["agent", "send", "--reviewer"],
        replies: ["sent to --reviewer, chat 12"],
        input: "Hello",
      );

      expect(result, {
        "code": 0,
        "out": "sent to --reviewer, chat 12\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {
              "token": "test-token",
              "name": "--reviewer",
              "text": "Hello",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a title beginning with dashes, when its command runs, then its original arguments and output are preserved.",
    () async {
      final result = await cli.run(
        ["state", "set", "s24", "--title", "--help"],
        replies: ["s24 · v1"],
        input: "Line",
      );

      expect(result, {
        "code": 0,
        "out": "s24 · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "s24",
              "title": "--help",
              "who": null,
              "markdown": "Line",
            },
          },
        ],
      });
    },
  );

  test(
    "Given literal search flags, when its command runs, then its original arguments and output are preserved.",
    () async {
      final result = await cli.run(
        ["decision", "find", "--version=2", "--", "-h"],
        replies: ["shell/p8"],
      );

      expect(result, {
        "code": 0,
        "out": "shell/p8\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/find",
            "body": {"token": "test-token", "text": "--version=2 -- -h"},
          },
        ],
      });
    },
  );

  test(
    "Given a server URL without its trailing slash, when its command runs, then its original arguments and output are preserved.",
    () async {
      final result = await cli.run(
        ["agent", "stop", "review"],
        replies: [true],
        trailingSlash: false,
      );

      expect(result, {
        "code": 0,
        "out": "stopped review\n",
        "err": "",
        "requests": [
          {
            "path": "/team/stop",
            "body": {"token": "test-token", "name": "review"},
          },
        ],
      });
    },
  );

  test(
    "Given a blocked member, when a message is sent, then the original delivery error is printed.",
    () async {
      final result = await cli.run(
        ["agent", "send", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "blocked",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Hello",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "not sent: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {"token": "test-token", "name": "review", "text": "Hello"},
          },
        ],
      });
    },
  );

  test(
    "Given a stopped member, when a message is sent, then the original delivery error is printed.",
    () async {
      final result = await cli.run(
        ["agent", "send", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "stopped",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Hello",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "not sent: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {"token": "test-token", "name": "review", "text": "Hello"},
          },
        ],
      });
    },
  );

  test(
    "Given a notFound member, when a message is sent, then the original delivery error is printed.",
    () async {
      final result = await cli.run(
        ["agent", "send", "review"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "notFound",
            "message": "Synthetic refusal.",
          },
        ],
        input: "Hello",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/team/send",
            "body": {"token": "test-token", "name": "review", "text": "Hello"},
          },
        ],
      });
    },
  );

  test(
    "Given no agent token, when a valid command runs, then the original missing-token refusal is printed.",
    () async {
      final result = await cli.run(["agent", "ls"], replies: [], token: null);

      expect(result, {
        "code": 1,
        "out":
            "refused: no RUDDR_TOKEN: only an agent the app started can call\n",
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given an empty agent token, when a valid command runs, then the original missing-token refusal is printed.",
    () async {
      final result = await cli.run(["agent", "ls"], replies: [], token: "");

      expect(result, {
        "code": 1,
        "out":
            "refused: no RUDDR_TOKEN: only an agent the app started can call\n",
        "err": "",
        "requests": [],
      });
    },
  );

  test(
    "Given no agent token, when the owner runs savings, then it asks the server for the last 7 days and prints what it read.",
    () async {
      final result = await cli.run(
        ["savings"],
        replies: [
          "2026-11-06 to 2026-11-12: where things stand opened once\n"
              "by day:\n"
              "  2026-11-12: opened once",
        ],
        token: null,
      );

      expect(result, {
        "code": 0,
        "out":
            "2026-11-06 to 2026-11-12: where things stand opened once\n"
            "by day:\n"
            "  2026-11-12: opened once\n",
        "err": "",
        "requests": [
          {
            "path": "/ruddr/savings",
            "body": {"days": 7},
          },
        ],
      });
    },
  );

  test(
    "Given an agent token, when the agent runs savings --days 3, then it asks the server for the last 3 days and prints what it read.",
    () async {
      final result = await cli.run(
        ["savings", "--days", "3"],
        replies: ["2026-11-10 to 2026-11-12: where things stand never opened"],
      );

      expect(result, {
        "code": 0,
        "out": "2026-11-10 to 2026-11-12: where things stand never opened\n",
        "err": "",
        "requests": [
          {
            "path": "/ruddr/savings",
            "body": {"days": 3},
          },
        ],
      });
    },
  );

  test(
    "Given no agent token, when savings --days 0 is refused, then the server's refusal is printed.",
    () async {
      final result = await cli.run(
        ["savings", "--days", "0"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "Synthetic refusal.",
          },
        ],
        status: 500,
        token: null,
      );

      expect(result, {
        "code": 1,
        "out": "refused: Synthetic refusal.\n",
        "err": "",
        "requests": [
          {
            "path": "/ruddr/savings",
            "body": {"days": 0},
          },
        ],
      });
    },
  );

  test(
    "Given savings --days week, when the command line is invalid, then the help of savings is printed with exit code 2.",
    () async {
      final result = await cli.run(
        ["savings", "--days", "week"],
        replies: [],
        token: null,
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("savings"),
        "requests": [],
      });
    },
  );

  test(
    "Given savings with an operand, when the command line is invalid, then the help of savings is printed with exit code 2.",
    () async {
      final result = await cli.run(["savings", "7"], replies: [], token: null);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("savings"),
        "requests": [],
      });
    },
  );

  test(
    "Given an unavailable endpoint, when the server responds with an HTTP error, then the original failure is printed.",
    () async {
      final result = await cli.run(
        ["state", "show"],
        replies: ["No route"],
        status: 404,
      );

      expect(result, {
        "code": 1,
        "out": "failed: ServerpodClientNotFound: Not found, statusCode: 404\n",
        "err": "",
        "requests": [
          {
            "path": "/state/show",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );
}
