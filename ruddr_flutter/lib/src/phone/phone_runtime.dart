import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../backend/anywhere_way.dart';
import '../backend/backend.dart';
import '../backend/phone_ways.dart';
import '../backend/server_address.dart';
import '../backend/server_api.dart';
import '../backend/server_backend.dart';
import '../backend/token_keep.dart';
import '../model/phone_pairing.dart';
import '../shell/page_web.dart' show localhostHostOf, localhostHostProvider;
import 'pair_with_pc.dart';
import 'push.dart';

// The phone's paired runtime (A382's map, §4; A387): what the phone starts
// outside itself, its push, its ways in, its backend with its watch, and
// the root's readers of it, starts only from a pairing or a paired launch,
// on Android and iOS alike. Each runtime has a root of its own, so that
// nothing of one that ended reaches the next.

/// What a paired runtime is made with: the phone's push, its way through
/// Anywhere, and its server's API at where its ways in find it. A test
/// stands in for each.
typedef PairedStarts = ({
  PushStarts Function() push,
  AnywhereWay Function(TokenKeep keep) anywhere,
  ServerApi Function(LocalServer server) api,
});

/// The phone's own: FCM's through FlutterFire, iroh's through ruddr.sh,
/// and Serverpod's client.
final PairedStarts phoneStarts = (
  push: FirebasePushStarts.new,
  anywhere: (keep) => IrohAnywhere(keep: keep, cloud: RuddrSh(RuddrSh.defined)),
  api: ClientApi.local,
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
    this.ways,
    this.backend,
  );

  /// A runtime for the phone on [platform] that keeps [keep], with its
  /// build's address [built], made with [starts]: its ways hold the PC
  /// [keep] keeps, read on the phone alone, and nothing is looked at,
  /// dialled, watched or registered until [start].
  static Future<PairedRuntime> make({
    required TokenKeep keep,
    required Uri? built,
    required TargetPlatform platform,
    PairedStarts? starts,
  }) async {
    starts ??= phoneStarts;
    final anywhere = starts.anywhere(keep);
    final ways = await PhoneWays.ready(
      keep: keep,
      built: built,
      anywhere: anywhere,
    );
    final api = starts.api(ways.server);
    return PairedRuntime._(
      keep,
      platform,
      starts.push(),
      anywhere,
      ways,
      ServerBackend(api),
    );
  }

  final TokenKeep _keep;
  final TargetPlatform _platform;
  final PushStarts _push;
  final AnywhereWay _anywhere;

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
  /// PC's ways in, done once none answered and Anywhere's try goes on, as
  /// the window opens (A332's review); then its backend's pairing, with its
  /// watch, as the app's token it holds, or none, says (S269). A paired
  /// launch starts it before the window opens; a pairing, at its first
  /// outside work. One ended starts nothing.
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    if (ended) return;
    Push? push;
    try {
      push = await _push.start();
    } catch (_) {
      // A push that fails to start, as notifications that don't, is none:
      // the phone pairs and runs without it, as a build with no Firebase
      // settings does, what it started ended.
      push = null;
    }
    // Ended meanwhile, its push's start ended what it started.
    if (ended) return;
    _pushed.value = push;
    if (_anywhere case final IrohAnywhere iroh) iroh.lendBehind();
    await ways.begin(beforeAnywhere: true);
    if (ended) return;
    unawaited(
      backend.startPairing(
        keep: _keep,
        platform: _platform,
        phone: true,
        ways: ways,
        pushTarget: push?.token,
        pushTargets: push?.tokens,
        // The phone's push handler pairs it behind the app, and says so.
        keptBehind: KeptBehind.heard(),
      ),
    );
  }

  /// Ends it whole, once: its backend's watch and clients, its ways and
  /// Anywhere, a dial under way with it, and its push, FCM's auto-init
  /// turned off, persisted, so that the phone's next launch registers
  /// nothing. What its work under way brings back late keeps nothing.
  Future<void> end() => _ending ??= _end();

  Future<void> _end() async {
    await backend.end();
    await ways.end();
    // A push's start still under way ends what it started as it comes
    // back.
    await _push.end();
  }
}

/// One of the phone's roots, each a ProviderScope of its own (A387): an
/// unpaired phone's, whose backend reaches nothing, or a paired runtime's,
/// as it launched paired or as a pairing opened Scan or Type it, [opens],
/// which then opens in it once its first frame, Pair with your PC, is
/// drawn.
final class PhoneRoot {
  PhoneRoot._(
    this._runtimes,
    this.backend,
    this._kept, {
    this.runtime,
    this.opens,
  });

  final PhoneRuntimes _runtimes;

  /// What its providers start from of what the device keeps, read as it
  /// was made.
  final List<Override> _kept;

  /// Its backend: its runtime's, else one that reaches nothing.
  final Backend backend;

  /// Its paired runtime; none for an unpaired phone's.
  final PairedRuntime? runtime;

