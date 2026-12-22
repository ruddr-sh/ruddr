import 'dart:async';
import 'dart:convert';
import 'dart:isolate' show ReceivePort;
import 'dart:ui' show IsolateNameServer;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/local_server.dart' show findWithin;
import 'package:ruddr_client/push_note.dart';

import '../backend/anywhere_way.dart';
import '../backend/backend.dart';
import '../backend/phone_ways.dart';
import '../backend/server_address.dart';
import '../backend/server_api.dart';
import '../backend/server_backend.dart';
import '../backend/token_keep.dart';
import '../backend/wire.dart' show devicePlatformOf;
import '../model/call.dart';
import '../model/phone_platform.dart';
import '../shell/mentions.dart' show ChatNames;
import '../shell/system_notifications.dart' show notifiedTitle;

/// The phone's push (calls.md, *A42's answers*), behind one interface so
/// that a test stands in: FCM's token, the phone's permission to notify, and
/// the calls' notifications the app posted while it was behind.
abstract interface class Push {
  /// The phone's FCM token, or null while FCM has none.
  Future<String?> token();

  /// Each token FCM gives the phone after the first.
  Stream<String> get tokens;

  /// Asks the phone for its permission to notify, while it isn't given.
  Future<void> askPermission();

  /// The item of each notification you tap, the one that started the app
  /// first.
  Stream<CallItem> get tapped;

  /// The item of each call FCM says stopped waiting on you while the app
  /// is in front (S112), whose notification goes, the first as one it
  /// brought before anything listened.
  Stream<CallItem> get gone;

  /// Each pairing code the server pushes the phone while the app is in
  /// front (S269), which pairs it.
  Stream<String> get codes;

  /// The calls' notifications showing now.
  Future<List<PushedCall>> showing();

  /// Takes [call]'s notification down.
  Future<void> remove(PushedCall call);
}

/// The phone's push, which `main` sets on the phone, Android or an iPhone,
/// once Firebase starts from the build's settings; without them, there's
/// none.
final pushProvider = Provider<Push?>((ref) => null);

/// A call's notification on the phone: its [id] and its [tag], which
/// Android knows it by together, its [item], and when it was [posted].
typedef PushedCall = ({int id, String? tag, CallItem item, DateTime posted});

/// How long the phone waits for a call's words before it posts the kind
/// alone (calls.md, *A42's answers*).
const readWithin = Duration(seconds: 4);

/// [item]'s call, as [backend] reads it within [readWithin]; null when the
/// server can't be reached in time, or has none.
Future<Call?> readCallWithin(Backend backend, CallItem item) async {
  try {
    return await backend.readCall(item).timeout(readWithin);
  } catch (_) {
    return null;
  }
}

/// What the phone's notification of [item] says: with its [call] read, its
/// chat and kind over its title, as Windows' does, each chat its title
/// numbers by the name the call gives it (S376); without, its kind alone.
({String title, String? body}) pushedWords(CallItem item, Call? call) =>
    switch (call) {
      final call? => (
        title: call.heading,
        body: notifiedTitle(call, chats: ChatNames.byNumber(call.titleChats)),
      ),
      null => (title: item.kind, body: null),
    };

/// What a notification keeps of its call: its item and when it was posted.
String payloadOf(CallItem item, DateTime posted) =>
    jsonEncode({...item.data, 'posted': '${posted.millisecondsSinceEpoch}'});

/// The call a notification's [payload] keeps, or null for one that isn't a
/// call's.
({CallItem item, DateTime posted})? pushedOf(String? payload) {
  if (payload == null) return null;
  try {
    if (jsonDecode(payload) case final Map<String, Object?> data) {
      final item = CallItem.fromData(data);
      final posted = int.tryParse('${data['posted']}');
      if (item == null || posted == null) return null;
      return (item: item, posted: DateTime.fromMillisecondsSinceEpoch(posted));
    }
  } on FormatException {
    // Not a call's.
  }
  return null;
}

