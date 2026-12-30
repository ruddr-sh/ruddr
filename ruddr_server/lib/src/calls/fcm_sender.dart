import 'dart:async';

import 'package:characters/characters.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

import '../generated/protocol.dart';
import 'devices.dart';
import 'push_sender.dart' show PushSender;

/// What a push names (SPEC §24): the call's type and the ids of what it
/// names, which a tap opens. Its gone names the call's own, which a page's
/// questions' push doesn't once the first of them was answered before it left
/// (S874): a phone knows it by the call's row.
typedef PushData = ({
  CallType type,
  int? chatId,
  int? decisionId,
  String? approvalId,
  int? threadId,
});

/// What came of a push (S834): the ids of the devices the relay sent it to,
/// and whether it's still [owed] to one it couldn't be sent to now, which
/// [PushSender] sends it to again.
typedef Pushed = ({List<int> reached, bool owed});

/// A call's words, as its notification says them (A386; calls.md, *A42's
/// answers*): its [heading], its chat and its kind, over its [title], which
/// a call's push carries sealed beside its [PushData], so that the phone
/// shows them with nothing asked of this machine (S557, A576). A gone
/// carries none.
typedef PushWords = ({String heading, String? title});

/// Pushes calls to the phones (S51; SPEC §24), through Anywhere's relay
/// alone (S449): to each device that gave its note key, the push's data
/// sealed to that key ([PushNote]), a call's with its words, which the
/// cloud sends on as an FCM data message, while this machine is signed in
/// to it. The words are cut so that no note is over [noteLimit], its type
/// and ids whole (S557). Nothing configures it,
/// and nothing else pushes: a device with no note key gets nothing, as
/// every device does while the machine is signed out.
///
/// Each try is sealed to the key its device holds as it goes, so one whose
/// key a reset took meanwhile, or forgotten, gets nothing more.
///
/// The relay's answers: sent, the device reached; gone, the device
/// forgotten; later, tried again up to [retries] more times, after its
/// wait, else [backoff]; failed, or one this server doesn't know, logged.
/// A push that couldn't leave is owed still (S834; [Pushed]): the cloud out
/// of reach, later past its tries, or this server stopping meanwhile.
/// One that says nothing goes now (no plan, the cloud's pushes off, or the
/// machine signed out) is logged once, until a push goes through, and
/// nothing more is sent for that push. Pushes go one at a time, their
/// devices one after another, and a call's gone (S112), the same data with
/// `gone: "1"`, goes as they do, to the devices its push reached. Both name
/// the call's own row, `callId`, which no other call has, so that the phone
/// tells it from another alike, and a gone takes down its call's
/// notification alone (S564).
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

  /// The most characters a push's note may be: 3 KB, well under the 4 KB
  /// APNs takes for a push's whole payload, beside the `aps` the relay adds
  /// and FCM's own keys (S557).
  static const noteLimit = 3072;

  /// Why the last push couldn't go through the relay, as logged once; null
  /// once one went.
  String? _cannot;

  var _pushing = Future<void>.value();
  var _closed = false;
  final _closing = Completer<void>();

  /// Pushes [data], the call's of the row [call], with the call's [words]
  /// and the [day] its title names, which the phone writes by its own clock
  /// (S846), to every device but those of the ids in [but], which it reached
  /// before, after the pushes before it. What came of it: the devices the
  /// relay sent it to are its gone's ([gone]).
  Future<Pushed> push(
    int call,
    PushData data,
    PushWords? words, {
    SaidDay? day,
    Set<int> but = const {},
  }) => _inTurn(
    () => _sendAll(
      call,
      data,
      words: words,
      day: day,
      gone: false,
      but: but,
    ),
  );

  /// Tells the devices of the ids in [reached], those still registered,
  /// that [data]'s call, of the row [call], is gone (S112), after the
  /// pushes before it: its push's data with `gone: "1"`, and none of its
  /// words, which takes its notification down.
  Future<void> gone(int call, PushData data, List<int> reached) =>
      _inTurn(() => _sendAll(call, data, gone: true, to: reached.toSet()));

  /// Tells every device that the computer called [name], the one of the
  /// EndpointId [pc] (S477), goes to sleep at [at] (S892; loading.md, *Your
  /// computer asleep*): at once, each beside the others and none behind the
  /// pushes under way, once each, as it sleeps whether or not they arrive.
  /// In the background, as a call's gone is, with no words to show.
  Future<void> asleep({
    required DateTime at,
    required String name,
    String? pc,
  }) async {
    final fields = {
      'type': 'asleep',
      'at': '${at.millisecondsSinceEpoch}',
      'name': name,
      'pc': ?pc,
    };
    await Future.wait([
      for (final device in await devices.all())
        if (device.noteKey case final noteKey?)
          _relay(
            device.fcmToken,
            fields,
            cloud.PushKind.background,
            'that the computer sleeps',
            retries: 0,
            sealedTo: noteKey,
          ),
    ]);
  }

  /// Runs [send] after the sends before it.
  Future<T> _inTurn<T>(Future<T> Function() send) {
    final sent = _pushing.then((_) => send());
    _pushing = sent.then<void>((_) {}, onError: (Object _) {});
    return sent;
  }

  /// Sends [call]'s [data], with its [words] and [day], or its [gone], to
  /// every device, or to those whose ids are [to], none of those in [but],
  /// one after another; what came of it.
  Future<Pushed> _sendAll(
    int call,
    PushData data, {
    required bool gone,
    PushWords? words,
    SaidDay? day,
    Set<int>? to,
    Set<int> but = const {},
  }) async {
    if (_closed) return (reached: const <int>[], owed: true);
    final List<Device> targets;
    try {
      targets = [
        for (final device in await devices.all())
          if ((to == null || to.contains(device.id)) &&
              !but.contains(device.id))
            device,
      ];
    } on Object catch (error) {
      _log('could not read the devices to push to: $error');
      return (reached: const <int>[], owed: true);
    }
    final fields = _withinLimit({
      'type': data.type.name,
      'callId': '$call',
      'chatId': ?data.chatId?.toString(),
      'decisionId': ?data.decisionId?.toString(),
      'approvalId': ?data.approvalId,
      'threadId': ?data.threadId?.toString(),
      if (gone) 'gone': '1',
      if (words != null && !gone) ...{
        'heading': words.heading,
        'title': ?words.title,
        if (day != null) ...{
          'said': day.said,
          'saidAt': '${day.at.millisecondsSinceEpoch}',
        },
      },
    });
    final what = gone
        ? 'a ${data.type.name} call\'s gone'
        : 'a ${data.type.name} call';
    final reached = <int>[];
    var owed = false;
    for (final device in targets) {
      final took = await _relay(
        device.fcmToken,
        fields,
        gone ? cloud.PushKind.background : cloud.PushKind.alert,
        what,
      );
      switch (took) {
        case _Took.sent:
          reached.add(device.id!);
        case _Took.not:
          break;
        case _Took.later:
          owed = true;
        case _Took.away:
          return (reached: reached, owed: true);
        case _Took.stop:
          return (reached: reached, owed: owed);
      }
    }
    return (reached: reached, owed: owed);
  }

  /// Sends [fields], a data message's, to the phone of [token] through
  /// [relay] as a push of [kind], each try sealed to the note key its device
  /// holds then; none to a device that holds none. Its log names it as
  /// [what], never by its token, nor its note. Tried [retries] more times
  /// after an answer of later, [this.retries] unless given; and sealed to
  /// [sealedTo] where whoever sends it has just read that key.
  Future<_Took> _relay(
    String token,
    Map<String, String> fields,
    cloud.PushKind kind,
    String what, {
    int? retries,
    String? sealedTo,
  }) async {
    final most = retries ?? this.retries;
    for (var retry = 0; ; retry++) {
      if (_closed) return _Took.away;
      final String? noteKey;
      try {
        noteKey = sealedTo ?? await devices.noteKeyOf(token);
      } on Object catch (error) {
        _log('could not read a device\'s note key: $error');
        return _Took.later;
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
        if (error.kind != AgentErrorKind.invalid) return _Took.away;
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
        case cloud.PushOutcome.later when retry < most:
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
          return answer.outcome == cloud.PushOutcome.later
              ? _Took.later
              : _Took.not;
      }
    }
  }

  /// [fields] with their words cut so that their note is at most
  /// [noteLimit] (PushNote.lengthOf): the title first, to as many of its
  /// first characters as fit, then an ellipsis, or left out when none fit,
  /// then the heading so; its type and ids whole.
  static Map<String, String> _withinLimit(Map<String, String> fields) {
    var within = fields;
    for (final name in const ['title', 'heading']) {
      if (PushNote.lengthOf(within) <= noteLimit) return within;
      final words = within[name];
      if (words == null) continue;
      final characters = words.characters.toList();
      Map<String, String> keeping(int count) => {
        ...within,
        name: '${characters.take(count).join()}…',
      };
      // The most characters that fit, by halves, below all of them, which
      // don't fit even without the ellipsis: none when the first doesn't.
      var fit = 0;
      var over = characters.length;
      while (over - fit > 1) {
        final middle = (fit + over) ~/ 2;
        if (PushNote.lengthOf(keeping(middle)) <= noteLimit) {
          fit = middle;
        } else {
          over = middle;
        }
      }
      if (fit > 0) {
        within = keeping(fit);
      } else {
        within = {...within}..remove(name);
      }
    }
    return within;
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

/// What came of a push to one device: [sent] to it; [not] to it, nor to be;
/// to it [later] (S834); or nothing more sent for that push: its way out is
/// [away], and it goes later to it and the rest, or [stop]ped, and it goes
/// to none of them.
enum _Took { sent, not, later, away, stop }
