import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'decision_fixtures.dart';
import 'decisions_view_fixtures.dart';
import 'fixtures.dart';
import 'page_fixtures.dart';

/// Design pages' lists in their three groups, as design page 14's v9 draws
/// them (navigation.md, *Every list in three groups*): its decisions, the
/// decisions page's P9 and P10 waiting on you under their page, P8
/// answered, waiting on its agent, and the Review page's and the GitHub
/// page's settled; its pages, the decisions page waiting on you, Where
/// things stand answered, The team through Ruddr settled, and Brief's
/// Projects page among kestrel's other pages. The titles and notes are made
/// up, the pages this repository's own.
abstract final class ListedState {
  /// The team page, at v2 since Tuesday, with nothing open on it.
  static final team = AgentPage(
    id: const PageId(5),
    project: Projects.kestrel.id,
    topic: 'team',
    chat: PagesPage.chat.id,
    file: 'design/team/index.html',
    latestVersion: 2,
    openedAt: DateTime(2026, 11, 3, 11, 40),
    title: 'The team through Ruddr',
  );

  static const teamView = AgentPageView(
    page: PageId(5),
    version: 2,
    file: 'design/team/index.html',
  );

  /// P8 in Design pages, answered A, waiting on its agent.
  static final p8Answered = DecisionsPage.p8.copyWith(
    waitsOn: () => WaitsOn.agent,
    answered: () => const [TitledOption('A', 'Docked, with Pop out')],
  );

  /// A backend with the card state's chats and decisions, P8 answered, P9
  /// and P10 on the decisions page, the Review page's and the GitHub
  /// page's settled, and kestrel's pages with the team page among Design
  /// pages', the decisions page's card in Design pages' chat.
  static FakeBackend backend() => FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      PagesPage.chat.id: [PagesPage.card],
    },
    decisions: [
      for (final decision in DecisionsPage.decisions)
        decision.id == p8Answered.id ? p8Answered : decision,
      PagesPage.p9,
      PagesPage.p10,
      ...DecisionsView.reviewPage,
      ...DecisionsView.githubPage,
    ],
    decisionViews: {
      ...DecisionsPage.views,
      PagesPage.p9.id: PagesPage.p9View,
      PagesPage.p10.id: PagesPage.p10View,
    },
    pages: [
      KestrelPages.decisions,
      KestrelPages.state,
      team,
      KestrelPages.projects,
    ],
    pageViews: {
      KestrelPages.decisions.id: PagesPage.v2,
      KestrelPages.state.id: KestrelPages.stateView,
      team.id: teamView,
      KestrelPages.projects.id: KestrelPages.projectsView,
    },
    pageFiles: PagesPage.files,
  );
}
