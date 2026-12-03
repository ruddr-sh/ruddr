import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

import '../generated/protocol.dart';
import 'devices.dart';

/// What a push carries (SPEC §24): no content, only the call's type and the
/// ids of what it names, which a tap opens.
typedef PushData = ({
  CallType type,
  int? chatId,
  int? decisionId,
  String? approvalId,
});

/// Pushes calls to the phones (S51; SPEC §24): an FCM data message with no
/// content, at high priority, to each device, through FCM's HTTP v1 API as
/// the service account in the file at [accountPath].
///
/// With no such file, or one others may read (its mode not 0600), nothing
/// is pushed, and the log says so once. The file is read at each push, so
/// one dropped in needs no restart; the client made from it, and the token
/// that client holds and refreshes, stay while its content does. A token FCM
/// calls unregistered loses its device; an answer FCM asks to try again
/// (429, 500, 503) is tried up to [retries] more times, after its
/// Retry-After, else [backoff]; anything else is logged. Pushes go one at a
/// time, and a call's gone (S112), the same message with `gone: "1"`, goes
/// as they do, to the devices its push reached.
final class FcmSender {
  FcmSender({
    required this.devices,
    required this.accountPath,
    http.Client? client,
    this.retries = 3,
    Duration Function(int retry)? backoff,
    void Function(String message)? log,
  }) : _http = client ?? http.Client(),
       _ownsHttp = client == null,
       _backoff = backoff ?? ((retry) => Duration(seconds: 1 << retry)),
       _log = log ?? ((_) {});

  /// Where the owner's Firebase service account goes (calls/c1).
  static String defaultAccountPath(String home) =>
      '$home/.config/ruddr/fcm-service-account.json';

  /// The scope a send through FCM's HTTP v1 API needs.
  static const scope = 'https://www.googleapis.com/auth/firebase.messaging';

  /// FCM's answers worth trying again.
  static const _again = {429, 500, 503};

  final Devices devices;
  final String accountPath;

  /// How many more times an answer worth trying again is tried.
  final int retries;

  final http.Client _http;
  final bool _ownsHttp;
  final Duration Function(int retry) _backoff;
  final void Function(String message) _log;

  /// The client made from the account file's [content], for its project.
  ({String content, String project, Future<AutoRefreshingAuthClient> client})?
  _account;

  /// Why the last push couldn't go, as logged once; null once one could.
  String? _cannot;

  var _pushing = Future<void>.value();
  var _closed = false;
  final _closing = Completer<void>();

  /// Pushes [data] to every device, after the pushes before it. Returns
  /// the ids of the devices FCM took it for, the call's gone's ([gone]).
  Future<List<int>> push(PushData data) =>
      _inTurn(() => _sendAll(data, gone: false));

  /// Tells the devices of the ids in [reached], those still registered,
  /// that [data]'s call is gone (S112), after the pushes before it: its
  /// push's message with `gone: "1"`, which takes its notification down.
  Future<void> gone(PushData data, List<int> reached) =>
      _inTurn(() => _sendAll(data, gone: true, to: reached.toSet()));

  /// Pushes [code], a pairing code (S269), to [device]'s phone alone, after
  /// the pushes before it: a data message of type `pairing`, which its app
  /// claims with. Whether FCM took it.
  Future<bool> pushPairing(Device device, String code) => _inTurn(() async {
    if (_closed) return false;
    final sending = await _clientNow();
    if (sending == null) return false;
    return _send(
      sending.client,
      sending.project,
      device.fcmToken,
      {'type': 'pairing', 'code': code},
      what: 'a pairing code',
    );
  });

  /// Runs [send] after the sends before it.
  Future<T> _inTurn<T>(Future<T> Function() send) {
    final sent = _pushing.then((_) => send());
    _pushing = sent.then<void>((_) {}, onError: (Object _) {});
    return sent;
  }

  /// Sends [data], or its [gone], to every device, or to those whose ids
  /// are [to]; returns the ids of those FCM took it for.
  Future<List<int>> _sendAll(
    PushData data, {
    required bool gone,
    Set<int>? to,
  }) async {
    if (_closed) return const [];
    final sending = await _clientNow();
    if (sending == null) return const [];
    final List<Device> targets;
    try {
      targets = [
        for (final device in await devices.all())
          if (to == null || to.contains(device.id)) device,
      ];
    } on Object catch (error) {
      _log('could not read the devices to push to: $error');
      return const [];
    }
    final took = await Future.wait([
      for (final device in targets)
        _send(
          sending.client,
          sending.project,
          device.fcmToken,
          {
            'type': data.type.name,
            'chatId': ?data.chatId?.toString(),
            'decisionId': ?data.decisionId?.toString(),
            'approvalId': ?data.approvalId,
            if (gone) 'gone': '1',
          },
          what: gone
              ? 'a ${data.type.name} call\'s gone'
              : 'a ${data.type.name} call',
        ),
    ]);
    return [
      for (final (index, device) in targets.indexed)
        if (took[index]) device.id!,
    ];
  }

