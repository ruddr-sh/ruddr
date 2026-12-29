import 'package:flutter/painting.dart' show TextSpan;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import 'fixtures.dart';

/// The Overview's row of the agent named [name] in its tree: a chat's name,
/// or a member's in its team.
Finder treeRow(String name) => find.byWidgetPredicate(
  (widget) =>
      widget is TreeRow &&
      (widget.coordinator == null
              ? widget.chat.name
              : teamNameOf(widget.chat, widget.coordinator)) ==
          name,
);

/// What the row of [name] in the Overview's tree says, left to right.
List<String> rowTexts(WidgetTester tester, String name) => [
  for (final text
      in tester
          .renderObjectList<RenderParagraph>(
            find.descendant(
              of: treeRow(name),
              matching: find.byElementPredicate(
                (element) => element.renderObject is RenderParagraph,
              ),
            ),
          )
          .toSet())
    if (text.text.toPlainText() case final said when said.isNotEmpty) said,
];

/// What the row of [name] in the Overview's tree says, as [rowTexts], in
/// the pieces its types and its colours part it in.
List<String> rowPieces(WidgetTester tester, String name) {
  final pieces = <String>[];
  for (final text
      in tester
          .renderObjectList<RenderParagraph>(
            find.descendant(
              of: treeRow(name),
              matching: find.byElementPredicate(
                (element) => element.renderObject is RenderParagraph,
              ),
            ),
          )
          .toSet()) {
    text.text.visitChildren((span) {
      if (span case TextSpan(text: final said?) when said.isNotEmpty) {
        pieces.add(said);
      }
      return true;
    });
  }
  return pieces;
}

/// Whether [text] in the Overview's row of [name] is cut short.
bool isCut(WidgetTester tester, String name, String text) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: treeRow(name),
        matching: find.text(text, findRichText: true),
      ),
    )
    .didExceedMaxLines;

/// field_notebook alone, with Contagens and its team of 26, as a project's Overview draws one (design
/// page 118), at [ProjectState.drawnAt]: eighteen that build, each on its
/// unit; four out of their week for 16 hours, two as an agent with more than
/// one subscription is held, two as one with its own login alone is; three
/// that review; and one with no unit.
FakeBackend teamOf26() {
  Chat member(
    int number,
    String name,
    RunsOn runsOn, {
    ChatUnit? unit,
    int minutes = 0,
    bool atRest = false,
    Interruption? held,
    String? latest,
  }) {
    final since = ProjectState.drawnAt.subtract(Duration(minutes: minutes));
    final working = !atRest && held == null;
    return TeamState.member(
      id: 100 + number,
      name: name,
      of: ChatState.contagens,
      kind: runsOn.model.startsWith('GPT') ? AgentKind.codex : AgentKind.claude,
      seed: 'a${number}m',
      agentId: 't${100 + number}',
      state: working ? AgentState.working : AgentState.idle,
      word: held != null
          ? 'error'
          : working
          ? 'working'
          : 'done',
      status: latest,
    ).copyWith(
      runsOn: runsOn,
      unit: unit,
      turnSince: working ? since : null,
      turnOverAt: working ? null : since,
      interruption: held,
    );
  }

  const builds = RunsOn('Opus 5.6', 'xhigh');
  const reviews = RunsOn('Opus 5.6', 'high');
  const sol = RunsOn('GPT-6.2 Sol', 'xhigh');
  final outSince = ProjectState.drawnAt.subtract(const Duration(hours: 16));
  final resets = DateTime(2026, 11, 7, 20, 55);
  final outOfWeek = Interruption(
    cause: InterruptionCause.usageLimit,
    since: outSince,
    resetsAt: resets,
    window: UsageWindowKind.week,
    waitsFor: LimitWait.itsReset,
    waitsOn: 'Main',
    waitsWindow: UsageWindowKind.week,
    waitsUntil: resets,
    nextTryAt: resets.add(const Duration(minutes: 1)),
  );
  final outAlone = Interruption(
    cause: InterruptionCause.usageLimit,
    since: outSince,
    resetsAt: resets,
    nextTryAt: resets,
  );
  const titles = [
    'A moved chat reads what was said, and going back goes on where it left',
    'What was said in a chat is a file, for the agent that takes it over',
    'A project with no chat says so',
    'A project with your fork reads the source it comes from',
    'A review of any size opens at once',
    'The tests take fewer minutes',
  ];
  final members = [
    for (var n = 0; n < 4; n++)
      member(
        n,
        [
          'navigator',
          'server-reviewer',
          'app-reviewer',
          'server-reviewer-2',
        ][n],
        sol,
        held: n < 2 ? outOfWeek : outAlone,
        minutes: 16 * 60,
      ),
    for (var n = 0; n < 18; n++)
      member(
        4 + n,
        n == 0 ? 'server-implementer' : 'app-implementer-${n + 1}',
        builds,
        unit: ChatUnit('S${600 + n}', titles[n % titles.length]),
        minutes: 1 + n * 2,
        atRest: n % 7 == 6,
      ),
    member(
      22,
      'app-reviewer-claude',
      reviews,
      unit: const ChatUnit(
        'S610',
        "The Mac's download is one disk image",
        reviews: true,
      ),
      minutes: 17,
    ),
    member(
      23,
      'server-reviewer-claude',
      reviews,
      unit: const ChatUnit(
        'S596',
        'The window you set for Claude holds in running chats',
        reviews: true,
      ),
      minutes: 1,
    ),
    member(
      24,
      'server-reviewer-claude-2',
      reviews,
      unit: const ChatUnit(
        'S569',
        'The issue a PR closes is read from GitHub',
        reviews: true,
      ),
      minutes: 5,
    ),
    member(
      25,
      'navigator-claude',
      reviews,
      latest: "Checking yesterday's lands against the docs",
      minutes: 14,
    ),
  ];
  return FakeBackend(
    chats: [
      TeamState.teamOf(ChatState.contagens, members).copyWith(
        agentId: 't45',
        state: AgentState.working,
        word: 'working',
        runsOn: const RunsOn('Opus 5.6', 'max'),
        headline: "The project's Overview, and a chat's menu, from your notes",
        turnSince: DateTime(2026, 11, 6, 14, 25),
      ),
      ...members,
      ChatState.cadernos.copyWith(
        agentId: 't46',
        word: 'done',
        runsOn: const RunsOn('Opus 5.6', 'max'),
        headline: "The week's posts wait for Sunday",
        turnOverAt: DateTime(2026, 11, 6, 11, 20),
      ),
    ],
    projects: const [Projects.fieldNotebook],
  );
}
