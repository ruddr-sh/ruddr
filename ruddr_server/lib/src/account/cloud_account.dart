import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

import '../generated/protocol.dart';
import '../kept_then_told.dart';
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../whole_file.dart';
import 'browser_asks.dart';

/// This machine's Ruddr account (S418; payments.md, Signing in and the plan):
/// its sign-in through its owner's browser, and what it keeps of what the
/// account holds, as Ruddr's cloud says it in plain (S576).
///
/// - **Signing in** ([signIn]) asks Ruddr's cloud for a sign-in of this
///   machine ([machineId], [name]), whose link the app opens and shows to
///   copy. The server then collects it with its secret, as often as
///   [collects] says, until the browser finished it, or the app cancelled
///   it ([cancel]); it ends, signed out, as its link ends, whatever the
///   cloud answered. Nothing listens on a port.
/// - **What it keeps,** once collected: the credential it calls the cloud with,
///   the account's email and what the account holds, in its file in [folder]
///   ([fileName]), the folder and the file readable by you alone. The credential reaches the
///   cloud's `machine` calls and an admin's two of `feedback` alone: it is
///   never logged, nor in a command line, nor in what the app reads ([watch]);
///   nor is the secret. A failure is logged by its kind alone, never by what
///   the cloud answered.
/// - **Whose account it is and what it holds,** its email, and its plan with
///   its end, are asked of the cloud in one call (`machine.account`) right
///   after signing in, then [renewEvery] after the last ask that went
///   through; one that failed, as with the cloud unreachable, is tried again
///   [retryAfter] later. The plan is kept until its end, then dropped,
///   whatever the cloud is doing, and an ask that answers none, as while the
///   account holds nothing, leaves none. The email stays all the while the
///   machine is signed in, a plan or none (S678). A file a server from
///   before S678 wrote keeps no email of its own: it's asked at once as the
///   server starts, what that file held standing meanwhile, with the email
///   in it.
/// - **Signing out** ([signOut]) tells the cloud, then forgets the credential
///   and what the account holds, even when the cloud can't be reached. A
///   renewal the cloud refuses the credential for forgets them too, as the
///   cloud says to sign in again, and so does any call of the cloud's that
///   carries it.
/// - **The plan** its account holds (S419; payments.md, Your plan, in the app),
///   as the app's R reads it, is never kept in the file. One read that failed
///   leaves the last, until the next; one asked before another already shown
///   is dropped. [siteLink] gives a link to the site signed in, and a sign-in
///   may start for a plan's checkout.
/// - **One read of the account** ([_readAccount]; S891; payments.md, *What the
///   R shows, your server holds*), whoever asks: a renewal, the server as it
///   starts, the R as it opens ([readPlan]), your return to the window with no
///   plan held ([cameToFront]), a checkout's look that finds a plan. What the
///   account holds is asked and kept, then its plan, shown only once what's
///   held says the same. So a plan the R shows is one all the server holds by,
///   and one that ended is held no more as the R says so.
/// - **What holds by it** hears each change from [watch]: Anywhere's endpoint
///   (AnywhereEndpoint.follow), Anywhere's record, which tells ruddr.sh the
///   keys and the home relay (AnywhereRecord), and every app; a pairing
///   ticket reads it as it's made ([sendPairingTicket]). A push asks the
///   cloud, which checks the plan itself.
/// - **A checkout** started from this machine (A438; payments.md, The
///   paywall), by a sign-in for a plan once collected, or a link to the
///   checkout signed in, is looked for: what the account holds is asked, as
///   often as [looks] says, until it holds a plan, for [lookFor] at most, and
///   its plan read once it does, so the app turns into your plan by itself,
///   and Anywhere's endpoint binds, with no day's wait for the next renewal.
///   A look asks `machine.account` alone, which reads the cloud's own
///   records; the plan, which asks the seller, waits for a plan to hold, and
///   the looks go on until it's read. When it started is kept in the file,
///   so a server that starts again meanwhile goes on looking (S784).
/// - **What waits on your browser** (S784), a sign-in or a checkout, is
///   asked less often after its first minutes, as most of what a crowd's
///   machines ask is of ones left there ([BrowserAsks]); and at once as
///   Ruddr comes to the front ([readPlan]), so that whoever comes back from
///   the browser never waits.
/// - **Anywhere's price** by the month ([price]; A438), which the app's
///   offer shows: the cloud's `plans.prices`, which takes no account, kept
///   [priceKeptFor] once read.
/// - **A push** through Ruddr's relay ([push], S449) goes with its
///   credential, as the calls' pushes ask.
/// - **The agents' answers people reported** ([answerReports],
///   [removeAnswerReport]; S652) are read and deleted with its credential,
///   which the cloud takes from an account on its admin list alone.
/// - **What Anywhere tells the cloud** (S480; anywhere.md, What ruddr.sh
///   does), each with the credential, while signed in, one after another
///   in the order asked, so the last of each stands: the machine's keys
///   ([sendKeys]), its home relay ([sendHomeRelay]) and a pairing ticket
///   ([sendPairingTicket]). One that fails is logged by its kind, and none
///   is tried again here: the keys and the home relay say what came of
///   them ([Told]), and Anywhere's record tells them again until they're
///   taken (S633; AnywhereRecord).
///
/// Where the machine stands changes at once, and the app's [watch] tells
/// it then; nothing waits on the cloud to change it. What the cloud answers
/// is taken only while the machine stands where it asked from: an answer
/// to a sign-in cancelled or ended since, or to a credential forgotten
/// since, is dropped. The file is written one write after another, each
/// writing where the machine stands as it runs. The desk is never gated by
/// what the account holds (go-to-market/p1 A; payments.md: "An ended plan
/// stops those, never the desk"): Anywhere's endpoint alone follows it,
/// running while it's Anywhere (S479; AnywhereEndpoint).
final class CloudAccount {
  CloudAccount({
    required this.client,
    required this.folder,
    required this.machineId,
    required this.name,
    Random? random,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    this.collects = const AskPace(
      every: Duration(seconds: 3),
      atFirst: Duration(minutes: 2),
      later: Duration(seconds: 15),
    ),
    this.renewEvery = const Duration(days: 1),
    this.retryAfter = const Duration(hours: 1),
    this.looks = const AskPace(
      every: Duration(seconds: 5),
      atFirst: Duration(minutes: 3),
      later: Duration(seconds: 30),
    ),
    this.lookFor = const Duration(minutes: 30),
    this.frontEvery = const Duration(minutes: 1),
    this.priceKeptFor = const Duration(hours: 1),
    void Function(String message)? log,
  }) : _random = random ?? Random.secure(),
       _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {});

  /// Ruddr's cloud's client, at the address ThisMachine.cloud names.
  final cloud.Client client;

  /// The folder its file is kept in, in the server's data folder.
  final String folder;

  /// This machine's id for the cloud (MachineId.read); null when it
  /// couldn't be read, which no sign-in starts without.
  final Future<String?> Function() machineId;

  /// This machine's name, as the network knows it (ThisMachine.host),
  /// which the sign-in's page shows.
  final String name;

  /// How often the server collects its sign-in, from its start.
  final AskPace collects;

  /// How long after a renewal that went through the next is due.
  final Duration renewEvery;

  /// How long after a renewal that failed it's tried again.
  final Duration retryAfter;

  /// How often the plan a checkout buys is looked for, from its start.
  final AskPace looks;

  /// How long a checkout is looked for, from its start, at most.
  final Duration lookFor;

  /// How long after your return asked of the account the next one's ask may
  /// go ([cameToFront]).
  final Duration frontEvery;

  /// How long Anywhere's price is kept once read, before it's read again.
  final Duration priceKeptFor;

  final Random _random;
  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// The file the credential and what the account holds are kept in, in
  /// [folder].
  static const fileName = 'account.json';

  String get _file => '$folder/$fileName';

  /// The file's writes, one after another.
  final _writes = Serial('account');
  final _changes = StreamController<RuddrAccount>.broadcast();
  _Stage _stage = const _SignedOut();
  RuddrAccount _shown = const _SignedOut().wire;
  final _timers = <Timer>[];
  Future<String>? _starting;

  /// The credentials whose renewal is under way, what the account holds,
  /// then its plan: one at a time for each.
  final _renewing = <String>{};

  /// What Anywhere tells the cloud, one after another (S480).
  final _tells = Serial('account tells');

  /// What the cloud is asked until your browser is done with it: the
  /// sign-in under way, or, signed in, the checkout looked for, [_waited],
  /// as where the machine stands names it ([_enter]).
  BrowserAsks? _asks;
  Object? _waited;

  /// Anywhere's price as last read, and when; the read under way.
  ({RuddrPrice price, DateTime at})? _price;
  Future<RuddrPrice?>? _pricing;

  /// How many asks of what the account holds were asked, and which of them
  /// was kept last.
  var _heldAsks = 0;
  var _heldKept = 0;

  /// How many plan reads were asked, and which of them was shown last.
  var _planAsks = 0;
  var _planShown = 0;

  /// When your last return asked of the account ([cameToFront]), and the ask
  /// that waits for [frontEvery] from it.
  DateTime? _frontAsked;
  Timer? _frontNext;
  var _closed = false;

  /// Reads what was kept, as the server starts: the account signed in, its
  /// email, what it holds kept until its end, and its renewal due as it was,
  /// or now when that's past, or when a server from before S678 wrote the
  /// file; the account read then, or now when its renewal isn't due, without
  /// waiting for it. With nothing kept, it's signed out.
  Future<void> start() async {
    final kept = await _readKept();
    if (kept == null) return;
    _enter(
      _SignedIn(
        credential: kept.credential,
        account: kept.account,
        email: kept.email,
        holds: _untilItsEnd(kept.holds),
        renewAt: kept.renewAt,
        plan: null,
        checkout: switch (kept.checkoutAt) {
          final at? when _now().isBefore(at.add(lookFor)) => _Checkout(at),
          _ => null,
        },
      ),
    );
    if (kept.renewAt.isAfter(_now())) unawaited(readPlan());
    await written;
  }

  /// Done once its file holds where the machine stands now.
  Future<void> get written => _writes.idle;

  /// Where the machine stands now, then again at each change.
  Stream<RuddrAccount> watch() =>
      keptThenTold(snapshot: () => _shown, told: [_changes.stream]);

  /// Starts signing the machine in, as the app asks: the link its browser
  /// opens, which [watch] gives too, with when it ends. With [plan] and
  /// [cycle], as the paywall's Start asks, the site goes on from the
  /// account to that plan's checkout; without, it's a plain sign-in. A
  /// sign-in under way gives its own link again.
  ///
  /// Throws [AgentException]: `invalid` for a plan or a cycle this server
  /// doesn't know, while it's signed in, or when the cloud refused it, in
  /// its words; `unavailable` when the machine's id couldn't be read, or
  /// the cloud couldn't be reached.
  Future<String> signIn({
    cloud.MachinePlanName? plan,
    cloud.MachinePlanCycle? cycle,
  }) async {
    final wanted = _planOf(plan);
    final every = _cycleOf(cycle);
    switch (_stage) {
      case _SigningIn(:final link):
        return link;
      case _SignedIn():
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$yourPc is signed in already: sign out first',
        );
      case _SignedOut():
        return _starting ??= _start(
          plan: wanted,
          cycle: every,
        ).whenComplete(() => _starting = null);
    }
  }

  Future<String> _start({
    required cloud.Plan? plan,
    required cloud.BillingCycle? cycle,
  }) async {
    final id = await machineId();
    if (id == null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: '$yourPc couldn\'t be identified, so it can\'t sign in',
      );
    }
    final cloud.MachineSignInStarted started;
    try {
      started = await client.machineSignIn.start(
        machineId: id,
        name: name,
        plan: plan,
        cycle: cycle,
      );
    } on cloud.MachineSignInRefused catch (refused) {
      _log('the cloud refused the sign-in: ${refused.reason.name}');
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: _wordsOf(refused.reason),
      );
    } on Object catch (error) {
      _log('a sign-in couldn\'t start: ${_why(error)}');
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Ruddr\'s cloud can\'t be reached: try again',
      );
    }
    _enter(
      _SigningIn(
        link: started.link,
        endsAt: started.endsAt,
        secret: started.secret,
        forPlan: plan != null,
      ),
    );
    return started.link;
  }

  /// Cancels the sign-in under way, as the app asks: the machine is signed
  /// out, and nothing is kept. Nothing happens while none is.
  Future<void> cancel() async {
    if (_stage is _SigningIn) {
      _log('the sign-in was cancelled');
      _enter(const _SignedOut());
    }
  }

  /// Signs the machine out, as the app asks: the cloud is told, then the
  /// credential and what the account holds are forgotten, even when it
  /// can't be reached.
  /// A sign-in under way is cancelled. Nothing happens while signed out.
  Future<void> signOut() async {
    switch (_stage) {
      case _SignedOut():
        return;
      case _SigningIn():
        await cancel();
      case _SignedIn(:final credential):
        try {
          await client.machine.signOut(credential: credential);
        } on cloud.MachineCredentialRefused {
          // The cloud knew it no more: signed out there already.
        } on Object catch (error) {
          _log(
            'Ruddr\'s cloud couldn\'t be told of the sign-out '
            '(${_why(error)}): the machine forgets its sign-in all the same',
          );
        }
        await _forget(credential, 'signed out');
    }
  }

  /// Reads the account again, as the app asks once its R opens: [watch] tells
  /// what it holds and its plan once read ([_readAccount]). While a sign-in is
  /// under way, or a checkout looked for, it's collected, or looked for, at
  /// once (S784; [BrowserAsks.atFront]). Nothing happens while it's signed
  /// out; a read that failed is logged, and leaves all as it was.
  Future<void> readPlan() async {
    if (_asks case final asks?) return asks.atFront();
    if (_stage case final _SignedIn asked) await _readNow(asked);
  }

  /// Has the cloud asked as you come back to Ruddr: of what waits on your
  /// browser, a sign-in or a checkout, at once, as [readPlan] does; else, while
  /// no plan is held, of the account, since a gift, the site or a card that
  /// took its time may have brought one (S891), [frontEvery] after your last
  /// return's ask at the soonest: one that comes before is asked then, never
  /// dropped. Nothing is asked while a plan is held, nor while signed out.
  Future<void> cameToFront() async {
    if (_asks case final asks?) return asks.atFront();
    final asked = _unheld;
    if (asked == null) return;
    final now = _now();
    final soonest = _frontAsked?.add(frontEvery);
    if (soonest == null || !now.isBefore(soonest)) {
      _frontAsked = now;
      return _readNow(asked);
    }
    _frontNext ??= _timer(soonest.difference(now), () {
      _frontNext = null;
      if (_unheld case final asked? when _asks == null) {
        _frontAsked = _now();
        unawaited(_readNow(asked));
      }
    });
  }

  /// Where the machine stands while it's signed in with no plan held; null
  /// otherwise.
  _SignedIn? get _unheld => switch (_stage) {
    final _SignedIn signedIn when signedIn.holds == null => signedIn,
    _ => null,
  };

  /// Anywhere's price by the month, as ruddr.sh sells it (A438; payments.md,
  /// The paywall), for the app's offer: the cloud's `plans.prices`, which
  /// takes no account, kept [priceKeptFor] once read, then read again as
  /// it's asked; one read under way answers every ask meanwhile. When it
  /// can't be read, the last one read, or none while none was, logged by
  /// its kind.
  Future<RuddrPrice?> price() {
    if (_price case (
      :final price,
      :final at,
    ) when _now().isBefore(at.add(priceKeptFor))) {
      return Future.value(price);
    }
    return _pricing ??= _readPrice().whenComplete(() => _pricing = null);
  }

  Future<RuddrPrice?> _readPrice() async {
    try {
      final prices = await client.plans.prices();
      for (final price in prices) {
        if (price.plan == cloud.Plan.anywhere &&
            price.cycle == cloud.BillingCycle.monthly) {
          final read = RuddrPrice(
            amount: price.amount,
            currency: price.currency,
          );
          _price = (price: read, at: _now());
          return read;
        }
      }
      _log('Ruddr\'s cloud gave no price for Anywhere by the month');
    } on Object catch (error) {
      _log('Anywhere\'s price couldn\'t be read now: ${_why(error)}');
    }
    return _price?.price;
  }

  /// A link to the site's [page], which opens it once, signed in as the
  /// account, as the app's Manage your plan, Update card and Renew ask:
  /// its plan's page, or the checkout, for [plan] each [cycle], which is
  /// then looked for. It's never logged.
  ///
  /// Throws [AgentException]: `invalid` for a plan or a cycle this server
  /// doesn't know, while it isn't signed in, or when the cloud refused the
  /// credential, signed out; `unavailable` when the cloud couldn't be
  /// reached.
  Future<String> siteLink(
    cloud.SiteLinkPage page, {
    cloud.MachinePlanName? plan,
    cloud.MachinePlanCycle? cycle,
  }) async {
    final wanted = _planOf(plan);
    final every = _cycleOf(cycle);
    final credential = _credentialNow();
    try {
      final link = await client.machine.siteLink(
        credential: credential,
        page: page,
        plan: wanted,
        cycle: every,
      );
      // Not once it signed out meanwhile.
      if (page == cloud.SiteLinkPage.checkout) {
        if (_heldNow(credential) case final now?) {
          _enter(now.copy(checkout: _started()));
          // Kept before your browser opens it, so that no restart from then
          // on forgets it.
          await written;
        }
      }
      return link;
    } on cloud.MachineCredentialRefused {
      await _forget(credential, _noLongerKnown);
      throw _signInAgain();
    } on Object catch (error) {
      _log('a link to the site couldn\'t be made: ${_why(error)}');
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Ruddr\'s cloud can\'t be reached: try again',
      );
    }
  }

  /// Pushes [note], sealed to its phone's key, to the phone whose FCM token
  /// is [token], through Ruddr's relay (S449; SPEC §24), as the calls'
  /// pushes ask: what the cloud says came of it. Neither the token nor the
  /// note is logged. [kind] is how the relay sends it on to an iPhone
  /// (S551, S557): a call's as an alert, whose Notification Service
  /// Extension opens its note into what it shows, and its gone in the
  /// background, which shows nothing.
  ///
  /// Throws [AgentException]: `invalid` while it isn't signed in, or when
  /// the cloud refused the credential, signed out; `unavailable` when the
  /// cloud couldn't be reached.
  Future<cloud.PushAnswer> push(
    String token,
    String note,
    cloud.PushKind kind,
  ) async {
    final credential = _credentialNow();
    try {
      return await client.machine.push(
        credential: credential,
        token: token,
        note: note,
        kind: kind,
      );
    } on cloud.MachineCredentialRefused {
      await _forget(credential, _noLongerKnown);
      throw _signInAgain();
    } on Object catch (error) {
      _log('a push couldn\'t go through the relay: ${_why(error)}');
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Ruddr\'s cloud can\'t be reached: try again',
      );
    }
  }

  /// The agents' answers people reported that ruddr.sh keeps (S652;
  /// feedback.md, How it travels), 50 at most, the newest day first: from
  /// the first, or past [after], the one before's `next`. Nothing of them is
  /// logged.
  ///
  /// Throws [AgentException]: `invalid` while it isn't signed in,
  /// `unauthorized` when its account isn't on ruddr.sh's admin list, and
  /// `unavailable` when ruddr.sh couldn't be reached.
  Future<cloud.AdminAnswerReports> answerReports({
    cloud.AdminAnswerReportsAfter? after,
  }) => _asAdmin(
    (credential) =>
        client.feedback.reports(credential: credential, after: after),
    failing: 'the reports couldn\'t be read',
  );

  /// Deletes the report [id] at ruddr.sh, for good (S652); one it keeps no
  /// more is no error.
  ///
  /// Throws [AgentException] as [answerReports] does.
  Future<void> removeAnswerReport(cloud.UuidValue id) => _asAdmin(
    (credential) =>
        client.feedback.removeReport(credential: credential, id: id),
    failing: 'a report couldn\'t be removed',
  );

  /// [call]'s answer, with the credential the machine holds, for a call the
  /// cloud takes from an admin's machine alone; [failing] is what the log
  /// says of one that failed, before why. A refusal forgets nothing: the
  /// cloud refuses an account that isn't an admin's as it does a credential
  /// it no longer knows, which the next renewal tells.
  Future<T> _asAdmin<T>(
    Future<T> Function(String credential) call, {
    required String failing,
  }) async {
    final credential = _credentialNow();
    try {
      return await call(credential);
    } on cloud.AdminAnswerReportsRefused catch (refused) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message: switch (refused.reason) {
          cloud.AdminAnswerReportsRefusal.notAnAdmin =>
            'only an admin of ruddr.sh can read the reports',
          cloud.AdminAnswerReportsRefusal.unknown =>
            'ruddr.sh refused this. Update Ruddr, then try again',
        },
      );
    } on Object catch (error) {
      _log('$failing: ${_why(error)}');
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Ruddr\'s cloud can\'t be reached: try again',
      );
    }
  }

  /// Tells the cloud the machine's keys, whole (S480; anywhere.md, What
  /// ruddr.sh does): [server], its Anywhere endpoint's EndpointId, and
  /// [phones], its paired phones', each as 64 lowercase hex characters,
  /// which the relays admit while its account holds Anywhere. What came
  /// of it ([Told]): [Told.refused] while it isn't signed in, when nothing
  /// is sent.
  Future<Told> sendKeys({
    required String server,
    required List<String> phones,
  }) => _tell(
    'its keys',
    (credential) async {
      await client.machine.setKeys(
        credential: credential,
        server: server,
        phones: phones,
      );
      return Told.taken;
    },
    failed: Told.notNow,
  ).then((told) => told ?? Told.refused);

  /// Tells the cloud the machine's home relay, [url], as Anywhere's
  /// endpoint took it (S480): what a phone's lookup finds. What came of
  /// it ([Told]): [Told.refused] while it isn't signed in, when nothing is
  /// sent. The cloud takes its own relays alone: one it refuses is no relay
  /// of its yet, as every one is until they're deployed, and is logged,
  /// [Told.refused] too.
  Future<Told> sendHomeRelay(String url) => _tell(
    'its home relay',
    (
      credential,
    ) async {
      try {
        await client.machine.setHomeRelay(credential: credential, url: url);
        return Told.taken;
      } on cloud.HomeRelayRefused {
        _log('Ruddr\'s cloud holds no relay at $url yet: it isn\'t told it');
        return Told.refused;
      }
    },
    failed: Told.notNow,
  ).then((told) => told ?? Told.refused);

  /// A pairing ticket for a code's QR (S480; anywhere.md, How the two meet):
  /// while the machine's account holds Anywhere, 16 random bytes, as 22
  /// base64url characters with no padding, sent to the cloud in place of the
  /// one before, the ticket once the cloud took it. Null when it didn't, as
  /// while its account holds Anywhere no more there, and when it couldn't be
  /// reached. Without Anywhere, none is made: null at once, never behind what's
  /// told before it, so a code on your Wi-Fi never waits on the cloud.
  Future<String?> sendPairingTicket() {
    if (!_holdsAnywhere) return Future.value();
    return _tell<String?>('a pairing ticket', (credential) async {
      // It may have gone while what came before was told.
      if (!_holdsAnywhere) return null;
      final ticket = base64Url
          .encode([for (var i = 0; i < 16; i++) _random.nextInt(256)])
          .replaceAll('=', '');
      final took = await client.machine.setPairingTicket(
        credential: credential,
        ticket: ticket,
      );
      return took ? ticket : null;
    });
  }

  /// Whether the machine's account holds Anywhere, as the cloud last said.
  bool get _holdsAnywhere => switch (_stage) {
    _SignedIn(:final holds?) => holds.plan == cloud.MachinePlanName.anywhere,
    _ => false,
  };

  /// [call]'s answer, with the credential the machine holds as its turn
  /// comes, after every tell asked before it; null while it isn't signed
  /// in, or the cloud refused the credential, which forgets the sign-in, or
  /// the machine no longer holds it as the call fails. When it fails while
  /// it does, logged as telling [what], [failed].
  Future<T?> _tell<T>(
    String what,
    Future<T> Function(String credential) call, {
    T? failed,
  }) => _tells.run(() async {
    final String credential;
    switch (_stage) {
      case _SignedIn(credential: final held):
        credential = held;
      case _SignedOut() || _SigningIn():
        return null;
    }
    try {
      return await call(credential);
    } on cloud.MachineCredentialRefused {
      await _forget(credential, _noLongerKnown);
    } on Object catch (error) {
      if (_heldNow(credential) != null) {
        _log('Ruddr\'s cloud couldn\'t be told $what now: ${_why(error)}');
        return failed;
      }
    }
    return null;
  });

  /// Stops its timers and its client, and ends every [watch].
  Future<void> close() async {
    _closed = true;
    _cancelTimers();
    _frontNext?.cancel();
    _asks?.stop();
    await _writes.idle;
    client.close();
    await _changes.close();
  }

  /// Makes [stage] where the machine stands, at once: its timers set for
  /// it, its file written as it stands, and the app told when what it reads
  /// changed.
  void _enter(_Stage stage) {
    if (_closed) return;
    final before = _stage;
    _stage = stage;
    _cancelTimers();
    _askOf(stage);
    switch (stage) {
      case _SignedOut():
        break;
      case final _SigningIn signingIn:
        _at(signingIn.endsAt, () => _ends(signingIn));
      case final _SignedIn signedIn:
        _at(signedIn.renewAt, _renew);
        if (signedIn.holds case final holds?) {
          _at(holds.until, () => _holdingEnds(holds));
        }
    }
    if (!identical(stage, before)) unawaited(_write());
    final wire = stage.wire;
    if (wire.toString() != _shown.toString()) {
      _shown = wire;
      _changes.add(wire);
    }
  }

  /// Runs [work] at [at], or at once when that's past.
  void _at(DateTime at, FutureOr<void> Function() work) {
    final after = at.difference(_now());
    _timers.add(
      _timer(after.isNegative ? Duration.zero : after, () {
        unawaited(
          Future.sync(work).catchError((Object error) {
            _log('the account\'s work failed: ${_why(error)}');
          }),
        );
      }),
    );
  }

  void _cancelTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  /// Ends [signingIn] as its link ends, unfinished, when it's still under
  /// way.
  void _ends(_SigningIn signingIn) {
    if (!identical(_stage, signingIn)) return;
    _log('the sign-in\'s link ended unfinished');
    _enter(const _SignedOut());
  }

  /// Has the cloud asked of what [stage] waits on your browser for, its
  /// sign-in or its checkout, and of nothing else: one asked of already goes
  /// on as it was, as a checkout does through a renewal.
  void _askOf(_Stage stage) {
    final waited = switch (stage) {
      _SignedOut() => null,
      _SigningIn() => stage,
      _SignedIn(:final checkout) => checkout,
    };
    if (identical(waited, _waited)) return;
    _asks?.stop();
    _waited = waited;
    _asks = switch (stage) {
      final _SigningIn signingIn => BrowserAsks(
        ({required atFront}) => _collect(signingIn),
        pace: collects,
        since: _now(),
        now: _now,
        timer: _timer,
      ),
      _SignedIn(:final credential, :final checkout?) => BrowserAsks(
        ({required atFront}) => _look(credential, checkout, atFront: atFront),
        pace: looks,
        since: checkout.startedAt,
        now: _now,
        timer: _timer,
      ),
      _ => null,
    };
  }

  /// Collects [signingIn]: not yet, until its browser finished it; then
  /// keeps its credential, signed in, and asks what the account holds at
  /// once. One the cloud knows no more ends, signed out. Whether the cloud
  /// answered: one whose collect failed is collected again, until its link
  /// ends.
  Future<bool> _collect(_SigningIn signingIn) async {
    final cloud.MachineSignInCollected? collected;
    try {
      collected = await client.machineSignIn.collect(secret: signingIn.secret);
    } on Object catch (error) {
      if (identical(_stage, signingIn)) {
        _log('the sign-in couldn\'t be collected now: ${_why(error)}');
      }
      return false;
    }
    if (!identical(_stage, signingIn)) return true;
    switch (collected) {
      case null:
        _log('the sign-in ended unfinished');
        _enter(const _SignedOut());
      case cloud.MachineSignInCollected(
        finished: true,
        :final credential?,
        :final account?,
      ):
        _log('signed in to Ruddr\'s account ${account.uuid}');
        _enter(
          _SignedIn(
            credential: credential,
            account: account,
            email: null,
            holds: null,
            renewAt: _now(),
            plan: null,
            // Its site goes on to the checkout once signed in.
            checkout: signingIn.forPlan ? _started() : null,
          ),
        );
      case cloud.MachineSignInCollected():
        break;
    }
    return true;
  }

  /// Renews the account of the machine signed in, as its renewal comes due
  /// ([_readAccount]), then has the next one due: [renewEvery] from then, or
  /// [retryAfter] when what it holds couldn't be read. Nothing happens while
  /// it isn't signed in, nor while its credential's renewal is under way,
  /// which is its only one; another credential's, as after signing out and in
  /// again, goes on beside it.
  void _renew() {
    final asked = _stage;
    if (asked is! _SignedIn || !_renewing.add(asked.credential)) return;
    unawaited(
      _readNow(
        asked,
        renews: true,
      ).whenComplete(() => _renewing.remove(asked.credential)),
    );
  }

  /// Reads [asked]'s account ([_readAccount]), and, once what it holds was
  /// read, has the next renewal due [renewEvery] from now, whoever asked. One
  /// that [renews] and couldn't is due again after [retryAfter]. What fails is
  /// logged.
  Future<void> _readNow(_SignedIn asked, {bool renews = false}) async {
    try {
      final held = await _readAccount(asked);
      final failed = held == _Renewal.failed;
      if (failed && !renews) return;
      if (_heldNow(asked.credential) case final now?) {
        _enter(
          now.copy(renewAt: _now().add(failed ? retryAfter : renewEvery)),
        );
      }
    } on Object catch (error) {
      _log('the account\'s work failed: ${_why(error)}');
    }
  }

  /// One read of [asked]'s account (S891): its email and what it holds, kept
  /// at once ([_askHeld]), then its plan, shown once that agrees ([_showPlan]).
  /// How the ask of what it holds went.
  Future<_Renewal> _readAccount(_SignedIn asked) async {
    final held = await _askHeld(asked);
    if (held != _Renewal.forgotten) await _showPlan(asked.credential);
    return held;
  }

  /// Asks for the email of [asked]'s account and what it holds, kept at once
  /// in place of those before, none held while it holds nothing. One the
  /// cloud refused the credential for forgets the sign-in. What the cloud
  /// answers counts only while the same credential is held: the machine may
  /// have signed out, or what it held ended, meanwhile; and unless one asked
  /// after it was kept first, as a return's beside a slow renewal (A609).
  Future<_Renewal> _askHeld(_SignedIn asked, {bool looking = false}) async {
    final ask = ++_heldAsks;
    final cloud.MachineAccount answer;
    try {
      answer = await client.machine.account(credential: asked.credential);
    } on cloud.MachineCredentialRefused {
      await _forget(asked.credential, _noLongerKnown);
      return _Renewal.forgotten;
    } on Object catch (error) {
      if (_heldNow(asked.credential) != null && !looking) {
        _log(
          'what the account holds couldn\'t be read now: ${_why(error)}; '
          'tried again',
        );
      }
      return _Renewal.failed;
    }
    final now = _heldNow(asked.credential);
    if (now == null) return _Renewal.forgotten;
    if (ask < _heldKept) return _Renewal.answered;
    _heldKept = ask;
    final cloud.MachineAccount(:email, :holding) = answer;
    if (holding == null && !looking) _log('the account holds nothing');
    // Nothing held, as before, on the same email: nothing changes, nor is
    // written again.
    if (holding == null && now.holds == null && email == now.email) {
      return _Renewal.answered;
    }
    final holds = switch (holding) {
      null => null,
      final holding => _Holds(plan: holding.plan, until: holding.until),
    };
    _enter(now.copy(email: email, holds: _untilItsEnd(holds)));
    return _Renewal.answered;
  }

  /// A checkout started now, whose plan is looked for from here on (A438).
  _Checkout _started() {
    _log(
      'a checkout started: what the account holds is asked until it holds a '
      'plan',
    );
    return _Checkout(_now());
  }

  /// One look for the plan [checkout] buys, started under [credential]:
  /// what the account holds is asked anew, never taken from what it held,
  /// which a plan that ended since the last renewal still names until its
  /// next; and its plan read once it holds one, which ends the looks once
  /// it's read, as the end of [lookFor] does. While a renewal is asking it
  /// now, the next look asks; but looked [atFront], it's asked beside it, as
  /// the cloud may have answered that one before you bought the plan, so that
  /// Anywhere starts at once (A609); and its plan is read whatever it found,
  /// as the app asked. Whether the cloud answered all it was asked: a look
  /// that failed isn't logged.
  Future<bool> _look(
    String credential,
    _Checkout checkout, {
    required bool atFront,
  }) async {
    final asked = _heldNow(credential);
    if (asked == null) return true;
    if (!_now().isBefore(checkout.startedAt.add(lookFor))) {
      _ended(credential, checkout);
      if (atFront) await _readNow(asked);
      return true;
    }
    _Renewal? looked;
    final alone = _renewing.add(credential);
    if (alone || atFront) {
      try {
        looked = await _askHeld(asked, looking: true);
      } finally {
        if (alone) _renewing.remove(credential);
      }
      if (_heldNow(credential) == null) return true;
    }
    final found =
        looked == _Renewal.answered && _heldNow(credential)?.holds != null;
    if (!found && !atFront) return looked != _Renewal.failed;
    final read = await _showPlan(credential);
    if (found && read) {
      _log('the account holds a plan: the checkout is no longer looked for');
      _ended(credential, checkout);
    }
    return read && looked != _Renewal.failed;
  }

  /// Looks for [checkout]'s plan no more, while it's the one looked for.
  void _ended(String credential, _Checkout checkout) {
    if (_heldNow(credential) case final now?
        when identical(now.checkout, checkout)) {
      _enter(now.copy(checkout: null));
    }
  }

  /// Drops [holds], which ended, while it's what the account holds.
  void _holdingEnds(_Holds holds) {
    if (_stage case final _SignedIn signedIn
        when identical(signedIn.holds, holds)) {
      _log('what the account held ended');
      _enter(signedIn.copy(holds: null));
    }
  }

  /// [holds] until its end; null from then on.
  _Holds? _untilItsEnd(_Holds? holds) =>
      holds != null && holds.until.isAfter(_now()) ? holds : null;

  /// The plan [credential]'s account holds now, as the cloud reads it, or
  /// none when it never held one; null when it couldn't be read, which is
  /// logged while [credential] is held, and the sign-in forgotten when the
  /// cloud refused [credential].
  Future<({cloud.MachinePlan? plan})?> _readPlan(String credential) async {
    try {
      return (plan: await client.machine.plan(credential: credential));
    } on cloud.MachineCredentialRefused {
      await _forget(credential, _noLongerKnown);
    } on Object catch (error) {
      if (_heldNow(credential) != null) {
        _log('the plan couldn\'t be read now: ${_why(error)}');
      }
    }
    return null;
  }

  /// Reads [credential]'s plan, and shows it while [credential] is held,
  /// unless a read asked after it was shown first. Whether it was read, and
  /// may be shown.
  ///
  /// The plan is read from the seller, which may tell the cloud what its
  /// records lacked, as that a plan ended: one that says another than what's
  /// held is shown only once what's held was asked again (S891), so that the R
  /// shows nothing the server doesn't hold by.
  Future<bool> _showPlan(String credential) async {
    final ask = ++_planAsks;
    final read = await _readPlan(credential);
    if (read == null) return false;
    if (ask < _planShown) return true;
    final now = _heldNow(credential);
    if (now == null) return true;
    if (_saysHeld(read.plan) case final held?
        when held != (now.holds != null)) {
      final again = await _askHeld(now, looking: true);
      if (again != _Renewal.answered) return false;
      if (ask < _planShown) return true;
    }
    if (_heldNow(credential) case final now?) {
      _planShown = ask;
      _enter(now.copy(plan: read.plan));
    }
    return true;
  }

  /// Whether [plan], as the cloud read it, holds now; null where it doesn't
  /// say, as with none, or a status a later cloud gives.
  static bool? _saysHeld(cloud.MachinePlan? plan) => switch (plan?.status) {
    null || cloud.MachinePlanStatus.unknown => null,
    final status => status != cloud.MachinePlanStatus.ended,
  };

  /// The credential the machine is signed in with now.
  ///
  /// Throws [AgentException] `invalid` while it isn't signed in.
  String _credentialNow() => switch (_stage) {
    _SignedIn(:final credential) => credential,
    _SignedOut() || _SigningIn() => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: '$yourPc isn\'t signed in: sign in first',
    ),
  };

  /// Where the machine stands while it holds [credential]; null once it
  /// doesn't.
  _SignedIn? _heldNow(String credential) => switch (_stage) {
    final _SignedIn signedIn when signedIn.credential == credential => signedIn,
    _ => null,
  };

  /// Forgets [credential] and what its account holds, while it's the one
  /// held: the machine signed out, as [why] says in the log, and its file gone.
  Future<void> _forget(String credential, String why) async {
    if (_heldNow(credential) == null) return;
    _log(why);
    _enter(const _SignedOut());
    await written;
  }

  /// Writes the file as the machine stands once its turn comes: its
  /// sign-in, readable by you alone; or none while signed out, nor while
  /// signing in, whose secret is never kept, so a restart then is signed
  /// out. One that couldn't be written or removed is logged.
  Future<void> _write() => _writes.run(() async {
    try {
      switch (_stage) {
        case _SignedIn(
          :final credential,
          :final account,
          :final email,
          :final holds,
          :final renewAt,
          :final checkout,
        ):
          await writeFileWhole(
            _file,
            jsonEncode({
              'credential': credential,
              'account': account.uuid,
              'email': email,
              'holds': holds?.kept,
              'renewAt': renewAt.toUtc().toIso8601String(),
              'checkoutAt': ?checkout?.startedAt.toUtc().toIso8601String(),
            }),
            yoursAlone: true,
          );
        case _SignedOut() || _SigningIn():
          await File(_file).delete();
      }
    } on PathNotFoundException {
      // Nothing was kept.
    } on FileSystemException catch (error) {
      _log('the sign-in\'s file couldn\'t be written: ${error.message}');
    }
  });

  /// What its file keeps; null with none, and for one that can't be read,
  /// which is logged. One a server from before S678 wrote has no `email` of
  /// its own: its renewal is due at once, with the email in what it held,
  /// if any, and what it held, if it says so in plain (S576).
  Future<_Kept?> _readKept() async {
    final String text;
    try {
      text = await File(_file).readAsString();
    } on PathNotFoundException {
      return null;
    } on FileSystemException catch (error) {
      _log('the sign-in\'s file can\'t be read: ${error.message}');
      return null;
    }
    try {
      return switch (jsonDecode(text)) {
        {
              'credential': final String credential,
              'account': final String account,
              'email': final String? email,
              'holds': final Map<String, dynamic>? holds,
              'renewAt': final String renewAt,
            } &&
            final Map<String, dynamic> kept =>
          _Kept(
            credential: credential,
            account: cloud.UuidValue.fromString(account),
            email: email,
            holds: holds == null ? null : _Holds.fromKept(holds),
            renewAt: DateTime.parse(renewAt),
            checkoutAt: switch (kept['checkoutAt']) {
              final String at => DateTime.parse(at),
              _ => null,
            },
          ),
        {
                  'credential': final String credential,
                  'account': final String account,
                } &&
                final Map<String, dynamic> kept
            when !kept.containsKey('email') =>
          _Kept(
            credential: credential,
            account: cloud.UuidValue.fromString(account),
            email: switch (kept['holds']) {
              {'email': final String email} => email,
              _ => null,
            },
            holds: switch (kept['holds']) {
              final Map<String, dynamic> holds => _Holds.fromKept(holds),
              _ => null,
            },
            renewAt: _now(),
            checkoutAt: null,
          ),
        _ => throw const FormatException('not a sign-in'),
      };
    } on FormatException {
      _log('the sign-in\'s file holds no sign-in: signed out');
      return null;
    }
  }

  /// What a failure of a call to the cloud was, by its kind alone: never
  /// its message, which can hold what the cloud answered.
  static String _why(Object error) => switch (error) {
    cloud.ServerpodClientNetworkException() => 'the cloud couldn\'t be reached',
    cloud.ServerpodClientHttpException(:final statusCode) =>
      'the cloud answered $statusCode',
    cloud.SerializableException() =>
      'the cloud refused it (${error.runtimeType})',
    _ => 'its answer couldn\'t be read (${error.runtimeType})',
  };

  /// Why a credential the cloud refused was forgotten, in the log.
  static const _noLongerKnown =
      'Ruddr\'s cloud no longer knows this machine\'s sign-in: signed out, '
      'to sign in again';

  /// What a call the cloud refused the credential for tells the app.
  static AgentException _signInAgain() => AgentException(
    kind: AgentErrorKind.invalid,
    message: '$yourPc was signed out of Ruddr\'s cloud: sign in again',
  );

  /// The cloud's plan for the app's [plan]; null for none.
  ///
  /// Throws [AgentException] `invalid` for one this server doesn't know.
  static cloud.Plan? _planOf(cloud.MachinePlanName? plan) => switch (plan) {
    null => null,
    cloud.MachinePlanName.anywhere => cloud.Plan.anywhere,
    cloud.MachinePlanName.unknown => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'update Ruddr to choose this plan',
    ),
  };

  /// The cloud's cycle for the app's [cycle]; null for none.
  ///
  /// Throws [AgentException] `invalid` for one this server doesn't know.
  static cloud.BillingCycle? _cycleOf(
    cloud.MachinePlanCycle? cycle,
  ) => switch (cycle) {
    null => null,
    cloud.MachinePlanCycle.monthly => cloud.BillingCycle.monthly,
    cloud.MachinePlanCycle.yearly => cloud.BillingCycle.yearly,
    cloud.MachinePlanCycle.unknown => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'update Ruddr to choose this plan',
    ),
  };

  static String _wordsOf(cloud.MachineSignInRefusal reason) => switch (reason) {
    cloud.MachineSignInRefusal.tooManyAttempts =>
      'Ruddr\'s cloud took too many sign-ins from this address: try '
          'again later',
    cloud.MachineSignInRefusal.invalidMachine =>
      'Ruddr\'s cloud doesn\'t take the name of $yourPc',
    _ => 'the sign-in was refused. Update Ruddr, then try again',
  };
}

