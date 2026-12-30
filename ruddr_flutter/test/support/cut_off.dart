import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart' show ChatModelsDropped;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPage;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart'
    show installedBuildNumberProvider;
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/send_to.dart' show KeptSend;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/write_count.dart';

import 'app.dart';
import 'motion.dart';

/// A server the connection to can go ([goAway]) and come back
/// ([comeBack]): while it's gone, no message, reply or draft reaches it.
/// Each that does goes as [FakeBackend] takes it, one of an id it took before
/// typing nothing.
class CutOff extends FakeBackend {
  CutOff({
    super.chats = const [],
    super.threads,
    super.projects,
    super.notes,
    super.chatThreads,
    super.threadItems,
    super.images,
    super.projectIssues,
    super.issueLooks,
    super.issues,
    super.clock,
  }) : super(
         // As the server tells each chat's, one with nothing written too.
         drafts: {
           for (final chat in chats)
             chat.id: const ChatDraft(text: '', version: 0),
         },
       );

  var _gone = false;

  /// Each message or reply that reached it, its words, in order, one sent
  /// again too.
  final reached = <String>[];

  /// The id each send carried, one that didn't reach it too, in order.
  final ids = <String?>[];

  /// How many of the next to go are lost on their way, the app hearing the
  /// server all along.
  var losesNext = 0;

  /// What the next that reaches it waits on before it's answered.
  Completer<void>? holdsNext;

  /// What its answer to the next that reaches it waits on, once it took it
  /// and told its line.
  Completer<void>? answersNextAfter;

  /// Whether the answer to the next that reaches it is lost, once it took
  /// it.
  var losesNextAnswer = false;

  /// What it refuses each with, or says of hc out of reach
  /// ([Unconfirmed]).
  Exception? answers;

  /// What each draft and stage waits on before the server takes it, as over
  /// a connection that hangs.
  Completer<void>? holdsBoxes;

  ({Completer<void> reached, Completer<void> release, bool loseAnswer})?
  _nextDraft;

  /// Holds the next draft request at the server, after it was sent and
  /// before it can write the box. Other devices can still write there. With
  /// [loseAnswer], the request stores the draft but its answer is lost.
  ({Completer<void> reached, Completer<void> release}) holdNextDraft({
    bool loseAnswer = false,
  }) {
    final reached = Completer<void>();
    final release = Completer<void>();
    _nextDraft = (reached: reached, release: release, loseAnswer: loseAnswer);
    return (reached: reached, release: release);
  }

  /// The connection goes: the app hears nothing of the server, its chats'
  /// stream dropped.
  void goAway() {
    _gone = true;
    tellModels(const ChatModelsDropped());
    loseServer(after: const Duration(seconds: 4));
  }

  /// The connection is back: the app hears the server, then its chats as
  /// they stand by then.
  void comeBack() {
    _gone = false;
    reachServer();
    unawaited(dropModels());
    boxDrafts.tellAgain();
  }

  Future<T> _reach<T>(Future<T> Function() write) async {
    if (_gone) throw StateError('The connection is gone.');
    return connections.apart(() async {
      if (holdsBoxes case final held?) await held.future;
      return write();
    });
  }

  Future<ChatDraft> _writeDraft(Future<ChatDraft> Function() write) => _reach(
    () async {
      if (_nextDraft case (:final reached, :final release, :final loseAnswer)) {
        _nextDraft = null;
        reached.complete();
        await release.future;
        final stored = await write();
        if (loseAnswer) throw StateError('The connection closed.');
        return stored;
      }
      return write();
    },
  );

  /// Once a call gets there; it throws while the connection is gone.
  Future<void> reaches() => _reach(() async {});

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) => _writeDraft(
    () => super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    ),
  );

  @override
  Future<ChatDraft> setBoxDraft(
    DraftPlace place,
    BoxDraft draft, {
    DraftTyped? typed,
  }) => _writeDraft(() => super.setBoxDraft(place, draft, typed: typed));

  @override
  Future<ChatDraft> setIssueDraft(
    ProjectId project,
    int number,
    String text, {
    bool note = false,
    String? repository,
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) => _writeDraft(
    () => super.setIssueDraft(
      project,
      number,
      text,
      note: note,
      repository: repository,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    ),
  );

  /// As the app's own calls say it while the server can't be reached, for the
  /// app to ask again once it is.
  @override
  Future<AgentPage> openIssue(ProjectId project, int number) => _gone
      ? Future.error(const OutOfReach())
      : _reach(() => super.openIssue(project, number));

  @override
  Future<String?> putUpImage(YourImage image) =>
      _reach(() => super.putUpImage(image));

  Future<T> _take<T>(
    String words,
    String? sendId,
    Future<T> Function() take,
  ) async {
    ids.add(sendId);
    if (_gone) throw StateError('The connection is gone.');
    if (losesNext > 0) {
      losesNext--;
      throw StateError('The connection closed.');
    }
    reached.add(words);
    if (answers case final answer?) throw answer;
    return connections.apart(() => _taken(take));
  }

  Future<T> _taken<T>(Future<T> Function() take) async {
    final hold = holdsNext;
    holdsNext = null;
    if (hold != null) await hold.future;
    final taken = await take();
    final after = answersNextAfter;
    answersNextAfter = null;
    if (after != null) await after.future;
    if (losesNextAnswer) {
      losesNextAnswer = false;
      throw StateError('The connection closed.');
    }
    return taken;
  }

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) => _take(
    text,
    sendId,
    () => super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    ),
  );

  @override
  Future<void> sendAgain(ChatId chat, String message) =>
      _take(message, null, () => super.sendAgain(chat, message));

  @override
  Future<void> cancel(ChatId chat, String message) =>
      _reach(() => super.cancel(chat, message));

  @override
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _take(
    text,
    sendId,
    () => super.writeInThread(
      thread,
      text,
      images: images,
      chips: chips,
      sendId: sendId,
      box: box,
    ),
  );
}

