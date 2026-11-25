@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// What a command that puts something on the owner's screen tells the agent
// that called it (quiet.md, *Kept by Ruddr, not by an agent's memory*;
// L224): `page publish`, in every form, `decision open` and `state set` end
// their line with " · on their screen now: don't retell it", in the agent's
// context as it writes its last message. Another command prints its line
// as the server gives it. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given the server publishing the page team as "team · v2", '
    'when page publish team is called, '
    "then its line ends with on their screen now: don't retell it.",
    () async {
      final result = await cli.run(
        ["page", "publish", "team"],
        replies: ["team · v2"],
      );

      expect(
        result["out"],
        "team · v2 · on their screen now: don't retell it\n",
      );
    },
  );

  group("Given a coordinator's folder holding question.md, a question,", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp("coordinator.");
      addTearDown(() => folder.delete(recursive: true));
      await File(
        "${folder.path}/question.md",
      ).writeAsString("# The model: a dropdown or tabs?\n## A. A dropdown\n");
    });

    test(
      'when page publish picker --decision question.md is called from that folder, the server publishing it as "picker · v2 · opened p1", '
      "then its line ends with on their screen now: don't retell it.",
      () async {
        final result = await cli.run(
          ["page", "publish", "picker", "--decision", "question.md"],
          replies: ["picker · v2 · opened p1"],
          workingDirectory: folder.path,
        );

        expect(
          result["out"],
          "picker · v2 · opened p1 · on their screen now: don't retell it\n",
        );
      },
    );
  });

  test(
    'Given the server opening a question as "shell/p8 · waiting · v1", '
    'when decision open --topic shell --waits is called with it, '
    "then its line ends with on their screen now: don't retell it.",
    () async {
      final result = await cli.run(
        ["decision", "open", "--topic", "shell", "--waits"],
        replies: ["shell/p8 · waiting · v1"],
        input: "# Choose a window\n## A. Docked\n## B. Separate\n",
      );

      expect(
        result["out"],
        "shell/p8 · waiting · v1 · on their screen now: don't retell it\n",
      );
    },
  );

  test(
    'Given the server keeping a line of block s24 as "s24 · v5", '
    'when state set s24 is called with it, '
    "then its line ends with on their screen now: don't retell it.",
    () async {
      final result = await cli.run(
        ["state", "set", "s24"],
        replies: ["s24 · v5"],
        input: "Building\n",
      );

      expect(
        result["out"],
        "s24 · v5 · on their screen now: don't retell it\n",
      );
    },
  );

  test(
    'Given the server keeping a line of item s24 as "s24 · v1", '
    'when state item s24 is called with it, '
    'then its line is the server\'s alone.',
    () async {
      final result = await cli.run(
        ["state", "item", "s24"],
        replies: ["s24 · v1"],
        input: "Building\n",
      );

      expect(result["out"], "s24 · v1\n");
    },
  );
}
