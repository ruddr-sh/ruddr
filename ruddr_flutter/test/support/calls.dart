import 'dart:async';

import 'package:clock/clock.dart';
import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/call_toast.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show ChatNames;
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'decision_fixtures.dart';
import 'fixtures.dart';

/// The calls the shell page draws (`design/shell/index.html`, its Decision
/// lands and Calls states) and the kinds its script cycles through, on the
/// decisions page's chats: Larch's made up, titles only, as the pages' are.
abstract final class CallsPage {
  /// When they're made: the chat state's 14:31.
  static final at = ChatState.drawnAt;

  /// Observações's screen, a check for you: the Decision lands state's toast.
  static final screenCheck = Call(
    id: 41,
    item: CallItem(
      CallType.decision,
      ChatState.observacoes.id,
      decision: DecisionsPage.screenCheck.id,
    ),
    at: at,
    showAs: CallShow.toast,
    chatName: ChatState.observacoes.name,
    avatarSeed: ChatState.observacoes.seed!,
    project: ChatState.observacoes.project,
    decisionKind: DecisionKind.check,
    title: 'Observações screen',
  );

  /// Search's empty state, a decision its agent waits for: the Calls
  /// state's Windows notification.
  static final searchDecision = Call(
    id: 42,
    item: CallItem(
      CallType.decision,
      ChatState.search.id,
      decision: DecisionsPage.search.id,
    ),
    at: at,
    showAs: CallShow.notification,
    chatName: ChatState.search.name,
    avatarSeed: ChatState.search.seed!,
    project: ChatState.search.project,
    decisionKind: DecisionKind.one,
    title: 'Search: empty state',
  );

  /// Retry fix's push, an Allow? for you.
  static final retryPush = Call(
    id: 43,
    item: CallItem(
      CallType.approval,
      ChatState.retryFix.id,
      approval: ChatState.retryFix.approvals.single.id,
    ),
    at: at,
    showAs: CallShow.toast,
    chatName: ChatState.retryFix.name,
    avatarSeed: ChatState.retryFix.seed!,
    project: ChatState.retryFix.project,
    title: ChatState.retryFix.approvals.single.summary,
  );

  /// Search's agent's reply to your first note on its empty state.
  static final searchReply = Call(
    id: 46,
    item: CallItem(
      CallType.reply,
      ChatState.search.id,
      decision: DecisionsPage.search.id,
    ),
    at: at,
    showAs: CallShow.notification,
    chatName: ChatState.search.name,
    avatarSeed: ChatState.search.seed!,
    project: ChatState.search.project,
    title: 'Search: empty state',
  );

  /// Its reply to your second note on it.
  static final searchSecondReply = Call(
    id: 47,
    item: searchReply.item,
    at: at.add(const Duration(minutes: 1)),
    showAs: CallShow.notification,
    chatName: ChatState.search.name,
    avatarSeed: ChatState.search.seed!,
    project: ChatState.search.project,
    title: 'Search: empty state',
  );

  /// Cadernos's turn, which ended: an output for you.
  static final cadernosFinished = Call(
    id: 44,
    item: CallItem(CallType.finished, ChatState.cadernos.id),
    at: at,
    showAs: CallShow.notification,
    chatName: ChatState.cadernos.name,
    avatarSeed: ChatState.cadernos.seed!,
    project: ChatState.cadernos.project,
    title: ChatState.cadernos.latest,
  );
}

/// [call] as the server shows it [as], or another of the same item with
/// [id].
Call shownAs(Call call, CallShow as, {int? id}) => Call(
  id: id ?? call.id,
  item: call.item,
  at: call.at,
  showAs: as,
  chatName: call.chatName,
  avatarSeed: call.avatarSeed,
  project: call.project,
  decisionKind: call.decisionKind,
  title: call.title,
);

/// A backend with the decisions page's chats and decisions.
FakeBackend callsBackend({List<Decision>? decisions}) =>
    DecisionsPage.backend(decisions: decisions);

