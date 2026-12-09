@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// `ruddr rows` (S372): each command's request and printed line, against a
// fake server. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    "Given a table piped in, when rows add names state.md, then its request carries the table and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["rows", "add", "state.md"],
        replies: ["state.md · 2 rows · #1 to #2"],
        input:
            "| Section | Rule | Place |\n"
            "|---|---|---|\n"
            "| Strip | Headline under the head | desktop, phone |\n",
      );

      expect(result, {
        "code": 0,
        "out": "state.md · 2 rows · #1 to #2\n",
        "err": "",
        "requests": [
          {
            "path": "/rows/add",
            "body": {
              "token": "test-token",
              "doc": "state.md",
              "table":
                  "| Section | Rule | Place |\n"
                  "|---|---|---|\n"
                  "| Strip | Headline under the head | desktop, phone |",
            },
          },
        ],
      });
    },
  );

  group('Given a Codex navigator\'s folder holding evidence.md,', () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp('rows.');
      addTearDown(() => folder.delete(recursive: true));
      await File(
        '${folder.path}/evidence.md',
      ).writeAsString('state_strip.dart:289\n');
    });

    test(
      "when rows mark is called from that folder for state.md#12 built with --file evidence.md, "
      "then its request carries the file's text as its evidence.",
      () async {
        final result = await cli.run(
          ["rows", "mark", "state.md#12", "built", "--file", "evidence.md"],
          replies: ["state.md#12 · built"],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 0,
          "out": "state.md#12 · built\n",
          "err": "",
          "requests": [
            {
              "path": "/rows/mark",
              "body": {
                "token": "test-token",
                "row": "state.md#12",
                "status": "built",
                "evidence": "state_strip.dart:289",
              },
            },
          ],
        });
      },
    );
  });

  test(
    "Given no doc, when rows ls runs, then its request names none.",
    () async {
      final result = await cli.run(
        ["rows", "ls"],
        replies: ["state.md · 2 rows: 2 open"],
      );

      expect(result, {
        "code": 0,
        "out": "state.md · 2 rows: 2 open\n",
        "err": "",
        "requests": [
          {
            "path": "/rows/list",
            "body": {"token": "test-token", "doc": null},
          },
        ],
      });
    },
  );
}
