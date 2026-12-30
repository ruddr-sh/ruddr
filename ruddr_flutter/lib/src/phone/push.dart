import 'dart:async';
import 'dart:convert';
import 'dart:isolate' show ReceivePort;
import 'dart:ui' show IsolateNameServer;

import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/local_server.dart' show findWithin;
import 'package:ruddr_client/push_note.dart';

import '../backend/anywhere_way.dart';
import '../backend/phone_ways.dart';
import '../backend/server_address.dart';
import '../backend/server_api.dart';
import '../backend/token_keep.dart';
import '../backend/wire.dart' show devicePlatformOf;
import '../model/asleep.dart';
import '../model/call.dart';
import '../model/notifying_device.dart';
import '../model/phone_platform.dart';
import '../shell/time.dart' show inYourDay;
import 'phone_model.dart' show phoneModelChannel;

/// The phone's push (calls.md, *A42's answers*), behind one interface so
/// that a test stands in: FCM's token, the phone's permission to notify and
/// whether it does ([NotifyingDevice]), and the calls' notifications the app
/// posted while it was behind.
abstract interface class Push implements NotifyingDevice {
  /// The phone's FCM token, or null while FCM has none.
  Future<String?> token();

  /// Each token FCM gives the phone after the first.
  Stream<String> get tokens;

  /// Asks the phone for its permission to notify, while you never answered
  /// whether to give it: once you refused, only Open Settings asks again,
  /// where the phone still does ([askAgain]; A599).
  Future<void> askPermission();

  /// The item of each notification you tap, the one that started the app
  /// first.
  Stream<CallItem> get tapped;

  /// The item of each call FCM says stopped waiting on you while the app
  /// is in front (S112), whose notification goes, the first as one it
  /// brought before anything listened.
  Stream<CallItem> get gone;

  /// Each call FCM brings while the app runs in front of you, or under what
  /// the phone put over it (S834), with the words its push carries: its
  /// stream may not have told it.
  Stream<CallPushed> get called;

