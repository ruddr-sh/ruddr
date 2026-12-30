import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'pngs.dart';

/// A page in the app, as the decisions page's group 4 draws it: Design
/// pages' agent's page of the decisions page, a note of yours on its seventh
/// rule, the agent's reply and yours, and v2, which answers the note and
/// opens P9. The page itself is a small one of the fixture's own, with tabs
/// for its states and a list its script builds, in two versions: no file
/// of the repository is read.
abstract final class PagesPage {
  static const id = PageId(1);

  static const file = 'design/decisions/index.html';

  /// Design pages, whose agent draws the page.
  static final chat = DecisionsPage.designPages;

  /// The page as its agent opened it, never seen.
  static final page = AgentPage(
    id: id,
    project: Projects.kestrel.id,
    topic: 'decisions-page',
    chat: chat.id,
    file: file,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 13, 58),
  );

  /// The rule your note is on, in v1, and where it stands.
  static const ruleText =
      "Try it opens that option in the App tab, at the bar's state, screen "
      'and theme.';
  static const rulePath = '#rules > li:nth-child(3)';

  /// Your note on the rule, at the card's state.
  static const noteWords =
      "Can't this integration be too hard for real projects? I would expect "
      'the app tab to hold the current application, and a "Try it" like '
      'this one open an overlay.';

  static final note = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 14, 2),
    id: 'n1',
    note: 'n1',
    words: noteWords,
    version: 1,
    path: rulePath,
    text: ruleText,
    address: '#d-card',
  );

  static final reply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 3),
    id: 'n2',
    note: 'n1',
    words:
        "Fair worry. An overlay with its own instance keeps the App tab as "
        "it is. Should I add it as a question, with the overlay as my lean?",
  );

  static final addIt = PageEntry(
    kind: PageEntryKind.write,
    at: DateTime(2026, 11, 6, 14, 5),
    id: 'n3',
    note: 'n1',
    words: 'Add it',
  );

  /// v2's entry: it answers your note, its agent given your words up to
  /// your Add it, and opens P9.
  static final v2Entry = PageEntry(
    kind: PageEntryKind.version,
    at: DateTime(2026, 11, 6, 14, 20),
    version: 2,
    answers: const ['n1'],
    opened: const ['p9'],
    upTo: 3,
  );

  /// v1 with no notes yet.
  static const v1Bare = AgentPageView(page: id, version: 1, file: file);

  /// v1 with your note on it.
  static final v1 = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note],
  );

  /// v1 with your note, the agent's reply and yours.
  static final v1Talked = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note, reply, addIt],
  );

  /// Your second note on v1, n4, still open, on the page's first rule,
  /// written after your Add it in n1 (design page 9's margin).
  static final n4 = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 14, 12),
    id: 'n4',
    note: 'n4',
    words: 'Should the card say who opened it?',
    version: 1,
    path: '#rules > li:nth-child(1)',
    text: "A decision opens from its chat's card.",
    address: '#d-card',
  );

  /// v1 with your two notes, both open: n1, which its agent replied to, and
  /// n4, newer, with no reply.
  static final v1TwoNotes = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note, reply, addIt, n4],
  );

  /// Eight notes more on v1, n20 to n27, each open, on one of the page's
  /// rules, written after n4: with your two, a list longer than the phone's
  /// sheet has room for at rest (A96).
  static final eightMore = [
    for (var index = 0; index < 8; index++)
      PageEntry(
        kind: PageEntryKind.note,
        at: DateTime(2026, 11, 6, 14, 30 + index),
        id: 'n${20 + index}',
        note: 'n${20 + index}',
        words: 'Should rule ${index + 1} say who it is for?',
        version: 1,
        path: '#rules > li:nth-child(1)',
        text: "A decision opens from its chat's card.",
        address: '#d-card',
      ),
  ];

  /// v1 with your two notes and the first four of [eightMore], all six
  /// open: a list a little longer than the phone's sheet has room for at
  /// rest, which all fits once it's pulled up (L183).
  static final v1SixNotes = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note, reply, addIt, n4, ...eightMore.take(4)],
  );

  /// v1 with your two notes and [eightMore], all ten open.
  static final v1TenNotes = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note, reply, addIt, n4, ...eightMore],
  );

  /// The agent's long reply in n4, thirty paragraphs, more than a phone's
  /// sheet holds.
  static final n4LongReply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 15),
    id: 'n40',
    note: 'n4',
    words: [
      for (var paragraph = 1; paragraph <= 30; paragraph++)
        'Paragraph $paragraph: it could, on its line, say who opened it.',
    ].join('\n\n'),
  );

  /// v1 with your ten notes and thirty more, more than a phone's sheet
  /// holds pulled up.
  static final v1FortyNotes = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [
      ...v1TenNotes.thread,
      for (var index = 0; index < 30; index++)
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 15, index),
          id: 'n${30 + index}',
          note: 'n${30 + index}',
          words: 'Should rule ${index + 9} say when it was written?',
          version: 1,
          path: '#rules > li:nth-child(1)',
          text: "A decision opens from its chat's card.",
          address: '#d-card',
        ),
    ],
  );

  /// [v1TenNotes] with [n4LongReply] in n4.
  static final v1LongThread = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [...v1TenNotes.thread, n4LongReply],
  );

  /// The agent's reply in n4, after your two notes.
  static final n4Reply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 14),
    id: 'n5',
    note: 'n4',
    words: 'It could, on its line: who opened it, and when.',
  );

  /// The page with its notes going together (S81), your words up to your
  /// Add it, n3, sent and given its agent, and seen at v1.
  static final together = page.copyWith(
    notes: PageNotes.together,
    sentUpTo: 3,
    watchedUpTo: 3,
    seenVersion: 1,
  );

  /// The page as [together], with its notes going at once instead.
  static final atOnce = together.copyWith(notes: PageNotes.atOnce);

  /// Your write in n4, after it, which waits with it on a page going
  /// together.
  static final n4More = PageEntry(
    kind: PageEntryKind.write,
    at: DateTime(2026, 11, 6, 14, 13),
    id: 'n5',
    note: 'n4',
    words: 'And when, on the same line.',
  );

  /// v1 with n1 talked over and sent, and n4 and your write in it, n5,
  /// after the last you sent: two to send on a page going together.
  static final v1Waiting = AgentPageView(
    page: id,
    version: 1,
    file: file,
    thread: [note, reply, addIt, n4, n4More],
  );

  /// v2, which answered your note.
  static final v2 = AgentPageView(
    page: id,
    version: 2,
    file: file,
    thread: [note, reply, addIt, v2Entry],
  );

  /// P9, which v2 opened on the page, at the Try it rule.
  static final p9 = Decision(
    id: const DecisionId(9),
    project: Projects.kestrel.id,
    topic: 'decisions-page',
    code: 'p9',
    chat: chat.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 20),
    pageAt: '#d-card',
    pageOn: '#rule-tryit',
    fromNote: 'n1',
    // As the server opens one from a note: its copy, n1, given its agent.
    watchedUpTo: 1,
  );

  static const p9Question = 'Where does Try it open?';

  /// P9's view: its question, its context and two options, and the note it
  /// came from, which the server copied into its thread as its first note,
  /// n1, pinned to the question (S52's `--from`).
  static final p9View = DecisionView(
    version: 1,
    thread: [
      DecisionEntry(
        kind: DecisionEntryKind.note,
        at: note.at,
        id: 'n1',
        pin: 'q',
        version: 1,
        text: note.words,
      ),
    ],
    blocks: const [
      DecisionBlock(id: 'q', text: p9Question),
      DecisionBlock(
        id: 'ctx',
        text:
            "Try it runs the project's harness, a build of its own. In the "
            "App tab it would hide the application you're running.",
      ),
      DecisionBlock(
        id: 'A',
        title: 'An overlay with its own instance',
        text: "It floats over the window and closes back to where you were.",
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'In the App tab',
        text: "One instance, but the option's build replaces what's running.",
      ),
    ],
  );

  /// P9's view with its options drawn at the page's states (S181): A at
  /// [a] and B at [b], either null for an option with nothing to draw.
  static DecisionView p9ViewDrawn({String? a, String? b}) => DecisionView(
    version: p9View.version,
    thread: p9View.thread,
    blocks: [
      for (final block in p9View.blocks)
        switch (block.id) {
          'A' || 'B' => DecisionBlock(
            id: block.id,
            title: block.title,
            text: block.text,
            recommended: block.recommended,
            address: block.id == 'A' ? a : b,
          ),
          _ => block,
        },
    ],
  );

  /// P9 as a question of several choices, any of its options to pick.
  static final p9Several = Decision(
    id: p9.id,
    project: p9.project,
    topic: p9.topic,
    code: p9.code,
    chat: p9.chat,
    state: p9.state,
    kind: DecisionKind.several,
    latestVersion: p9.latestVersion,
    openedAt: p9.openedAt,
    pageAt: p9.pageAt,
    pageOn: p9.pageOn,
    fromNote: p9.fromNote,
    watchedUpTo: p9.watchedUpTo,
  );

  /// Your note on P9's option A after the note it came from: n2, which
  /// waits with its page's notes while they go together.
  static final p9Note = DecisionEntry(
    kind: DecisionEntryKind.note,
    at: DateTime(2026, 11, 6, 14, 24),
    id: 'n2',
    pin: 'A',
    version: 1,
    text: 'Would the overlay keep its own window size?',
  );

  /// P9's view with [p9Note] after the note it came from.
  static final p9ViewNoted = p9View.copyWith(
    thread: [...p9View.thread, p9Note],
  );

  /// Your answer to P9, A, after the note it came from: n2.
  static final p9Answer = DecisionEntry(
    kind: DecisionEntryKind.answer,
    at: DateTime(2026, 11, 6, 14, 24),
    id: 'n2',
    version: 1,
    options: const ['A'],
  );

  /// P9's view with [p9Answer] after the note it came from.
  static final p9ViewAnswered = p9View.copyWith(
    thread: [...p9View.thread, p9Answer],
  );

  /// P10, a second question v2 opened, at the page's Try it state.
  static final p10 = Decision(
    id: const DecisionId(209),
    project: Projects.kestrel.id,
    topic: 'decisions-page',
    code: 'p10',
    chat: chat.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 21),
    pageAt: '#d-tryit',
    pageOn: '#built',
  );

  static const p10Question = 'What does the built list show?';

  static final p10View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p10Question),
      DecisionBlock(id: 'A', title: 'Every built decision'),
      DecisionBlock(id: 'B', title: 'The last week'),
    ],
  );

  /// The page's card in Design pages' chat.
  static final card = PageCard(
    id: 'page-card:1',
    at: DateTime(2026, 11, 6, 13, 58),
    page: id,
  );

  /// The page's v1, as its file is served: tabs for its states, its rules,
  /// and a list its script builds.
  static const v1Html = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions page</title>
