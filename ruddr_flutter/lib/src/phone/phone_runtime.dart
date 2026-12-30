import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../backend/anywhere_way.dart';
import '../backend/backend.dart';
import '../backend/device_pictures.dart';
import '../backend/phone_copy.dart';
import '../backend/phone_ways.dart';
import '../backend/server_address.dart';
import '../backend/server_api.dart';
import '../backend/server_backend.dart';
import '../backend/token_keep.dart';
import '../demo/demo_backend.dart';
import '../demo/demo_root.dart';
import '../model/call.dart';
import '../model/pairing.dart';
import '../model/phone_pairing.dart';
import '../shell/open_item.dart' show DecisionShows, openCall;
import '../shell/page_web.dart' show localhostHostOf, localhostHostProvider;
import '../theme/form_factor.dart' show FormFactor;
import 'pair_with_pc.dart';
import 'phone_model.dart';
import 'phone_moves.dart';
import 'push.dart';

export '../demo/demo_root.dart' show demoOpensNoWebWords;

// The phone's paired runtime (A382's map, §4; A387): what the phone starts
// outside itself, its push, its ways in, its backend with its watch, and
// the root's readers of it, starts only from a pairing or a paired launch,
// on Android and iOS alike. Each runtime has a root of its own, so that
// nothing of one that ended reaches the next.

/// What a paired runtime is made with: the phone's push, keeping in the
/// phone's keychain whether it owes Google its forgetting, its steps at
/// Firebase in the queue of the app's run's push identity, its way through
/// Anywhere, its server's API at where its ways in find it, and what tells
/// that the phone may be nearer its PC. A test stands in for each.
typedef PairedStarts = ({
  PushStarts Function(TokenKeep keep, PushIdentity identity) push,
  AnywhereWay Function(TokenKeep keep) anywhere,
  ServerApi Function(LocalServer server) api,
  Stream<PhoneMove> Function() moves,
});

/// The phone's own: FCM's through FlutterFire, iroh's through ruddr.sh,
/// Serverpod's client, and its network's changes through its runner.
final PairedStarts phoneStarts = (
  push: FirebasePushStarts.new,
  anywhere: (keep) => IrohAnywhere(keep: keep, cloud: RuddrSh(RuddrSh.defined)),
  api: ClientApi.local,
  moves: phoneMoves,
);

/// The phone's paired runtime: made fresh at a paired launch or as Scan or
/// Type it opens, starting nothing outside the phone as it's made, and
/// ended whole as its pairing is left with nothing paired or its reset is
/// heard. Its [backend] is that of its root alone.
final class PairedRuntime {
  PairedRuntime._(
    this._keep,
    this._platform,
    this._push,
    this._anywhere,
    this._moves,
    this.ways,
    this.backend,
  );

  /// A runtime for the phone on [platform] that keeps [keep], with its
  /// build's address [built], made with [starts], its push's steps at
  /// Firebase in [identity]'s queue: its ways hold the PC
  /// [keep] keeps, read on the phone alone, and nothing is looked at,
  /// dialled, watched or registered until [start]. Its backend starts from
  /// your chats as [kept], and keeps them in [copy] (A619).
  static Future<PairedRuntime> make({
    required TokenKeep keep,
    required Uri? built,
    required TargetPlatform platform,
    required PushIdentity identity,
    PairedStarts? starts,
    DevicePictures? pictures,
    PhoneCopy? copy,
    Future<KeptCopy?>? kept,
  }) async {
    starts ??= phoneStarts;
    final anywhere = starts.anywhere(keep);
    final (ways, chats) = await (
      PhoneWays.ready(keep: keep, built: built, anywhere: anywhere),
      kept ?? Future<KeptCopy?>.value(),
    ).wait;
    final api = starts.api(ways.server);
    return PairedRuntime._(
      keep,
      platform,
      starts.push(keep, identity),
      anywhere,
      starts.moves,
      ways,
      ServerBackend(api, pictures: pictures, copy: copy, kept: chats),
    );
  }

  final TokenKeep _keep;
  final TargetPlatform _platform;
  final PushStarts _push;
  final AnywhereWay _anywhere;
  final Stream<PhoneMove> Function() _moves;

  /// The phone's ways to its PC.
  final PhoneWays ways;

  /// Its backend, its root's.
  final ServerBackend backend;

  /// The phone's push once [start] started it; none before, nor for a
  /// build with no Firebase settings.
  ValueListenable<Push?> get push => _pushed;
  final _pushed = ValueNotifier<Push?>(null);