  /// What opens in it once it's drawn: Scan or Type it, as a pairing
  /// opened it; none at a launch, or as a pairing gave way to an unpaired
  /// root.
  final PairScreen? opens;

  /// What its ProviderScope takes beside what every root does.
  List<Override> get overrides => [..._kept, ..._own];

  List<Override> get _own => switch (runtime) {
    final runtime? => [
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
      pairingStartsProvider.overrideWithValue(runtime.start),
      // Once its runtime ended, Pair with your PC, still shown here, opens
      // a pairing in a fresh runtime's root, as an unpaired root does.
      pairingOpensProvider.overrideWithValue(
        (screen) => runtime.ended && _runtimes._opens(screen),
      ),
      pairingLeftProvider.overrideWithValue(() => _runtimes._left(this)),
      pairingRestsProvider.overrideWithValue(() => _runtimes._rests(this)),
    ],
    null => [
      backendProvider.overrideWithValue(backend),
      // No push, no proxy, and none of the root's readers of its backend:
      // nothing outside the phone (A382's map, §4, row 7).
      localhostHostProvider.overrideWithValue(null),
      rootReadsProvider.overrideWithValue(false),
      pairingOpensProvider.overrideWithValue(_runtimes._opens),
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
/// a reset, which ends its runtime at once.
final class PhoneRuntimes extends ChangeNotifier {
  PhoneRuntimes._(
    this._keep,
    this._built,
    this._platform,
    this._starts,
    this._kept,
  );

  /// The roots of the phone on [platform] that keeps [keep], with its
  /// build's address [built], made with [starts], each starting from what
  /// [kept] reads of what the device keeps as it's made: a launch that
  /// finds a token in the keychain builds a paired runtime and starts it;
  /// one that finds none reads the PC kept, to name it, and starts nothing
  /// outside the phone.
  static Future<PhoneRuntimes> launch({
    required TokenKeep keep,
    required Uri? built,
    required TargetPlatform platform,
    PairedStarts? starts,
    Future<List<Override>> Function()? kept,
  }) async {
    final runtimes = PhoneRuntimes._(
      keep,
      built,
      platform,
      starts ?? phoneStarts,
      kept ?? () async => const [],
    );
    if (await _holdsToken(keep)) {
      final runtime = await runtimes._make();
      await runtime.start();
      runtimes._root = PhoneRoot._(
        runtimes,
        runtime.backend,
        await runtimes._kept(),
        runtime: runtime,
      );
    } else {
      runtimes._root = await runtimes._unpaired();
    }
    return runtimes;
  }

  final TokenKeep _keep;
  final Uri? _built;
  final TargetPlatform _platform;
  final PairedStarts _starts;

  /// What each root starts from of what the device keeps, read again as
  /// each is made: one made after the launch, as a pairing's or a reset's,
  /// starts from what the device keeps then, as a search engine you chose
  /// since (live.md; L119).
  final Future<List<Override>> Function() _kept;

  /// The root that shows.
  PhoneRoot get root => _root;
  late PhoneRoot _root;

  /// Whether Scan or Type it is making a runtime to open in.
  var _opening = false;

  static Future<bool> _holdsToken(TokenKeep keep) async {
    try {
      return await keep.read() != null;
    } catch (_) {
      return false;
    }
  }

  Future<PairedRuntime> _make() async {
    final runtime = await PairedRuntime.make(
      keep: _keep,
      built: _built,
      platform: _platform,
      starts: _starts,
    );
    // A reset heard ends it at once: what it reaches outside the phone
    // goes as Pair with your PC fades in, and its root gives way once it
    // rests there.
    void forgot() {
      if (runtime.backend.tokenForgotten.value) unawaited(runtime.end());
    }

    runtime.backend.tokenForgotten.addListener(forgot);
    return runtime;
  }

  /// An unpaired phone's root: the PC kept, read on the phone alone, named
  /// on Pair with your PC.
  Future<PhoneRoot> _unpaired() async {
    PairedPc? kept;
    try {
      kept = await _keep.readPc();
    } catch (_) {
      // A keychain it can't read names none.
    }
    return PhoneRoot._(this, ServerBackend.unpaired(kept: kept), await _kept());
  }

  /// Opens [screen] in a fresh paired runtime's root, as [_open] does,
  /// saying that it does.
  bool _opens(PairScreen screen) {
    unawaited(_open(screen));
    return true;
  }

  /// Opens [screen] in a fresh paired runtime's root, which takes the
  /// place of the one that shows at once, drawing the same: an unpaired
  /// root, or one whose runtime ended, which an unpaired one was to take
  /// the place of.
  Future<void> _open(PairScreen screen) async {
    if (_opening) return;
    if (_root.runtime case final runtime? when !runtime.ended) return;
    _opening = true;
    try {
      final runtime = await _make();
      runtime.backend.standBy(runtime.ways);
      final kept = await _kept();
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

  void _show(PhoneRoot root) {
    _root = root;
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
        child: switch (root.opens) {
          final screen? => _OpensOnceDrawn(screen, child: child),
          null => child,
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