/// The code a pairing push carries (S269): the data of type `pairing`,
/// which the server pushes the phone alone. Null for any other message.
String? pairingCodeOf(Map<String, Object?> data) => switch (data) {
  {'type': 'pairing', 'code': final String code} when code.isNotEmpty => code,
  _ => null,
};

/// The item a call's gone names (S112): the data of its push, with
/// `gone: "1"`, once the call stopped waiting on you. Null for a call's
/// own push, or a message that isn't a call's.
CallItem? goneOf(Map<String, Object?> data) =>
    data['gone'] == '1' ? CallItem.fromData(data) : null;

/// What a push's [data] carries (SPEC §24): through Anywhere's relay, its
/// `note`, the push's fields sealed to this phone's note key, opened with
/// the pair [keep] holds; through your own Firebase, the fields themselves,
/// in the clear. Null for a note that doesn't open, as one sealed to
/// another key, which says nothing.
Future<Map<String, Object?>?> pushedFieldsOf(
  Map<String, Object?> data, {
  required TokenKeep keep,
}) async {
  if (data['note'] case final String note) {
    try {
      final pair = await keep.keptNoteKey();
      return pair == null ? null : PushNote.open(note, pair);
    } catch (_) {
      // A keychain that can't be read opens nothing.
      return null;
    }
  }
  return data;
}

/// The one channel the calls' notifications go to, at high importance, so
/// that each comes as a heads-up.
const _channel = AndroidNotificationChannel(
  'calls',
  'Calls',
  description:
      'A decision, a check, an Allow?, a stop, a reply or an output '
      'that waits for you',
  importance: Importance.high,
);

/// The notifications' small icon: the app's mark, in one colour.
const _icon = 'ic_call';

/// The calls' notifications on the phone, through
/// flutter_local_notifications, on Android's one Calls channel: each posted
/// by FCM's handler behind the app, read and taken down by the app in
/// front. Each keeps its item and when it was posted in its tag, as in its
/// payload: Android lists the notifications showing with their tags, but
/// with no payload (calls.md, A42's correction 1), and iOS with their
/// payloads, with no tag (S548).
final class CallNotifications {
  CallNotifications(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// Starts the plugin and its channel, giving each tap on a notification
  /// to [onTap].
  Future<void> start({
    void Function(NotificationResponse response)? onTap,
  }) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // Its permission is asked as Android's is ([askPermission]), never
        // as the plugin starts.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: onTap,
    );
    await _android?.createNotificationChannel(_channel);
  }

  /// The tap on a notification that started the app, if one did.
  Future<NotificationResponse?> launchTap() async {
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp ?? false
        ? launch?.notificationResponse
        : null;
  }

  /// Posts [item]'s notification, [posted] now: its [call]'s words when
  /// they were read, else its kind alone. It goes under its call's id, its
  /// own row's on the server; or, when its call wasn't read, under one no
  /// notification showing has ([_freeIdFrom]). iOS shows one notification
  /// per id, and replaces the one showing under an id posted again, so
  /// that two calls their pushes name alike, as two replies to your notes
  /// on one decision, show both (S548).
  Future<void> post(
    CallItem item,
    Call? call, {
    required DateTime posted,
  }) async {
    final words = pushedWords(item, call);
    final kept = payloadOf(item, posted);
    final id = call?.id ?? await _freeIdFrom(posted);
    await _plugin.show(
      id: id,
      title: words.title,
      body: words.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          tag: kept,
        ),
      ),
      payload: kept,
    );
  }

  /// The first id from the second [posted] falls in that no notification
  /// showing goes under, each one after a taken one tried in turn.
  Future<int> _freeIdFrom(DateTime posted) async {
    final taken = {
      for (final shown in await _plugin.getActiveNotifications()) shown.id,
    };
    var id = posted.millisecondsSinceEpoch ~/ 1000 % 0x7fffffff;
    while (taken.contains(id)) {
      id = (id + 1) % 0x7fffffff;
    }
    return id;
  }

  /// The calls' notifications showing now, by what their tags keep, or
  /// their payloads on iOS, which lists no tags.
  Future<List<PushedCall>> showing() async => [
    for (final shown in await _plugin.getActiveNotifications())
      if ((shown.id, pushedOf(shown.tag ?? shown.payload)) case (
        final id?,
        (:final item, :final posted),
      ))
        (id: id, tag: shown.tag, item: item, posted: posted),
  ];

  /// Takes [call]'s notification down: on an iPhone through the runner,
  /// which takes down one its Notification Service Extension showed from a
  /// push as well as one the app posted (S551), as the plugin cancels only
  /// those it posted.
  Future<void> remove(PushedCall call) => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => _shownOnIPhone.invokeMethod<void>('remove', call.id),
    _ => _plugin.cancel(id: call.id, tag: call.tag),
  };

  /// The runner's take-down of a call's notification on an iPhone
  /// (ios/Runner/ShownNotifications.swift).
  static const _shownOnIPhone = MethodChannel('ruddr/notifications');

  /// Takes down each notification of [item] showing, by the id and the
  /// tag it was posted with; with none, does nothing.
  Future<void> takeDown(CallItem item) async {
    for (final shown in await showing()) {
      if (shown.item == item) await remove(shown);
    }
  }

  /// Asks the phone for its permission to notify, while it isn't given:
  /// Android's, or an iPhone's to show and sound its notifications.
  Future<void> askPermission() async {
    await _android?.requestNotificationsPermission();
    await _iOS?.requestPermissions(alert: true, sound: true);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _iOS => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
}