  Future<void>? _starting;
  Future<void>? _ending;

  /// Whether it [end]ed.
  bool get ended => _ending != null;

  /// Starts what it reaches outside the phone, once: FCM's auto-init on and
  /// its push; Anywhere lent to the push handler; the first look at the
  /// PC's ways in, and again as the phone moves nearer (A435), Anywhere's too
  /// as you ask it to try again (A441); and its backend's pairing, with its
  /// watch, as the app's token it holds, or none, says (S269). All of it goes
  /// on behind what starts it, so that a paired launch, which starts it
  /// before its window opens, waits for no network nor for Firebase (A614),
  /// and what the window asks for meanwhile goes once the PC is found. One
  /// ended starts nothing.
  Future<void> start() => _starting ??= _start();

  /// Starts it as a pairing does, at its first outside work: done once its
  /// push has started too.
  Future<void> startPairing() async {
    await start();
    await _pushStarts;
  }

  /// Done once its pairing took up what the keychain holds, or couldn't:
  /// what a paired launch's window waits for, as it's on the phone alone.
  Future<void> get tookUp => _tookUp.future;
  final _tookUp = Completer<void>();

  /// Its push's start; none before [start].
  Future<Push?>? _pushStarts;

  /// Hears Ruddr go behind, where its system may end it: your chats are kept
  /// as they stand then (A619).
  AppLifecycleListener? _behind;

  Future<void> _start() async {
    if (ended) return _tookUp.complete();
    _behind = AppLifecycleListener(onHide: backend.keepCopy);
    final push = _pushStarts = _startPush();
    if (_anywhere case final IrohAnywhere iroh) iroh.lendBehind();
    ways.hear(_moves(), backend.reach);
    backend.reach.asked.addListener(ways.tryNow);
    backend.reach.looks();
    unawaited(ways.begin());
    unawaited(
      backend
          .startPairing(
            keep: _keep,
            platform: _platform,
            phone: true,
            ways: ways,
            model: () => phoneModel(_platform),
            pushTarget: () async => (await push)?.token(),
            pushTargets: Stream.fromFuture(
              push,
            ).asyncExpand((push) => push?.tokens ?? const Stream.empty()),
            // The phone's push handler pairs it behind the app, and says so.
            keptBehind: KeptBehind.heard(),
          )
          .whenComplete(_tookUp.complete),
    );
  }

  /// The call whose notification you tapped to start the app
  /// ([PushStarts.startedBy]).
  Future<CallItem?> startedBy() => _push.startedBy();

  /// Starts its push, told as [push] once it did. One that fails to start, as
  /// notifications that don't, is none: the phone pairs and runs without it,
  /// as a build with no Firebase settings does, what it started ended. So is
  /// one whose runtime ended meanwhile.
  Future<Push?> _startPush() async {
    Push? push;
    try {
      push = await _push.start();
    } catch (_) {
      push = null;
    }
    if (ended) return null;
    return _pushed.value = push;
  }

  /// Ends it whole, once: its backend's watch and clients, its ways and
  /// Anywhere, a dial under way with it, and its push, FCM's auto-init
  /// turned off, persisted, so that the phone's next launch registers
  /// nothing. What its work under way brings back late keeps nothing.
  Future<void> end() => _ending ??= _end();

  Future<void> _end() async {
    _behind?.dispose();
    await backend.end();
    await ways.end();
    // A push's start still under way ends what it started as it comes
    // back.
    await _push.end();
  }
}

/// One of the phone's roots, each a ProviderScope of its own (A387): an
/// unpaired phone's, whose backend reaches nothing, a paired runtime's, as
/// it launched paired or as a pairing opened Scan or Type it, [opens],
/// which then opens in it once its first frame, Pair with your PC, is
/// drawn, or the demo's, on the fake alone, which takes nothing the device
/// keeps (A391; A382's map, §4).
final class PhoneRoot {
  PhoneRoot._(
    this._runtimes,
    this.backend,
    this._kept, {
    this.runtime,
    this.opens,
    this._startedBy,
  }) : demo = null;

  /// The demo's root, on [demo], drawing Pair with your PC, as the root it
  /// takes the place of did, until its first frame is drawn, then Home,
  /// rising as after a pairing.
  PhoneRoot._demo(this._runtimes, DemoBackend this.demo)
    : backend = demo,
      _kept = const [],
      _startedBy = null,
      runtime = null,
      opens = null;

