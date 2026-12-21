import 'dart:async';

import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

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

/// Pushes calls to the phones (S51; SPEC §24), through Anywhere's relay
/// alone (S449): to each device that gave its note key, the push's data
/// sealed to that key ([PushNote]), which the cloud sends on as an FCM data
/// message, while this machine is signed in to it. Nothing configures it,
/// and nothing else pushes: a device with no note key gets nothing, as
/// every device does while the machine is signed out.
///
/// Each try is sealed to the key its device holds as it goes, so one whose
/// key a reset took meanwhile, or forgotten, gets nothing more.
///
/// The relay's answers: sent, the device reached; gone, the device
/// forgotten; later, tried again up to [retries] more times, after its
/// wait, else [backoff]; failed, or one this server doesn't know, logged.
/// One that says nothing goes now (no plan, the cloud's pushes off, or the
/// machine signed out) is logged once, until a push goes through, and
/// nothing more is sent for that push. Pushes go one at a time, their
/// devices one after another, and a call's gone (S112), the same data with
/// `gone: "1"`, goes as they do, to the devices its push reached.
final class FcmSender {
  FcmSender({
    required this.devices,
    required this.relay,
    this.retries = 3,
    Duration Function(int retry)? backoff,
    void Function(String message)? log,
  }) : _backoff = backoff ?? ((retry) => Duration(seconds: 1 << retry)),
       _log = log ?? ((_) {});

  final Devices devices;

  /// Pushes a note to the phone of a token through Anywhere's relay
  /// (CloudAccount.push), as its kind says the relay sends it on to an
  /// iPhone: a call's as an alert, its gone in the background. What came of
  /// it. It throws an [AgentException], `invalid` while the machine isn't
  /// signed in, `unavailable` when the cloud couldn't be reached.
  final Future<cloud.PushAnswer> Function(
    String token,
    String note,
    cloud.PushKind kind,
  )
  relay;

  /// How many more times an answer of later is tried.
  final int retries;

  final Duration Function(int retry) _backoff;
  final void Function(String message) _log;

  /// Why the last push couldn't go through the relay, as logged once; null
  /// once one went.
  String? _cannot;

  var _pushing = Future<void>.value();
  var _closed = false;
  final _closing = Completer<void>();

  /// Pushes [data] to every device, after the pushes before it. Returns
  /// the ids of the devices the relay sent it to, the call's gone's
  /// ([gone]).
  Future<List<int>> push(PushData data) =>
      _inTurn(() => _sendAll(data, gone: false));

  /// Tells the devices of the ids in [reached], those still registered,
  /// that [data]'s call is gone (S112), after the pushes before it: its
  /// push's data with `gone: "1"`, which takes its notification down.
  Future<void> gone(PushData data, List<int> reached) =>
      _inTurn(() => _sendAll(data, gone: true, to: reached.toSet()));

  /// Runs [send] after the sends before it.
  Future<T> _inTurn<T>(Future<T> Function() send) {
    final sent = _pushing.then((_) => send());
    _pushing = sent.then<void>((_) {}, onError: (Object _) {});
    return sent;
  }

  /// Sends [data], or its [gone], to every device, or to those whose ids
  /// are [to], one after another; returns the ids of those the relay sent
  /// it to.
  Future<List<int>> _sendAll(
    PushData data, {
    required bool gone,
    Set<int>? to,
  }) async {
    if (_closed) return const [];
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
    final fields = {
      'type': data.type.name,
      'chatId': ?data.chatId?.toString(),
      'decisionId': ?data.decisionId?.toString(),
      'approvalId': ?data.approvalId,
      if (gone) 'gone': '1',
    };
    final what = gone
        ? 'a ${data.type.name} call\'s gone'
        : 'a ${data.type.name} call';
    final reached = <int>[];
    for (final device in targets) {
      final took = await _relay(
        device.fcmToken,
        fields,
        gone ? cloud.PushKind.background : cloud.PushKind.alert,
        what,
      );
      if (took == _Took.stop) return reached;
      if (took == _Took.sent) reached.add(device.id!);
    }
    return reached;
  }

  /// Sends [fields], a data message's, to the phone of [token] through
  /// [relay] as a push of [kind], each try sealed to the note key its device
  /// holds then; none to a device that holds none. Its log names it as
  /// [what], never by its token, nor its note.
  Future<_Took> _relay(
    String token,
    Map<String, String> fields,
    cloud.PushKind kind,
    String what,
  ) async {
    for (var retry = 0; ; retry++) {
      if (_closed) return _Took.stop;
      final String? noteKey;
      try {
        noteKey = await devices.noteKeyOf(token);
      } on Object catch (error) {
        _log('could not read a device\'s note key: $error');
        return _Took.not;
      }
      if (noteKey == null) return _Took.not;
      final String note;
      try {
        note = PushNote.seal(fields, noteKey);
      } on FormatException {
        _log('a device\'s note key isn\'t a key: nothing is sealed to it');
        return _Took.not;
      }
      final cloud.PushAnswer answer;
      try {
        answer = await relay(token, note, kind);
      } on AgentException catch (error) {
        // Unreachable, the account logged it.
        if (error.kind != AgentErrorKind.invalid) return _Took.not;
        return _stop(
          'this machine isn\'t signed in to Ruddr\'s cloud: no push '
          'through its relay',
        );
      }
      switch (answer.outcome) {
        case cloud.PushOutcome.sent:
          _cannot = null;
          return _Took.sent;
        case cloud.PushOutcome.gone:
          await _forget(token);
          return _Took.not;
        case cloud.PushOutcome.later when retry < retries:
          final wait = answer.waitSeconds;
          await Future.any([
            Future<void>.delayed(
              wait != null && wait >= 0
                  ? Duration(seconds: wait)
                  : _backoff(retry),
            ),
            _closing.future,
          ]);
          continue;
        case cloud.PushOutcome.noPlan:
          return _stop(
            'Ruddr\'s account holds no plan that pushes now: no push '
            'through its relay',
          );
        case cloud.PushOutcome.off:
          return _stop(
            'Ruddr\'s cloud pushes nothing now: no push through its relay',
          );
        case cloud.PushOutcome.later ||
            cloud.PushOutcome.failed ||
            cloud.PushOutcome.unknown:
          _log('Ruddr\'s relay couldn\'t push $what (${answer.outcome.name})');
          return _Took.not;
      }
    }
  }

  /// Logs [reason] unless it was the last one logged; stops the push.
  _Took _stop(String reason) {
    if (_cannot != reason) _log(reason);
    _cannot = reason;
    return _Took.stop;
  }

  /// Forgets [token]'s device, as FCM no longer knows the token.
  Future<void> _forget(String token) async {
    try {
      await devices.forget(token);
      _log('FCM no longer knows a device\'s token: it is forgotten');
    } on Object catch (error) {
      _log('could not forget an unregistered device: $error');
    }
  }

  /// Stops pushing, after the pushes going; one waiting to try again gives
  /// up.
  Future<void> close() async {
    _closed = true;
    if (!_closing.isCompleted) _closing.complete();
    await _pushing;
  }
}

/// What came of a push to one device: [sent] to it, [not] to it, or
/// [stop]ped, with nothing more sent for that push.
enum _Took { sent, not, stop }
