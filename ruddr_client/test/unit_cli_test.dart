@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr unit` (S79): each command's request and printed line, against a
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
    "Given a brief piped in, when unit add names its member with every option, then its request carries them and the server's line is printed.",
    () async {
      final result = await cli.run(
        [
          "unit",
          "add",
          "server-implementer",
          "--review",
          "server-reviewer",
          "--after",
          "S78",
          "--over",
          "S77",
          "--after-land",
          "S76",
          "--hold",
          "--item",
          "s79",
          "--fix",
        ],
        replies: ["S79 · held for server-implementer · 2nd"],
        input: "- **S79. A unit**\nIts brief.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · held for server-implementer · 2nd\n",
        "err": "",
        "requests": [
          {
            "path": "/units/add",
            "body": {
              "token": "test-token",
              "member": "server-implementer",
              "review": "server-reviewer",
              "after": "S78",
              "over": "S77",
              "afterLand": "S76",
              "hold": true,
              "item": "s79",
              "brief": "- **S79. A unit**\nIts brief.",
              "fix": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a brief piped in, when unit add names its member alone, then its request adds a feature, not a fix.",
    () async {
      final result = await cli.run(
        ["unit", "add", "server-implementer"],
        replies: ["S79 · queued for server-implementer · 1st"],
        input: "- **S79. A unit**\nIts brief.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · queued for server-implementer · 1st\n",
        "err": "",
        "requests": [
          {
            "path": "/units/add",
            "body": {
              "token": "test-token",
              "member": "server-implementer",
              "review": null,
              "after": null,
              "over": null,
              "afterLand": null,
              "hold": false,
              "item": null,
              "brief": "- **S79. A unit**\nIts brief.",
              "fix": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given no member, when unit add is called, then the help of unit add is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["unit", "add"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "add"),
        "requests": [],
      });
    },
  );

  test(
    "Given a folder of tests, when unit try names a file and a folder, then its request carries them as named, with the folder it's called from.",
    () async {
      final result = await cli.run(
        ["unit", "try", "test/a_test.dart", "test/shell/"],
        replies: ["try 12 · on GitHub · wakes you once it ends"],
      );

      expect(result, {
        "code": 0,
        "out": "try 12 · on GitHub · wakes you once it ends\n",
        "err": "",
        "requests": [
          {
            "path": "/units/tryTests",
            "body": {
              "token": "test-token",
              "folder": Directory.current.path,
              "paths": ["test/a_test.dart", "test/shell/"],
            },
          },
        ],
      });
    },
  );

  test(
    "Given a try, when unit try names it with --drop, then its request carries its number alone and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "try", "--drop", "12"],
        replies: ["try 12 · dropped · its run is stopped"],
      );

      expect(result, {
        "code": 0,
        "out": "try 12 · dropped · its run is stopped\n",
        "err": "",
        "requests": [
          {
            "path": "/units/dropTry",
            "body": {"token": "test-token", "number": "12"},
          },
        ],
      });
    },
  );

  test(
    "Given a team's tries, when unit try is called with no test, then its request asks for them all and the server's lines are printed.",
    () async {
      const listed =
          "try 12 · server-implementer · S80 · 3 machines · on GitHub · since 10:04\n"
          "try 14 · app-implementer · A9 · 60 machines · waits for room, next in line · since 10:06";
      final result = await cli.run(["unit", "try"], replies: [listed]);

      expect(result, {
        "code": 0,
        "out": "$listed\n",
        "err": "",
        "requests": [
          {
            "path": "/units/listTries",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a try that waits, when unit try names it with --first, then its request carries its number alone and the server's line is printed.",
    () async {
      const moved =
          "try 14 · moved · waits for room, next in line · takes 6 machines";
      final result = await cli.run(
        ["unit", "try", "--first", "14"],
        replies: [moved],
      );

      expect(result, {
        "code": 0,
        "out": "$moved\n",
        "err": "",
        "requests": [
          {
            "path": "/units/moveTry",
            "body": {"token": "test-token", "number": "14"},
          },
        ],
      });
    },
  );

  test(
    "Given two tries, when unit try names one with --first and the other with --drop, then the help of unit try is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(
        ["unit", "try", "--first", "14", "--drop", "12"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "try"),
        "requests": [],
      });
    },
  );

  test(
    "Given a try, when unit try names a test beside --drop, then the help of unit try is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(
        ["unit", "try", "test/a_test.dart", "--drop", "12"],
        replies: [],
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "try"),
        "requests": [],
      });
    },
  );

  test(
    "Given a unit, when unit move names --after, then its request carries it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "move", "S80", "--after", "S79"],
        replies: ["S80 · server-implementer's 2nd"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · server-implementer's 2nd\n",
        "err": "",
        "requests": [
          {
            "path": "/units/move",
            "body": {
              "token": "test-token",
              "unit": "S80",
              "after": "S79",
              "first": false,
              "to": null,
              "out": false,
              "review": null,
              "over": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit queued to land, when unit move names --out, then its request takes its land out, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "move", "S80", "--out"],
        replies: ["S80 · out of the land queue, passed"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · out of the land queue, passed\n",
        "err": "",
        "requests": [
          {
            "path": "/units/move",
            "body": {
              "token": "test-token",
              "unit": "S80",
              "after": null,
              "first": false,
              "to": null,
              "out": true,
              "review": null,
              "over": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit in review, when unit move names --review, then its request moves its review to that member, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "move", "S80", "--review", "server-reviewer-2"],
        replies: ["S80 · reviewed by server-reviewer-2 · its 3rd"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · reviewed by server-reviewer-2 · its 3rd\n",
        "err": "",
        "requests": [
          {
            "path": "/units/move",
            "body": {
              "token": "test-token",
              "unit": "S80",
              "after": null,
              "first": false,
              "to": null,
              "out": false,
              "review": "server-reviewer-2",
              "over": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit in hand, when unit move names --over, then its request builds it over that unit, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "move", "S595", "--over", "S590"],
        replies: ["S595 · built over S590"],
      );

      expect(result, {
        "code": 0,
        "out": "S595 · built over S590\n",
        "err": "",
        "requests": [
          {
            "path": "/units/move",
            "body": {
              "token": "test-token",
              "unit": "S595",
              "after": null,
              "first": false,
              "to": null,
              "out": false,
              "review": null,
              "over": "S590",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit, when unit move names both --first and --to, then the help of unit move is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "unit",
        "move",
        "S80",
        "--first",
        "--to",
        "app-implementer",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "move"),
        "requests": [],
      });
    },
  );

  test(
    "Given a unit, when unit drop is called, then its request names it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "drop", "S80"],
        replies: ["S80 · dropped"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · dropped\n",
        "err": "",
        "requests": [
          {
            "path": "/units/drop",
            "body": {
              "token": "test-token",
              "unit": "S80",
              "to": null,
              "unbuilt": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit that another leaves work to, when unit drop names --to, then its request carries the unit that takes it over and the server's lines are printed.",
    () async {
      final result = await cli.run(
        ["unit", "drop", "S80", "--to", "S82"],
        replies: ["S80 · dropped\nwhat S79 leaves to it goes to S82"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · dropped\nwhat S79 leaves to it goes to S82\n",
        "err": "",
        "requests": [
          {
            "path": "/units/drop",
            "body": {
              "token": "test-token",
              "unit": "S80",
              "to": "S82",
              "unbuilt": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit that another leaves work to, when unit drop is given both --to and --unbuilt, then the help of unit drop is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "unit",
        "drop",
        "S80",
        "--to",
        "S82",
        "--unbuilt",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "drop"),
        "requests": [],
      });
    },
  );

  test(
    "Given two units, when unit hold names both, then its request carries both in order and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "hold", "S79", "S80"],
        replies: ["S79 S80 · held"],
      );

      expect(result, {
        "code": 0,
        "out": "S79 S80 · held\n",
        "err": "",
        "requests": [
          {
            "path": "/units/hold",
            "body": {
              "token": "test-token",
              "units": ["S79", "S80"],
              "untilLand": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit, when unit hold names it with --until-land, then its request carries the unit whose land it waits for and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "hold", "S79", "--until-land", "A244"],
        replies: ["S79 · held until A244 lands"],
      );

      expect(result, {
        "code": 0,
        "out": "S79 · held until A244 lands\n",
        "err": "",
        "requests": [
          {
            "path": "/units/hold",
            "body": {
              "token": "test-token",
              "units": ["S79"],
              "untilLand": "A244",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a parked unit, when unit release names it with --flag, then its request carries the flag and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "release", "S79", "--flag"],
        replies: ["S79 · passed, its repeat kept as a flag"],
      );

      expect(result, {
        "code": 0,
        "out": "S79 · passed, its repeat kept as a flag\n",
        "err": "",
        "requests": [
          {
            "path": "/units/release",
            "body": {
              "token": "test-token",
              "units": ["S79"],
              "flag": true,
              "ruling": "",
              "decision": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a ruling piped in, when unit release names a parked unit with --decision, then its request carries the ruling and the decision and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "release", "S79", "--decision", "cloud/p9"],
        replies: [
          "S79 · back to server-implementer with its findings, for round 4",
        ],
        input: "Nothing checks the code again.\n",
      );

      expect(result, {
        "code": 0,
        "out":
            "S79 · back to server-implementer with its findings, for round 4\n",
        "err": "",
        "requests": [
          {
            "path": "/units/release",
            "body": {
              "token": "test-token",
              "units": ["S79"],
              "flag": false,
              "ruling": "Nothing checks the code again.",
              "decision": "cloud/p9",
            },
          },
        ],
      });
    },
  );

  test(
    "Given no unit, when unit release is called, then the help of unit release is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["unit", "release"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "release"),
        "requests": [],
      });
    },
  );

  test(
    "Given an answer piped in, when unit answer is called, then its request carries it and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "answer", "S79"],
        replies: ["S79 · answered server-implementer"],
        input: "Take A.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · answered server-implementer\n",
        "err": "",
        "requests": [
          {
            "path": "/units/answer",
            "body": {"token": "test-token", "unit": "S79", "text": "Take A."},
          },
        ],
      });
    },
  );

  test(
    "Given a unit, when unit show is called, then the server's text is printed as it comes.",
    () async {
      final result = await cli.run(
        ["unit", "show", "S79"],
        replies: ["unit S79 · A unit · queued\nsteps:"],
      );

      expect(result, {
        "code": 0,
        "out": "unit S79 · A unit · queued\nsteps:\n",
        "err": "",
        "requests": [
          {
            "path": "/units/show",
            "body": {"token": "test-token", "unit": "S79", "notes": false},
          },
        ],
      });
    },
  );

  test(
    "Given a member, when unit next is called, then its request carries its token alone and the server's text is printed.",
    () async {
      final result = await cli.run(
        ["unit", "next"],
        replies: ["unit S79 · A unit · working"],
      );

      expect(result, {
        "code": 0,
        "out": "unit S79 · A unit · working\n",
        "err": "",
        "requests": [
          {
            "path": "/units/next",
            "body": {"token": "test-token"},
          },
        ],
      });
    },
  );

  test(
    "Given a patch named from the member's folder and a note piped in, when unit done is called, then its request carries the patch's absolute path and the note.",
    () async {
      final result = await cli.run(
        ["unit", "done", "S79", "--patch", "work/s79.patch"],
        replies: ["S79 · to server-reviewer, round 1 · sha256 3b10923f1846"],
        input: "Tests: 12 pass.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · to server-reviewer, round 1 · sha256 3b10923f1846\n",
        "err": "",
        "requests": [
          {
            "path": "/units/done",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "patch": "${Directory.current.path}/work/s79.patch",
              "note": "Tests: 12 pass.",
              "report": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a report named from the member's folder and a note piped in, when unit done is called with it alone, then its request carries the report's absolute path and no patch (S794).",
    () async {
      final result = await cli.run(
        ["unit", "done", "S79", "--report", "work/s79.md"],
        replies: ["S79 · to server-reviewer, round 1"],
        input: "Measured ten times.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · to server-reviewer, round 1\n",
        "err": "",
        "requests": [
          {
            "path": "/units/done",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "patch": null,
              "note": "Measured ten times.",
              "report": "${Directory.current.path}/work/s79.md",
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit of the team, when unit show is called with --notes, then its request asks for each step's note whole (S794).",
    () async {
      final result = await cli.run(
        ["unit", "show", "S79", "--notes"],
        replies: ["unit S79 · The first · working"],
      );

      expect(result, {
        "code": 0,
        "out": "unit S79 · The first · working\n",
        "err": "",
        "requests": [
          {
            "path": "/units/show",
            "body": {"token": "test-token", "unit": "S79", "notes": true},
          },
        ],
      });
    },
  );

  test(
    "Given neither a patch nor a report, when unit done is called, then the help of unit done is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["unit", "done", "S79"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "done"),
        "requests": [],
      });
    },
  );

  test(
    "Given a question piped in, when unit ask is called with --block, then its request says it blocks and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "ask", "S79", "--block"],
        replies: ["S79 · blocked: the coordinator is told"],
        input: "Which store?\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · blocked: the coordinator is told\n",
        "err": "",
        "requests": [
          {
            "path": "/units/ask",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "block": true,
              "text": "Which store?",
            },
          },
        ],
      });
    },
  );

  test(
    "Given findings piped in, when unit findings is called with --repeats, then its request says it repeats and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "findings", "S79", "--repeats"],
        replies: ["S79 · parked: a repeat, for the owner"],
        input: "blocker: the hold again.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · parked: a repeat, for the owner\n",
        "err": "",
        "requests": [
          {
            "path": "/units/findings",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "repeats": true,
              "text": "blocker: the hold again.",
            },
          },
        ],
      });
    },
  );

  group(
    "Given a member's folder holding findings.md, Markdown of two paragraphs with a dollar sign, backticks and quotes, ending in a line end,",
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp("member.");
        addTearDown(() => folder.delete(recursive: true));
        await File("${folder.path}/findings.md").writeAsString(
          "# S79 round 1\n"
          "\n"
          "blocker: `\$HOME/notes` is read as \"~/notes\".\n",
        );
      });

      test(
        "when unit findings is called from that folder with --file findings.md, "
        "then its request carries the file's text without its last line end.",
        () async {
          final result = await cli.run(
            ["unit", "findings", "S79", "--file", "findings.md"],
            replies: ["S79 · findings to server-implementer, round 1"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "S79 · findings to server-implementer, round 1\n",
            "err": "",
            "requests": [
              {
                "path": "/units/findings",
                "body": {
                  "token": "test-token",
                  "unit": "S79",
                  "repeats": false,
                  "text":
                      "# S79 round 1\n"
                      "\n"
                      "blocker: `\$HOME/notes` is read as \"~/notes\".",
                },
              },
            ],
          });
        },
      );

      test(
        "when unit done is called from that folder with --patch s79.patch and --file findings.md, "
        "then its request carries the patch's absolute path and the file's text as its note.",
        () async {
          final result = await cli.run(
            [
              "unit",
              "done",
              "S79",
              "--patch",
              "s79.patch",
              "--file",
              "findings.md",
            ],
            replies: [
              "S79 · to server-reviewer, round 1 · sha256 3b10923f1846",
            ],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "S79 · to server-reviewer, round 1 · sha256 3b10923f1846\n",
            "err": "",
            "requests": [
              {
                "path": "/units/done",
                "body": {
                  "token": "test-token",
                  "unit": "S79",
                  "patch": "${folder.resolveSymbolicLinksSync()}/s79.patch",
                  "note":
                      "# S79 round 1\n"
                      "\n"
                      "blocker: `\$HOME/notes` is read as \"~/notes\".",
                  "report": null,
                },
              },
            ],
          });
        },
      );

      test(
        "when unit ask is called from that folder with --block and --file findings.md, "
        "then its request carries the file's text as its question.",
        () async {
          final result = await cli.run(
            ["unit", "ask", "S79", "--block", "--file", "findings.md"],
            replies: ["S79 · blocked: the coordinator is told"],
            workingDirectory: folder.path,
          );

          expect(result, {
            "code": 0,
            "out": "S79 · blocked: the coordinator is told\n",
            "err": "",
            "requests": [
              {
                "path": "/units/ask",
                "body": {
                  "token": "test-token",
                  "unit": "S79",
                  "block": true,
                  "text":
                      "# S79 round 1\n"
                      "\n"
                      "blocker: `\$HOME/notes` is read as \"~/notes\".",
                },
              },
            ],
          });
        },
      );
    },
  );

  group("Given a member's folder with no note.md,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("member.");
      addTearDown(() => folder.delete(recursive: true));
    });

    test(
      "when unit findings is called from that folder with --file note.md, "
      "then it is refused with exit code 1 and nothing is sent.",
      () async {
        final result = await cli.run(
          ["unit", "findings", "S79", "--file", "note.md"],
          replies: [],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 1,
          "out": "refused: can't read note.md: No such file or directory\n",
          "err": "",
          "requests": [],
        });
      },
    );
  });

  test(
    "Given a note of a nit and a flag piped in, when unit pass is called, then its request carries the note and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "pass", "S79"],
        replies: ["S79 · passed, round 2"],
        input: "nit: a comment's typo.\nflag: a restart between two writes.\n",
      );

      expect(result, {
        "code": 0,
        "out": "S79 · passed, round 2\n",
        "err": "",
        "requests": [
          {
            "path": "/units/pass",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "note":
                  "nit: a comment's typo.\nflag: a restart between two writes.",
              "tests": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given S80 and S81 read by server-reviewer, when unit pass is called for both with --in 'the seventh part' and --read server-reviewer, then its request carries both, what they go in with and who read them, and the server's line is printed.",
    () async {
      final result = await cli.run(
        [
          "unit",
          "pass",
          "S80",
          "S81",
          "--in",
          "the seventh part",
          "--read",
          "server-reviewer",
        ],
        replies: [
          "S80 S81 · passed, read by server-reviewer · go in with the seventh part",
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "S80 S81 · passed, read by server-reviewer · go in with the seventh part\n",
        "err": "",
        "requests": [
          {
            "path": "/units/passIn",
            "body": {
              "token": "test-token",
              "units": ["S80", "S81"],
              "goesInWith": "the seventh part",
              "reader": "server-reviewer",
              "note": "",
            },
          },
        ],
      });
    },
  );

  test(
    "Given S80 read by mail, when unit pass is called with --in 'the seventh part' and no --read, then its help is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "unit",
        "pass",
        "S80",
        "--in",
        "the seventh part",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "pass"),
        "requests": [],
      });
    },
  );

  test(
    "Given S80 and S81 in review, when unit pass is called for both with neither --in nor --read, then its help is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["unit", "pass", "S80", "S81"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "pass"),
        "requests": [],
      });
    },
  );

  group("Given a reviewer's folder holding pass.md, its flag,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("reviewer.");
      addTearDown(() => folder.delete(recursive: true));
      await File(
        "${folder.path}/pass.md",
      ).writeAsString("flag: a restart between two writes.\n");
    });

    test(
      "when unit pass is called from that folder with --file pass.md, "
      "then its request carries the file's text as its note.",
      () async {
        final result = await cli.run(
          ["unit", "pass", "S79", "--file", "pass.md"],
          replies: ["S79 · passed, round 2"],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 0,
          "out": "S79 · passed, round 2\n",
          "err": "",
          "requests": [
            {
              "path": "/units/pass",
              "body": {
                "token": "test-token",
                "unit": "S79",
                "note": "flag: a restart between two writes.",
                "tests": null,
              },
            },
          ],
        });
      },
    );
  });

  group("Given a reviewer's folder holding s79-tests.patch, its tests,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("reviewer.");
      addTearDown(() => folder.delete(recursive: true));
      await File("${folder.path}/s79-tests.patch").writeAsString(
        "diff --git a/test/s79_test.dart b/test/s79_test.dart\n",
      );
    });

    test(
      "when unit pass is called from that folder with --tests s79-tests.patch, "
      "then its request carries the tests patch's absolute path, and the server's line is printed.",
      () async {
        final result = await cli.run(
          ["unit", "pass", "S79", "--tests", "s79-tests.patch"],
          replies: ["S79 · passed, round 2 · sha256 3b10923f1846"],
          workingDirectory: folder.path,
        );

        expect(result, {
          "code": 0,
          "out": "S79 · passed, round 2 · sha256 3b10923f1846\n",
          "err": "",
          "requests": [
            {
              "path": "/units/pass",
              "body": {
                "token": "test-token",
                "unit": "S79",
                "note": "",
                "tests": "${folder.resolveSymbolicLinksSync()}/s79-tests.patch",
              },
            },
          ],
        });
      },
    );
  });

  test(
    "Given a unit in review, when unit pass is refused, then the refusal is printed with exit code 1.",
    () async {
      final result = await cli.run(
        ["unit", "pass", "S79"],
        replies: [
          {
            "__className__": "AgentException",
            "kind": "invalid",
            "message": "S79 is server-reviewer's to review",
          },
        ],
        status: 500,
      );

      expect(result, {
        "code": 1,
        "out": "refused: S79 is server-reviewer's to review\n",
        "err": "",
        "requests": [
          {
            "path": "/units/pass",
            "body": {
              "token": "test-token",
              "unit": "S79",
              "note": "",
              "tests": null,
            },
          },
        ],
      });
    },
  );

  test(
    "Given two commits' messages piped in, a line each, when unit land names two units, then its request carries the units and the messages, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "land", "S94", "A84"],
        replies: ["S94 and A84 · queued to land on projects, behind S93"],
        input: "feat: Keep a chat's threads\nfix: Show its threads\n",
      );

      expect(result, {
        "code": 0,
        "out": "S94 and A84 · queued to land on projects, behind S93\n",
        "err": "",
        "requests": [
          {
            "path": "/units/land",
            "body": {
              "token": "test-token",
              "units": ["S94", "A84"],
              "message": "feat: Keep a chat's threads\nfix: Show its threads",
              "first": false,
              "alone": false,
              "pr": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a commit's message piped in, when unit land names a unit with --flag and a text after it, then the help of unit land is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(
        ["unit", "land", "S94", "--flag", "A thread of a deleted chat stays"],
        replies: [],
        input: "feat: Keep a chat's threads\n",
      );

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "land"),
        "requests": [],
      });
    },
  );

  test(
    "Given a fix's message piped in, when unit land names a unit with --first, then its request puts it first, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "land", "S95", "--first"],
        replies: ["S95 · queued to land on projects, behind S94"],
        input: "fix: Keep the queue going\n",
      );

      expect(result, {
        "code": 0,
        "out": "S95 · queued to land on projects, behind S94\n",
        "err": "",
        "requests": [
          {
            "path": "/units/land",
            "body": {
              "token": "test-token",
              "units": ["S95"],
              "message": "fix: Keep the queue going",
              "first": true,
              "alone": false,
              "pr": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a feature's message piped in, when unit land names a unit with --alone, then its request lands it alone, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "land", "S244", "--alone"],
        replies: ["S244 · queued to land on projects, behind S243"],
        input: "feat: Tell a lost connection\n",
      );

      expect(result, {
        "code": 0,
        "out": "S244 · queued to land on projects, behind S243\n",
        "err": "",
        "requests": [
          {
            "path": "/units/land",
            "body": {
              "token": "test-token",
              "units": ["S244"],
              "message": "feat: Tell a lost connection",
              "first": false,
              "alone": true,
              "pr": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a feature's message piped in, when unit land names a unit with --pr, then its request lands it by pull request, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "land", "S425", "--pr"],
        replies: ["S425 · landing on projects by pull request"],
        input: "feat: Land by pull request\n",
      );

      expect(result, {
        "code": 0,
        "out": "S425 · landing on projects by pull request\n",
        "err": "",
        "requests": [
          {
            "path": "/units/land",
            "body": {
              "token": "test-token",
              "units": ["S425"],
              "message": "feat: Land by pull request",
              "first": false,
              "alone": false,
              "pr": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a line's messages piped in and a file of who read what, when unit land names a commit with --line and that file with --read, then its request lands that commit's line from the folder it's called from, and the server's line is printed.",
    () async {
      final folder = await Directory.systemTemp.createTemp("ruddr-reads.");
      addTearDown(() => folder.delete(recursive: true));
      final reads = File("${folder.path}/read.txt");
      await reads.writeAsString("S81 41c0 server-reviewer\n");

      final result = await cli.run(
        ["unit", "land", "--line", "HEAD", "--read", reads.path],
        replies: ["2 units · landing on main by pull request"],
        input: "S80 feat: Add S80\nS81 fix: Add S81\n",
      );

      expect(result, {
        "code": 0,
        "out": "2 units · landing on main by pull request\n",
        "err": "",
        "requests": [
          {
            "path": "/units/landLine",
            "body": {
              "token": "test-token",
              "folder": Directory.current.path,
              "commit": "HEAD",
              "message": "S80 feat: Add S80\nS81 fix: Add S81",
              "reads": "S81 41c0 server-reviewer",
              "dry": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given nothing piped in, when unit land names a commit with --line and --dry, then its request only reads that line, and what the server says of it is printed.",
    () async {
      final result = await cli.run(
        ["unit", "land", "--line", "HEAD", "--dry"],
        replies: ["2 commits from 1a2b3c4 to 5d6e7f8 · 2 ready"],
        input: "",
      );

      expect(result, {
        "code": 0,
        "out": "2 commits from 1a2b3c4 to 5d6e7f8 · 2 ready\n",
        "err": "",
        "requests": [
          {
            "path": "/units/landLine",
            "body": {
              "token": "test-token",
              "folder": Directory.current.path,
              "commit": "HEAD",
              "message": "",
              "reads": null,
              "dry": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a unit whose land's check hangs, when unit land names it with --stop, then its request stops what that land runs, and the server's line is printed.",
    () async {
      final result = await cli.run(
        [
          "unit",
          "land",
          "--stop",
          "S80",
        ],
        replies: ["S80 · its check stopped"],
      );

      expect(result, {
        "code": 0,
        "out": "S80 · its check stopped\n",
        "err": "",
        "requests": [
          {
            "path": "/units/stopLand",
            "body": {"token": "test-token", "named": "S80"},
          },
        ],
      });
    },
  );

  test(
    "Given a unit named beside the one to stop, when unit land is called, then the help of unit land is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "unit",
        "land",
        "S81",
        "--stop",
        "S80",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "land"),
        "requests": [],
      });
    },
  );

  test(
    "Given a unit named beside a line, when unit land is called, then the help of unit land is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run([
        "unit",
        "land",
        "S80",
        "--line",
        "HEAD",
      ], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "land"),
        "requests": [],
      });
    },
  );

  test(
    "Given a commit's message piped in, when unit commit is called with --pr, then its request commits it by pull request, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "commit", "--pr"],
        replies: ["your commit · landing on projects by pull request"],
        input: "docs: Settle the land queue\n",
      );

      expect(result, {
        "code": 0,
        "out": "your commit · landing on projects by pull request\n",
        "err": "",
        "requests": [
          {
            "path": "/units/commit",
            "body": {
              "token": "test-token",
              "message": "docs: Settle the land queue",
              "pr": true,
            },
          },
        ],
      });
    },
  );

  test(
    "Given a commit's message piped in, when unit commit is called, then its request carries the message, and the server's line is printed.",
    () async {
      final result = await cli.run(
        ["unit", "commit"],
        replies: ["your commit · queued to land on projects, behind S94"],
        input: "docs: Settle the land queue\n",
      );

      expect(result, {
        "code": 0,
        "out": "your commit · queued to land on projects, behind S94\n",
        "err": "",
        "requests": [
          {
            "path": "/units/commit",
            "body": {
              "token": "test-token",
              "message": "docs: Settle the land queue",
              "pr": false,
            },
          },
        ],
      });
    },
  );

  test(
    "Given no unit, when unit land is called, then the help of unit land is printed with exit code 2 and nothing is sent.",
    () async {
      final result = await cli.run(["unit", "land"], replies: []);

      expect(result, {
        "code": 2,
        "out": "",
        "err": help.command("unit", "land"),
        "requests": [],
      });
    },
  );

  test(
    "Given a member with a unit in hand, a queue and a context, when agent ls is called, then its line names them before its message.",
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
              "agentKind": "claude",
              "state": "working",
              "message": "Writing tests",
              "unit": "S79",
              "queue": ["S80", "S93"],
              "contextTokens": 182400,
            },
            {
              "__className__": "TeamMemberView",
              "name": "coordinator",
              "chatId": 5,
              "agentKind": "claude",
              "state": "idle",
              "contextTokens": 340000,
            },
          ],
        ],
      );

      expect(result, {
        "code": 0,
        "out":
            "server-implementer implementer claude working unit:S79 "
            "queue:S80,S93 context:182k Writing tests\n"
            "coordinator - claude idle context:340k\n",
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