  final PhoneRuntimes _runtimes;

  /// What its providers start from of what the device keeps, read as it
  /// was made.
  final List<Override> _kept;

  /// The call whose notification started the app, which a paired launch's
  /// first root opens; none for any other.
  final CallItem? _startedBy;

  /// Its backend: its runtime's, else one that reaches nothing.
  final Backend backend;

  /// Its paired runtime; none for an unpaired phone's.
  final PairedRuntime? runtime;

  /// What opens in it once it's drawn: Scan or Type it, as a pairing
  /// opened it; none at a launch, or as a pairing gave way to an unpaired
  /// root.
  final PairScreen? opens;

  /// The demo's backend, in the demo's root alone.
  final DemoBackend? demo;

  /// Whether the demo's Leave was tapped: it goes back to Pair with your
  /// PC, then gives way to a fresh unpaired root.
  var _left = false;

  /// What its ProviderScope takes beside what every root does: Pair with
  /// your PC's scroll among it, the roots' one, so that it stands where the
  /// root before had it.
  List<Override> get overrides => [
    ..._kept,
    ..._own,
    pairingScrollProvider.overrideWithValue(_runtimes._pairingScroll),
  ];

  List<Override> get _own => switch ((runtime, demo)) {
    (final runtime?, _) => [
      backendProvider.overrideWithValue(backend),
      pushProvider.overrideWith((ref) => _heard(ref, runtime.push)),
      // Where the phone's web views reach its PC's localhost links: the
      // tailnet's way in alone (SPEC §14; A314).
      localhostHostProvider.overrideWith(
        (ref) => localhostHostOf(
          ref,
          kept: runtime.ways.kept,
          built: runtime.ways.built,
        ),
      ),
      pairingStartsProvider.overrideWithValue(runtime.startPairing),
      // Once its runtime ended, Pair with your PC, still shown here, opens
      // a pairing in a fresh runtime's root, as an unpaired root does.
      pairingOpensProvider.overrideWithValue(
        (screen) => runtime.ended && _runtimes._opens(this, screen),
      ),
      pairingLeftProvider.overrideWithValue(() => _runtimes._left(this)),
      pairingRestsProvider.overrideWithValue(() => _runtimes._rests(this)),
      // Pair with your PC, as a reset brings it back, opens the demo, once
      // its runtime ended.
      tryDemoProvider.overrideWithValue(_runtimes._tryDemo),
    ],
    (null, final demo?) => [
      // The fake alone, with its own readers, no push, no proxy and none
      // of the device's files, its two doors to the web opening nothing:
      // the demo starts nothing outside the phone (A382's map, §4).
      ...demoOverrides(demo),
      // Pair with your PC, as it shows going in, takes a tap on Scan or
      // Type it and opens nothing: the demo goes on to Home, and only its
      // Leave ends it. Once left, it pairs as it does anywhere.
      pairingOpensProvider.overrideWithValue(
        (screen) => !_left || _runtimes._opens(this, screen),
      ),
      tryDemoProvider.overrideWithValue(_runtimes._tryDemo),
      leaveDemoProvider.overrideWithValue(() => _runtimes._leaveDemo(this)),
      pairingRestsProvider.overrideWithValue(
        () => _runtimes._restsAfterDemo(this),
      ),
    ],
    (null, null) => [
      backendProvider.overrideWithValue(backend),
      // No push, no proxy, and none of the root's readers of its backend:
      // nothing outside the phone (A382's map, §4, row 7).
      localhostHostProvider.overrideWithValue(null),
      rootReadsProvider.overrideWithValue(false),
      pairingOpensProvider.overrideWithValue(
        (screen) => _runtimes._opens(this, screen),
      ),
      tryDemoProvider.overrideWithValue(_runtimes._tryDemo),
    ],
  };
}

/// [push]'s value, read again as it changes.
Push? _heard(Ref ref, ValueListenable<Push?> push) {
  void changed() => ref.invalidateSelf();
  push.addListener(changed);
  ref.onDispose(() => push.removeListener(changed));
  return push.value;
}

/// The phone's roots, one at a time (A387): a paired runtime's from a
/// paired launch, else an unpaired one's, which Scan or Type it gives way
/// to a fresh runtime's as either opens. That root's runtime ends whole,
/// and gives way to a fresh unpaired root, once the phone rests on Pair
/// with your PC holding no token: a pairing left with nothing paired, or
/// a reset, which ends its runtime at once. Try a demo, on Pair with your
/// PC, gives way to the demo's root, and its Leave to a fresh unpaired
/// root, once Pair with your PC shows again (A391).
final class PhoneRuntimes extends ChangeNotifier {
  PhoneRuntimes._(
    this._keep,
    this._built,
    this._platform,
    this._starts,
    this._kept,
    this._demo,
    this._forgets,
    this._pictures,
    this._copy,
  );