/// FCM's handler of a data message while the app is behind or gone (SPEC
/// §24; calls.md, *A42's answers*): its fields, opened from their note when
/// they come sealed ([pushedFieldsOf]), name a call, whose words it reads
/// from the server within [readWithin] and posts its notification, or the
/// kind alone, as on a phone that holds no token, which reads none and
/// looks for no PC (A387). A call's gone (S112) posts nothing and takes its
/// notification down; a note that doesn't open does nothing. A message in
/// front is FCM's onMessage's: the app drops a call's, as its stream shows
/// the call there, and takes a gone's down ([Push.gone]). While the demo
/// shows ([DemoShows]), it drops what came before anything else: it reaches
/// no server, and reads or writes no token (A382's map, §4, row 4; A391).
/// A claim it sent before the demo opened keeps no token once it shows.
@pragma('vm:entry-point')
Future<void> onPushBehind(RemoteMessage message) async {
  if (DemoShows.now) return;
  final keep = KeychainTokens();
  final data = await pushedFieldsOf(message.data, keep: keep);
  if (data == null) return;
  // A pairing code (S269) pairs the phone here, its token kept in its
  // keychain, where the app finds it as it starts or as its watch says.
  // One that fails, the next code, pushed at the server's next start,
  // pairs.
  if (pairingCodeOf(data) case final code?) {
    await withServerBehind(
      (api) => pairBehind(code, api: api, keep: keep),
      keep: keep,
      built: _built,
    );
    return;
  }
  if (goneOf(data) case final gone?) {
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.takeDown(gone);
    return;
  }
  final item = CallItem.fromData(data);
  if (item == null) return;
  // A build with no server it may reach posts the kind alone, and so does
  // a phone that isn't paired, as one whose PC reset its pairing before a
  // push came late: it reads no call and looks for no PC (A387).
  final call = await _holdsToken(keep)
      ? await withServerBehind(
          (api) => readCallBehind(item, api: api, keep: keep),
          keep: keep,
          built: _built,
        )
      : null;
  final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
  await notifications.start();
  await notifications.post(item, call, posted: DateTime.now());
}