/// What came of a tell of Anywhere's to the cloud (S633;
/// CloudAccount.sendKeys, CloudAccount.sendHomeRelay).
enum Told {
  /// The cloud took it.
  taken,

  /// It couldn't be told now, as with the cloud out of reach or failing:
  /// another try may take it.
  notNow,

  /// No try takes it as the machine stands: the cloud refused it, or the
  /// credential, which signed the machine out, or the machine isn't signed
  /// in.
  refused,
}

/// How an ask of what the account holds went.
enum _Renewal {
  /// The cloud answered: what it said kept, none while the account holds
  /// nothing.
  answered,

  /// The cloud couldn't be reached, or failed: tried again later.
  failed,

  /// The cloud refused the credential, or the machine signed out: nothing
  /// is held.
  forgotten,
}

/// What the file keeps.
final class _Kept {
  const _Kept({
    required this.credential,
    required this.account,
    required this.email,
    required this.holds,
    required this.renewAt,
    required this.checkoutAt,
  });

  final String credential;
  final cloud.UuidValue account;
  final String? email;
  final _Holds? holds;
  final DateTime renewAt;

  /// When the checkout looked for started; none with none looked for.
  final DateTime? checkoutAt;
}

/// What the account holds, as the cloud said it: its plan, unknown for one
/// a later cloud sells, and its end.
final class _Holds {
  const _Holds({required this.plan, required this.until});