  /// The client FCM's sends go through now, and its project; null when
  /// there's none, logged.
  Future<({AutoRefreshingAuthClient client, String project})?>
  _clientNow() async {
    final account = await _accountNow();
    if (account == null) return null;
    try {
      return (client: await account.client, project: account.project);
    } on Object catch (error) {
      // The next push asks again.
      if (identical(_account, account)) _account = null;
      _log('could not get FCM\'s token for $accountPath: $error');
      return null;
    }
  }

  /// The account the file at [accountPath] holds now, its client kept while
  /// its content is; null, logged once, when it can't push.
  Future<
    ({String content, String project, Future<AutoRefreshingAuthClient> client})?
  >
  _accountNow() async {
    final file = File(accountPath);
    final stat = await file.stat();
    if (stat.type == FileSystemEntityType.notFound) {
      return _cannotPush('no FCM service account at $accountPath: no push');
    }
    if (stat.mode & 0x3f != 0) {
      return _cannotPush(
        '$accountPath can be read by others (mode '
        '${(stat.mode & 0x1ff).toRadixString(8)}), not 0600: no push',
      );
    }
    final String content;
    try {
      content = await file.readAsString();
    } on FileSystemException catch (error) {
      return _cannotPush('could not read $accountPath: ${error.message}');
    }
    if (_account case final kept? when kept.content == content) {
      _cannot = null;
      return kept;
    }
    final ServiceAccountCredentials credentials;
    final String project;
    try {
      final json = jsonDecode(content) as Map<String, dynamic>;
      credentials = ServiceAccountCredentials.fromJson(json);
      project = json['project_id'] as String;
    } on Object catch (error) {
      return _cannotPush(
        '$accountPath isn\'t a service account ($error): no push',
      );
    }
    final before = _account;
    final client = clientViaServiceAccount(credentials, [
      scope,
    ], baseClient: _http);
    _account = (content: content, project: project, client: client);
    _cannot = null;
    if (before != null) unawaited(_closeClient(before.client));
    return _account;
  }

  /// Logs [reason] unless it was the last one logged; returns null.
  Null _cannotPush(String reason) {
    if (_cannot != reason) _log(reason);
    _cannot = reason;
    return null;
  }

  /// Sends [data], a data message's, to the device of [token], as
  /// [project]'s; returns whether FCM took it. Its log names it as [what],
  /// never by its data.
  Future<bool> _send(
    http.Client client,
    String project,
    String token,
    Map<String, String> data, {
    required String what,
  }) async {
    final body = jsonEncode({
      'message': {
        'token': token,
        // FCM takes only strings in a data message.
        'data': data,
        'android': {'priority': 'high'},
      },
    });
    final url = Uri.https(
      'fcm.googleapis.com',
      '/v1/projects/$project/messages:send',
    );
    for (var retry = 0; ; retry++) {
      final http.Response response;
      try {
        response = await client.post(
          url,
          headers: {'content-type': 'application/json'},
          body: body,
        );
      } on Object catch (error) {
        _log('could not push $what: $error');
        return false;
      }
      if (response.statusCode == 200) return true;
      if (_unregistered(response)) {
        try {
          await devices.forget(token);
          _log('FCM no longer knows a device\'s token: it is forgotten');
        } on Object catch (error) {
          _log('could not forget an unregistered device: $error');
        }
        return false;
      }
      if (_again.contains(response.statusCode) && retry < retries) {
        await Future.any([
          Future<void>.delayed(_retryAfter(response) ?? _backoff(retry)),
          _closing.future,
        ]);
        if (_closed) return false;
        continue;
      }
      _log(
        'FCM refused $what (${response.statusCode}): '
        '${response.body.replaceAll(RegExp(r'\s+'), ' ').trim()}',
      );
      return false;
    }
  }

  /// Whether FCM's [response] says the token is unregistered.
  static bool _unregistered(http.Response response) {
    if (response.statusCode != 404) return false;
    try {
      final error = (jsonDecode(response.body) as Map)['error'] as Map;
      return (error['details'] as List? ?? const []).any(
        (detail) => detail is Map && detail['errorCode'] == 'UNREGISTERED',
      );
    } on Object {
      return false;
    }
  }

  /// The wait [response]'s Retry-After asks, in seconds; null for none.
  static Duration? _retryAfter(http.Response response) =>
      switch (int.tryParse(response.headers['retry-after'] ?? '')) {
        final seconds? when seconds >= 0 => Duration(seconds: seconds),
        _ => null,
      };

  static Future<void> _closeClient(
    Future<AutoRefreshingAuthClient> client,
  ) async {
    try {
      (await client).close();
    } on Object {
      // Its token never came: nothing to close.
    }
  }

  /// Closes the client, after the pushes going; one waiting to try again
  /// gives up.
  Future<void> close() async {
    _closed = true;
    if (!_closing.isCompleted) _closing.complete();
    await _pushing;
    if (_account case final account?) await _closeClient(account.client);
    _account = null;
    if (_ownsHttp) _http.close();
  }
}
