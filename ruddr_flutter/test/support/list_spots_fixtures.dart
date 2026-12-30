import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'app.dart' show drawingClock;
import 'files_fixtures.dart';
import 'motion.dart' show settle;
import 'fixtures.dart' show Projects;
import 'work_fixtures.dart';

/// Design pages and Brief, two of kestrel's chats, each with long lists
/// behind every door of its head, as a chat's lists grow after weeks of
/// work (A344): pages, decisions and threads of its own, and kestrel's
/// worktree, which both work in, with many files at its top. Every word
/// made up.
abstract final class LongLists {
  /// How many pages, decisions and threads each chat has, and files at the
  /// worktree's top.
  static const count = 40;

  /// [chat]'s pages, [count] of them, Part 1 the newest, each seen at its
  /// latest version, their ids from [from].
  static List<AgentPage> pagesOf(
    Chat chat,
    int from, {
    int count = LongLists.count,
  }) => [
    for (var at = 0; at < count; at++)
      AgentPage(
        id: PageId(from + at),
        project: Projects.kestrel.id,
        topic: 'part-${at + 1}',
        title: 'Part ${at + 1}',
        chat: chat.id,
        file: 'docs/part-${at + 1}.html',
        latestVersion: 1,
        seenVersion: 1,
        openedAt: CodeWork.now.subtract(Duration(hours: 1, minutes: at)),
      ),
  ];

  /// [chat]'s decisions, [count] of them, one in two waiting on you, their
  /// ids from [from].
  static List<Decision> decisionsOf(
    Chat chat,
    int from, {
    int count = LongLists.count,
  }) => [
    for (var at = 0; at < count; at++)
      Decision(
        id: DecisionId(from + at),
        project: Projects.kestrel.id,
        topic: 'part',
        code: 'p${at + 1}',
        chat: chat.id,
        state: at.isEven ? DecisionState.waiting : DecisionState.settled,
        kind: DecisionKind.one,
        latestVersion: 1,
        question: 'Where does part ${at + 1} go?',
        openedAt: CodeWork.now.subtract(Duration(hours: 1, minutes: at)),
        settledAt: at.isEven
            ? null
            : CodeWork.now.subtract(Duration(minutes: at)),
      ),
  ];

  /// [chat]'s open threads, their ids from [from].
  static List<ChatThread> threadsOf(Chat chat, int from) => [
    for (var at = 0; at < count; at++)
      ChatThread(
        id: ChatThreadId(from + at),
        chat: chat.id,
        number: at + 1,
        topic: 'Part ${at + 1}',
        openedAt: CodeWork.now.subtract(Duration(hours: 1, minutes: at)),
      ),
  ];

  /// kestrel's files, with [count] more at its worktree's top.
  static final files = [
    ...CodeFiles.files,
    for (var at = 0; at < count; at++)
      CodeFiles.dart('part_${at + 1}.dart', 'class Part${at + 1} {}\n'),
  ];

  /// kestrel's chats with [own] pages in Design pages and [others] in Brief,
  /// and [artifacts] published in Design pages.
  static FakeBackend withPages({
    required int own,
    required int others,
    required int artifacts,
  }) =>
      FakeBackend(
          chats: CodeWork.chats,
          projects: Projects.all,
          pages: [
            ...pagesOf(CodeWork.designPages, 5000, count: own),
            ...pagesOf(CodeWork.brief, 6000, count: others),
          ],
          work: {Projects.kestrel.id: CodeWork.rows},
          clock: drawingClock(CodeWork.now),
        )
        ..chatLinks[CodeWork.designPages.id] = ChatLinks(
          artifacts: [
            for (var at = 0; at < artifacts; at++)
              ArtifactLink(
                url: Uri.parse('https://claude.ai/code/artifact/part-$at'),
                at: CodeWork.now.subtract(Duration(hours: 2, minutes: at)),
                title: 'Part chart ${at + 1}',
              ),
          ],
        );

  /// kestrel's work and worktrees, with Design pages' and Brief's long
  /// lists, Design pages' decisions being [decisions] when given.
  static FakeBackend backend({List<Decision>? decisions}) => FakeBackend(
    chats: CodeWork.chats,
    projects: Projects.all,
    pages: [
      ...pagesOf(CodeWork.designPages, 5000),
      ...pagesOf(CodeWork.brief, 5100),
    ],
    decisions: [
      ...decisions ?? decisionsOf(CodeWork.designPages, 5000),
      ...decisionsOf(CodeWork.brief, 5100),
    ],
    chatThreads: {
      CodeWork.designPages.id: threadsOf(CodeWork.designPages, 5000),
      CodeWork.brief.id: threadsOf(CodeWork.brief, 5100),
    },
    work: {Projects.kestrel.id: CodeWork.rows},
    worktrees: {Projects.kestrel.id: CodeFiles.worktrees},
    files: files,
    clock: drawingClock(CodeWork.now),
  );
}

/// The first list that scrolls down under [within].
Finder listUnder(Finder within) => find
    .descendant(
      of: within,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    )
    .first;

/// How far down the list [list] finds stands.
double standsAt(WidgetTester tester, Finder list) =>
    tester.state<ScrollableState>(list).position.pixels;

/// Taps [label] under [within], a fold's row or a tab, and lets what it
/// opens come to rest.
Future<void> tapAndSettle(
  WidgetTester tester,
  Finder within,
  String label,
) async {
  await tester.tap(find.descendant(of: within, matching: find.text(label)));
  await settle(tester);
}