  /// Posts [call]'s notification, as its push does with the app behind; or
  /// [silent], for one the app showed as it left the screen (S838): with no
  /// sound, no vibration and nothing over what shows.
  Future<void> notify(CallPushed call, {bool silent = false});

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
/// Android knows it by together, its [item], and when it was [posted] if
/// the system returns that metadata with the notification.
typedef PushedCall = ({int id, String? tag, CallItem item, DateTime? posted});

/// What a call's notification on the phone says: its [title], over its
/// [body] when it has one.
typedef NotifiedWords = ({String title, String? body});

/// A call as its push brings it: its item, and its notification's words.
typedef CallPushed = ({CallItem item, NotifiedWords words});

/// What the phone's notification of [item] says, all of it from its push's
/// [data] (A576): the words its server wrote there (S557), its heading over
/// its title, as Windows' notification and an iPhone's say them, a day the
/// title names by the phone's own clock (S846); its kind alone for a push
/// that carries none, as from a server before S557.
NotifiedWords pushedWords(CallItem item, Map<String, Object?> data) =>
    switch (data['heading']) {
      final String heading when heading.isNotEmpty => (
        title: heading,
        body: switch ((data['title'], data['said'], _saidAt(data))) {
          (final String title, final String said, final at?) => inYourDay(
            title,
            said: said,
            at: at,
          ),
          (final String title, _, _) => title,
          _ => null,
        },
      ),
      _ => (title: item.kind, body: null),
    };

/// The instant of the day that [data]'s title names, which its server
/// counts in milliseconds; null for a title that names none.
DateTime? _saidAt(Map<String, Object?> data) =>
    switch (int.tryParse('${data['saidAt']}')) {
      final at? => DateTime.fromMillisecondsSinceEpoch(at),
      null => null,
    };

/// What a notification keeps of its call: its item and when it was posted.
String payloadOf(CallItem item, DateTime posted) =>
    jsonEncode({...item.data, 'posted': '${posted.millisecondsSinceEpoch}'});

/// The call a notification's [payload] keeps, or null for one that isn't a
/// call's.
({CallItem item, DateTime? posted})? pushedOf(String? payload) {
  if (payload == null) return null;
  try {
    if (jsonDecode(payload) case final Map<String, Object?> data) {
      final item = CallItem.fromData(data);
      final posted = int.tryParse('${data['posted']}');
      if (item == null || (posted == null && item.call == null)) return null;
      return (
        item: item,
        posted: posted == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(posted),
      );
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

/// Keeps [word], which a push brought as the phone's computer goes to sleep
/// (S892; loading.md, *Your computer asleep*), then tells the app, while it
/// runs ([AsleepBehind]): in front and behind alike, as either may end before
/// the word is needed. One of another computer than the one the phone keeps is
/// dropped, and one [keep] can't write leaves the phone as with no word.
Future<void> keepAsleep(ComputerAsleep word, {required TokenKeep keep}) async {
  try {
    if (!word.isOf((await keep.readPc())?.endpointId)) return;
  } catch (_) {
    // A keychain locked with the phone names no computer: the app asks again
    // as it reads the word.
  }
  try {
    await keep.keepAsleepWord(word);
  } catch (_) {
    return;
  }
  AsleepBehind.tell();
}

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
      'that waits on you',
  importance: Importance.high,
);

/// The notifications' small icon: the app's mark, in one colour.
const _icon = 'ic_call';

/// The calls' notifications on the phone, through
/// flutter_local_notifications, on Android's one Calls channel: each posted
/// by FCM's handler behind the app, read and taken down by the app in
/// front. A numbered call's tag carries its stable identity on Android,
/// which lists tags without payloads (calls.md, A42's correction 1). iOS
/// lists their payloads (S548), which also carry the time they were posted.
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

  /// What the notification that started the app keeps, if one did, read
  /// before [start] and on the phone alone (A614): Android's plug-in reads
  /// it from what opened the app, and an iPhone's runner has it as the
  /// window's scene connects, whether the app posted it or its extension
  /// showed it from a push, which only Firebase would tell otherwise.
  Future<String?> startedBy() async => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => await _shownOnIPhone.invokeMethod<String>(
      'startedBy',
    ),
    _ => (await launchTap())?.payload,
  };

  /// Posts [item]'s notification, [posted] now, saying [words]. It goes
  /// under its call's own row on the server, which its push names and no
  /// other call has (S564), as Ruddr's extension shows it on an iPhone
  /// (PushNote.swift). iOS shows one notification per id, and replaces the
  /// one showing under an id posted again, so that two calls alike, as two
  /// replies to your notes on one decision, show both (S548), whenever each
  /// is posted. A server from before S564 names no row: then the second it
  /// was [posted], which Android tells apart by its tag. A [silent] one waits
  /// for your next glance (S838), on Android's Calls channel too, and at an
  /// iPhone's passive level.
  Future<void> post(
    CallItem item,
    NotifiedWords words, {
    required DateTime posted,
    bool silent = false,
  }) async {
    final kept = payloadOf(item, posted);
    final id = item.call ?? posted.millisecondsSinceEpoch ~/ 1000 % 0x7fffffff;
    final numberedOnAndroid =
        defaultTargetPlatform == TargetPlatform.android && item.call != null;
    final tag = numberedOnAndroid ? jsonEncode(item.data) : kept;
    final previous = numberedOnAndroid ? await showing() : const <PushedCall>[];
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
          tag: tag,
          silent: silent,
        ),
        iOS: silent
            ? const DarwinNotificationDetails(
                presentBanner: false,
                presentSound: false,
                interruptionLevel: InterruptionLevel.passive,
              )
            : null,
      ),
      payload: kept,
    );
    // A numbered push replaces the legacy notification for the same call,
    // including one still using the tag format with its posting time.
    for (final shown in previous) {
      if ((shown.id, shown.tag) != (id, tag) && shown.item.isCallOf(item)) {
        await remove(shown);
      }
    }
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

  /// The runner's take-down of a call's notification on an iPhone, and the
  /// one that started the app (ios/Runner/ShownNotifications.swift).
  static const _shownOnIPhone = MethodChannel('ruddr/notifications');

  /// Takes down the notification of [item]'s call showing, and no other
  /// call's ([CallItem.isCallOf]), by the id and the tag it was posted
  /// with; with none, does nothing.
  Future<void> takeDown(CallItem item) async {
    for (final shown in await showing()) {
      if (shown.item.isCallOf(item)) await remove(shown);
    }
  }

  /// Asks the phone for its permission to notify, while it was never
  /// answered: Android's, or an iPhone's to show and sound its
  /// notifications. An iPhone asks once, whatever you answer; Android would
  /// ask a second time, which waits for Open Settings ([askAgain]).
  Future<void> askPermission() async {
    if (await _asksAgain()) return;
    await _android?.requestNotificationsPermission();
    await _iOS?.requestPermissions(alert: true, sound: true);
  }

  /// Whether Android shows what calls you: with the app's own switch on,
  /// and its Calls channel's. Null where it doesn't say.
  Future<bool?> notifiesOnAndroid() async {
    final android = _android;
    if (android == null) return null;
    if (await android.areNotificationsEnabled() == false) return false;
    final calls = (await android.getNotificationChannels())
        ?.where((channel) => channel.id == _channel.id)
        .firstOrNull;
    return calls?.importance != Importance.none;
  }

  /// Asks you again where Android still does, once after a refusal; false,
  /// with nothing asked, where it doesn't, and on an iPhone, which never
  /// asks twice.
  Future<bool> askAgain() async {
    if (!await _asksAgain()) return false;
    await _android?.requestNotificationsPermission();
    return true;
  }

  /// Whether Android asks a second time, as its runner reads it
  /// (MainActivity).
  Future<bool> _asksAgain() async {
    if (_android == null) return false;
    try {
      return await phoneModelChannel.invokeMethod<bool>('asksToNotifyAgain') ??
          false;
    } on MissingPluginException {
      // A build without the channel, as a test's.
      return false;
    } on PlatformException {
      return false;
    }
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
/// they come sealed ([pushedFieldsOf]), name a call, whose notification it
/// posts at once in the words they carry ([pushedWords]): it asks the PC
/// for nothing and looks for none, whether or not one is in reach, or the
/// phone is paired (A576). A call's gone (S112) posts nothing and takes its
/// notification down; a note that doesn't open does nothing. A pairing code
/// alone looks for the phone's server (S269). The word that its computer goes
/// to sleep is kept, and shows nothing ([keepAsleep]). A message in front is
/// FCM's onMessage's: a call's is the app's to show, unless its stream did
/// ([Push.called]), and a gone's taken down ([Push.gone]). While the demo shows
/// ([DemoShows]), it drops what came before anything else: it reaches no
/// server, and reads or writes no token (A382's map, §4, row 4; A391). A
/// claim it sent before the demo opened keeps no token once it shows.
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
  if (ComputerAsleep.ofPush(data) case final word?) {
    return keepAsleep(word, keep: keep);
  }
  if (goneOf(data) case final gone?) {
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.takeDown(gone);
    return;
  }
  final item = CallItem.fromData(data);
  if (item == null) return;
  final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
  await notifications.start();
  await notifications.post(
    item,
    pushedWords(item, data),
    posted: DateTime.now(),
  );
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
    // It calls, and opens no stream.
    streams: false,
  );
  return ClientApi.local(ways.server);
}

