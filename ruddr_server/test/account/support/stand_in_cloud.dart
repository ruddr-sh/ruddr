import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:test/test.dart';

/// A push the stand-in took to relay: the credential it carried, the
/// phone's token, the note sealed to it and the kind it named, none for a
/// server before kinds.
typedef RelayedPush = ({
  String credential,
  String token,
  String note,
  cloud.PushKind? kind,
});

/// Ruddr's cloud, stood in for the account's tests (S418, S419; mechanics
/// only): an HTTP server on a free port of 127.0.0.1 that answers the calls
/// ruddr_cloud_client makes of the cloud's machine endpoints, in the client's
/// own encoding, as ruddr_cloud_server's machines.dart and
/// machine_endpoints.dart answer them, with no database. It holds one sign-in
/// at a time, whose link lasts 15 minutes on the test's clock ([now]), and says
/// whose account it is ([email]) and what it holds ([holding]), until 14 days
/// from then. Its `machine`
/// calls take the credential its collect gave, or [knows] named, alone, as the
/// cloud's do; its plan is [machinePlan]. Each push it relays (S449) is sent
/// unless [answerPushes] says otherwise. Its `plans.prices`, which takes no
/// credential, gives [prices] (A438). What it was asked is in [calls],
/// [starts], [startedFor], [siteLinks], [pushes] and [credentials]; what
/// Anywhere told it (S480) in [keys], [homeRelays] and [tickets]. It takes an
/// agent's answer someone reports (S581; `feedback.answer`) with no
/// credential, 10 a day from one address by [now], as the cloud does: what
/// it was asked is in [answersAsked], what it took in [answers]. It gives the
/// reports it keeps, [reports], and deletes one by its id (S652;
/// `feedback.reports` and `feedback.removeReport`), for the machine it knows,
/// while its account is an [admin]'s alone.
final class StandInCloud {
  StandInCloud._(this._server, {required this.now});

  /// One on a free port, stopped after the test that made it.
  static Future<StandInCloud> start({required DateTime Function() now}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final cloud = StandInCloud._(server, now: now);
    server.listen(cloud._answer);
    addTearDown(cloud.stop);
    return cloud;
  }

  final HttpServer _server;

  /// The test's clock.
  final DateTime Function() now;

  /// Its address, as ThisMachine.cloud gives one.
  String get address => 'http://127.0.0.1:${_server.port}/';

  /// The link a sign-in it starts answers with.
  static const link = 'https://ruddr.sh/sign-in#a-sign-in-token';

  /// The secret a sign-in it starts answers with.
  static const secret = 'a-sign-in-secret';

  /// The token in the fragment of each link to the site it makes.
  static const siteToken = 'a-site-token';

  /// How long a sign-in's link lasts, as the cloud's.
  static const signInLasts = Duration(minutes: 15);

  /// How long what its account holds stands once it said it, as the
  /// cloud's.
  static const holdingLasts = Duration(days: 14);

  /// Each call it was asked, as `endpoint.method`, in order, those it
  /// didn't answer while [reachable] was false among them.
  final calls = <String>[];

  /// Each sign-in it started, by the machine's id and name.
  final starts = <({String machineId, String name})>[];

  /// The plan and cycle each sign-in it started was for, as the client
  /// sent their words; none for a plain one.
  final startedFor = <({String? plan, String? cycle})>[];

  /// Each link to the site it made: its page, and the plan and cycle, as
  /// the client sent their words.
  final siteLinks = <({String page, String? plan, String? cycle})>[];

  /// The credential each of the `machine` calls carried, in order.
  final credentials = <String>[];

  /// Each push it took to relay, for the sign-in collected: the
  /// credential it carried, the phone's token, the note sealed to it and
  /// the kind it named, none for a server before kinds (S557), in order.
  final pushes = <RelayedPush>[];

  final _pushAnswers = <String, List<Map<String, dynamic>>>{};

  /// Each report of an agent's answer it was asked to take (S581;
  /// `feedback.answer`), in order, those it refused and those it cut off
  /// while [reachable] was false among them: the request's headers, each
  /// by its name, and its arguments as the client sent them.
  final answersAsked =
      <({Map<String, List<String>> headers, Map<String, dynamic> arguments})>[];