  /// The roots of the phone on [platform] that keeps [keep], with its
  /// build's address [built], made with [starts], each starting from what
  /// [kept] reads of what the device keeps as it's made: a launch that
  /// finds a token in the keychain builds a paired runtime and starts it,
  /// its look for the PC and its push going on behind the window (A614);
  /// one that finds none reads the PC kept, to name it, and starts nothing
  /// outside the phone but the forgetting it still owes Google, where a
  /// pairing ended with no network (L497; [PushStarts.forgetOwed]). The
  /// demo's root runs on what [demo] makes, a
  /// [DemoBackend] on the clock's time unless given. Each unpaired root,
  /// its phone holding no token, calls [unpaired] as it's made, for what
  /// goes with a pairing to go, as what you sent that never went (A515).
  /// Each paired runtime keeps the pictures it reads in [pictures], those
  /// this device has, and your chats in [copy], which the launch opens on
  /// (A619).
  static Future<PhoneRuntimes> launch({
    required TokenKeep keep,
    required Uri? built,
    required TargetPlatform platform,
    PairedStarts? starts,
    Future<List<Override>> Function()? kept,
    DemoBackend Function()? demo,
    void Function()? unpaired,
    DevicePictures? pictures,
    PhoneCopy? copy,
  }) async {
    final runtimes = PhoneRuntimes._(
      keep,
      built,
      platform,
      starts ?? phoneStarts,
      kept ?? () async => const [],
      demo ?? DemoBackend.new,
      unpaired,
      pictures,
      copy,
    );
    if (await _tokenIn(keep) case final token?) {
      final chats = copy?.read(token);
      // A phone paired owes Google no forgetting: one a reset wrote before
      // the app stopped, its token still kept, goes, and the reset, heard
      // again, owes it again (L497).
      try {
        await keep.oweForgetting(false);
      } catch (_) {
        // Owed still, till a pairing kept or a forgetting done clears it.
      }
      final runtime = await runtimes._make(kept: chats);
      // All of it on the phone alone, as its window waits for it (A614).
      final (startedBy, _, kept) = await (
        runtime.startedBy(),
        runtime.start().then((_) => runtime.tookUp),
        runtimes._kept(),
      ).wait;
      runtime.backend.opensOn = startedBy?.chat;
      runtimes._root = PhoneRoot._(
        runtimes,
        runtime.backend,
        kept,
        runtime: runtime,
        startedBy: startedBy,
      );
    } else {
      runtimes._root = await runtimes._unpaired();
      // A pairing that ended with no network left Google its push token
      // and its installation to forget: deleted now (L497), behind the
      // window, which waits for none of it.
      unawaited(runtimes._starts.push(keep, runtimes._identity).forgetOwed());
    }
    return runtimes;
  }

  final TokenKeep _keep;
  final DevicePictures? _pictures;
  final PhoneCopy? _copy;
  final Uri? _built;
  final TargetPlatform _platform;
  final PairedStarts _starts;

  /// The phone's push identity at Firebase, the app's run's, which each of
  /// its runtimes' pushes shares (L497).
  final _identity = PushIdentity();

  /// What each root starts from of what the device keeps, read again as
  /// each is made: one made after the launch, as a pairing's or a reset's,
  /// starts from what the device keeps then, as a search engine you chose
  /// since (live.md; L119).
  final Future<List<Override>> Function() _kept;

  /// Makes the demo's backend, fresh for each demo.
  final DemoBackend Function() _demo;

  /// Lets go of what the device keeps with its pairing, once it holds none.
  final void Function()? _forgets;

  /// The demo's port, named while its root shows, for the handler behind
  /// the app ([DemoShows]).
  final _demoShows = DemoShows();

  /// Where Pair with your PC stands scrolled, over every root.
  final _pairingScroll = PairingScroll();

  /// The root that shows.
  PhoneRoot get root => _root;
  late PhoneRoot _root;

  /// Whether Scan or Type it is making a runtime to open in.
  var _opening = false;

  /// The token the phone holds; none for a keychain it can't read.
  static Future<String?> _tokenIn(TokenKeep keep) async {
    try {
      return await keep.read();
    } catch (_) {
      return null;
    }
  }

