import 'package:ruddr_client/standing.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/decisions/thread_rules.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// A project's kept list as the app holds it (S173, S527), made of what its
/// watch told, in order: each page and each question as it was last told, with
/// what moved of it since. It decides nothing of what it holds.
final class KeptList {
  KeptList.of(List<ArtifactsEvent> told) {
    told.forEach(_take);
  }

  final _pages = <int, ChatPageState>{};
  final _questions = <int, ChatDecision>{};

  /// The page on [topic]; null for one it holds not.
  ChatPageState? page(String topic) => [
    for (final held in _pages.values)
      if (held.page.topic == topic) held,
  ].firstOrNull;

  /// What of the page on [topic] waits, as its row and the door count it.
  PageStanding countsOf(String topic) =>
      pageCounts(page(topic)!, _questions.values);

  void _take(ArtifactsEvent event) {
    switch (event.kind) {
      case ArtifactsEventKind.snapshot:
        _pages
          ..clear()
          ..addAll({for (final page in event.pages!) page.page.id!: page});
        _questions
          ..clear()
          ..addAll({
            for (final question in event.questions!)
              question.decision.id!: question,
          });
      case ArtifactsEventKind.page:
        final page = event.page!;
        _pages[page.page.id!] = page;
      case ArtifactsEventKind.pageMoved:
        final move = event.pageMove!;
        if (_pages[move.pageId] case final held?) {
          _pages[move.pageId] = pageAfter(held, move);
        }
      case ArtifactsEventKind.question:
        final question = event.question!;
        _questions[question.decision.id!] = question;
      case ArtifactsEventKind.questionMoved:
        final move = event.questionMove!;
        if (_questions[move.decisionId] case final held?) {
          _questions[move.decisionId] = ChatDecision(
            decision: move.decision ?? held.decision,
            version: move.version ?? held.version,
            thread: [...held.thread, ...?move.entries],
          );
        }
      case ArtifactsEventKind.changed || ArtifactsEventKind.unknown:
    }
  }
}

/// [held], a page as an app holds it, once [move] was told of it.
ChatPageState pageAfter(ChatPageState held, ChatPageMove move) => ChatPageState(
  page: move.page ?? held.page,
  version: held.version,
  thread: [...held.thread, ...?move.entries],
  unread: held.unread,
  questions: move.questions ?? held.questions,
  review: move.review ?? held.review,
);

/// What of [held], a page as an app holds it, waits, on you or on its agent,
/// with those of [questions] asked on it that the app holds: as every app
/// since 1.0.0 counts it from the entries it was sent, what you deleted aside.
PageStanding pageCounts(
  ChatPageState held,
  Iterable<ChatDecision> questions,
) {
  final row = held.page;
  bool waits(String? id, {required int sentUpTo, required int watchedUpTo}) =>
      waitsToBeSent(
        entryNumberOf(id),
        together: row.notes == PageNotes.together,
        sentUpTo: sentUpTo,
        watchedUpTo: watchedUpTo,
      );
  final thread = <PageEntry>[];
  for (final entry in held.thread) {
    if (entry.kind != PageEntryKind.delete) {
      thread.add(entry);
      continue;
    }
    thread.removeWhere(
      (each) =>
          each.id == entry.deletes ||
          each.kind == PageEntryKind.write && each.note == entry.deletes,
    );
  }
  final stands = <String, ThreadStanding>{};
  for (final entry in thread) {
    switch (entry.kind) {
      case PageEntryKind.note || PageEntryKind.agentNote:
        stands[entry.id!] ??= ThreadStanding(
          entryNumberOf(entry.id),
          agents: entry.kind == PageEntryKind.agentNote,
        );
      case PageEntryKind.write:
        stands[entry.note]?.wrote(entryNumberOf(entry.id));
      case PageEntryKind.reply:
        stands[entry.note]?.replied();
      case PageEntryKind.resolve:
        stands[entry.note]?.closed(entry.upTo ?? 0);
      case PageEntryKind.reopen:
        stands[entry.note]?.openedAgain();
      case PageEntryKind.version:
        for (final note in entry.answers ?? const <String>[]) {
          stands[note]?.closed(entry.upTo ?? 0);
        }
      default:
    }
  }
  final asked = [
    for (final question in questions)
      if (held.questions.contains(question.decision.id)) question,
  ];
  return PageStanding.of(
    threads: stands.values.map((thread) => thread.standing),
    questions: asked.map((each) => DecisionService.turnOf(each.decision)),
    toSend: [
      for (final entry in thread)
        if ((entry.kind == PageEntryKind.note ||
                entry.kind == PageEntryKind.write) &&
            waits(
              entry.id,
              sentUpTo: row.sentUpTo,
              watchedUpTo: row.watchedUpTo,
            ))
          entry,
      for (final ChatDecision(:decision, :thread) in asked)
        for (final entry in thread)
          if ((entry.kind == DecisionEntryKind.note ||
                  entry.kind == DecisionEntryKind.answer) &&
              waits(
                entry.id,
                sentUpTo: decision.sentUpTo,
                watchedUpTo: decision.watchedUpTo,
              ))
            entry,
    ].length,
  );
}
