import 'package:ruddr_client/standing.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/rail_numbers.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/sessions.dart';
import '../../team/support/team_support.dart';

/// [world]'s projects' numbers behind the endpoints, as `run` wires them,
/// with its chats' own terminals, each printing until it printed nothing
/// for a moment; gone after the test or group that asked.
ChatTerminals serveNumbers(DecisionWorld world) {
  final terminals = ChatTerminals(
    agents: world.chats.agents,
    quiet: const Duration(milliseconds: 50),
  )..start();
  addTearDown(terminals.close);
  RuddrServices.railNumbers = RailNumbers(
    decisions: world.decisions,
    terminals: terminals,
    log: printOnFailure,
  );
  addTearDown(() => RuddrServices.railNumbers = null);
  return terminals;
}

/// Project [projectId]'s numbers as `projects.watchNumbers` streams them
/// to your paired app, watched until the test or group ends, its first
/// message waited for.
Future<NumbersSeen> watchingNumbers(
  TestEndpoints endpoints,
  TestSessionBuilder sessionBuilder,
  int projectId,
) async {
  final seen = NumbersSeen();
  final watch = endpoints.projects
      .watchNumbers(asOwner(sessionBuilder), projectId)
      .listen(seen.told.add);
  addTearDown(watch.cancel);
  await until(() => seen.told.isNotEmpty, what: 'the numbers\' snapshot');
  return seen;
}

/// What a watch of a project's numbers was told, in order.
final class NumbersSeen {
  final told = <ProjectNumbersEvent>[];

  /// The numbers as last told.
  ProjectNumbers get now => told.last.numbers!;

  /// What [read] reads of the numbers each time it changed, as first told
  /// first.
  List<T> each<T>(T Function(ProjectNumbers now) read) {
    final values = <T>[];
    for (final event in told) {
      final value = read(event.numbers!);
      if (values.isEmpty || values.last != value) values.add(value);
    }
    return values;
  }

  /// Waits until the numbers told last [hold].
  Future<void> untilNow(
    bool Function(ProjectNumbers now) hold, {
    required String what,
  }) => until(() => hold(now), what: what);
}

/// Opens [topic]/index.html in [repository] as [chat]'s page on [topic],
/// and returns its row's id (mechanics only).
Future<int> openPage(
  DecisionWorld world,
  Teammate chat,
  String repository,
  String topic,
) async {
  await writeIn(repository, '$topic/index.html', '<p>$topic</p>');
  await world.pages.open(
    chat.token,
    file: '$repository/$topic/index.html',
    topic: topic,
  );
  return (await world.pageRowsOf(
    chat,
  )).singleWhere((row) => row.topic == topic).id!;
}

/// Your note [text] on page [pageId]'s rules (mechanics only).
Future<void> noteOn(DecisionWorld world, int pageId, String text) =>
    world.pages.note(
      pageId,
      version: 1,
      path: '#rules',
      element: 'Rules',
      text: text,
    );

/// Asks "Which way?" on [topic], its answers A and B, on [topic]'s page's
/// rules when [onPage]; and returns its row's id (mechanics only).
Future<int> ask(
  DecisionWorld world,
  Teammate chat,
  String topic, {
  required bool onPage,
}) async {
  await world.decisions.open(
    chat.token,
    topic: topic,
    kind: DecisionKind.one,
    waits: true,
    markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
    pageOn: onPage ? '#rules' : null,
  );
  return (await world.rowsOf(chat)).lastWhere((row) => row.topic == topic).id!;
}

/// How many pages of [kept], a project's list as `projects.watchArtifacts`
/// first sends it, wait on you, each counted from its row, its thread and
/// its questions' as the list holds them (mechanics only).
int pagesWaitingIn(ArtifactsEvent kept) {
  final questions = {
    for (final each in kept.questions!) each.decision.id: each,
  };
  int numberOf(String? id) => int.parse((id ?? 'n0').substring(1));
  var waiting = 0;
  for (final held in kept.pages!) {
    final page = held.page;
    if (page.kind == PageKind.review || page.droppedAt != null) continue;
    final asked = [for (final id in held.questions) questions[id]!];
    final stands = <String, ThreadStanding>{};
    for (final entry in held.thread) {
      switch (entry.kind) {
        case PageEntryKind.note:
          stands[entry.id!] = ThreadStanding(numberOf(entry.id));
        case PageEntryKind.reply:
          stands[entry.note]!.replied();
        default:
          break;
      }
    }
    bool toSend(int number, int sentUpTo, int watchedUpTo) => waitsToBeSent(
      number,
      together: page.notes == PageNotes.together,
      sentUpTo: sentUpTo,
      watchedUpTo: watchedUpTo,
    );
    final standing = PageStanding.of(
      threads: stands.values.map((thread) => thread.standing),
      questions: asked.map((each) => DecisionService.turnOf(each.decision)),
      toSend: [
        for (final entry in held.thread)
          if (entry.kind == PageEntryKind.note &&
              toSend(numberOf(entry.id), page.sentUpTo, page.watchedUpTo))
            entry,
        for (final ChatDecision(:decision, :thread) in asked)
          for (final entry in thread)
            if (entry.kind == DecisionEntryKind.answer &&
                toSend(
                  numberOf(entry.id),
                  decision.sentUpTo,
                  decision.watchedUpTo,
                ))
              entry,
      ].length,
    );
    if (standing.standing == Standing.waiting) waiting++;
  }
  return waiting;
}