/// Windows' notifications as a test stands them in: each one shown and
/// taken down stays on record, and a test opens one as a click would.
class FakeNotifications implements SystemNotifications {
  /// Each call shown, in order.
  final shown = <Call>[];

  /// Each call shown, as Windows' notification's XML, in order.
  final shownXml = <String>[];

  /// Each call taken down, in order.
  final removed = <Call>[];

  final _active = <int, Call>{};
  final _opened = StreamController<OpenedCall>.broadcast();

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) async {
    shown.add(call);
    shownXml.add(toastXml(call, chats: chats));
    _active[call.id] = call;
  }

  @override
  Future<List<NotifiedCall>> showing() async =>
      _active.values.map(notifiedCallOf).toList();

  @override
  Future<void> remove(int id) async {
    if (_active.remove(id) case final call?) removed.add(call);
  }

  @override
  Stream<OpenedCall> get opened => _opened.stream;

  /// Opens [call]'s notification, by its Open or a click on it.
  void open(Call call) {
    _active.remove(call.id);
    _opened.add((call: call.id, item: call.item));
  }
}

/// The PC's presence as a test sets it: how long since its last input, and
/// whether its screen is locked.
class FakePresence implements PcPresence {
  FakePresence({this.idle = Duration.zero});

  @override
  Duration? idle;

  @override
  bool locked = false;

  @override
  Future<void> refresh() async {}
}

/// A PC whose last key or click ages with the test's own time, from when the
/// test makes it, in its body.
class AgingPresence implements PcPresence {
  DateTime _used = clock.now();

  /// You press a key or click on the PC, in whichever window.
  void use() => _used = clock.now();

  /// What happens as the app next reads it, once.
  void Function()? asItReads;

  @override
  Duration? get idle => clock.now().difference(_used);

  @override
  bool locked = false;

  @override
  Future<void> refresh() async {
    final happens = asItReads;
    asItReads = null;
    happens?.call();
  }
}

/// Starts the app on [backend] in [frame], a desktop's window, with the
/// desktop's [notifications] and [presence] when given, and opens Search's
/// chat.
Future<void> startOnSearch(
  WidgetTester tester,
  FakeBackend backend, {
  required FakeFrame frame,
  SystemNotifications? notifications,
  PcPresence? presence,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      systemNotificationsProvider.overrideWithValue(notifications),
      pcPresenceProvider.overrideWithValue(presence),
    ],
  );
  await readDecisions(tester);
  await showChat(tester, ChatState.search.id);
}

/// Makes [call] to the app, and lets it reach the desktop.
Future<void> deliverCall(
  WidgetTester tester,
  FakeBackend backend,
  Call call,
) async {
  backend.call(call);
  await deliver(tester);
}

/// [item] as its call's push names it, by the call's row on the server too,
/// [call] (S564).
CallItem pushedAs(int call, CallItem item) => CallItem(
  item.type,
  item.chat,
  decision: item.decision,
  approval: item.approval,
  thread: item.thread,
  call: call,
);

/// FCM's message of a push whose data, [fields], the server sealed to the
/// phone's [noteKey], as Anywhere's relay sends it on.
RemoteMessage sealedPush(Map<String, String> fields, NoteKeyPair noteKey) =>
    RemoteMessage(data: {'note': PushNote.seal(fields, noteKey.publicKey)});

/// Shows [call]'s notification through [notifications], [posted] then, as
/// its push does: under its row on the server, in its words (mechanics
/// only).
Future<void> postPushed(
  CallNotifications notifications,
  Call call, {
  required DateTime posted,
}) => notifications.post(pushedAs(call.id, call.item), (
  title: call.heading,
  body: notifiedTitle(call),
), posted: posted);

/// The phone's push as [FirebasePush] is it, its notifications the
/// system's, with no token of FCM's, as Firebase doesn't start in a test.
class InFrontPush implements Push {
  InFrontPush(this._push);

  final FirebasePush _push;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokens => const Stream.empty();

  @override
  Future<void> askPermission() => _push.askPermission();

  @override
  Future<bool?> notifies() => _push.notifies();

  @override
  Future<bool> askAgain() => _push.askAgain();