/// That the demo shows, told to the handler behind the app (A382's map,
/// §4, row 4; A391): the demo's root names a port of its own by [portName]
/// while it shows, as the app lends the handler its Anywhere by a port's
/// name ([AnywhereBehind]). The name is the process's, so the handler finds
/// it in whichever isolate it runs, its own engine's on Android or the
/// app's.
final class DemoShows {
  /// The name its port goes by while the demo shows.
  static const portName = 'ruddr.demo';

  /// Whether the demo shows, as its port's name says.
  static bool get now => IsolateNameServer.lookupPortByName(portName) != null;

  ReceivePort? _port;

  /// Names its port, as the demo's root shows.
  void hold() {
    if (_port != null) return;
    final port = _port = ReceivePort();
    IsolateNameServer.removePortNameMapping(portName);
    IsolateNameServer.registerPortWithName(port.sendPort, portName);
  }

  /// Takes its port's name back, as the demo's root goes: a pushed code
  /// then pairs as before.
  void release() {
    final port = _port;
    if (port == null) return;
    _port = null;
    if (IsolateNameServer.lookupPortByName(portName) == port.sendPort) {
      IsolateNameServer.removePortNameMapping(portName);
    }
    port.close();
  }
}

/// Whether the phone holds a pairing's token, as [keep] reads it: not
/// while it can't be read.
Future<bool> _holdsToken(TokenKeep keep) async {
  try {
    return await keep.read() != null;
  } catch (_) {
    return false;
  }
}

/// The server the build names, as the app's [serverAddress]: one the app
/// may not talk to throws; none for a build that names none.
Uri? _built() => serverAddress(
  defined: const String.fromEnvironment('RUDDR_SERVER'),
  platform: defaultTargetPlatform,
  debug: kDebugMode,
);

/// The phone's server behind the app (A309; SPEC §24), as the app in front
/// finds it ([PhoneWays]): the first of the kept PC's ways in that answers
/// within [within], else, given [anywhere], Anywhere's (A332), the app's
/// own while it runs and the handler's own while it doesn't
/// ([AnywhereBehind]), which its caller closes ([withServerBehind]); its
/// https taking that PC's key alone through this isolate's own
/// [HttpOverrides], as the app's doesn't reach it; with none kept,
/// [built], the build's, when it names one.
Future<ClientApi> apiBehind({
  required TokenKeep keep,
  required Uri? built,
  Duration within = findWithin,
  AnywhereWay? anywhere,
}) async {
  final ways = await PhoneWays.start(
    keep: keep,
    built: built,
    within: within,
    anywhere: anywhere,
  );
  return ClientApi.local(ways.server);
}

/// How long the push handler gives what it does at the phone's server,
/// its look for it included (A332's review): the look at its ways in,
/// Anywhere's try and a call's read, each within its own time, so that its
/// notification always posts, with its call's words or its kind alone.
final behindWithin = findWithin + IrohAnywhere.dialsWithin + readWithin;

/// What [use] makes of the phone's server behind the app ([apiBehind]),
/// the build's address [built] gives, within [within] of its look's start,
/// [behindWithin] unless told another: none where it fails, or takes
/// longer. Its way through Anywhere, [anywhere], the handler's own dial
/// ([AnywhereBehind]) unless told another, closes as it ends, the
/// handler's endpoint with it, where it bound one, so that none stands
/// beside the app's on the phone's key once its push is done (A332's
/// review).
Future<T?> withServerBehind<T>(
  Future<T> Function(ClientApi api) use, {
  required TokenKeep keep,
  required Uri? Function() built,
  AnywhereWay? anywhere,
  Duration? within,
}) async {
  final way =
      anywhere ??
      AnywhereBehind(
        own: () => IrohAnywhere(keep: keep, cloud: RuddrSh(RuddrSh.defined)),
      );
  var ended = false;
  ClientApi? api;
  Future<T> using() async {
    final made = await apiBehind(keep: keep, built: built(), anywhere: way);
    if (ended) {
      made.close();
      throw StateError('Its time ended before the server was found');
    }
    api = made;
    return use(made);
  }

  try {
    return await using().timeout(within ?? behindWithin);
  } catch (_) {
    return null;
  } finally {
    ended = true;
    api?.close();
    await way.close();
  }
}

