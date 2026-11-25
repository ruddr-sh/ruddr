@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// Additional old-CLI goldens for S92's multiline-option correction. The same
// native-binary scenarios run against the old CLI before fixing the adapter.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    "Given a page selector containing a carriage return, "
    "when opening its question, "
    "then the selector and operands reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--topic",
          "layout",
          "--waits",
          "--at",
          "#wide",
          "--on",
          ".card\r .button",
        ],
        replies: ["layout/p1 · waiting · v1"],
        input: "# Which color?\n## A. Blue\n## B. Red",
      );

      expect(result, {
        "code": 0,
        "out":
            "layout/p1 · waiting · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "kind": "one",
              "waits": true,
              "goesOnWith": null,
              "markdown": "# Which color?\n## A. Blue\n## B. Red",
              "pageAt": "#wide",
              "pageOn": ".card\r .button",
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page selector containing a line feed, "
    "when opening its question, "
    "then the selector and operands reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--topic",
          "layout",
          "--waits",
          "--at",
          "#wide",
          "--on",
          ".card\n .button",
        ],
        replies: ["layout/p1 · waiting · v1"],
        input: "# Which color?\n## A. Blue\n## B. Red",
      );

      expect(result, {
        "code": 0,
        "out":
            "layout/p1 · waiting · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "kind": "one",
              "waits": true,
              "goesOnWith": null,
              "markdown": "# Which color?\n## A. Blue\n## B. Red",
              "pageAt": "#wide",
              "pageOn": ".card\n .button",
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a page selector containing CRLF, "
    "when opening its question, "
    "then the selector and operands reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "decision",
          "open",
          "--topic",
          "layout",
          "--waits",
          "--at",
          "#wide",
          "--on",
          ".card\r\n .button",
        ],
        replies: ["layout/p1 · waiting · v1"],
        input: "# Which color?\n## A. Blue\n## B. Red",
      );

      expect(result, {
        "code": 0,
        "out":
            "layout/p1 · waiting · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/decisions/open",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "kind": "one",
              "waits": true,
              "goesOnWith": null,
              "markdown": "# Which color?\n## A. Blue\n## B. Red",
              "pageAt": "#wide",
              "pageOn": ".card\r\n .button",
              "fromNote": null,
              "checkAnswer": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a state title with a trailing line feed, "
    "when setting its block, "
    "then the block and title reach the server intact.",
    () async {
      final result = await cli.run(
        ["state", "set", "review", "--title", "Review\n"],
        replies: ["review · v1"],
        input: "Reading the patch.",
      );

      expect(result, {
        "code": 0,
        "out": "review · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "review",
              "title": "Review\n",
              "who": null,
              "markdown": "Reading the patch.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member list containing a carriage return, "
    "when assigning the state block, "
    "then every member and the block title reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "state",
          "set",
          "review",
          "--who",
          "reviewer\rhelper",
          "builder",
          "--title",
          "Review",
        ],
        replies: ["review · v1"],
        input: "Reading the patch.",
      );

      expect(result, {
        "code": 0,
        "out": "review · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "review",
              "title": "Review",
              "who": ["reviewer\rhelper", "builder"],
              "markdown": "Reading the patch.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member list containing a line feed, "
    "when assigning the state block, "
    "then every member and the block title reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "state",
          "set",
          "review",
          "--who",
          "reviewer\nhelper",
          "builder",
          "--title",
          "Review",
        ],
        replies: ["review · v1"],
        input: "Reading the patch.",
      );

      expect(result, {
        "code": 0,
        "out": "review · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "review",
              "title": "Review",
              "who": ["reviewer\nhelper", "builder"],
              "markdown": "Reading the patch.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a member list containing CRLF, "
    "when assigning the state block, "
    "then every member and the block title reach the server intact.",
    () async {
      final result = await cli.run(
        [
          "state",
          "set",
          "review",
          "--who",
          "reviewer\r\nhelper",
          "builder",
          "--title",
          "Review",
        ],
        replies: ["review · v1"],
        input: "Reading the patch.",
      );

      expect(result, {
        "code": 0,
        "out": "review · v1 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/state/setBlock",
            "body": {
              "token": "test-token",
              "block": "review",
              "title": "Review",
              "who": ["reviewer\r\nhelper", "builder"],
              "markdown": "Reading the patch.",
            },
          },
        ],
      });
    },
  );

  test(
    "Given an answer list containing a carriage return, "
    "when publishing the page, "
    "then every answer and the topic reach the server intact.",
    () async {
      final result = await cli.run(
        ["page", "publish", "layout", "--answers", "n3\rn5", "n7"],
        replies: ["layout · v2"],
        input: "",
      );

      expect(result, {
        "code": 0,
        "out": "layout · v2 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "answers": ["n3\rn5", "n7"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given an answer list containing a line feed, "
    "when publishing the page, "
    "then every answer and the topic reach the server intact.",
    () async {
      final result = await cli.run(
        ["page", "publish", "layout", "--answers", "n3\nn5", "n7"],
        replies: ["layout · v2"],
        input: "",
      );

      expect(result, {
        "code": 0,
        "out": "layout · v2 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "answers": ["n3\nn5", "n7"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given an answer list containing CRLF, "
    "when publishing the page, "
    "then every answer and the topic reach the server intact.",
    () async {
      final result = await cli.run(
        ["page", "publish", "layout", "--answers", "n3\r\nn5", "n7"],
        replies: ["layout · v2"],
        input: "",
      );

      expect(result, {
        "code": 0,
        "out": "layout · v2 · on their screen now: don't retell it\n",
        "err": "",
        "requests": [
          {
            "path": "/pages/publish",
            "body": {
              "token": "test-token",
              "topic": "layout",
              "answers": ["n3\r\nn5", "n7"],
            },
          },
        ],
      });
    },
  );
}