/// How long a pushed code's claim has at the phone's server, once found.
const claimWithin = Duration(seconds: 4);

/// How long the push handler gives what it does at the phone's server,
/// its look for it included (A332's review): the look at its ways in,
/// Anywhere's try and a code's claim, each within its own time, so that
/// the push after it never waits on it longer.
final behindWithin = findWithin + IrohAnywhere.dialsWithin + claimWithin;

/// Does [use] at the phone's server behind the app ([apiBehind]), the
/// build's address [built] gives, within [within] of its look's start,
/// [behindWithin] unless told another: one that fails, or takes longer, is
/// left. Its way through Anywhere, [anywhere], the handler's own dial
/// ([AnywhereBehind]) unless told another, closes as it ends, the
/// handler's endpoint with it, where it bound one, so that none stands
/// beside the app's on the phone's key once its push is done (A332's
/// review).
Future<void> withServerBehind(
  Future<void> Function(ClientApi api) use, {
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
  Future<void> using() async {
    final made = await apiBehind(keep: keep, built: built(), anywhere: way);
    if (ended) {
      made.close();
      throw StateError('Its time ended before the server was found');
    }
    api = made;
    await use(made);
  }

  try {
    await using().timeout(within ?? behindWithin);
  } catch (_) {
    // The next code, pushed at the server's next start, pairs.
  } finally {
    ended = true;
    api?.close();
    await way.close();
  }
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
/// its token, so that a phone that isn't paired registers nothing; and, as
/// its pairing ends, Google's forgetting of the phone (L497).
abstract interface class PushStarts {
  /// The call whose notification you tapped to start the app, as the phone
  /// itself keeps it: read before the window opens, it waits for neither
  /// Firebase nor a network (A614). None for any other start, for one a
  /// [start] of this run took already, and where the phone can't say, which
  /// [start]'s push then tells ([Push.tapped]).
  Future<CallItem?> startedBy();

  /// The phone's push, started: FCM's auto-init on, then its handlers;
  /// none for a build with no Firebase settings.
  Future<Push?> start();

  /// Ends what [start] started: FCM's messages in front heard no more, and
  /// its auto-init off, which persists, so that the phone's next launch
  /// registers nothing, natively either; then its push token and its
  /// installation at Firebase deleted, while no start since holds them.
  Future<void> end();

  /// Deletes the phone's push token and its installation at Firebase where
  /// the phone still owes Google its forgetting, as an end with no network
  /// left it ([TokenKeep.owesForgetting]): as an unpaired phone launches.
  Future<void> forgetOwed();
}

/// [PushStarts] through FlutterFire: [startPush]'s, on the phone it runs
/// on, keeping in [keep] whether it owes Google its forgetting, its steps
/// at Firebase in the queue of the phone's push [identity], the app's
/// run's. Ended while it starts, its start turns nothing on, or ends what
/// it started as it comes back, and gives none.
final class FirebasePushStarts implements PushStarts {
  FirebasePushStarts(this._keep, this._identity);

  final TokenKeep _keep;
  final PushIdentity _identity;

  FirebasePush? _push;

  /// Whether it [end]ed.
  var _ended = false;

  @override
  Future<CallItem?> startedBy() => FirebasePush._startedBy();

  @override
  Future<Push?> start() async {
    final push = await startPush(
      defaultTargetPlatform,
      firebase: () => FirebasePush.start(
        ended: () => _ended,
        owed: _keep,
        identity: _identity,
      ),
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

  @override
  Future<void> forgetOwed() => _identity.forgetOwed(_keep);
}

/// The phone's push identity at Firebase (L497): FCM's auto-init, its push
/// token and its installation, which every push of the app's run shares,
/// its runtimes' one after another. What's asked of it waits in one queue,
/// each step for the one asked before ([_inTurn]): its auto-init's sets,
/// its token's asks, and Google's forgettings, a pairing's end's or the
/// one an unpaired launch still owes. One app's run has one, as its
/// phone's runtimes launch it.
final class PushIdentity {
  /// How many starts turned FCM's auto-init on in this run. The flag is the
  /// phone's, not a push's: the newest start holds it, and only its end
  /// turns it off, so that a start that ended late, as a pairing left
  /// while its notifications set up, turns off none of the next one's
  /// (A387).
  var _autoInitsOn = 0;

  /// How many forgettings were asked in this run: the last one's alone
  /// clears what the phone owes.
  var _forgetsAsked = 0;

  /// The last step asked of it, done once FCM answered it.
  Future<void> _last = Future.value();

  /// Turns FCM's auto-init on, in its turn, behind a forgetting under way,
  /// so that the token asked after it is never one about to be deleted:
  /// asked now, and waited for by nothing. It gives which start this was,
  /// the newest from now on.
  int _turnOn() {
    final turnedOn = ++_autoInitsOn;
    unawaited(_inTurn(() => _autoInit(true)));
    return turnedOn;
  }

  /// Turns FCM's auto-init off, persisted, in its turn, while the start
  /// that turned it on, [turnedOn], is the newest.
  Future<void> _turnOff(int turnedOn) {
    if (turnedOn != _autoInitsOn) return Future.value();
    return _inTurn(() => _autoInit(false));
  }

  /// The phone's push target, FCM's registration token, asked in its turn.
  Future<String?> _token() => _inTurn(() async {
    try {
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  });

  /// Google forgets the phone as its pairing ends (L497), owed in [owed]
  /// from now on, then deleted in its turn ([_deletes]): only while the
  /// start [heldBy] is the newest, as one since, a pairing again, holds the
  /// token and the installation. A start after it waits for it whole.
  Future<void> _forget(int heldBy, TokenKeep owed) {
    if (heldBy != _autoInitsOn) return Future.value();
    final asked = ++_forgetsAsked;
    final owing = _kept(() => owed.oweForgetting(true));
    return _inTurn(() async {
      await owing;
      await _deletes(owed, asked);
    });
  }

  /// Deletes the phone's push token and its installation at Firebase, as
  /// its pairing ended with no network to do it then, which [owed] keeps
  /// ([TokenKeep.owesForgetting]), in its turn, so that a pairing that
  /// starts meanwhile asks for its token after it: nothing where it owes
  /// none, or where the build has no Firebase settings. It begins as an
  /// end does, FCM's auto-init turned off, persisted: an app closed before
  /// its end's own was kept would register the phone again.
  Future<void> forgetOwed(TokenKeep owed) {
    final asked = ++_forgetsAsked;
    return _inTurn(() async {
      try {
        if (!await owed.owesForgetting()) return;
        await Firebase.initializeApp();
      } catch (_) {
        return;
      }
      await _autoInit(false);
      await _deletes(owed, asked);
    });
  }

  /// Deletes the phone's push token, then its installation at Firebase,
  /// which Google would otherwise keep for 270 days unused; then the phone
  /// owes Google its forgetting no more, unless a forgetting asked after
  /// this one, [asked], owes its own. An iPhone with no APNs token, as one
  /// launched unpaired, its auto-init off, has no push token FlutterFire
  /// would delete, as it refuses before asking Google: its installation
  /// alone is deleted, so that FCM fetches the next pairing a new token,
  /// the one it kept made for an installation that's gone. Its failure is
  /// kept, never thrown: it holds up nothing, and the phone still owes it.
  Future<void> _deletes(TokenKeep owed, int asked) async {
    try {
      if (defaultTargetPlatform != TargetPlatform.iOS ||
          await FirebaseMessaging.instance.getAPNSToken() != null) {
        // The token the server sends to, HTTP v1's, as [_token] gives it;
        // unregister() would end the installation's registration instead.
        // ignore: deprecated_member_use
        await FirebaseMessaging.instance.deleteToken();
      }
      await FirebaseInstallations.instance.delete();
      if (asked == _forgetsAsked) await owed.oweForgetting(false);
    } catch (_) {
      // Owed still: the next unpaired launch deletes them.
    }
  }

  /// [write] done, its failure kept: a keychain that can't be written owes
  /// what it owed.
  static Future<void> _kept(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {}
  }

  /// Sets FCM's auto-init, which its SDK persists.
  static Future<void> _autoInit(bool on) async {
    try {
      await FirebaseMessaging.instance.setAutoInitEnabled(on);
    } catch (_) {
      // On, its token is asked for all the same, and given while FCM can;
      // off, the manifest's and the plist's holds at the next install.
    }
  }

  /// Runs [step] once each asked before it is done, as FCM answered it:
  /// one at a time, in the order asked. FlutterFire's Android side sets
  /// auto-init on a pool of threads, where two asked together may land in
  /// either order, an older off after a newer on (A387); and a token asked
  /// for as one is deleted may be the one deleted.
  Future<T> _inTurn<T>(Future<T> Function() step) {
    final turn = _last.then((_) => step());
    _last = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }
}

/// The phone's push through FlutterFire and flutter_local_notifications.
final class FirebasePush implements Push {
  /// The push posting through [_notifications], which hears [inFront],
  /// FCM's data messages while the app is in front, in order, each note
  /// opened with the pair [keep] holds: calls, by their rows on the server,
  /// their gones, pairing codes, and the word that the phone's computer
  /// sleeps, which [keep] keeps. It hears [opened] too, FCM's
  /// taps on a notification iOS showed from a push (S551), each opening
  /// the call its payload keeps, as a tap on one the app posted does.
  FirebasePush(
    Stream<RemoteMessage> inFront,
    this._notifications, {
    required TokenKeep keep,
    Stream<RemoteMessage> opened = const Stream.empty(),
    PushIdentity? identity,
    this._turnedOn,
    this._owed,
  }) : _identity = identity ?? PushIdentity() {
    _inFront = inFront
        .asyncMap((message) => pushedFieldsOf(message.data, keep: keep))
        .listen((data) {
          if (data == null) return;
          if (pairingCodeOf(data) case final code?) return _codes.add(code);
          if (ComputerAsleep.ofPush(data) case final word?) {
            return unawaited(keepAsleep(word, keep: keep));
          }
          if (goneOf(data) case final gone?) return _gone.add(gone);
          // One of no row, as a server before S564 pushes it, tells nothing
          // the app's stream tells it by.
          if (CallItem.fromData(data) case final item? when item.call != null) {
            _called.add((item: item, words: pushedWords(item, data)));
          }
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

  /// What the notification that started the app keeps, once the first root
  /// took it to open ([_startedBy]): no push opens it again.
  static String? _launchOpened;

  /// [PushStarts.startedBy].
  static Future<CallItem?> _startedBy() async {
    if (_launchTaken) return null;
    try {
      final kept = await CallNotifications(
        FlutterLocalNotificationsPlugin(),
      ).startedBy();
      final item = pushedOf(kept)?.item;
      if (item != null) _launchOpened = kept;
      return item;
    } catch (_) {
      // The push says it, once it started.
      return null;
    }
  }

  /// The phone's push identity its steps at Firebase wait their turn in;
  /// one of its own for a push made with no start, as a test makes one.
  final PushIdentity _identity;

  /// Which of its identity's starts its start was; none for a push made
  /// with no start.
  final int? _turnedOn;

  /// Where it keeps whether the phone owes Google its forgetting; none for
  /// a push made with no start.
  final TokenKeep? _owed;

  /// What was tapped, as the tap that started the app, before anything
  /// listened too.
  final _tapped = HeldUntilHeard<CallItem>();

  /// The calls FCM said stopped waiting, as a gone it brought as the app
  /// opened, before the shell listened too (S551).
  final _gone = HeldUntilHeard<CallItem>();

  /// The calls FCM brought in front, as one it brought as the app opened,
  /// before the shell listened too.
  final _called = HeldUntilHeard<CallPushed>();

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
  /// then on, at every launch, until [_end] turns it off. Each waits its
  /// turn in the queue of the phone's push [identity], its own unless
  /// given, behind a forgetting under way, so that the token it gives is
  /// never one about to be deleted (L497); the start, and the pairing with
  /// it, waits for neither.
  ///
  /// One [ended] once Firebase started turns nothing on, and gives none.
  /// One whose notifications fail to start stops what it started, its
  /// auto-init off again, then fails: its phone, paired still, keeps its
  /// token, and owes Google nothing.
  static Future<FirebasePush?> start({
    bool Function()? ended,
    TokenKeep? owed,
    PushIdentity? identity,
  }) async {
    identity ??= PushIdentity();
    try {
      await Firebase.initializeApp();
    } catch (_) {
      return null;
    }
    if (ended?.call() ?? false) return null;
    // Taken with nothing waiting between it and the check above.
    final turnedOn = identity._turnOn();
    FirebasePush? push;
    try {
      FirebaseMessaging.onBackgroundMessage(onPushBehind);
      push = FirebasePush(
        FirebaseMessaging.onMessage,
        CallNotifications(FlutterLocalNotificationsPlugin()),
        keep: KeychainTokens(),
        opened: FirebaseMessaging.onMessageOpenedApp,
        identity: identity,
        turnedOn: turnedOn,
        owed: owed,
      );
      if (_launchOpened case final opened?) push._opened.add(opened);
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
      final off = identity._turnOff(turnedOn);
      await push?._stopHearing();
      await off;
      rethrow;
    }
  }

  /// FCM's messages in front and its taps on what iOS showed, heard no
  /// more.
  Future<void> _stopHearing() async {
    await _inFront.cancel();
    await _tapsShown.cancel();
  }

  /// Ends it, as its paired runtime ends, its pairing with it (A387): FCM's
  /// messages in front and its taps on what iOS showed heard no more, and
  /// its auto-init off, persisted, while no start since turned it on; then
  /// Google forgets the phone ([PushIdentity._forget]), unless a start
  /// since holds its push.
  Future<void> _end() async {
    // Both asked before anything here waits, so that no newer start comes
    // between the check and the ask, nor before them in the queue.
    final turnedOn = _turnedOn;
    final off = turnedOn == null
        ? Future<void>.value()
        : _identity._turnOff(turnedOn);
    final forgot = switch ((turnedOn, _owed)) {
      (final turnedOn?, final owed?) => _identity._forget(turnedOn, owed),
      _ => Future<void>.value(),
    };
    await _stopHearing();
    await off;
    await forgot;
  }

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
  // Asked in its turn, after a forgetting under way (L497).
  @override
  Future<String?> token() => _identity._token();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokens => FirebaseMessaging.instance.onTokenRefresh;

  /// Whether the phone was asked for its permission in this run, or had its
  /// answer: before then, one never asked reads as one that refused, on
  /// Android.
  var _asked = false;

  @override
  Future<void> askPermission() async {
    try {
      await _notifications.askPermission();
    } finally {
      _asked = true;
    }
  }

  /// Whether the phone shows what calls you. On an iPhone, with its switch
  /// on, at least one of its banners, its lock screen and its notification
  /// centre has them; none in all three shows nothing.
  @override
  Future<bool?> notifies() async {
    if (!_asked) return null;
    try {
      if (defaultTargetPlatform != TargetPlatform.iOS) {
        return await _notifications.notifiesOnAndroid();
      }
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.notDetermined => null,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently => false,
        AuthorizationStatus.authorized || AuthorizationStatus.provisional => [
          settings.alert,
          settings.lockScreen,
          settings.notificationCenter,
        ].contains(AppleNotificationSetting.enabled),
      };
    } catch (_) {
      // Not told: it says nothing.
      return null;
    }
  }

  @override
  Future<bool> askAgain() => _notifications.askAgain();

  @override
  Stream<CallItem> get tapped => _tapped.stream;

  @override
  Stream<CallItem> get gone => _gone.stream;

  @override
  Stream<CallPushed> get called => _called.stream;

  @override
  Future<void> notify(CallPushed call, {bool silent = false}) => _notifications
      .post(call.item, call.words, posted: DateTime.now(), silent: silent);

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<List<PushedCall>> showing() => _notifications.showing();

  @override
  Future<void> remove(PushedCall call) => _notifications.remove(call);
}
