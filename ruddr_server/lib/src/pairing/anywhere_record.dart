import 'dart:async';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;

import '../account/cloud_account.dart';
import '../generated/protocol.dart';
import '../said_duration.dart';
import '../serial.dart';
import 'anywhere_endpoint.dart';
import 'endpoint_key.dart';

/// What ruddr.sh keeps of this machine for Anywhere (S480; anywhere.md,
/// What ruddr.sh does), as the server tells it through its account
/// ([CloudAccount]), whose credential each call carries:
///
/// - **Its keys,** whole: the server's EndpointId ([server]) and its paired
///   phones' ([phones]), which the relays admit while its plan holds. Told
///   at each sign-in, as the server starts signed in, and at each claim
///   and each reset ([follow]); each time ruddr.sh takes them under the
///   sign-in they were told for, [keysTaken] is told, as Anywhere's
///   endpoint dials its relays from then on.
/// - **Its home relay,** as Anywhere's endpoint takes another
///   ([followRelays]), and again at each sign-in: what a phone's lookup
///   finds.
///
/// A sign-in on ruddr.sh replaces the machine's record there, its keys and
/// its home relay with it, so both are told again then, and so is each as
/// the server starts signed in. Each is told until ruddr.sh takes it
/// (S633): one it didn't, as with ruddr.sh out of reach, is logged by the
/// account and told again by itself, as it stands then, after a minute,
/// then five, then every fifteen ([tries]), until ruddr.sh takes it. A
/// newer one takes the place of the one waiting. A try that comes due while
/// the account holds no Anywhere tells nothing, and waits for the next; a
/// sign-out, or another sign-in, which tells both afresh, ends the wait.
/// Anywhere's endpoint and the other ways in go on meanwhile.
final class AnywhereRecord {
  AnywhereRecord({
    required this.account,
    required this.server,
    required this.phones,
    this.keysTaken,
    void Function(String message)? log,
    Timer Function(Duration after, void Function() then)? timer,
  }) : _log = log ?? ((_) {}),
       _timer = timer ?? Timer.new;

  /// How long after a try that left something untold it's told again: after
  /// the first, the second and the third in a row, and the third's after each
  /// one more, as Anywhere's endpoint tries its relays again.
  static const tries = AnywhereEndpoint.tries;

  /// The machine's account, which tells ruddr.sh.
  final CloudAccount account;

  /// The server's EndpointId, as endpointIdOf writes it.
  final String server;

  /// The paired phones' EndpointIds now, as endpointIdOf writes them
  /// (Pairing.phoneEndpointIds).
  final Future<List<String>> Function() phones;

  /// Told each time ruddr.sh took the keys under the sign-in they were
  /// told for (AnywhereEndpoint.keysTaken); none unless given.
  final void Function()? keysTaken;

  final void Function(String message) _log;
  final Timer Function(Duration after, void Function() then) _timer;

  /// Its keys' tells, each read as its turn comes, one after another, so
  /// the last asked stands.
  final _keys = Serial('anywhere keys');
  final _following = <StreamSubscription<Object?>>[];

  /// What ruddr.sh didn't take when it was last told, and is told again.
  final _untold = <_Told>{};

  /// The next try of what's [_untold], while one is due.
  Timer? _again;

  /// How many tries in a row, the first tell among them, left something
  /// untold.
  var _missed = 0;

  /// Whether the machine's account holds Anywhere, as [follow] read it last.
  var _holdsAnywhere = false;

  var _closed = false;

  /// The account the machine is signed in to, as [follow] read it last;
  /// null while it isn't.
  String? _signedIn;

  /// How many sign-ins and sign-outs [follow] read: keys told under one
  /// that a later one followed tell [keysTaken] nothing.
  var _moves = 0;

  /// The home relay Anywhere's endpoint took last; null before it took
  /// one.
  String? _homeRelay;

  /// Tells ruddr.sh as [accountWatch], the machine's account as the server
  /// watches it, says the machine signed in, from where it stands now, and
  /// as [pairings], each claim and each reset, says the paired phones
  /// changed.
  void follow({
    required Stream<RuddrAccount> accountWatch,
    required Stream<void> pairings,
  }) {
    _following
      ..add(
        accountWatch.listen((read) {
          final now = read.stage == RuddrAccountStage.signedIn
              ? read.account?.uuid
              : null;
          _holdsAnywhere =
              now != null && read.plan == MachinePlanName.anywhere.name;
          final signedIn = now != null && now != _signedIn;
          if (now != _signedIn) {
            _moves++;
            _waitsNoMore();
          }
          _signedIn = now;
          if (!signedIn) return;
          _tellKeys();
          _tellHomeRelay();
        }),
      )
      ..add(pairings.listen((_) => _tellKeys()));
  }