/// [item]'s call, read behind the app as [readCallWithin] reads it, its
/// read carrying the token [keep] holds, as every call of the app does
/// (S269).
Future<Call?> readCallBehind(
  CallItem item, {
  required ServerApi api,
  required TokenKeep keep,
}) {
  api.pairedTokenLoading = keep.read();
  return readCallWithin(ServerBackend(api), item);
}

/// Pairs the phone behind the app with [code], the one its server pushed
/// it (S269), naming the phone's EndpointId, its key [keep] holds
/// (anywhere.md, *How the two meet*; A331): its token kept in [keep], then
/// the app in front, while it runs, told ([KeptBehind]), as its watch may
/// have said its push target held before the token was kept. A claim the
/// PC answers once the demo shows keeps nothing, nor one whose token the
/// keychain was still writing as the demo opened, as the demo pairs
/// nothing (A382's map, §4, row 4; A391).
Future<void> pairBehind(
  String code, {
  required ServerApi api,
  required TokenKeep keep,
}) async {
  final key = await keep.phoneKey();
  final claimed = await api.claimPairing(
    devicePlatformOf(defaultTargetPlatform),
    code,
    endpointId: key.endpointId,
  );
  if (DemoShows.now) return;
  await keep.write(claimed.token);
  // The demo opened while the keychain wrote it: it takes the token back,
  // as the phone was before the claim, its PC kept.
  if (DemoShows.now) return keep.clear();
  KeptBehind.tell();
}

/// Events told to whoever listens, and, while none does, kept for the next
/// to listen, in order: as the tap that started the app, or a pairing code
/// FCM brought before the window listened.
final class HeldUntilHeard<T> {
  final _out = StreamController<T>.broadcast();
  final _held = <T>[];

  /// Tells [event] to whoever listens, else keeps it.
  void add(T event) {
    if (_out.hasListener) {
      _out.add(event);
    } else {
      _held.add(event);
    }
  }

  /// What [add] tells: first what it kept, which the first to listen
  /// takes, then each event as it comes.
  Stream<T> get stream => Stream.multi((listener) {
    for (final event in _held) {
      listener.add(event);
    }
    _held.clear();
    final heard = _out.stream.listen(listener.add);
    listener.onCancel = heard.cancel;
  });
}

/// The push the app starts with on [platform] (main): on the phone, Android
/// or an iPhone ([isPhone]), [firebase]'s, FirebasePush's unless told
/// another, which is none for a build that had no Firebase settings; away
/// from the phone none, with nothing of Firebase started.
Future<Push?> startPush(
  TargetPlatform platform, {
  Future<Push?> Function() firebase = FirebasePush.start,
}) async => isPhone(platform) ? await firebase() : null;

/// What the phone's paired runtime starts of its push, and ends (A382's
/// map, §4, 1 to 3; A387): FCM's auto-init, off in the manifest and the
/// plist until a pairing or a paired launch turns it on, its handlers and
/// its token, so that a phone that isn't paired registers nothing.
abstract interface class PushStarts {
  /// The phone's push, started: FCM's auto-init on, then its handlers;
  /// none for a build with no Firebase settings.
  Future<Push?> start();

  /// Ends what [start] started: FCM's messages in front heard no more, and
  /// its auto-init off, which persists, so that the phone's next launch
  /// registers nothing, natively either.
  Future<void> end();
}