<style>
body { margin: 0; font: 13px/1.45 system-ui, sans-serif; background: #fff; color: #18181b; }
main { width: 640px; margin: 0 auto; padding: 18px 24px; }
[role=tablist] { display: flex; gap: 6px; margin-bottom: 12px; }
[role=tab] { padding: 3px 9px; border-radius: 999px; background: #f1f1f4; cursor: pointer; }
[role=tab][aria-selected=true] { background: #18181b; color: #fff; }
section { display: none; } section.on { display: block; }
h2 { font-size: 10px; letter-spacing: .08em; text-transform: uppercase; color: #71717a; }
</style></head>
<body><main>
<nav role="tablist">
<span role="tab" data-go="d-card" aria-selected="true">From the card</span>
<span role="tab" data-go="d-tryit">Try it</span>
</nav>
<section id="s-d-card" class="on"><h2>How it behaves</h2>
<ol id="rules">
<li>A decision opens from its chat's card.</li>
<li>Expand gives it the whole window, its options side by side.</li>
<li>Try it opens that option in the App tab, at the bar's state, screen and theme.</li>
</ol></section>
<section id="s-d-tryit"><h2>Built</h2><ul id="built"></ul></section>
</main>
<script>
for (const row of ['Find', 'Built', 'Decisions view']) {
  const li = document.createElement('li');
  li.textContent = row;
  document.getElementById('built').appendChild(li);
}
function show() {
  const at = (location.hash || '#d-card').slice(1);
  for (const tab of document.querySelectorAll('[role=tab]')) {
    tab.setAttribute('aria-selected', String(tab.dataset.go === at));
  }
  for (const s of document.querySelectorAll('section')) s.classList.toggle('on', s.id === 's-' + at);
}
for (const tab of document.querySelectorAll('[role=tab]')) {
  tab.addEventListener('click', () => { location.hash = tab.dataset.go; });
}
addEventListener('hashchange', show);
show();
</script></body></html>
''';

  /// v2: the Try it rule rewritten, as P9's element, a rule added, and a
  /// row more in the built list.
  static final v2Html = v1Html
      .replaceFirst(
        "<li>Try it opens that option in the App tab, at the bar's state, "
            'screen and theme.</li>',
        '<li id="rule-tryit">Try it opens over the window, in an overlay '
            "with the option's own build (P9).</li>\n"
            "<li>The App tab keeps the current application.</li>",
      )
      .replaceFirst("'Decisions view']", "'Decisions view', 'Try it']");

  /// The page's files, each version's.
  static final files = {
    (id, 1, file): Uint8List.fromList(utf8.encode(v1Html)),
    (id, 2, file): Uint8List.fromList(utf8.encode(v2Html)),
  };

  /// v1 as rendered: its tabs, its rules and its built list's rows.
  static final v1Rendered = renderedOf(const [
    (0, 'html', ''),
    (1, 'head', ''),
    (1, 'body', ''),
    (2, 'main', ''),
    (3, 'nav', ''),
    (4, 'span', 'From the card'),
    (4, 'span', 'Try it'),
    (3, 'section', ''),
    (4, 'h2', 'How it behaves'),
    (4, 'ol', ''),
    (5, 'li', "A decision opens from its chat's card."),
    (5, 'li', 'Expand gives it the whole window, its options side by side.'),
    (5, 'li', ruleText),
    (3, 'section', ''),
    (4, 'h2', 'Built'),
    (4, 'ul', ''),
    (5, 'li', 'Find'),
    (5, 'li', 'Built'),
    (5, 'li', 'Decisions view'),
    (2, 'script', ''),
  ]);

  /// v2 as rendered: the rule rewritten, a rule and a row come, 3 changes.
  static final v2Rendered = renderedOf(const [
    (0, 'html', ''),
    (1, 'head', ''),
    (1, 'body', ''),
    (2, 'main', ''),
    (3, 'nav', ''),
    (4, 'span', 'From the card'),
    (4, 'span', 'Try it'),
    (3, 'section', ''),
    (4, 'h2', 'How it behaves'),
    (4, 'ol', ''),
    (5, 'li', "A decision opens from its chat's card."),
    (5, 'li', 'Expand gives it the whole window, its options side by side.'),
    (
      5,
      'li',
      "Try it opens over the window, in an overlay with the option's own "
          'build (P9).',
    ),
    (5, 'li', 'The App tab keeps the current application.'),
    (3, 'section', ''),
    (4, 'h2', 'Built'),
    (4, 'ul', ''),
    (5, 'li', 'Find'),
    (5, 'li', 'Built'),
    (5, 'li', 'Decisions view'),
    (5, 'li', 'Try it'),
    (2, 'script', ''),
  ]);

  /// Each version's file as rendered.
  static final rendered = {
    (id, 1, file): v1Rendered,
    (id, 2, file): v2Rendered,
  };

  /// A backend with the card state's chats, or [chats], and decisions,
  /// [questions] on the page, the page's [row] and [view], its card in
  /// Design pages' chat with [lines] after it, its files, and the [images]
  /// the server keeps by their chat and id, telling the time by [clock]; its
  /// versions keep [filesToo] beside the page.
  static FakeBackend backend({
    List<Chat>? chats,
    List<Project>? projects,
    AgentPage? row,
    AgentPageView? view,
    List<Decision> questions = const [],
    List<ThreadItem> lines = const [],
    Map<ChatId, List<ChatThread>> chatThreads = const {},
    Map<ChatThreadId, List<ThreadItem>> threadItems = const {},
    Map<(ChatId, String), Uint8List> images = const {},
    Map<(PageId, int, String), Uint8List> filesToo = const {},
    Clock? clock,
  }) => FakeBackend(
    chats: chats ?? DecisionsPage.chats,
    projects: projects ?? Projects.all,
    threads: {
      chat.id: [card, ...lines],
    },
    chatThreads: chatThreads,
    threadItems: threadItems,
    images: images,
    decisions: [...DecisionsPage.decisions, ...questions],
    decisionViews: {...DecisionsPage.views, p9.id: p9View, p10.id: p10View},
    pages: [row ?? page],
    pageViews: {id: view ?? v1Bare},
    pageFiles: {...files, ...filesToo},
    clock: clock,
  );
}

/// kestrel's pages, as design page 9's *The chat's pages* lists them from
/// Design pages: the decisions page at v2, with P9 open on it; Where things
/// stand, opened after it but published before its v2, with two notes
/// open; Brief's Projects page, with no title; and a page of pebble_sync's,
/// which no kestrel chat lists. The titles and notes are made up, the
/// pages this repository's own.
abstract final class KestrelPages {
  /// The decisions page, its title as its file has it, at v2.
  static final decisions = PagesPage.page.copyWith(
    latestVersion: 2,
    title: 'Decisions page',
  );

  /// Where things stand, Design pages' too, opened at 14:00.
  static final state = AgentPage(
    id: const PageId(2),
    project: Projects.kestrel.id,
    topic: 'state',
    chat: PagesPage.chat.id,
    file: 'design/state/index.html',
    latestVersion: 2,
    openedAt: DateTime(2026, 11, 6, 14),
    title: 'Where things stand',
  );

  /// Your two notes on Where things stand, and its v2 at 14:12, which
  /// answers neither.
  static final stateView = AgentPageView(
    page: state.id,
    version: 2,
    file: state.file,
    thread: [
      PageEntry(
        kind: PageEntryKind.note,
        at: DateTime(2026, 11, 6, 14, 4),
        id: 'n1',
        note: 'n1',
        words: 'Should reading all fold what is done too?',
        version: 1,
        path: '#desktop > div:nth-child(2)',
        text: 'Mark all read',
      ),
      PageEntry(
        kind: PageEntryKind.note,
        at: DateTime(2026, 11, 6, 14, 6),
        id: 'n2',
        note: 'n2',
        words: 'The waits-on-you tag could sit on the step.',
        version: 1,
        path: '#desktop > div:nth-child(3)',
        text: 'Batch uploads',
      ),
      PageEntry(
        kind: PageEntryKind.version,
        at: DateTime(2026, 11, 6, 14, 12),
        version: 2,
        upTo: 0,
      ),
    ],
  );

  /// Its agent's reply in your n1 on Where things stand, after its v2: n1's
  /// last word, so n1 waits on you.
  static final stateReply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 16),
    id: 'n3',
    note: 'n1',
    words: 'It could: done steps fold under the day, a click away.',
  );

  /// [stateView] with [stateReply] after its v2.
  static final stateReplied = AgentPageView(
    page: state.id,
    version: 2,
    file: state.file,
    thread: [...stateView.thread, stateReply],
  );

  /// Brief's Projects page, whose file has no title, opened the day before.
  static final projects = AgentPage(
    id: const PageId(3),
    project: Projects.kestrel.id,
    topic: 'projects',
    chat: DecisionsPage.brief.id,
    file: 'design/projects/index.html',
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 5, 16, 20),
  );

  static const projectsView = AgentPageView(
    page: PageId(3),
    version: 1,
    file: 'design/projects/index.html',
  );

  /// Retry fix's page, in pebble_sync.
  static final offline = AgentPage(
    id: const PageId(4),
    project: Projects.pebbleSync.id,
    topic: 'conflicts',
    chat: ChatState.retryFix.id,
    file: 'design/conflicts/index.html',
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 15),
    title: 'Conflict resolution',
  );

  static const offlineView = AgentPageView(
    page: PageId(4),
    version: 1,
    file: 'design/conflicts/index.html',
  );

  /// A backend with the card state's chats and decisions, P9 open on the
  /// decisions page, which v2 answered your note on, and kestrel's pages and
  /// pebble_sync's, Where things stand's thread as [stateThread] has it,
  /// [stateView] unless given, the decisions page's card in Design pages'
  /// chat, then [lines], and each chat's state in [states], none unless
  /// given; P9 as [p9] has it, else as it was opened.
  static FakeBackend backend({
    List<ThreadItem> lines = const [],
    AgentPageView? stateThread,
    Map<ChatId, StateView> states = const {},
    Decision? p9,
  }) => FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    states: states,
    threads: {
      PagesPage.chat.id: [PagesPage.card, ...lines],
    },
    decisions: [...DecisionsPage.decisions, p9 ?? PagesPage.p9],
    decisionViews: {...DecisionsPage.views, PagesPage.p9.id: PagesPage.p9View},
    pages: [decisions, state, projects, offline],
    pageViews: {
      decisions.id: PagesPage.v2,
      state.id: stateThread ?? stateView,
      projects.id: projectsView,
      offline.id: offlineView,
    },
    pageFiles: PagesPage.files,
  );
}

/// Elements as rendered from [elements], each its depth, tag and own text
/// in document order, their paths as the app's script reads them, and
/// their attributes by their paths in [attributes], none for those it
/// doesn't name.
List<RenderedElement> renderedOf(
  List<(int, String, String)> elements, {
  Map<String, String> attributes = const {},
}) {
  final paths = <int, String>{};
  final counts = <int, int>{};
  return [
    for (final (depth, tag, text) in elements)
      () {
        final place = counts[depth] = (counts[depth] ?? 0) + 1;
        counts.removeWhere((each, _) => each > depth);
        final path = depth == 0 ? tag : '${paths[depth - 1]}>$tag:$place';
        paths[depth] = path;
        return RenderedElement(
          depth: depth,
          path: path,
          tag: tag,
          attributes: attributes[path] ?? '',
          ownText: text,
          textStart: text,
        );
      }(),
  ];
}

/// A still of the page's [version], where the page goes in the window's
/// tests and captures, as the WebView isn't drawn there: the page's light
/// sheet, its tabs, its rules, one more in v2, painted in shapes only, once
/// in the test file ([paintedOnce]).
Uint8List pageStill(int version, {int width = 904, int height = 720}) =>
    paintedOnce((
      'pageStill',
      version,
      width,
      height,
    ), () => _paintPageStill(version, width: width, height: height));

Uint8List _paintPageStill(
  int version, {
  required int width,
  required int height,
}) {
  const ground = Color(0xFFFFFFFF);
  const tab = Color(0xFFF1F1F4);
  const on = Color(0xFF18181B);
  const ink = Color(0xFFD4D4D8);
  const soft = Color(0xFFE4E4E7);
  // The page's sheet is 640 wide, centred, and starts at its padding in
  // a narrower window.
  final left = math.max(24.0, (width - 640) / 2 + 24);
  final pixels = Pixels(width, height)
    ..fill(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), ground)
    ..fill(Rect.fromLTWH(left, 18, 96, 22), on, radius: 11)
    ..fill(Rect.fromLTWH(left + 102, 18, 56, 22), tab, radius: 11)
    ..fill(Rect.fromLTWH(left, 62, 110, 8), soft, radius: 4);
  final rules = version == 1 ? 3 : 4;
  for (var i = 0; i < rules; i++) {
    pixels
      ..fill(Rect.fromLTWH(left, 86.0 + 26 * i, 16, 16), soft, radius: 8)
      ..fill(
        Rect.fromLTWH(left + 26, 90.0 + 26 * i, 300.0 + 70 * (i % 3), 9),
        ink,
        radius: 4,
      );
  }
  return pixels.png;
}

/// The decisions page with its sheets' threads long, as A178 measures them
/// on the phone: Design pages' chat with thirty turns before the page's
/// card, the page with forty notes and n4's thread of twenty entries more,
/// and P9 waiting on it with a thread of thirty, each reply in Markdown, a
/// list, code and bold among them. The page itself is long, a box first
/// on it, and a site's long page goes with it, as A184 measures their own
/// scrolls, each telling the run that measures it that it loaded and how
/// far its content moved ([tells]). With its pictures, as A420 measures
/// it, a paragraph to note follows the box, and each block holds a
/// picture, as a design page holds its captures. Every word is made up.
abstract final class LongSheets {
  /// Where a tap lands in the page's box, from the page's top left at its
  /// top: the box is the page's first thing, 12 px in, 48 px tall.
  static const boxTap = (x: 60.0, y: 36.0);

  /// Where a press lands on the paragraph to note on the page with its
  /// pictures, from the page's top left at its top: the paragraph follows
  /// the box, 12 px under it, 40 px tall.
  static const pressTap = (x: 60.0, y: 92.0);

  /// The pictures of the page with its pictures, as a design page shows
  /// its captures: six stills of a page ([pageStill]), each as wide as a
  /// phone's capture or a little narrower.
  static final _pictures = [
    for (final width in [1080, 960, 840])
      for (final version in [1, 2])
        'data:image/png;base64,'
            '${base64Encode(pageStill(version, width: width, height: 720))}',
  ];

  /// Long words for a page, [count] blocks of them, numbered by [seed],
  /// each with a picture after its words, given [pictures].
  static String blocks(String seed, int count, {bool pictures = false}) => [
    for (var n = 1; n <= count; n++)
      '<div><h3>$seed, part $n</h3>'
          '<p>The rail and the review move together while the list keeps '
          'its order and each row its avatar, and the sheet stands over the '
          'page, line $n.</p>'
          '<ul><li>the sheet keeps its place</li><li>the list and the box '
          'move with it</li><li>nothing under it moves</li></ul>'
          '<pre>final sheet = $seed.of(context); // $n\n'
          'sheet.follow(delta);</pre>'
          '<div style="height:48px;border-radius:8px;'
          'background:linear-gradient(90deg,#d8e3f0,#f0e0d8)"></div>'
          '${pictures ? '<img alt="$seed, part $n" '
                    'src="${_pictures[n % _pictures.length]}" '
                    'style="display:block;width:100%;height:auto;'
                    'margin-top:12px">' : ''}'
          '</div>',
  ].join('\n');

  /// A script that tells [to], the run's own server (`/told`), that its
  /// page, [from], loaded, and, every 200 ms while it scrolls, where its
  /// content stood down at least and at most in those 200 ms, from where
  /// it stood before them, any scroller of it, where it stands at their
  /// end, and when they began, in ms since the epoch: as
  /// `/told?from=site&loaded=1` and
  /// `/told?from=site&low=0&high=420&at=420&since=1764597600000`.
  static String tells(String from, {required String to}) =>
      '<script>(() => {'
      'const tell = (what) => navigator.sendBeacon('
      '"$to/told?from=$from&" + what);'
      'addEventListener("load", () => tell("loaded=1"));'
      'let at = 0, low = 0, high = 0, since = null;'
      'document.addEventListener("scroll", (event) => {'
      'const el = event.target === document '
      '? document.scrollingElement : event.target;'
      'if (since === null) {'
      'since = Date.now();'
      'low = high = at;'
      'setTimeout(() => {'
      'tell("low=" + Math.round(low) + "&high=" + Math.round(high) '
      '+ "&at=" + Math.round(at) + "&since=" + since);'
      'since = null;'
      '}, 200);'
      '}'
      'at = el.scrollTop;'
      'low = Math.min(low, at);'
      'high = Math.max(high, at);'
      '}, {capture: true, passive: true});'
      '})();</script>';

  /// The decisions page's v1, at the view's width, with its box first and
  /// forty blocks after its own words, telling the run's server at
  /// 127.0.0.1:[port] what it does ([tells]); given [pictures], the
  /// paragraph to note after its box, and a picture in each block.
  static String page({required int port, bool pictures = false}) => PagesPage
      .v1Html
      .replaceFirst(
        '<body><main>',
        '<body>${tells('page', to: 'http://127.0.0.1:$port')}'
            '<textarea id="box" style="display:block;'
            'box-sizing:border-box;margin:12px;width:80%;height:48px;'
            'font-size:16px"></textarea>'
            '${pictures ? '<p id="press" style="box-sizing:border-box;'
                      'margin:12px;height:40px">A paragraph to note, '
                      'before the pictures.</p>' : ''}'
            '<main>',
      )
      .replaceFirst(
        '</main>',
        '</main>${blocks('Page', 40, pictures: pictures)}',
      )
      .replaceFirst('</style>', 'main { width: auto; }\n</style>');

  /// A site's long page, sixty blocks of words, telling the server it came
  /// from what it does ([tells]).
  static final site =
      '<!doctype html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>A long site</title></head><body style="margin:16px;'
      'font-family:sans-serif">${tells('site', to: '')}'
      '${blocks('Site', 60)}</body></html>';

  /// Markdown a paragraph at a time, [count] of them, numbered by [seed].
  static String markdown(String seed, int count) => [
    for (var n = 1; n <= count; n++)
      switch (n % 4) {
        0 =>
          '- **$seed, point $n:** the sheet keeps its place\n'
              '- the list and the box move with it\n'
              '- nothing under it moves',
        1 =>
          '$seed, paragraph $n: the rail and the review move together '
              'while the list keeps its order and each row its avatar, and '
              'the sheet stands over the page.',
        2 =>
          '`dart test test/shell/page_sheet_test.dart` passes, and '
              '*$seed* reads as it did, line $n.',
        _ =>
          '```\nfinal sheet = $seed.of(context); // $n\n'
              'sheet.follow(delta);\n```',
      },
  ].join('\n\n');

  /// Design pages' chat before the page's card: [count] turns, your
  /// question and its agent's reply, a minute apart.
  static List<ThreadItem> chatTurns(int count) {
    final from = PagesPage.card.at.subtract(Duration(minutes: count + 1));
    return [
      for (var n = 1; n <= count; n++) ...[
        YourMessage(
          id: 'long-q-$n',
          at: from.add(Duration(minutes: n)),
          text: 'Question $n: what does the sheet do as it moves?',
        ),
        AgentMessage(
          id: 'long-r-$n',
          at: from.add(Duration(minutes: n, seconds: 30)),
          text: markdown('Reply $n', 3),
        ),
      ],
    ];
  }

  /// P9's view, its thread its note and then [count] replies and notes of
  /// yours on its question in turn.
  static DecisionView p9View(int count) => PagesPage.p9View.copyWith(
    thread: [
      ...PagesPage.p9View.thread,
      for (var n = 1; n <= count; n++)
        DecisionEntry(
          id: 'p9-n${n + 1}',
          kind: n.isOdd ? DecisionEntryKind.reply : DecisionEntryKind.note,
          at: PagesPage.note.at.add(Duration(minutes: n)),
          pin: n.isOdd ? null : 'q',
          version: n.isOdd ? null : 1,
          text: markdown('P9 entry $n', n.isOdd ? 3 : 1),
        ),
    ],
  );

  /// v1 with forty notes, n4's thread [replies] entries longer: the agent's
  /// replies and your words in turn.
  static AgentPageView view(int replies) => AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      ...PagesPage.v1FortyNotes.thread,
      for (var n = 1; n <= replies; n++)
        PageEntry(
          kind: n.isOdd ? PageEntryKind.reply : PageEntryKind.write,
          at: DateTime(2026, 11, 6, 16, n),
          id: 'n${100 + n}',
          note: 'n4',
          words: markdown('n4 entry $n', n.isOdd ? 4 : 1),
        ),
    ],
  );

  /// The fake server with all of it; the page's v1 long ([page]), telling
  /// the run's server at 127.0.0.1:[tellsTo] what it does, given one, with
  /// its [pictures] given those.
  static FakeBackend backend({int? tellsTo, bool pictures = false}) =>
      FakeBackend(
        chats: DecisionsPage.chats,
        projects: Projects.all,
        threads: {
          PagesPage.chat.id: [...chatTurns(30), PagesPage.card],
        },
        decisions: [...DecisionsPage.decisions, PagesPage.p9],
        decisionViews: {
          ...DecisionsPage.views,
          PagesPage.p9.id: p9View(30),
          PagesPage.p10.id: PagesPage.p10View,
        },
        pages: [PagesPage.page.copyWith(seenVersion: 1)],
        pageViews: {PagesPage.id: view(20)},
        pageFiles: {
          ...PagesPage.files,
          if (tellsTo != null)
            (PagesPage.id, 1, PagesPage.file): Uint8List.fromList(
              utf8.encode(page(port: tellsTo, pictures: pictures)),
            ),
        },
      );
}

/// A Claude artifact Design pages' agent published, as its line in the
/// chat holds it: its title and its address on claude.ai, both made up
/// (L52).
abstract final class ClaudeArtifact {
  static const title = 'Search flow map';

  static final url = Uri.parse(
    'https://claude.ai/code/artifact/8d0c4f1e-2b7a-4c55-9e1d-3f6a0b2c7d90',
  );

  /// Where the artifact's own link takes it: its share page.
  static final shared = Uri.parse(
    'https://claude.ai/code/artifact/8d0c4f1e-2b7a-4c55-9e1d-3f6a0b2c7d90/share',
  );

  static final line = Artifact(
    id: 'artifact:search-flow',
    at: DateTime(2026, 11, 6, 14, 12),
    title: title,
    url: url,
  );
}

/// A still of a web page, where it goes in the window's tests and captures,
/// as the WebView isn't drawn there: a light sheet, its header and a few
/// blocks, painted in shapes only, once in the test file ([paintedOnce]).
Uint8List siteStill({int width = 904, int height = 720}) => paintedOnce((
  'siteStill',
  width,
  height,
), () => _paintSiteStill(width: width, height: height));

Uint8List _paintSiteStill({required int width, required int height}) {
  const ground = Color(0xFFFAF9F7);
  const header = Color(0xFFEDEAE4);
  const block = Color(0xFFE2DED6);
  const ink = Color(0xFFC9C4BA);
  final left = math.max(24.0, (width - 720) / 2);
  final pixels = Pixels(width, height)
    ..fill(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), ground)
    ..fill(Rect.fromLTWH(0, 0, width.toDouble(), 48), header)
    ..fill(Rect.fromLTWH(left, 80, 260, 14), ink, radius: 7);
  for (var i = 0; i < 3; i++) {
    pixels.fill(
      Rect.fromLTWH(left, 120.0 + 132 * i, math.min(720, width - 48), 112),
      block,
      radius: 12,
    );
  }
  return pixels.png;
}

/// Design pages' agent's Markdown page, docs/features/decisions.md (design
/// page 73's drawing; docs.md, *Read, Edit, Markdown*), which the server
/// draws as docs/features/decisions.md.html, at v1, which you saw: its
/// heading on line 1, a paragraph on line 3, and a list of two items on
/// lines 5 and 6. The words are made up.
abstract final class MarkdownPage {
  static const file = 'docs/features/decisions.md';
  static const drawn = 'docs/features/decisions.md.html';

  /// v1's text, line by line.
  static const v1Lines = [
    '# Decisions',
    '',
    "A decision opens from its chat's card.",
    '',
    "- **The card opens the decision**: a decision opens from its chat's card.",
    '- **Needs you is what blocks**: waiting decisions sit there.',
  ];

  static final page = AgentPage(
    id: PagesPage.id,
    project: Projects.kestrel.id,
    topic: 'decisions',
    chat: PagesPage.chat.id,
    file: file,
    latestVersion: 1,
    seenVersion: 1,
    title: 'Decisions',
    openedAt: DateTime(2026, 11, 6, 13, 58),
  );

  static const v1 = AgentPageView(page: PagesPage.id, version: 1, file: drawn);

  /// Your note on the list's first item, and its element in the page's
  /// window.
  static final note = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 14, 20),
    id: 'n1',
    note: 'n1',
    words: 'Say the row in Needs you too.',
    version: 1,
    path: 'main > ul:nth-child(3) > li:nth-child(1)',
    text: "The card opens the decision: a decision opens from its chat's card.",
    address: '',
  );
  static const notePlace = Rect.fromLTWH(118, 180, 600, 26);

  /// v1 with your note on it.
  static final v1WithNote = AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: drawn,
    thread: [note],
  );

  /// The page as the server draws a version, its list's first item's words
  /// after its bold ones [firstItem].
  static List<RenderedElement> renderedWith(String firstItem) => renderedOf([
    (0, 'html', ''),
    (1, 'head', ''),
    (2, 'title', 'Decisions'),
    (1, 'body', ''),
    (2, 'main', ''),
    (3, 'h1', 'Decisions'),
    (3, 'p', "A decision opens from its chat's card."),
    (3, 'ul', ''),
    (4, 'li', firstItem),
    (4, 'li', 'waiting decisions sit there.'),
  ]);

  /// The words of the list's first item, as drawn, in v1 and as you wrote
  /// them in v2.
  static const v1FirstItem = ": a decision opens from its chat's card.";
  static const v2FirstItem =
      ": a decision opens from its chat's card, or from its row in Needs you.";

  /// Design pages, its Markdown page at v1, as [view] shows it, and v1's
  /// file.
  static FakeBackend backend({AgentPageView view = v1}) => PagesPage.backend(
    row: page,
    view: view,
  )..setPageFile(PagesPage.id, 1, file, utf8.encode('${v1Lines.join('\n')}\n'));
}