  /// Tells ruddr.sh each home relay [relays], Anywhere's endpoint's, gives
  /// (AnywhereEndpoint.homeRelays).
  void followRelays(Stream<String> relays) {
    _following.add(
      relays.listen((relay) {
        _homeRelay = relay;
        _tellHomeRelay();
      }),
    );
  }

  /// Stops following, and trying again, once what it asked was told.
  Future<void> close() async {
    _closed = true;
    _waitsNoMore();
    for (final following in _following) {
      await following.cancel();
    }
    await _keys.idle;
  }

  /// Tells ruddr.sh the keys as they stand once its turn comes, a phone's
  /// that isn't an EndpointId left out, logged, as the relays could take
  /// none of them with it; and [keysTaken] once it took them, unless the
  /// machine signed out or in again meanwhile. Keys it didn't take are
  /// told again ([_came]), and so are those whose phones couldn't be read.
  void _tellKeys() {
    final under = _moves;
    unawaited(
      _keys.run(() async {
        final List<String> named;
        try {
          named = await phones();
        } on Object catch (error) {
          _log('the paired phones\' keys couldn\'t be read: $error');
          _came(_Told.keys, Told.notNow, under: under);
          return;
        }
        final phonesHex = <String>[];
        for (final phone in named) {
          if (EndpointKey.hexOf(phone) case final hex?) {
            phonesHex.add(hex);
          } else {
            _log(
              'a paired phone\'s key is no EndpointId: ruddr.sh isn\'t told it',
            );
          }
        }
        final told = await account.sendKeys(
          server: EndpointKey.hexOf(server)!,
          phones: phonesHex,
        );
        if (told == Told.taken && under == _moves) keysTaken?.call();
        _came(_Told.keys, told, under: under);
      }),
    );
  }

  /// Tells ruddr.sh the home relay Anywhere's endpoint took last, where it
  /// took one; told again while ruddr.sh didn't take it ([_came]).
  void _tellHomeRelay() {
    final relay = _homeRelay;
    if (relay == null) return;
    final under = _moves;
    unawaited(
      account.sendHomeRelay(relay).then((told) {
        // A newer one was asked after it, and what came of that stands.
        if (relay != _homeRelay) return;
        _came(_Told.homeRelay, told, under: under);
      }),
    );
  }

  /// Takes [told], what came of telling [what] under the sign-in [under]:
  /// what ruddr.sh didn't take now waits for its next try, timed as the next
  /// of [tries] where none is due; what it took, or refused, waits no more.
  /// Nothing, under a sign-in another followed, nor once it's closed.
  void _came(_Told what, Told told, {required int under}) {
    if (_closed || under != _moves) return;
    if (told != Told.notNow) {
      _untold.remove(what);
      if (_untold.isEmpty) _waitsNoMore();
      return;
    }
    _untold.add(what);
    if (_again != null) return;
    final after = _tryAgain();
    _log(
      'ruddr.sh didn\'t take ${what.said}: it\'s told again in '
      '${saidDuration(after)}',
    );
  }

  /// Times the next try of what's [_untold], after the next of [tries],
  /// which it gives: it tells each as it stands then, while the account
  /// holds Anywhere, and tells nothing while it doesn't, timing the one
  /// after.
  Duration _tryAgain() {
    _missed++;
    final after = tries[(_missed < tries.length ? _missed : tries.length) - 1];
    _again = _timer(after, () {
      _again = null;
      if (_closed || _untold.isEmpty) return;
      if (!_holdsAnywhere) {
        _tryAgain();
        return;
      }
      for (final told in _untold.toList()) {
        switch (told) {
          case _Told.keys:
            _tellKeys();
          case _Told.homeRelay:
            _tellHomeRelay();
        }
      }
    });
    return after;
  }

  /// Ends the wait for the next try: nothing is untold any more.
  void _waitsNoMore() {
    _again?.cancel();
    _again = null;
    _untold.clear();
    _missed = 0;
  }
}

/// What Anywhere's record tells ruddr.sh, as its log says it.
enum _Told {
  keys('its keys'),
  homeRelay('its home relay');

  const _Told(this.said);

  final String said;
}