  /// What [kept], the file's, says.
  ///
  /// Throws a [FormatException] when it's none.
  factory _Holds.fromKept(Map<String, dynamic> kept) => switch (kept) {
    {'plan': final String plan, 'until': final String until} => _Holds(
      plan: cloud.MachinePlanName.fromJson(plan),
      until: DateTime.parse(until),
    ),
    _ => throw const FormatException('not what an account holds'),
  };

  final cloud.MachinePlanName plan;
  final DateTime until;

  /// It as the file keeps it.
  Map<String, Object?> get kept => {
    'plan': plan.name,
    'until': until.toUtc().toIso8601String(),
  };
}

/// Where the machine stands.
sealed class _Stage {
  const _Stage();

  /// What the app reads of it.
  RuddrAccount get wire;
}

final class _SignedOut extends _Stage {
  const _SignedOut();

  @override
  RuddrAccount get wire => RuddrAccount(stage: RuddrAccountStage.signedOut);
}

final class _SigningIn extends _Stage {
  const _SigningIn({
    required this.link,
    required this.endsAt,
    required this.secret,
    required this.forPlan,
  });

  final String link;
  final DateTime endsAt;

  /// What it's collected with, which nothing else is given.
  final String secret;

  /// Whether it was started for a plan's checkout, which its site goes on
  /// to once signed in.
  final bool forPlan;