  /// Each report of an agent's answer it took, in order.
  final answers = <cloud.AnswerReport>[];

  /// The reports of an agent's answer it keeps for its admins (S652), those
  /// a test names, in any order: `feedback.reports` gives them as the cloud
  /// does, 50 at a time, the newest day first, two of one day by their ids,
  /// the greatest first.
  final reports = <cloud.AdminAnswerReport>[];

  /// Whether the account of the machine it knows is on its admin list.
  var admin = false;

  /// How many reports it took from each address, by day.
  final _answersOn = <String, int>{};

  /// Answers the next pushes to [token] with [answers], in order; the ones
  /// after them are sent.
  void answerPushes(String token, List<cloud.PushAnswer> answers) =>
      _pushAnswers[token] = [for (final answer in answers) answer.toJson()];

  /// Answers the next push with an outcome from a newer cloud.
  void answerPushWithNewOutcome(String token, String outcome) {
    _pushAnswers[token] = [
      {'__className__': 'PushAnswer', 'outcome': outcome},
    ];
  }

  /// Each set of keys it took (S480; `machine.setKeys`), in order: the
  /// server's EndpointId and its phones', as the client sent them.
  final keys = <({String server, List<String> phones})>[];

  /// Each set of keys it was asked to take, in order, those it failed or
  /// refused among them, as [keys] holds those it took.
  final keysAsked = <({String server, List<String> phones})>[];

  /// The relays it holds as its own, which `machine.setHomeRelay` takes
  /// alone: none, as before Anywhere's relays are deployed, unless named.
  final relays = <String>{};

  /// Each home relay it took (S480; `machine.setHomeRelay`), in order.
  final homeRelays = <String>[];

  /// Each pairing ticket it was sent (S480; `machine.setPairingTicket`),
  /// in order, and whether it took it: while its account holds Anywhere
  /// ([holding]), as the cloud's.
  final tickets = <({String ticket, bool took})>[];

  /// The plan the account holds, as `machine.account` answers it; none
  /// while it holds nothing.
  cloud.MachinePlanName? holding;

  /// What `machine.plan` answers: the plan the account holds as the app's
  /// R reads it; none while it never held one.
  cloud.MachinePlan? machinePlan;

  /// What `plans.prices` answers: the plans' prices, as the cloud's catalog
  /// gives them (A438); none until named.
  List<cloud.PlanPrice> prices = const [];

  /// The word [holding] and [machinePlan]'s plan are sent as, when set,
  /// such as one a later cloud sells.
  String? planWord;

  /// The account's email, which `machine.account` names whatever it holds;
  /// none while it has none.
  String? email;

  /// What each call is answered with while set, whatever it asks: the
  /// status, and the body, as a cloud's server that fails answers.
  ({int status, String body})? failure;

  /// Each call's answer as the cloud's own Serverpod wrote it (S550), by
  /// its `endpoint.method`: its status and its body, given back as they
  /// are, as that server sends them. While set, it answers every call: one
  /// it doesn't hold is answered 404, as a server with no such method, and
  /// never with the stand-in's own answer.
  Map<String, ({int status, String body})>? written;

  /// Whether each collect is answered with a credential that isn't a
  /// string, which the client can't read.
  var malformedCollects = false;

  /// While set as a collect arrives, its answer, made as it arrives, waits
  /// for it to complete before it's sent, as while the cloud is slow.
  Completer<void>? collectsHeld;

  /// While set as a link to the site is asked, its answer, made as it
  /// arrives, waits for it to complete before it's sent.
  Completer<void>? siteLinksHeld;

  /// While set as a renewal arrives, its answer, made as it arrives,
  /// waits for it to complete before it's sent.
  Completer<void>? renewalsHeld;

  /// While set as a plan read arrives, its answer, made as it arrives,
  /// waits for it to complete before it's sent, as while its seller is slow.
  Completer<void>? plansHeld;

  /// While set as a `machine.setKeys` call arrives, the call waits for it
  /// to complete before the keys are taken ([keys]) and answered, as
  /// ruddr.sh slow to take them.
  Completer<void>? keysHeld;

  /// The calls answered 503, as by a cloud's server that fails, while
  /// named here, such as `machine.account`.
  final failing = <String>{};