  Future<PairedRuntime> _make({Future<KeptCopy?>? kept}) async {
    final runtime = await PairedRuntime.make(
      keep: _keep,
      built: _built,
      platform: _platform,
      identity: _identity,
      starts: _starts,
      pictures: _pictures,
      copy: _copy,
      kept: kept,
    );
    // A reset heard ends it at once: what it reaches outside the phone
    // goes as Pair with your PC fades in, and its root gives way once it
    // rests there. What the phone keeps of your chats goes the moment it's
    // heard (A619).
    void forgot() {
      if (!runtime.backend.tokenForgotten.value) return;
      unawaited(runtime.end());
      _forgets?.call();
    }

    runtime.backend.tokenForgotten.addListener(forgot);
    return runtime;
  }

  /// An unpaired phone's root: the PC kept, read on the phone alone, named
  /// on Pair with your PC.
  Future<PhoneRoot> _unpaired() async {
    try {
      if (await _keep.read() == null) _forgets?.call();
    } catch (_) {
      // A keychain it can't read says nothing of its pairing.
    }
    PairedPc? kept;
    try {
      kept = await _keep.readPc();
    } catch (_) {
      // A keychain it can't read names none.
    }
    return PhoneRoot._(this, ServerBackend.unpaired(kept: kept), await _kept());
  }

  /// Opens [screen] in a fresh paired runtime's root, as [_open] does,
  /// asked from [from], saying that it took the tap: here, never in place.
  bool _opens(PhoneRoot from, PairScreen screen) {
    unawaited(_open(from, screen));
    return true;
  }

  /// Opens [screen] in a fresh paired runtime's root, which takes the
  /// place of the one that shows at once, drawing the same: an unpaired
  /// root, or one whose runtime ended, which an unpaired one was to take
  /// the place of. Only [from], the root it was asked from, gives way: one
  /// that no longer shows, as the demo's took its place, opens nothing,
  /// whether as it's asked or once its runtime is made, which then ends.
  Future<void> _open(PhoneRoot from, PairScreen screen) async {
    if (_opening || !identical(from, _root)) return;
    if (_root.runtime case final runtime? when !runtime.ended) return;
    _opening = true;
    try {
      final runtime = await _make();
      runtime.backend.standBy(runtime.ways);
      final kept = await _kept();
      if (!identical(from, _root)) {
        unawaited(runtime.end());
        return;
      }
      _show(
        PhoneRoot._(
          this,
          runtime.backend,
          kept,
          runtime: runtime,
          opens: screen,
        ),
      );
    } finally {
      _opening = false;
    }
  }

  /// Scan or Type it was left in [root]: its runtime, holding no token as
  /// Back takes it there, ends whole at once, its work under way with it,
  /// so that a claim that answers late keeps nothing (A382's map, §4, row
  /// 9). Paired, it holds one, and goes on.
  void _left(PhoneRoot root) {
    final runtime = root.runtime;
    if (runtime == null || runtime.backend.pairedToken != null) return;
    unawaited(runtime.end());
  }

  /// [root] rests on Pair with your PC: its runtime, holding no token,
  /// ends whole, and a fresh unpaired root takes its place.
  Future<void> _rests(PhoneRoot root) async {
    final runtime = root.runtime;
    if (!identical(root, _root) ||
        runtime == null ||
        runtime.backend.pairedToken != null) {
      return;
    }
    unawaited(runtime.end());
    final unpaired = await _unpaired();
    if (identical(root, _root)) _show(unpaired);
  }

  /// Try a demo (A391): the demo, on a fresh [DemoBackend], in a root of
  /// its own, which takes the place of the one that shows at once, drawing
  /// the same Pair with your PC, the PC the phone keeps named as it was,
  /// then Home rising as after a pairing. Nothing of a runtime under way
  /// carries across: one that runs keeps its root. Tapped again in the
  /// demo's root as it comes, it does nothing; once Leave took it back
  /// there, it opens a fresh demo.
  void _tryDemo() {
    if (_root.runtime case final runtime? when !runtime.ended) return;
    if (_root.demo != null && !_root._left) return;
    final demo = _demo();
    demo.pairing.value = AppPairing.unpaired;
    demo.pairedPc.value = _root.backend.pairedPc.value;
    _show(PhoneRoot._demo(this, demo));
  }