  @override
  RuddrAccount get wire => RuddrAccount(
    stage: RuddrAccountStage.signingIn,
    link: link,
    linkEndsAt: endsAt,
  );
}

/// A checkout your browser is on, whose plan is looked for: one started
/// again is another.
final class _Checkout {
  _Checkout(this.startedAt);

  final DateTime startedAt;
}

final class _SignedIn extends _Stage {
  const _SignedIn({
    required this.credential,
    required this.account,
    required this.email,
    required this.holds,
    required this.renewAt,
    required this.plan,
    required this.checkout,
  });

  /// What it calls the cloud's `machine` calls with, and an admin's two of
  /// `feedback`, which nothing else is given.
  final String credential;

  /// The account it signed in to.
  final cloud.UuidValue account;

  /// That account's email, as the cloud last said, whatever it holds; none
  /// while it has none, and until it's first asked.
  final String? email;

  /// What the account holds, as the cloud last said, until its end; none
  /// while it holds nothing, and until it's first asked.
  final _Holds? holds;

  /// When its next renewal is due.
  final DateTime renewAt;

  /// The plan its account holds, as the cloud last read it; none while it
  /// never held one, and until it's first read.
  final cloud.MachinePlan? plan;

  /// The checkout whose plan is looked for (A438); none with none.
  final _Checkout? checkout;

  _SignedIn copy({
    Object? email = _same,
    Object? holds = _same,
    DateTime? renewAt,
    Object? plan = _same,
    Object? checkout = _same,
  }) => _SignedIn(
    credential: credential,
    account: account,
    email: identical(email, _same) ? this.email : email as String?,
    holds: identical(holds, _same) ? this.holds : holds as _Holds?,
    renewAt: renewAt ?? this.renewAt,
    plan: identical(plan, _same) ? this.plan : plan as cloud.MachinePlan?,
    checkout: identical(checkout, _same)
        ? this.checkout
        : checkout as _Checkout?,
  );

  @override
  RuddrAccount get wire => RuddrAccount(
    stage: RuddrAccountStage.signedIn,
    account: account,
    plan: holds?.plan.name,
    email: email,
    until: holds?.until,
    planHeld: plan,
    looksForPlan: checkout != null,
  );
}

const _same = Object();
