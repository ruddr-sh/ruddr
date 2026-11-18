@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr thread` (S94): each command's request and printed line, against a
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
    "Given a first message piped in, when thread open names its topic, then its request carries both and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["thread", "open", "--topic", "Release notes"],
        replies: ["t4 · Release notes"],
        input: "\nShall the notes list the fixes?\n\n",
      );

      expect(result, {
        "code": 0,
        "out": "t4 · Release notes\n",
        "err": "",
        "requests": [
          {
            "path": "/threads/open",
            "body": {
              "token": "test-token",
              "topic": "Release notes",
              "markdown": "\nShall the notes list the fixes?\n",
            },
          },
        ],
      });
    },
  );

  test(
    "Given no topic, when thread open is called, then the help of thread open is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(
        ["thread", "open"],
        replies: [],
        input: "A first message\n",
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("thread", "open"),
        "requests": [],
      });
    },
  );

  // More than a pipe holds: the CLI exits on its usage before it all goes
  // in, as a short message can when the machine is busy.
  test(
    "Given no topic and a first message longer than a pipe holds, when thread open is called, then the help of thread open is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(
        ["thread", "open"],
        replies: [],
        input: "A first message\n" * 65536,
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("thread", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given a reply piped in, when thread reply names its thread, then its request carries both and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["thread", "reply", "t4"],
        replies: ["t4 · replied"],
        input: "They do, under Fixed.\n",
      );

      expect(result, {
        "code": 0,
        "out": "t4 · replied\n",
        "err": "",
        "requests": [
          {
            "path": "/threads/reply",
            "body": {
              "token": "test-token",
              "thread": "t4",
              "markdown": "They do, under Fixed.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a thread its chat doesn't have, when thread reply is refused, then the server's refusal is printed with exit code 1.",
    () async {
      final result = await cli.run(
        ["thread", "reply", "t9"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "notFound",
            "message": "no thread t9 in your chat: one is t1, t2…",
          },
        ],
        input: "A reply\n",
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: no thread t9 in your chat: one is t1, t2…\n",
        "err": "",
        "requests": [
          {
            "path": "/threads/reply",
            "body": {
              "token": "test-token",
              "thread": "t9",
              "markdown": "A reply",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a thread, when thread resolve names it, then its request carries it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["thread", "resolve", "t4"],
        replies: ["t4 · resolved"],
      );

      expect(result, {
        "code": 0,
        "out": "t4 · resolved\n",
        "err": "",
        "requests": [
          {
            "path": "/threads/resolveByAgent",
            "body": {"token": "test-token", "thread": "t4"},
          },
        ],
      });
    },
  );
}