  /// Leave, on the demo's band in [root]: Pair with your PC comes back in
  /// Home's place, fading in from above as after a reset; once it rests
  /// there, a fresh unpaired root takes its place ([_restsAfterDemo]).
  void _leaveDemo(PhoneRoot root) {
    final demo = root.demo;
    if (demo == null || root._left || !identical(root, _root)) return;
    root._left = true;
    demo.pairing.value = AppPairing.unpaired;
  }

  /// [root], the demo's, rests on Pair with your PC after its Leave: a
  /// fresh unpaired root, read from the keychain on the phone alone, takes
  /// its place, drawing the same.
  Future<void> _restsAfterDemo(PhoneRoot root) async {
    if (!identical(root, _root) || !root._left) return;
    final unpaired = await _unpaired();
    if (identical(root, _root)) _show(unpaired);
  }

  /// Shows [root] in the place of the one that showed, which, the demo's,
  /// ends with it: its agents' turns stop, and the handler behind the app
  /// is told it shows no more.
  void _show(PhoneRoot root) {
    final gone = _root;
    _root = root;
    if (root.demo != null) _demoShows.hold();
    if (!identical(gone, root) && gone.demo != null) {
      gone.demo!.end();
      if (root.demo == null) _demoShows.release();
    }
    notifyListeners();
  }
}

/// The phone's app over its roots ([PhoneRuntimes]): [child] under the
/// root that shows, in a ProviderScope of its own, with [overrides] and
/// the root's, so that every provider starts fresh with each root.
class PhoneRoots extends StatelessWidget {
  const PhoneRoots({
    super.key,
    required this.runtimes,
    required this.overrides,
    required this.child,
  });

  final PhoneRuntimes runtimes;
  final List<Override> overrides;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: runtimes,
    builder: (context, _) {
      final root = runtimes.root;
      return ProviderScope(
        key: ObjectKey(root),
        overrides: [...overrides, ...root.overrides],
        child: switch ((root.opens, root.demo)) {
          (final screen?, _) => _OpensOnceDrawn(screen, child: child),
          (null, final demo?) => _DemoOnceDrawn(demo, child: child),
          (null, null) => switch (root._startedBy) {
            final call? => _OpensAtStart(call, child: child),
            null => child,
          },
        },
      );
    },
  );
}

/// [child], with [screen] opened once its first frame is drawn, sliding in
/// over Pair with your PC as it does in place.
class _OpensOnceDrawn extends ConsumerStatefulWidget {
  const _OpensOnceDrawn(this.screen, {required this.child});

  final PairScreen screen;
  final Widget child;

  @override
  ConsumerState<_OpensOnceDrawn> createState() => _OpensOnceDrawnState();
}

class _OpensOnceDrawnState extends ConsumerState<_OpensOnceDrawn> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final screens = ref.read(pairScreenProvider.notifier);
      switch (widget.screen) {
        case PairScreen.scan:
          screens.scan();
        case PairScreen.type:
          screens.type();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// [child], open from its first frame on at what [call] is about, whose
/// notification started the app (A614): no frame has Home, or nothing, in its
/// place.
class _OpensAtStart extends ConsumerStatefulWidget {
  const _OpensAtStart(this.call, {required this.child});

  final CallItem call;
  final Widget child;

  @override
  ConsumerState<_OpensAtStart> createState() => _OpensAtStartState();
}

class _OpensAtStartState extends ConsumerState<_OpensAtStart> {
  var _opened = false;

  @override
  void initState() {
    super.initState();
    // No provider changes while the tree builds, and nothing is drawn before
    // this.
    scheduleMicrotask(() {
      if (!mounted) return;
      openCall(
        ref,
        widget.call,
        shows: switch (FormFactor.ofSize(MediaQuery.sizeOf(context))) {
          FormFactor.phone => DecisionShows.ownScreen,
          FormFactor.desktop => DecisionShows.besideChat,
        },
      );
      setState(() => _opened = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      _opened ? widget.child : const SizedBox.shrink();
}

/// [child], the demo's, Home rising in its place once its first frame,
/// Pair with your PC as the root before it drew it, is drawn, as after a
/// pairing (A391).
class _DemoOnceDrawn extends StatefulWidget {
  const _DemoOnceDrawn(this.demo, {required this.child});

  final DemoBackend demo;
  final Widget child;

  @override
  State<_DemoOnceDrawn> createState() => _DemoOnceDrawnState();
}

class _DemoOnceDrawnState extends State<_DemoOnceDrawn> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.demo.pairing.value = AppPairing.paired;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
