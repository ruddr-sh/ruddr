import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, onItsWayAfter;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles;

// A wait that takes the place of one already showing its face keeps that
// face, with no new 500 ms (loading.md, *A view with nothing yet*;
// loading/p4 A): a second review chosen while the first is on its way, a
// second page, and a second file in Files, each view still its own.

/// Holds the server's reads of the reviews watched from now on, on
/// [backend], until it completes, made in the tester's zone, where it can
/// end as the test does.
Completer<void> holdReviews(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.reviewsHeld = held.future;
  return held;
}

/// Chooses review [review] in the side panel, as its line or its row does,
/// and lets a frame build it.
Future<void> chooseReview(WidgetTester tester, PageId review) async {
  containerOf(tester).read(sidePanelProvider.notifier).openPage(review);
  await tester.pump();
}

/// The face standing in the review's place.
Finder get reviewFace => inReview(find.byType(OnItsWayFace));

/// Whose chat's face [face] is.
ChatId faceChatOf(WidgetTester tester, Finder face) => tester
    .widget<ChatAvatar>(
      find.descendant(of: face, matching: find.byType(ChatAvatar)),
    )
    .chat
    .id;

/// The faces standing in the page's place.
Finder get pageFace => find.descendant(
  of: find.byType(PagePane),
  matching: find.byType(OnItsWayFace),
);

/// Opens [path] of kestrel's worktree in its Files, and lets a frame build
/// it.
Future<void> chooseFile(WidgetTester tester, String path) async {
  containerOf(tester)
      .read(
        filesPlaceProvider((project: Projects.kestrel.id, chat: null)).notifier,
      )
      .openFile(path);
  await tester.pump();
}

