import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show YourReviewCard;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'project_rename_test.dart' show renameInHead;

// Captures of the one sheet that asks before it acts, in its four places, and
// of your draft for GitHub in a thread and at a Conversation's foot, for the
// coordinator to hold beside each other (L726).

void main() {
  readsSemantics();

  testWidgets("Given a chat's Delete asking, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: AgentsPage.triage.id,
    );
    await chooseInChatMenu(tester, 'Delete…');
    await settle(tester);

    final size = await captureWindow(tester, 'asking-delete.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a chat's Delete asking, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: AgentsPage.triage.id,
    );
    await chooseInChatMenu(tester, 'Delete…');
    await settle(tester);

    final size = await captureWindow(tester, 'asking-delete.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a project's rename asking, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await showProject(tester, Projects.pebbleSync.id);
    await renameInHead(tester, 'sync_engine');

    final size = await captureWindow(tester, 'asking-rename.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a project's rename asking, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await showProject(tester, Projects.pebbleSync.id);
    await renameInHead(tester, 'sync_engine');

    final size = await captureWindow(tester, 'asking-rename.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Codex's Reset now asking, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, FakeBackend(machine: ProvidersDrawn.machine));
    await openProvidersPanel(tester, codexMark);
    await tapInProviders(tester, inProvidersPanel(buttonSaying('Reset now')));

    final size = await captureWindow(tester, 'asking-reset.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Codex's Reset now asking, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, FakeBackend(machine: ProvidersDrawn.machine));
    await openProvidersPanel(tester, codexMark);
    await tapInProviders(tester, inProvidersPanel(buttonSaying('Reset now')));

    final size = await captureWindow(tester, 'asking-reset.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Save as a template asking, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openSaveFromTeams(tester, 'Design pages');

    final size = await captureWindow(tester, 'asking-template.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Save as a template asking, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openSaveFromTeams(tester, 'Design pages');

    final size = await captureWindow(tester, 'asking-template.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given your comment drafted in a note's thread, opened whole, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.lineDrafted,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
          ],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, inReviewCode(find.byType(NoteCard)));

      final size = await captureWindow(tester, 'draft-thread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your review drafted at its Conversation's foot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.lineDrafted,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
          ],
        ),
      );
      await openReviewExpanded(tester);
      await tester.ensureVisible(find.byType(YourReviewCard));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'draft-foot.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your comment drafted in a note's thread, opened whole, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.lineDrafted,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
          ],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, inReviewCode(find.byType(NoteCard)));

      final size = await captureWindow(tester, 'draft-thread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your review drafted at its Conversation's foot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.lineDrafted,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
          ],
        ),
      );
      await openReviewExpanded(tester);
      await tester.ensureVisible(find.byType(YourReviewCard));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'draft-foot.dark');

      expect(size, desktopDrawing);
    },
  );
}