  @override
  Stream<CallItem> get tapped => _push.tapped;

  @override
  Stream<CallItem> get gone => _push.gone;

  @override
  Stream<CallPushed> get called => _push.called;

  @override
  Future<void> notify(CallPushed call, {bool silent = false}) =>
      _push.notify(call, silent: silent);

  @override
  Stream<String> get codes => _push.codes;

  @override
  Future<List<PushedCall>> showing() => _push.showing();

  @override
  Future<void> remove(PushedCall call) => _push.remove(call);
}

/// The phone's push as a test stands it in: FCM's token, its refreshes,
/// Android's permission, the notifications showing, each tap on one, and
/// each call and each gone FCM tells the app in front.
class FakePush implements Push {
  FakePush({this.first, this.onAsked});

  /// The token FCM has for the phone at its start, or none.
  final String? first;

  /// Told as the app asks the phone for its permission to notify, for a
  /// test to read what shows then.
  final void Function()? onAsked;

  /// How many times the app asked Android for its permission to notify.
  var asked = 0;

  /// Whether the phone shows what calls you, as its settings have it now;
  /// null while it was never asked.
  bool? shows = true;

  /// What you answer as Open Settings has the phone ask you again; null
  /// where the phone asks no more.
  bool? answersAgain;

  @override
  Future<bool?> notifies() async => shows;

  @override
  Future<bool> askAgain() async {
    final answer = answersAgain;
    if (answer == null) return false;
    answersAgain = null;
    shows = answer;
    return true;
  }

  /// The calls' notifications showing now, as Android has them.
  final notifications = <PushedCall>[];

  /// Each notification taken down, by its id, in order.
  final removed = <int>[];

  final _tokens = StreamController<String>.broadcast();
  final _tapped = StreamController<CallItem>.broadcast();

  @override
  Future<String?> token() async => first;

  @override
  Stream<String> get tokens => _tokens.stream;

  /// Gives the phone [token], as FCM does when it changes one.
  void refresh(String token) => _tokens.add(token);

  /// Whether anything listens for the tokens FCM gives after the first.
  bool get tokensHeard => _tokens.hasListener;

  @override
  Future<void> askPermission() async {
    asked++;
    onAsked?.call();
  }

  @override
  Stream<CallItem> get tapped => _tapped.stream;

  /// Taps the notification of [item].
  void tap(CallItem item) => _tapped.add(item);

  final _gone = StreamController<CallItem>.broadcast();

  @override
  Stream<CallItem> get gone => _gone.stream;

  final _called = StreamController<CallPushed>.broadcast();

  @override
  Stream<CallPushed> get called => _called.stream;

  /// Brings the app in front [call]'s push, as FCM does, under its row on
  /// the server, in its words.
  void bring(Call call) => _called.add((
    item: pushedAs(call.id, call.item),
    words: (title: call.heading, body: notifiedTitle(call)),
  ));

  /// Each call whose notification the app posted itself, in order, as its
  /// push does; and each it posted silent, as it left the screen (S838).
  final posted = <CallPushed>[];
  final postedSilent = <CallPushed>[];

  @override
  Future<void> notify(CallPushed call, {bool silent = false}) async =>
      (silent ? postedSilent : posted).add(call);

  final _codes = StreamController<String>.broadcast();

  @override
  Stream<String> get codes => _codes.stream;

  /// Gives the app in front [code], a pairing code its server pushed
  /// (S269).
  void pushCode(String code) => _codes.add(code);

  /// Tells the app in front that [item]'s call stopped waiting on you, as
  /// FCM does with its gone.
  void tellGone(CallItem item) => _gone.add(item);

  @override
  Future<List<PushedCall>> showing() async => [...notifications];

  @override
  Future<void> remove(PushedCall call) async {
    removed.add(call.id);
    notifications.remove(call);
  }
}

/// The toast's text, its words as the window draws them.
Finder onToast(Finder finder) =>
    find.descendant(of: find.byType(CallToastLayer), matching: finder);

/// The container the app was started in, for a test that reads a provider.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));
