@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// `ruddr agent send --file` (L161): a send's message from a file in the
// member's folder, as Codex's rule runs it. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  group(
    "Given a member's folder holding message.md, Markdown of two paragraphs with a dollar sign, backticks and quotes, ending in a line end,",
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp("member.");
        addTearDown(() => folder.delete(recursive: true));
        await File("${folder.path}/message.md").writeAsString(
          "Done: S79\n"
          "\n"
          "`\$HOME/notes` is read as \"~/notes\" now.\n",
        );
      });

      test(
        "when agent send coordinator is called from that folder with --file message.md, "
        "then its request carries the file's text without its last line end.",
        () async {
          final result = await cli.run(
            ["agent", "send", "coordinator", "--file", "message.md"],
            replies: ["sent to coordinator, chat 5"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "sent to coordinator, chat 5\n",
            "err": "",
            "requests": [
              {
                "path": "/team/send",
                "body": {
                  "token": "test-token",
                  "name": "coordinator",
                  "text":
                      "Done: S79\n"
                      "\n"
                      "`\$HOME/notes` is read as \"~/notes\" now.",
                },
              },
            ],
          });
        },
      );

      test(
        "when agent send chat:5 is called from that folder with --file message.md, "
        "then its request carries the file's text for chat:5.",
        () async {
          final result = await cli.run(
            ["agent", "send", "chat:5", "--file", "message.md"],
            replies: ["sent to chat:5, chat 5"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "sent to chat:5, chat 5\n",
            "err": "",
            "requests": [
              {
                "path": "/team/send",
                "body": {
                  "token": "test-token",
                  "name": "chat:5",
                  "text":
                      "Done: S79\n"
                      "\n"
                      "`\$HOME/notes` is read as \"~/notes\" now.",
                },
              },
            ],
          });
        },
      );
    },
  );

  group("Given a member's folder with no message.md,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("member.");
      addTearDown(() => folder.delete(recursive: true));
    });

    test(
      "when agent send coordinator is called from that folder with --file message.md, "
      "then it is refused with exit code 1 and nothing is sent.",
      () async {
        final result = await cli.run(
          ["agent", "send", "coordinator", "--file", "message.md"],
          replies: [],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 1,
          "out": "refused: can't read message.md: No such file or directory\n",
          "err": "",
          "requests": [],
        });
      },
    );
  });
}
