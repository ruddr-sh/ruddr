@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr review open` (S115): its request and printed line, against a fake
// server; with --branch, --repo and --base, a local branch's (S283), the
// folder it runs in sent. All data is synthetic.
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
              "cwd": Directory.current.path,
              "branch": null,
              "repo": null,
              "base": null,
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
            "body": {
              "token": "test-token",
              "url": null,
              "cwd": Directory.current.path,
              "branch": null,
              "repo": null,
              "base": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a folder it runs in, "
    "when review open is called with --branch pebble-sync, --repo ../serverpod and --base upstream/main, "
    "then its request carries them, the path in full, with the folder, and the server's line is printed.",
    () async {
      final folder = await Directory(
        '${cli.folder.path}/app',
      ).create(recursive: true);
      final here = folder.resolveSymbolicLinksSync();

      final result = await cli.run(
        [
          "review",
          "open",
          "--branch",
          "pebble-sync",
          "--repo",
          "../serverpod",
          "--base",
          "upstream/main",
        ],
        replies: ["review-pebble-sync · review"],
        workingDirectory: here,
      );

      expect(result, {
        "code": 0,
        "out": "review-pebble-sync · review\n",
        "err": "",
        "requests": [
          {
            "path": "/reviews/openFor",
            "body": {
              "token": "test-token",
              "url": null,
              "cwd": here,
              "branch": "pebble-sync",
              "repo": "$here/../serverpod",
              "base": "upstream/main",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a PR's URL, "
    "when review open is called with it and --branch, "
    "then the help of review open is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "review",
        "open",
        "https://github.com/acme/rocket-sled/pull/7",
        "--branch",
        "pebble-sync",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("review", "open"),
        "requests": [],
      });
    },
  );

  test(
    "Given no branch and no path, "
    "when review open is called with --base upstream/main alone, "
    "then the help of review open is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "review",
        "open",
        "--base",
        "upstream/main",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("review", "open"),
        "requests": [],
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

  test(
    "Given a review's topic, "
    "when review close is called with it, "
    "then its request carries it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["review", "close", "review-picker"],
        replies: ["review-picker · closed"],
      );

      expect(result, {
        "code": 0,
        "out": "review-picker · closed\n",
        "err": "",
        "requests": [
          {
            "path": "/reviews/closeFor",
            "body": {"token": "test-token", "topic": "review-picker"},
          },
        ],
      });
    },
  );

  test(
    "Given no topic, "
    "when review close is called, "
    "then the help of review close is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["review", "close"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("review", "close"),
        "requests": [],
      });
    },
  );
}
