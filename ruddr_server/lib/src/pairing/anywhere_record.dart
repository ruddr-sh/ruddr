import 'dart:async';

import '../account/cloud_account.dart';
import '../generated/protocol.dart';
import '../serial.dart';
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
/// its home relay with it, so both are told again then. One that fails, as
/// with ruddr.sh unreachable, is logged by the account and told again at
/// the next of these: Anywhere's endpoint and the other ways in go on
/// meanwhile.
final class AnywhereRecord {
  AnywhereRecord({
    required this.account,
    required this.server,
    required this.phones,
    this.keysTaken,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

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

  /// Its keys' tells, each read as its turn comes, one after another, so
  /// the last asked stands.
  final _keys = Serial();
  final _following = <StreamSubscription<Object?>>[];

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
          final signedIn = now != null && now != _signedIn;
          if (now != _signedIn) _moves++;
          _signedIn = now;
          if (!signedIn) return;
          _tellKeys();
          if (_homeRelay case final relay?) {
            unawaited(account.sendHomeRelay(relay));
          }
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
        unawaited(account.sendHomeRelay(relay));
      }),
    );
  }

  /// Stops following, once what it asked was told.
  Future<void> close() async {
    for (final following in _following) {
      await following.cancel();
    }
    await _keys.idle;
  }

  /// Tells ruddr.sh the keys as they stand once its turn comes, a phone's
  /// that isn't an EndpointId left out, logged, as the relays could take
  /// none of them with it; and [keysTaken] once it took them, unless the
  /// machine signed out or in again meanwhile.
  void _tellKeys() {
    final under = _moves;
    unawaited(
      _keys.run(() async {
        final List<String> named;
        try {
          named = await phones();
        } on Object catch (error) {
          _log('the paired phones\' keys couldn\'t be read: $error');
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
        final took = await account.sendKeys(
          server: EndpointKey.hexOf(server)!,
          phones: phonesHex,
        );
        if (took && under == _moves) keysTaken?.call();
      }),
    );
  }
}