/// [CutOff], whose connection takes the chats' boxes with it: while it's
/// gone, no draft, stage, bring back or discard reaches it either.
class CutOffBoxes extends CutOff {
  CutOffBoxes({super.chats, super.threads, super.clock});

  /// How many of the next stages the app's wait ends on, none of which
  /// reaches it, as over a connection too slow to drop.
  var stagesTooSlow = 0;

  @override
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  }) => _reach(() async {
    if (stagesTooSlow > 0) {
      stagesTooSlow--;
      throw TimeoutException("the app's wait ended");
    }
    return super.stage(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      sendId: sendId,
    );
  });

  @override
  Future<ChatDraft> bringBack(ChatId chat, int staged) =>
      _reach(() => super.bringBack(chat, staged));

  @override
  Future<ChatDraft> discardStaged(ChatId chat, int staged) =>
      _reach(() => super.discardStaged(chat, staged));
}

/// The device's file of what waits for the server, in memory, as it reads
/// on the disk.
class SendsOnDevice extends KeptSendsFile {
  SendsOnDevice() : super(File('sends.json'));

  /// What it holds; null while there's none.
  String? holds;

  /// What its count of its writes keeps beside it; null while there's none, as
  /// before a build that counts them ran on it.
  String? counts;

  /// Its count as Ruddr starts on it, which its next start goes on from.
  WriteCount startsCounting() => WriteCount.after(
    counts == null ? null : WriteCountFile.decode(counts!),
    (now) async => counts = WriteCountFile.encode(now),
  );

  @override
  Future<KeptSends> read() async =>
      holds == null ? KeptSends.none : KeptSendsFile.decode(holds!);

  @override
  Future<void> write(KeptSends kept) async =>
      holds = kept.isEmpty ? null : KeptSendsFile.encode(kept);

  /// Twenty-five hours go by with the app closed: each it holds was sent
  /// that much earlier.
  void waitADay() => _keeps(
    (send) => (at: send.at.subtract(const Duration(hours: 25)), box: send.box),
  );

  /// Each send it holds was written in the box at [place], as a version before
  /// this one named it.
  void namesBox(DraftPlace place) =>
      _keeps((send) => (at: send.at, box: place));

  /// Each send it holds is as [now] says, the rest of it as it was.
  void _keeps(({DateTime at, DraftPlace? box}) Function(KeptSend send) now) {
    final kept = KeptSendsFile.decode(holds!);
    holds = KeptSendsFile.encode(
      KeptSends(kept.pairing, [
        for (final send in kept.sends)
          KeptSend(
            sendId: send.sendId,
            at: now(send).at,
            to: send.to,
            words: send.words,
            images: send.images,
            chips: send.chips,
            box: now(send).box,
            draft: send.draft,
            beside: send.beside,
            notSent: send.notSent,
          ),
      ], boxes: kept.boxes),
    );
  }
}

/// The app's build numbered [app] and [backend]'s server's numbered
/// [server], with [sends] the device's file and what it holds now, or, started
/// in the place of a Ruddr that's there still, once that one has [gone]: a
/// server at the app's build or later takes each send's id once.
List<Override> cutOffStart(
  FakeBackend backend, {
  required SendsOnDevice sends,
  int app = 7,
  int server = 7,
  Future<void>? gone,
}) {
  backend.serverRuns = ServerChanges(
    build: 'build-$server',
    buildNumber: server,
    changes: const [],
  );
  return [
    installedBuildNumberProvider.overrideWithValue(app),
    keptSendsFileProvider.overrideWithValue(sends),
    gone == null
        ? keptSendsAtStartProvider.overrideWithValue(
            sends.holds == null
                ? KeptSends.none
                : KeptSendsFile.decode(sends.holds!),
          )
        : keptSendsOnce(gone, sends.read),
    writeCountProvider.overrideWithValue(sends.startsCounting()),
  ];
}

/// Closes the window, what it kept on the device staying there.
Future<void> closeWindow(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

/// [backend]'s connection back, what waited for it gone out, and what that
/// moves settled.
Future<void> comeBack(WidgetTester tester, CutOff backend) async {
  backend.comeBack();
  await deliver(tester);
  await settle(tester);
}

/// What the lines under your messages in the thread say: how many say
/// [words] there.
int linesSaying(String words) => find
    .descendant(
      of: find.byType(ThreadView),
      matching: find.textContaining(words),
    )
    .evaluate()
    .length;

/// The connection to [backend] goes for everything that carries a send's
/// id: nothing of it reaches the server, and the app hears that it's gone.
void cutOff(FakeBackend backend) => backend
  ..sendsUnreached = true
  ..loseServer(after: const Duration(seconds: 4));

/// The stream of the app's that [dropsBriefly] drops.
final _brief = Object();

/// [backend]'s connection goes, a stream of the app's yet to try again: no
/// loss, until that first try fails too.
void dropsBriefly(FakeBackend backend) => backend.reach.waits(
  _brief,
  after: const Duration(milliseconds: 500),
  gone: false,
  now: () {},
);

/// That first try hears [backend] again, then what each of your boxes holds,
/// as their stream starts anew.
void hearsAtItsFirstTry(FakeBackend backend) => backend
  ..reach.answered(_brief)
  ..boxDrafts.tellAgain();

/// [backend]'s connection is back, and the app hears it, then what each of
/// your boxes holds, as their stream starts anew.
void reachAgain(FakeBackend backend) => backend
  ..sendsUnreached = false
  ..reachServer()
  ..boxDrafts.tellAgain();
