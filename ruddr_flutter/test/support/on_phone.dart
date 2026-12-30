import 'dart:async';
import 'dart:io' show IOOverrides;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_client/local_server.dart' show findWithin;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/socket_pass.dart' show PassSide;
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/picture_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;

import 'pc_tls.dart' show testPcKey;
import 'phone_network.dart' show PhoneSockets;
import 'send_under_id.dart';

// The phone's side of a test of its ways in, mechanics only: in an isolate
// of its own, as the phone's main isolate and its push handler's are.
// There the phone's https stands before the isolate's first WebSocket,
// which keeps the https that stood then ([PinnedHttps]), where a test's
// isolate opened one first, the test runner's own. What runs there is
// sent there: a test gives it what an isolate can take, as a function of
// its file's top level, and nothing that holds a socket or iroh's endpoint.

/// The phone's pairing with Studio-PC, on its Wi-Fi at [port] here, or at each
/// of [addresses], the nearest first.
MemoryTokens pairedOnWiFi(
  int port, {
  List<String> addresses = const ['127.0.0.1'],
}) => MemoryTokens(
  'phone-token',
  PairedPc(addresses: addresses, port: port, key: testPcKey, name: 'Studio-PC'),
);

/// What [act] does with the ways in of a phone that keeps [keep], started
/// as the app starts them ([PhoneWays.start]), with [built] its address
/// built in, and through its API ([ClientApi.local]), each call carrying
/// the token [keep] holds, as the app's do ([ServerApi.pairedTokenLoading]).
/// With [anywhere], the phone dials the way it makes there with [keep]
/// third (A332), each try through it taking [anywhereWithin] at most.
Future<T> withPhoneWays<T>(
  MemoryTokens keep,
  Future<T> Function(PhoneWays ways, ClientApi api) act, {
  Uri? built,
  AnywhereWay Function(TokenKeep keep)? anywhere,
  Duration anywhereWithin = IrohAnywhere.dialsWithin,
}) => Isolate.run(() async {
  final ways = await PhoneWays.start(
    keep: keep,
    built: built ?? Uri.parse('http://127.0.0.1:1/'),
    anywhere: anywhere?.call(keep),
    anywhereWithin: anywhereWithin,
  );
  final api = ClientApi.local(ways.server)..pairedTokenLoading = keep.read();
  try {
    return await act(ways, api);
  } finally {
    api.client.close();
  }
});

/// What [read] reads through the API of a phone that keeps the PC [kept]
/// and [token] ([withPhoneWays]).
Future<T> onPhone<T>(
  PairedPc kept,
  Future<T> Function(ClientApi api) read, {
  required String token,
  AnywhereWay Function(TokenKeep keep)? anywhere,
}) => withPhoneWays(
  MemoryTokens(token, kept),
  (_, api) => read(api),
  anywhere: anywhere,
);

/// A phone that stands in an isolate of its own while a test goes on around
/// it, as its PC comes nearer or goes: its ways in started as the app's
/// ([withPhoneWays]), its machine watched as the backend watches it
/// ([reconnecting]), and its network changing when the test says
/// ([networkChanges]; [PhoneWays.hear]).
final class StandingPhone {
  StandingPhone._(this._asks, this._broke);

  final SendPort _asks;

  /// The error nobody caught there, which ended its isolate.
  final Future<Object?> _broke;

  /// One that keeps [keep], waits [within] for each way in it asks, and
  /// dials the way through Anywhere [anywhere] makes there, once its watch
  /// heard the machine. It ends as the test ends.
  static Future<StandingPhone> start(
    MemoryTokens keep, {
    AnywhereWay Function(TokenKeep keep)? anywhere,
    Duration within = findWithin,
  }) async {
    final stands = ReceivePort();
    final gone = ReceivePort();
    await Isolate.spawn(
      _standing,
      (keep: keep, anywhere: anywhere, within: within, stands: stands.sendPort),
      onExit: gone.sendPort,
      onError: stands.sendPort,
    );
    final (first, broke) = (Completer<Object?>(), Completer<Object?>());
    stands.listen(
      (said) => first.isCompleted ? broke.complete(said) : first.complete(said),
    );
    final said = await first.future;
    if (said is! SendPort) throw StateError('The phone never stood: $said');
    final phone = StandingPhone._(said, broke.future);
    addTearDown(() async {
      said.send(null);
      await gone.first;
      stands.close();
    });
    return phone;
  }

  Future<T> _ask<T>(Future<T> Function(_Standing phone) what) async {
    final answers = ReceivePort();
    _asks.send((what: what, answers: answers.sendPort));
    switch (await Future.any([answers.first, _broke])) {
      case (answer: final T answer):
        return answer;
      case final failed:
        throw StateError('The phone failed: $failed');
    }
  }

  /// Its network changes, [times] at once, as its runner tells it: done as
  /// it heard, with what it does of it still to come.
  Future<void> networkChanges({int times = 1}) => _ask(_changesNetwork(times));

  /// Where its calls and streams go now, by the host they go to; how many
  /// times its watch was opened, what each opening heard first once it did;
  /// whether it ever read its PC as out of reach, or a look as finding
  /// none; and how many times it left Anywhere.
  Future<PhoneStands> stands() => _ask(_stands);

