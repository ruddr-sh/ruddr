@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr page publish --decision` (S181): a page's version published with
// its question, read from a file in the coordinator's folder and pinned as
// `decision open` pins one. All data is synthetic.
void main() {
  late CliHarness cli;
  final help = HelpGoldens();

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  group(
    "Given a coordinator's folder holding question.md, a question whose option A, recommended, names #a-dropdown and B names #b-tabs, ending in a line end,",
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp("coordinator.");
        addTearDown(() => folder.delete(recursive: true));
        await File("${folder.path}/question.md").writeAsString(
          "# The model: a dropdown or tabs?\n"
          "## A. A dropdown in every card {rec} {#a-dropdown}\n"
          "## B. Tabs up to five {#b-tabs}\n",
        );
      });

      test(
        "when page publish picker is called from that folder with --decision question.md, --at #k-picker and --answers n3, "
        "then its request carries the file's text without its last line end, its pin and the note it answers.",
        () async {
          final result = await cli.run(
            [
              "page",
              "publish",
              "picker",
              "--decision",
              "question.md",
              "--at",
              "#k-picker",
              "--answers",
              "n3",
            ],
            replies: ["picker · v2 · resolved n3 · opened p1"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out":
                "picker · v2 · resolved n3 · opened p1 · on their screen now: don't retell it\n",
            "err": "",
            "requests": [
              {
                "path": "/pages/publishWithDecision",
                "body": {
                  "token": "test-token",
                  "topic": "picker",
                  "answers": ["n3"],
                  "decision":
                      "# The model: a dropdown or tabs?\n"
                      "## A. A dropdown in every card {rec} {#a-dropdown}\n"
                      "## B. Tabs up to five {#b-tabs}",
                  "several": false,
                  "pageAt": "#k-picker",
                  "pageOn": null,
                  "fromNote": null,
                },
              },
            ],
          });
        },
      );
    },
  );

  group(
    "Given a coordinator's folder holding views.md, a question of numbered options, 1 naming #tabs and 2 naming #stack,",
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp("coordinator.");
        addTearDown(() => folder.delete(recursive: true));
        await File("${folder.path}/views.md").writeAsString(
          "# Which views?\n"
          "## 1. Tabs {#tabs}\n"
          "## 2. Stack {#stack}\n",
        );
      });

      test(
        "when page publish picker is called from that folder with --answers n3 n5 before --decision views.md, --several, --on #model and --from n2, "
        "then its request carries both notes, the file's text, several choices and its pins.",
        () async {
          final result = await cli.run(
            [
              "page",
              "publish",
              "picker",
              "--answers",
              "n3",
              "n5",
              "--decision",
              "views.md",
              "--several",
              "--on",
              "#model",
              "--from",
              "n2",
            ],
            replies: ["picker · v2 · resolved n3 n5 · opened p1"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out":
                "picker · v2 · resolved n3 n5 · opened p1 · on their screen now: don't retell it\n",
            "err": "",
            "requests": [
              {
                "path": "/pages/publishWithDecision",
                "body": {
                  "token": "test-token",
                  "topic": "picker",
                  "answers": ["n3", "n5"],
                  "decision":
                      "# Which views?\n"
                      "## 1. Tabs {#tabs}\n"
                      "## 2. Stack {#stack}",
                  "several": true,
                  "pageAt": null,
                  "pageOn": "#model",
                  "fromNote": "n2",
                },
              },
            ],
          });
        },
      );
    },
  );

  group("Given a coordinator's folder with no question.md,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("coordinator.");
      addTearDown(() => folder.delete(recursive: true));
    });

    test(
      "when page publish picker is called from that folder with --decision question.md and --at #k-picker, "
      "then it is refused with exit code 1 and nothing is sent.",
      () async {
        final result = await cli.run(
          [
            "page",
            "publish",
            "picker",
            "--decision",
            "question.md",
            "--at",
            "#k-picker",
          ],
          replies: [],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 1,
          "out": "refused: can't read question.md: No such file or directory\n",
          "err": "",
          "requests": [],
        });
      },
    );
  });

  test(
    "Given a page round with no question to publish, "
    "when page publish picker is called with --at #k-picker and no --decision, "
    "then the help of page publish is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "page",
        "publish",
        "picker",
        "--at",
        "#k-picker",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("page", "publish"),
        "requests": [],
      });
    },
  );
}
