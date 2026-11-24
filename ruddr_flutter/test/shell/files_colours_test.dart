import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/shell/files_state.dart';

import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/work_fixtures.dart';

// A long file's colours in Files (A134): its text shows first, and all its
// colours follow from its grammar's own thread, whether its view is still
// open or not, and the newer of two texts at one place takes its own; and
// its language server's tokens, kept whether its view is still open or not.

/// A Dart file's text of [lines] lines, each a value's declaration.
String longDart(int lines) =>
    [for (var n = 1; n <= lines; n++) 'final value$n = $n;'].join('\n');

/// herdr's [path] in its own worktree.
FilesAt herdrAt(String path) =>
    (project: Projects.herdr.id, worktree: CodeFiles.herdr, path: path);

void main() {
  group(
    'Given herdr with a long Dart file shown in Files, its text before its colours,',
    () {
      const path = 'lib/long.dart';
      late ProviderContainer container;
      late ProviderSubscription<AsyncValue<FilesShown>> showing;
      late FilesShown shown;

      setUp(() async {
        final backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [CodeFiles.dart(path, longDart(7963))],
        );
        container = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        showing = container.listen(
          filesShownProvider(herdrAt(path)),
          (_, _) {},
        );
        shown = await container.read(filesShownProvider(herdrAt(path)).future);
      });

      test('when all of its colours come, '
          "then it shows them, its last line's final a keyword.", () async {
        await container.read(filesKeptProvider).coloured(herdrAt(path), shown);
        await container.pump();

        final now = showing.read().value!;
        expect(
          (coloured: now.coloured, last: now.colours[7963]?.first.kind),
          (coloured: true, last: CodeKind.keyword),
        );
      });

      test(
        'when its view closes before its colours come, '
        'then its colours still come whole, nothing failing for the closed view.',
        () async {
          final colours = container
              .read(filesKeptProvider)
              .coloured(herdrAt(path), shown);

          showing.close();
          await container.pump();

          expect((await colours).coloured, true);
        },
      );
    },
  );

  test('Given two texts of a long Dart file at one place in herdr, '
      'when the newer is kept as the older is coloured, '
      'then the newer is kept with its own colours whole.', () async {
    const path = 'lib/changing.dart';
    final older = CodeFiles.dart(path, longDart(7963));
    final newer = CodeFiles.dart(
      path,
      [for (var n = 1; n <= 7963; n++) '// comment $n'].join('\n'),
    );
    final backend = CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: [older],
    );
    final kept = FilesKept();
    final first = await kept.read(backend, herdrAt(path));
    final second = FilesShown(newer, coloured: false);

    final olderColours = kept.coloured(herdrAt(path), first);
    kept.keep(herdrAt(path), second);
    final newerColours = kept.coloured(herdrAt(path), second);
    await olderColours;
    final coloured = await newerColours;

    expect(
      (
        text: coloured.file.hash,
        kept: kept.of(herdrAt(path))?.coloured,
        comment: kept.of(herdrAt(path))?.colours[1]?.first.kind,
      ),
      (text: newer.hash, kept: true, comment: CodeKind.comment),
    );
  });

  test(
    "Given herdr's socket_path.dart shown in Files while Dart's language server reads it, "
    'when its view closes before the tokens come, '
    'then the tokens are kept for the next, nothing failing for the closed view.',
    () async {
      final at = herdrAt(CodeFiles.socketPath);
      final reply = Completer<void>();
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [CodeFiles.dart(CodeFiles.socketPath, CodeFiles.socketPathText)],
      )..filesTokensHeld[(at.worktree, at.path)] = reply.future;
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final showing = container.listen(filesShownProvider(at), (_, _) {});
      await container.read(filesShownProvider(at).future);

      showing.close();
      await container.pump();
      reply.complete();
      await pumpEventQueue();

      expect(
        container.read(filesKeptProvider).of(at)?.tokens,
        CodeFiles.socketPathTokens,
      );
    },
  );
}