  /// How many times it dialled Anywhere.
  Future<int> dialsOfAnywhere() => _ask(_dialsOfAnywhere);

  /// The build of the server that answers its next call.
  Future<String> answeredBy() => _ask(_answeredBy);

  /// Whether the server posted a reply on issue 7 that it sends now.
  Future<bool> posts() => _ask(_posts);

  /// Whether the server took a message it sends chat 1 now.
  Future<bool> sends() => _ask(_sends);

  /// Whether the server took a message with a picture of [bytes] it sends
  /// chat 1 now, and how long that took.
  Future<({bool taken, Duration took})> sendsPicture({required int bytes}) =>
      _ask(_sendsPicture(bytes));

  /// Puts a picture of [bytes] up, as a box's goes ahead of its message: how
  /// long that took.
  Future<Duration> putsUp({required int bytes}) => _ask(_putsUp(bytes));

  /// Makes a call of each kind at once (A638), its picture of [bytes]: how each
  /// ended, once they all did.
  Future<CallsEnded> makesOfEachKind({required int bytes}) =>
      _ask(_makesOfEachKind(bytes));

  /// Until its watch heard its [count]th opening.
  Future<void> untilHeard(int count) => _ask(_untilHeard(count));

  /// Until its watch hears its PC once more.
  Future<void> hearsAgain() => _ask(_hearsAgain);

  /// Watches its chats too, as the backend does: once it heard them.
  Future<void> watchesChats() => _ask(_watchesChats);

  /// Watches its chats' models, as the backend does: once it heard its first
  /// event.
  Future<void> hearsModel() => _ask(_hearsModel);

  /// Signs in to Claude's subscription in its Providers panel, as the
  /// backend opens the sign-in: once it told its first.
  Future<void> signsIn() => _ask(_signsIn);

  /// Whether the sign-in it opened ([signsIn]) goes on.
  Future<bool> signInGoesOn() => _ask(_signInGoesOn);
}

/// How a [StandingPhone] stands ([StandingPhone.stands]).
typedef PhoneStands = ({
  String host,
  int openings,
  bool everLost,
  int leftAnywhere,
});

/// How a call of a [StandingPhone]'s ended: whether it was answered, or left
/// with no answer, and how long it took.
typedef CallEnded = ({bool answered, bool noAnswer, Duration took});

/// How each of a [StandingPhone]'s calls ended ([StandingPhone.makesOfEachKind]):
/// the [send] of a message and the [picture] a box puts up go as the app has them
/// go, until they're there; the [draft]'s write, the [read] and the [post] to GitHub are
/// one call each.
typedef CallsEnded = ({
  CallEnded send,
  CallEnded draft,
  CallEnded picture,
  CallEnded read,
  CallEnded post,
});

/// The phone in its isolate.
final class _Standing {
  _Standing(this.ways, this.api, this.reach, this.moves);

  final PhoneWays ways;
  final ClientApi api;
  final Reach reach;
  late final pictures = PictureWays(api, reach, DevicePictures());
  final StreamController<PhoneMove> moves;
  final heard = StreamController<int>.broadcast();
  final view = StreamController<wire.TerminalView>();
  final others = <StreamSubscription<void>>[];
  var openings = 0;
  var hears = 0;
  var everLost = false;
  var signInEnded = false;
}

Future<void> Function(_Standing phone) _changesNetwork(int times) =>
    (phone) async {
      for (var time = 0; time < times; time++) {
        phone.moves.add(PhoneMove.network);
      }
    };

Future<PhoneStands> _stands(_Standing phone) async => (
  host: phone.ways.server.address.host,
  openings: phone.openings,
  everLost: phone.everLost,
  leftAnywhere: _Left.times,
);

Future<int> _dialsOfAnywhere(_Standing phone) async => _Left.dials;

Future<String> _answeredBy(_Standing phone) async =>
    (await phone.api.changes()).build;

Future<bool> _posts(_Standing phone) =>
    phone.api.postIssueReply(1, 7, 'Mended.').then((_) => true);

Future<bool> _sends(_Standing phone) => phone.api.sendToChat(1, 'On my way.');

Future<({bool taken, Duration took})> Function(_Standing phone) _sendsPicture(
  int bytes,
) => (phone) async {
  final sending = Stopwatch()..start();
  final taken = await phone.api.sendToChat(
    1,
    'The quay this morning.',
    images: [wire.ChatImage(name: 'quay.jpg', bytes: ByteData(bytes))],
  );
  return (taken: taken, took: sending.elapsed);
};

/// A picture of [bytes], as a box holds it.
YourImage _quay(int bytes) =>
    YourImage(name: 'quay.jpg', bytes: Uint8List(bytes));

Future<Duration> Function(_Standing phone) _putsUp(int bytes) => (phone) async {
  final going = Stopwatch()..start();
  await phone.pictures.putUp(_quay(bytes));
  return going.elapsed;
};