  /// Whether it refuses every credential, as one no machine's.
  var refusesCredentials = false;

  /// Whether it answers: while false, each call's connection is cut, as
  /// with no network.
  var reachable = true;

  DateTime? _endsAt;
  ({String credential, cloud.UuidValue account})? _finished;
  ({String credential, cloud.UuidValue account})? _collected;

  final _askedAt = <({String call, DateTime at})>[];

  /// When it was asked each [call], as `endpoint.method`, after [since]
  /// when it's named, by [now], in order.
  List<DateTime> askedAt(String call, {DateTime? since}) => [
    for (final asked in _askedAt)
      if (asked.call == call && (since == null || asked.at.isAfter(since)))
        asked.at,
  ];

  /// Finishes the sign-in under way as its browser does, for [account]:
  /// its next collect gives [credential].
  void finish({required String credential, required cloud.UuidValue account}) {
    _finished = (credential: credential, account: account);
  }

  /// Knows [credential] as [account]'s machine's, as one signed in before
  /// the test.
  void knows({required String credential, required cloud.UuidValue account}) {
    _collected = (credential: credential, account: account);
  }

  /// Stops it: each call after is refused.
  Future<void> stop() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final call = request.uri.path.substring(1).replaceAll('/', '.');
    final arguments =
        jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>;
    calls.add(call);
    _askedAt.add((call: call, at: now()));
    if (call == 'feedback.answer') {
      final headers = <String, List<String>>{};
      request.headers.forEach((name, values) => headers[name] = values);
      answersAsked.add((headers: headers, arguments: arguments));
    }
    if (call == 'machine.setKeys') {
      keysAsked.add(_keysIn(arguments));
      await keysHeld?.future;
    }
    if (!reachable) {
      (await request.response.detachSocket()).destroy();
      return;
    }
    if (arguments['credential'] case final String credential) {
      credentials.add(credential);
    }
    if (written case final written?) {
      final (:status, :body) =
          written[call] ?? (status: HttpStatus.notFound, body: '');
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(body);
      await request.response.close();
      return;
    }
    if (failure case (:final status, :final body)) {
      request.response
        ..statusCode = status
        ..write(body);
      await request.response.close();
      return;
    }
    if (failing.contains(call)) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }
    final held = switch (call) {
      'machineSignIn.collect' => collectsHeld,
      'machine.siteLink' => siteLinksHeld,
      'machine.account' => renewalsHeld,
      'machine.plan' => plansHeld,
      _ => null,
    };
    Object? answer;
    cloud.SerializableException? refusal;
    try {
      answer = switch (call) {
        'machineSignIn.start' => _start(arguments),
        'machineSignIn.collect' when malformedCollects => {
          'finished': true,
          'credential': 42,
        },
        'machineSignIn.collect' => _collect(arguments),
        'machine.account' => _holding(arguments, (_) => _account()),
        'machine.signOut' => _holding(arguments, (_) {
          _collected = null;
          return null;
        }),
        'machine.plan' => _holding(arguments, (_) => _plan()),
        'machine.siteLink' => _holding(
          arguments,
          (_) => _siteLink(arguments),
        ),
        'machine.setKeys' => _holding(arguments, (_) => _setKeys(arguments)),
        'machine.setHomeRelay' => _holding(
          arguments,
          (_) => _setHomeRelay(arguments),
        ),
        'machine.setPairingTicket' => _holding(
          arguments,
          (_) => _setPairingTicket(arguments),
        ),
        'machine.push' => _holding(arguments, (_) => _push(arguments)),
        'feedback.answer' => _answerReported(
          arguments,
          from: request.connectionInfo?.remoteAddress.address ?? '',
        ),
        'feedback.reports' => _asAdmin(arguments, () => _reports(arguments)),
        'feedback.removeReport' => _asAdmin(arguments, () {
          reports.removeWhere((each) => each.id.uuid == arguments['id']);
          return null;
        }),
        'plans.prices' => prices,
        _ => throw StateError('the stand-in has no $call'),
      };
    } on cloud.SerializableException catch (refused) {
      refusal = refused;
    }
    await held?.future;
    if (refusal != null) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..write(cloud.Protocol().encodeWithType(refusal));
      await request.response.close();
      return;
    }
    request.response
      ..headers.contentType = ContentType.json
      ..write(cloud.SerializationManager.encode(answer));
    await request.response.close();
  }

  cloud.MachineSignInStarted _start(Map<String, dynamic> arguments) {
    starts.add((
      machineId: arguments['machineId'] as String,
      name: arguments['name'] as String,
    ));
    startedFor.add((
      plan: arguments['plan'] as String?,
      cycle: arguments['cycle'] as String?,
    ));
    _endsAt = now().add(signInLasts);
    _finished = null;
    return cloud.MachineSignInStarted(
      link: link,
      secret: secret,
      endsAt: _endsAt!,
    );
  }

  cloud.MachineSignInCollected? _collect(Map<String, dynamic> arguments) {
    final endsAt = _endsAt;
    if (arguments['secret'] != secret ||
        endsAt == null ||
        !now().isBefore(endsAt)) {
      return null;
    }
    final finished = _finished;
    if (finished == null) return cloud.MachineSignInCollected(finished: false);
    _endsAt = null;
    _collected = finished;
    return cloud.MachineSignInCollected(
      finished: true,
      credential: finished.credential,
      account: finished.account,
    );
  }

  /// Takes the report of an agent's answer the arguments hold, [from] an
  /// address, as the cloud's `feedback.answer` does: refused past 10 from
  /// that address on [now]'s day, and for a quote and words past 20,000
  /// characters together, or an agent, a model or a version past 100.
  Object? _answerReported(
    Map<String, dynamic> arguments, {
    required String from,
  }) {
    final report = cloud.AnswerReport.fromJson(
      arguments['report'] as Map<String, dynamic>,
    );
    final day = now().toUtc();
    final on = '$from ${day.year}-${day.month}-${day.day}';
    if ((_answersOn[on] ?? 0) >= 10) {
      throw cloud.AnswerReportRefused(
        reason: cloud.AnswerReportRefusal.tooMany,
      );
    }
    if (report.quote.length + report.words.length > 20000 ||
        [
          report.agent,
          report.model ?? '',
          report.version,
        ].any((each) => each.length > 100)) {
      throw cloud.AnswerReportRefused(
        reason: cloud.AnswerReportRefusal.tooLong,
      );
    }
    _answersOn[on] = (_answersOn[on] ?? 0) + 1;
    answers.add(report);
    return null;
  }

  /// The 50 of [reports] past the arguments' `after`, or the first, and
  /// where the next start while more follow.
  cloud.AdminAnswerReports _reports(Map<String, dynamic> arguments) {
    // A day's text and an id's order as the days and the ids do.
    String place(DateTime day, cloud.UuidValue id) =>
        '${day.toUtc().toIso8601String()} ${id.uuid}';
    final after = switch (arguments['after']) {
      final Map<String, dynamic> after =>
        cloud.AdminAnswerReportsAfter.fromJson(after),
      _ => null,
    };
    final left = [
      for (final each in reports)
        if (after == null ||
            place(each.day, each.id).compareTo(place(after.day, after.id)) < 0)
          each,
    ]..sort((a, b) => place(b.day, b.id).compareTo(place(a.day, a.id)));
    final page = left.take(50).toList();
    return cloud.AdminAnswerReports(
      reports: page,
      next: left.length > page.length
          ? cloud.AdminAnswerReportsAfter(
              id: page.last.id,
              day: page.last.day,
            )
          : null,
    );
  }

  /// [answer]'s for the machine it knows while its account is an [admin]'s;
  /// refused for any other, as the cloud refuses each alike.
  Object? _asAdmin(
    Map<String, dynamic> arguments,
    Object? Function() answer,
  ) {
    final collected = _collected;
    if (!admin ||
        collected == null ||
        arguments['credential'] != collected.credential) {
      throw cloud.AdminAnswerReportsRefused(
        reason: cloud.AdminAnswerReportsRefusal.notAnAdmin,
      );
    }
    return answer();
  }

  /// The account's [email], and what it holds ([_held]).
  Map<String, dynamic> _account() => {
    ...cloud.MachineAccount(email: email).toJson(),
    'holding': ?_held(),
  };

  /// [holding], its plan sent as [planWord] when set.
  Map<String, dynamic>? _held() => switch (holding) {
    null => null,
    final plan => {
      ...cloud.MachineHolding(
        email: email,
        plan: plan,
        until: now().add(holdingLasts),
      ).toJson(),
      'plan': planWord ?? plan.name,
    },
  };

  /// [machinePlan], its plan sent as [planWord] when set.
  Map<String, dynamic>? _plan() => switch (machinePlan) {
    null => null,
    final plan => {...plan.toJson(), 'plan': planWord ?? plan.plan.name},
  };

  /// A link to the page the arguments name, [siteToken] in its fragment.
  String _siteLink(Map<String, dynamic> arguments) {
    final page = arguments['page'] as String;
    siteLinks.add((
      page: page,
      plan: arguments['plan'] as String?,
      cycle: arguments['cycle'] as String?,
    ));
    return 'https://ruddr.sh/$page#$siteToken';
  }

  /// What a push of the arguments' note to their token comes to: the next
  /// answer [answerPushes] gave its token, else sent.
  Object _push(Map<String, dynamic> arguments) {
    final token = arguments['token'] as String;
    pushes.add((
      credential: arguments['credential'] as String,
      token: token,
      note: arguments['note'] as String,
      kind: switch (arguments['kind']) {
        final String kind => cloud.PushKind.fromJson(kind),
        _ => null,
      },
    ));
    final queued = _pushAnswers[token];
    return queued == null || queued.isEmpty
        ? cloud.PushAnswer(outcome: cloud.PushOutcome.sent)
        : queued.removeAt(0);
  }

  /// Takes the keys the arguments name, each an EndpointId as the relays
  /// write one, 64 lowercase hex characters; refuses them all else.
  Object? _setKeys(Map<String, dynamic> arguments) {
    final (:server, :phones) = _keysIn(arguments);
    if (![server, ...phones].every(_hexKey.hasMatch)) {
      throw cloud.MachineKeysRefused(
        message:
            'Each key must be an iroh EndpointId, 64 lowercase hex '
            'characters.',
      );
    }
    keys.add((server: server, phones: phones));
    return null;
  }

  static final _hexKey = RegExp(r'^[0-9a-f]{64}$');

  /// The keys a `machine.setKeys` call's [arguments] name.
  static ({String server, List<String> phones}) _keysIn(
    Map<String, dynamic> arguments,
  ) => (
    server: arguments['server'] as String,
    phones: (arguments['phones'] as List).cast<String>(),
  );

  /// Takes the home relay the arguments name when it's one of [relays];
  /// refuses it else.
  Object? _setHomeRelay(Map<String, dynamic> arguments) {
    final url = arguments['url'] as String;
    if (!relays.contains(url)) {
      throw cloud.HomeRelayRefused(
        message: 'That URL is none of Ruddr\'s relays.',
      );
    }
    homeRelays.add(url);
    return null;
  }

  /// Takes the pairing ticket the arguments name while its account holds
  /// Anywhere, and answers whether it did; refuses one that isn't 16
  /// bytes as 22 base64url characters with no padding.
  bool _setPairingTicket(Map<String, dynamic> arguments) {
    final ticket = arguments['ticket'] as String;
    if (!RegExp(r'^[A-Za-z0-9_-]{21}[AQgw]$').hasMatch(ticket)) {
      throw cloud.PairingTicketRefused(
        message:
            'A pairing ticket must be 16 bytes, as 22 base64url characters '
            'with no padding.',
      );
    }
    final took = holding == cloud.MachinePlanName.anywhere;
    tickets.add((ticket: ticket, took: took));
    return took;
  }

  /// [answer]'s for the sign-in collected, for a call that carries its
  /// credential; refused for any other, and for every one while it
  /// [refusesCredentials].
  Object? _holding(
    Map<String, dynamic> arguments,
    Object? Function(({String credential, cloud.UuidValue account})) answer,
  ) {
    final collected = _collected;
    if (refusesCredentials ||
        collected == null ||
        arguments['credential'] != collected.credential) {
      throw cloud.MachineCredentialRefused(
        message: 'This credential is no machine\'s: sign in again.',
      );
    }
    return answer(collected);
  }
}