void main() {
  group(
    "Given Design pages' review and Brief's, the server holding each one's read from when it's watched,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend(pages: [CodeWork.briefRow]));

      testWidgets(
        "when Design pages' review opens and waits until its face shows, and Brief's is then chosen and waits as long, "
        "then a face stands in the review from the frame Brief's is chosen and at every frame after, Brief's.",
        (tester) async {
          holdReviews(backend);
          await startWithReview(tester, backend);
          await chooseReview(tester, ReviewPage.id);
          await tester.pump(onItsWayAfter);

          holdReviews(backend);
          await chooseReview(tester, CodeWork.briefReview);
          final chosen = reviewFace.evaluate().length;
          final frames = await eachFrame(
            tester,
            onItsWayAfter,
            () => reviewFace.evaluate().length,
          );

          expect(
            (
              chosen: chosen,
              framesWithout: frames.where((faces) => faces != 1).length,
              whose: faceChatOf(tester, reviewFace),
            ),
            (chosen: 1, framesWithout: 0, whose: CodeWork.brief.id),
          );
        },
      );

      testWidgets(
        "when Design pages' review opens and waits until its face shows, Brief's is then chosen, its read comes and half the face's leaving passes, "
        "then Brief's code stands part shown under the face, which is part faded.",
        (tester) async {
          holdReviews(backend);
          await startWithReview(tester, backend);
          await chooseReview(tester, ReviewPage.id);
          await tester.pump(onItsWayAfter);

          final brief = holdReviews(backend);
          await chooseReview(tester, CodeWork.briefReview);
          brief.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          final code = opacityOf(tester, reviewCode);
          final face = opacityOf(tester, reviewFace);
          expect(
            (code: code > 0 && code < 1, face: face > 0 && face < 1),
            (code: true, face: true),
          );
        },
      );

      testWidgets(
        "when Design pages' review opens, and Brief's is chosen 300 ms later, before any face showed, "
        "then no face shows until Design pages' review has waited 500 ms, and one shows as it has.",
        (tester) async {
          const first = Duration(milliseconds: 300);
          holdReviews(backend);
          await startWithReview(tester, backend);
          await chooseReview(tester, ReviewPage.id);
          await tester.pump(first);

          holdReviews(backend);
          await chooseReview(tester, CodeWork.briefReview);
          await tester.pump(
            onItsWayAfter - first - const Duration(milliseconds: 1),
          );
          final before = reviewFace.evaluate().length;
          await tester.pump(const Duration(milliseconds: 1));
          final after = reviewFace.evaluate().length;

          expect((before: before, after: after), (before: 0, after: 1));
        },
      );
    },
  );

  group(
    "Given Design pages' review, its read held by the server, and Brief's, which the server reads at once,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend(pages: [CodeWork.briefRow]));

      testWidgets(
        "when Design pages' review opens and waits until its face shows, Brief's is then chosen and half the face's leaving passes, "
        "then Brief's code stands part shown under the face, which is part faded.",
        (tester) async {
          holdReviews(backend);
          await startWithReview(tester, backend);
          await chooseReview(tester, ReviewPage.id);
          await tester.pump(onItsWayAfter);

          backend.reviewsHeld = null;
          await chooseReview(tester, CodeWork.briefReview);
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          final code = opacityOf(tester, reviewCode);
          final face = opacityOf(tester, reviewFace);
          expect(
            (code: code > 0 && code < 1, face: face > 0 && face < 1),
            (code: true, face: true),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' review and Brief's, both of which the server reads at once,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend(pages: [CodeWork.briefRow]));

      testWidgets(
        "when Design pages' review opens and shows its code, and Brief's is then chosen and a frame passes, "
        'then Brief\'s code stands whole, and no face stands in the review.',
        (tester) async {
          await startWithReview(tester, backend);
          await chooseReview(tester, ReviewPage.id);
          await letPageSettle(tester);

          await chooseReview(tester, CodeWork.briefReview);
          await tester.pump();

          expect(
            (
              code: opacityOf(tester, reviewCode),
              faces: reviewFace.evaluate().length,
            ),
            (code: 1.0, faces: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page and Where things stand, each one\'s view taking 3 s to load, '
    'when the decisions page opens and waits until its face shows, and Where things stand is then opened and waits as long, '
    'then a face stands in the page from the frame Where things stand opens and at every frame after.',
    (tester) async {
      await startWithPage(
        tester,
        KestrelPages.backend(),
        FakePageWeb()..loadTakes = const Duration(seconds: 3),
      );
      final panel = containerOf(tester).read(sidePanelProvider.notifier);
      panel.openPage(KestrelPages.decisions.id);
      await tester.pump();
      await tester.pump(onItsWayAfter);

      panel.openPage(KestrelPages.state.id);
      await tester.pump();
      final opened = pageFace.evaluate().length;
      final frames = await eachFrame(
        tester,
        onItsWayAfter,
        () => pageFace.evaluate().length,
      );
      // Lets its loads end, so that the test leaves none waiting.
      await tester.pump(const Duration(seconds: 3));

      expect(
        (
          opened: opened,
          framesWithout: frames.where((faces) => faces != 1).length,
        ),
        (opened: 1, framesWithout: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, the server holding its reads of gateway.dart and of socket_path.dart, "
    'when gateway.dart opens and waits until its face shows, and socket_path.dart is then opened and waits as long, '
    "then a face stands in the file's place from the frame socket_path.dart opens and at every frame after.",
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.filesHeld[(CodeFiles.kestrel, CodeFiles.gateway)] = held.future;
      backend.filesHeld[(CodeFiles.kestrel, CodeFiles.socketPath)] =
          held.future;
      await showKestrelFiles(tester, backend);
      await chooseFile(tester, CodeFiles.gateway);
      await tester.pump(onItsWayAfter);

      await chooseFile(tester, CodeFiles.socketPath);
      final opened = inFilesCode(find.byType(OnItsWayFace)).evaluate().length;
      final frames = await eachFrame(
        tester,
        onItsWayAfter,
        () => inFilesCode(find.byType(OnItsWayFace)).evaluate().length,
      );

      expect(
        (
          opened: opened,
          framesWithout: frames.where((faces) => faces != 1).length,
        ),
        (opened: 1, framesWithout: 0),
      );
    },
  );
}