/// [PushStarts] through FlutterFire: [startPush]'s, on the phone it runs
/// on. Ended while it starts, its start turns nothing on, or ends what it
/// started as it comes back, and gives none.
final class FirebasePushStarts implements PushStarts {
  FirebasePush? _push;

  /// Whether it [end]ed.
  var _ended = false;

  @override
  Future<Push?> start() async {
    final push = await startPush(
      defaultTargetPlatform,
      firebase: () => FirebasePush.start(ended: () => _ended),
    );
    if (push is! FirebasePush) return push;
    if (_ended) {
      await push._end();
      return null;
    }
    _push = push;
    return push;
  }

  @override
  Future<void> end() async {
    _ended = true;
    final push = _push;
    _push = null;
    await push?._end();
  }
}

/// The phone's push through FlutterFire and flutter_local_notifications.
final class FirebasePush implements Push {
  /// The push posting through [_notifications], which hears [inFront],
  /// FCM's data messages while the app is in front, in order, each note
  /// opened with the pair [keep] holds: only gones and pairing codes, as
  /// the app's stream shows each call there. It hears [opened] too, FCM's
  /// taps on a notification iOS showed from a push (S551), each opening
  /// the call its payload keeps, as a tap on one the app posted does.
  FirebasePush(
    Stream<RemoteMessage> inFront,
    this._notifications, {
    required TokenKeep keep,
    Stream<RemoteMessage> opened = const Stream.empty(),
    this._turnedOn,
  }) {
    _inFront = inFront
        .asyncMap((message) => pushedFieldsOf(message.data, keep: keep))
        .listen((data) {
          if (data == null) return;
          if (goneOf(data) case final gone?) _gone.add(gone);
          if (pairingCodeOf(data) case final code?) _codes.add(code);
        });
    _tapsShown = opened.listen(_openPushed);
  }

  final CallNotifications _notifications;

  /// FCM's messages in front, as it hears them.
  late final StreamSubscription<void> _inFront;

  /// FCM's taps on a notification iOS showed from a push, as it hears them.
  late final StreamSubscription<void> _tapsShown;

  /// Whether a push of this run took the tap that started the app: a
  /// paired runtime started again, after a reset, takes it no more (A387).
  static var _launchTaken = false;

  /// How many starts turned FCM's auto-init on in this run. The flag is the
  /// phone's, not a push's: the newest start holds it, and only its end
  /// turns it off, so that a start that ended late, as a pairing left
  /// while its notifications set up, turns off none of the next one's
  /// (A387).
  static var _autoInitsOn = 0;

  /// Which of [_autoInitsOn] its start was; none for a push made with no
  /// start, as a test makes one.
  final int? _turnedOn;

  /// What was tapped, as the tap that started the app, before anything
  /// listened too.
  final _tapped = HeldUntilHeard<CallItem>();

  /// The calls FCM said stopped waiting, as a gone it brought as the app
  /// opened, before the shell listened too (S551).
  final _gone = HeldUntilHeard<CallItem>();

  /// The pairing codes FCM brought in front, as one the server pushed as
  /// the app opened, before the window listened too.
  final _codes = HeldUntilHeard<String>();

  /// The notifications already opened, by what they keep: Android gives the
  /// one that started the app both to the tap's callback and as its launch.
  final _opened = <String>{};

