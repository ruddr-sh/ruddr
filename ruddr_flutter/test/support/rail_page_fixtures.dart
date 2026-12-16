import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';

/// Rail page, a page of Design pages' with three questions waiting on you
/// on it, as round 2 of design page 2 draws it (round2.html, rnext and
/// rview): its card in the chat says how many wait, and the Decisions view
/// lists them under it. Its file is named, never read; the questions and
/// their options are the drawing's, made up.
abstract final class RailPage {
  static final page = AgentPage(
    id: const PageId(7),
    project: Projects.kestrel.id,
    topic: 'rail-page',
    chat: DecisionsPage.designPages.id,
    file: 'design/rail/index.html',
    latestVersion: 1,
    seenVersion: 1,
    openedAt: DateTime(2026, 11, 6, 12, 40),
  );

  /// Its card in Design pages' chat, as its agent put it there at 12:40.
  static final card = PageCard(
    id: 'page-card:7',
    at: DateTime(2026, 11, 6, 12, 40),
    page: page.id,
  );

  /// P1 to P3, each pinned to the rail's element it decides, with the
  /// option it recommends.
  static final questions = [
    question(
      1,
      'Where do archived chats go?',
      'A',
      'Under Projects, by project',
    ),
    question(
      2,
      'Does a muted chat keep its place?',
      'A',
      'It keeps its place, dimmed',
    ),
    question(3, 'How many chats show before More?', 'B', 'Twelve, then More'),
  ];

  /// Rail page's question P[n], asking [asked], recommending option [option]
  /// titled [title].
  static Decision question(int n, String asked, String option, String title) =>
      Decision(
        id: DecisionId(300 + n),
        project: Projects.kestrel.id,
        topic: 'rail-page',
        code: 'p$n',
        chat: DecisionsPage.designPages.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 12, 40),
        question: asked,
        recommended: [TitledOption(option, title)],
        pageAt: '#rail',
        pageOn: '#rail-p$n',
      );
}
