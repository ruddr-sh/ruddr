@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr agent compact` (S165, S175): a coordinator's compaction of its
// member, with the focus it keeps piped in or from --file; a call naming
// none goes to the server, which refuses it. All data is synthetic.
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
    "Given a focus of two lines piped in, "
    "when agent compact is called for the member review, "
    "then its request names review and carries the focus without its last line end, and its line is printed.",
    () async {
      final result = await cli.run(
        ["agent", "compact", "review"],
        replies: ["review compacts at its turn's end, chat 18"],
        input: "S165 in hand.\nNext: compactions.dart.\n",
      );

      expect(result, {
        "code": 0,
        "out": "review compacts at its turn's end, chat 18\n",
        "err": "",
        "requests": [
          {
            "path": "/team/compact",
            "body": {
              "token": "test-token",
              "name": "review",
              "focus": "S165 in hand.\nNext: compactions.dart.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given nothing piped in, "
    "when agent compact is called for the member review, "
    "then its request names review with an empty focus.",
    () async {
      final result = await cli.run(
        ["agent", "compact", "review"],
        replies: ["review compacts at its turn's end, chat 18"],
      );

      expect(result, {
        "code": 0,
        "out": "review compacts at its turn's end, chat 18\n",
        "err": "",
        "requests": [
          {
            "path": "/team/compact",
            "body": {"token": "test-token", "name": "review", "focus": ""},
          },
        ],
      });
    },
  );

  group(
    "Given a coordinator's folder holding focus.md, ending in a line end,",
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp("coordinator.");
        addTearDown(() => folder.delete(recursive: true));
        await File(
          "${folder.path}/focus.md",
        ).writeAsString("S165: the lane, then the tests.\n");
      });

      test(
        "when agent compact is called from that folder for the member review with --file focus.md, "
        "then its request carries the file's text without its last line end.",
        () async {
          final result = await cli.run(
            ["agent", "compact", "review", "--file", "focus.md"],
            replies: ["review compacts at its turn's end, chat 18"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "review compacts at its turn's end, chat 18\n",
            "err": "",
            "requests": [
              {
                "path": "/team/compact",
                "body": {
                  "token": "test-token",
                  "name": "review",
                  "focus": "S165: the lane, then the tests.",
                },
              },
            ],
          });
        },
      );
    },
  );

  test(
    "Given a server that refuses a compaction naming no member, "
    "when agent compact is called with no name, "
    "then its request names no one and the refusal is printed with exit code 1.",
    () async {
      final result = await cli.run(
        ["agent", "compact"],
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
            "path": "/team/compact",
            "body": {"token": "test-token", "name": null, "focus": ""},
          },
        ],
      });
    },
  );

  test(
    "Given agent compact with two names, "
    "when the command line is invalid, "
    "then the help of agent compact is printed with exit code 2.",
    () async {
      final result = await cli.run([
        "agent",
        "compact",
        "review",
        "parser",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("agent", "compact"),
        "requests": [],
      });
    },
  );
}