  /// Starts Firebase from the settings the build read from the owner's
  /// `google-services.json` on Android, or its `GoogleService-Info.plist`
  /// on an iPhone, and hears FCM's data messages; null when the build had
  /// none, so the phone runs without push.
  ///
  /// FCM's auto-init, off in the manifest and the plist, is turned on
  /// before anything asks for a token (A387): FCM registers the phone from
  /// then on, at every launch, until [_end] turns it off.
  ///
  /// One [ended] once Firebase started turns nothing on, and gives none.
  /// One whose notifications fail to start ends what it started, its
  /// auto-init off again, then fails.
  static Future<FirebasePush?> start({bool Function()? ended}) async {
    try {
      await Firebase.initializeApp();
    } catch (_) {
      return null;
    }
    if (ended?.call() ?? false) return null;
    // Taken with nothing waiting between it and the check above.
    final turnedOn = ++_autoInitsOn;
    await _autoInit(true);
    FirebasePush? push;
    try {
      FirebaseMessaging.onBackgroundMessage(onPushBehind);
      push = FirebasePush(
        FirebaseMessaging.onMessage,
        CallNotifications(FlutterLocalNotificationsPlugin()),
        keep: KeychainTokens(),
        opened: FirebaseMessaging.onMessageOpenedApp,
        turnedOn: turnedOn,
      );
      await push._notifications.start(onTap: push._open);
      if (!_launchTaken) {
        _launchTaken = true;
        if (await push._notifications.launchTap() case final tap?) {
          push._open(tap);
        }
        // A tap on one iOS showed from a push, which started the app (S551).
        if (await FirebaseMessaging.instance.getInitialMessage()
            case final tap?) {
          push._openPushed(tap);
        }
      }
      return push;
    } catch (_) {
      await (push?._end() ?? _autoInitOff(turnedOn));
      rethrow;
    }
  }

  /// Ends it, as its paired runtime ends (A387): FCM's messages in front
  /// and its taps on what iOS showed heard no more, and its auto-init off,
  /// persisted, while no start since turned it on.
  Future<void> _end() async {
    // Asked before anything here waits, so that no newer start comes
    // between the check and the ask.
    final off = _autoInitOff(_turnedOn);
    await _inFront.cancel();
    await _tapsShown.cancel();
    await off;
  }

  /// Turns FCM's auto-init off, persisted, while the start that turned it
  /// on, [turnedOn], is the newest.
  static Future<void> _autoInitOff(int? turnedOn) async {
    if (turnedOn == null || turnedOn != _autoInitsOn) return;
    await _autoInit(false);
  }

  /// Sets FCM's auto-init, which its SDK persists, once FCM answered what
  /// was asked of it before: FlutterFire's Android side sets each on a
  /// pool of threads, where two asked together may land in either order,
  /// an older off after a newer on (A387).
  static Future<void> _autoInit(bool on) =>
      _autoInitAsked = _autoInitAsked.then((_) async {
        try {
          await FirebaseMessaging.instance.setAutoInitEnabled(on);
        } catch (_) {
          // On, its token is asked for all the same, and given while FCM
          // can; off, the manifest's and the plist's holds at the next
          // install.
        }
      });

  /// What was last asked of FCM's auto-init, done once FCM answered it.
  static Future<void> _autoInitAsked = Future.value();

  void _open(NotificationResponse response) => _openKept(response.payload);

  /// Opens the call a notification iOS showed from [message] keeps, as
  /// its Notification Service Extension kept it (ios/RuddrPush): under
  /// `payload`, as a notification the app posts keeps it.
  void _openPushed(RemoteMessage message) =>
      _openKept(switch (message.data['payload']) {
        final String payload => payload,
        _ => null,
      });

  void _openKept(String? payload) {
    if (payload == null || !_opened.add(payload)) return;
    final pushed = pushedOf(payload);
    if (pushed == null) return;
    _tapped.add(pushed.item);
  }

  // The server sends to FCM's registration token, HTTP v1's `token` (S51),
  // which these give; register() and onRegistered, which FlutterFire would
  // have instead, give the installation's ID, a send of another kind.
  @override
  Future<String?> token() async {
    try {
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokens => FirebaseMessaging.instance.onTokenRefresh;

  @override
  Future<void> askPermission() => _notifications.askPermission();

  @override
  Stream<CallItem> get tapped => _tapped.stream;

  @override
  Stream<CallItem> get gone => _gone.stream;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<List<PushedCall>> showing() => _notifications.showing();

  @override
  Future<void> remove(PushedCall call) => _notifications.remove(call);
}