Future<CallsEnded> Function(_Standing phone) _makesOfEachKind(int bytes) =>
    (phone) async {
      final _Standing(:api, :reach, :pictures) = phone;
      final quay = _quay(bytes);
      final (send, draft, picture, read, post) = await (
        _ends(
          () => sendUnderId(
            reach,
            (id) => api.sendToChat(1, 'On my way.', sendId: id),
            again: () => true,
          ),
        ),
        _ends(() => CallConnections.goesAgain(() => api.setDraft(1, 'On my'))),
        _ends(() => pictures.putUp(quay)),
        _ends(api.changes),
        _ends(() => api.postIssueReply(1, 7, 'Mended.')),
      ).wait;
      return (
        send: send,
        draft: draft,
        picture: picture,
        read: read,
        post: post,
      );
    };

Future<CallEnded> _ends(Future<Object?> Function() call) async {
  final going = Stopwatch()..start();
  var answered = false;
  var noAnswer = false;
  try {
    await call();
    answered = true;
  } on Object catch (error) {
    noAnswer = isUnreached(error);
  }
  return (answered: answered, noAnswer: noAnswer, took: going.elapsed);
}

Future<void> Function(_Standing phone) _untilHeard(int count) => (phone) async {
  if (phone.hears >= count) return;
  await phone.heard.stream.firstWhere((hears) => hears >= count);
};

Future<void> _hearsAgain(_Standing phone) => phone.heard.stream.first;

Future<void> _watchesChats(_Standing phone) =>
    _watches(phone, phone.api.watchList);

Future<void> _hearsModel(_Standing phone) =>
    _watches(phone, () => phone.api.watchModels(null));

/// Watches what [open] opens until the phone ends: once it heard its first.
Future<void> _watches<T>(_Standing phone, Stream<T> Function() open) {
  final heard = Completer<void>();
  final watch = reconnecting(open).listen((_) {
    if (!heard.isCompleted) heard.complete();
  });
  phone.others.add(watch);
  return heard.future;
}

Future<void> _signsIn(_Standing phone) {
  final told = Completer<void>();
  final signIn = phone.api
      .signInSubscription(wire.AgentKind.claude, phone.view.stream)
      .listen(
        (_) => told.complete(),
        onError: (Object _) {},
        onDone: () => phone.signInEnded = true,
      );
  phone.others.add(signIn);
  return told.future;
}

Future<bool> _signInGoesOn(_Standing phone) async => !phone.signInEnded;

typedef _Stand = ({
  MemoryTokens keep,
  AnywhereWay Function(TokenKeep keep)? anywhere,
  Duration within,
  SendPort stands,
});

Future<void> _standing(_Stand stand) async {
  IOOverrides.global = PhoneSockets();
  final asks = ReceivePort();
  final way = stand.anywhere?.call(stand.keep);
  final ways = await PhoneWays.start(
    keep: stand.keep,
    built: null,
    within: stand.within,
    anywhere: way == null ? null : _Left(way),
  );
  final moves = StreamController<PhoneMove>.broadcast(sync: true);
  final api = ClientApi.local(ways.server)
    ..pairedTokenLoading = stand.keep.read();
  // As the backend's, with Ruddr in front.
  final reach = ServerBackend.reachOf(api)..inFront = true;
  ways.hear(moves.stream, reach);
  final phone = _Standing(ways, api, reach, moves);
  reach.addListener(() => phone.everLost |= reach.value.lost);
  ways.server.finds.addListener(
    () => phone.everLost |= !ways.server.finds.value,
  );
  final watch = reconnecting(() {
    phone.openings++;
    return phone.api.watchMachine();
  }, reach: reach).listen((_) => phone.heard.add(++phone.hears));
  await _untilHeard(1)(phone);
  stand.stands.send(asks.sendPort);
  await for (final ask in asks) {
    if (ask case (
      what: final Future<Object?> Function(_Standing) what,
      answers: final SendPort answers,
    )) {
      // Asked beside what it does already, as a call under way.
      unawaited(
        what(phone).then<void>(
          (answer) => answers.send((answer: answer)),
          onError: (Object error) => answers.send('$error'),
        ),
      );
    } else {
      asks.close();
    }
  }
  await watch.cancel();
  for (final other in phone.others) {
    await other.cancel();
  }
  await ways.end();
  phone.api.close();
  // iroh keeps ports of its own open here, which would hold the isolate.
  Isolate.exit();
}

/// A way through Anywhere that counts how many times the phone dialled it
/// and left it, in its isolate.
final class _Left implements AnywhereWay {
  _Left(this._way);

  final AnywhereWay _way;

  static var dials = 0;
  static var times = 0;

  @override
  void leave() {
    times++;
    _way.leave();
  }

  @override
  void tryNow() => _way.tryNow();

  @override
  void networkChanged() => _way.networkChanged();

  @override
  Future<bool> reach(PairedPc pc) {
    dials++;
    return _way.reach(pc);
  }

  @override
  Future<PassSide> open(PairedPc pc) => _way.open(pc);

  @override
  Future<bool> admit(PairedPc pc, String ticket) => _way.admit(pc, ticket);

  @override
  Stream<String> get notAdmitted => _way.notAdmitted;

  @override
  Future<void> close() => _way.close();
}
