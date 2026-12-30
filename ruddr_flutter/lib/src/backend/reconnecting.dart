import 'dart:async';
import 'dart:math' show min;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:ruddr_client/server_lacks.dart';

import 'backend.dart' show Refused;
import 'reach.dart';
import 'server_api.dart'
    show ServerGone, ServerMoved, isLineGone, isTokenRefusal;

/// How long the app waits before it opens a dropped stream again, after
/// [attempt] tries in a row that brought nothing: half a second, doubling to
/// 4 s, where it stays, so that a stream is back within 4 s of the server
/// listening again, however long it was away (SPEC §12.4).
Duration backoff(int attempt) {
  const first = Duration(milliseconds: 500);
  const longest = Duration(seconds: 4);
  if (attempt >= _longestFrom) return longest;
  return first * (1 << attempt);
}

/// The try from which [backoff] grows no more.
const _longestFrom = 3;

/// How long the app waits before it opens a stream again that failed by itself,
/// its server there, after [failures] in a row before it (A778): as [wait] has a
/// dropped one's, then on doubling to a minute. One that fails each time, as at an
/// event this app can't read, has the server tell it all it told before each time
/// too.
Duration failureBackoff(
  int failures, {
  Duration Function(int attempt) wait = backoff,
}) {
  const longest = Duration(minutes: 1);
  final more = failures - _longestFrom;
  if (more <= 0) return wait(failures);
  // Well past a minute by the tenth, and never past what an int holds.
  final after = wait(_longestFrom) * (1 << min(more, 10));
  return after < longest ? after : longest;
}

/// The events of what [open] opens, opened again each time it ends, as when
/// the server's WebSocket drops (SPEC §12.4): after a wait that grows with
/// each try that brings nothing, from [backoff]. Each opening starts with
/// what the server sends a new watcher, such as its snapshot or `resync`.
///
/// One that fails by itself, its server there, waits longer each time, up to a
/// minute, whatever it brought before it failed ([failureBackoff]; A778): as one
/// that ends at an event this app can't read, or that the server closes. It waits
/// as after a first failure again once it has stood for [stands] since it opened.
/// A connection that went ([isLineGone]) is none, however short it stood, nor is
/// a refusal that passes or of the app's token.
///
/// The server's own errors, such as a chat it doesn't have, end the stream:
/// opening it again would bring them again. One [transient] names, as hc's
/// connection gone, passes, and is a drop. With [dropped], each drop, and
/// each opening that fails after it, says so with its event, ahead of the
/// wait. An event [last] says is the last, as a terminal's end, ends the
/// stream after it: there's nothing to open again.
///
/// It tells [reach] each wait, whether the PC said that its server isn't
/// there ([ServerGone]), and each event, as the server heard (loading.md,
/// *Out of reach*); [Reach.tryNow] ends its wait at once, and
/// [Reach.tryAnew] does and has the waits after it grow from the first
/// again. One that was open until then, as while the phone slept, its end
/// heard only as you're back, opens again at once, that once (A616): the next
/// wait is the first.
///
/// With [repaired], the server's refusal of the app's token
/// ([isTokenRefusal]) is no drop (S446): the server is there, and the app
/// isn't paired with it, or no more. It opens again once [repaired], asked
/// as it opened, says the app was paired since, as after its claim; it
/// tells nothing meanwhile, and waits no time.
///
/// A server that has no such stream, as one older than the app ([ServerLacks];
/// A642), is asked for it no more: its answer is the stream's error, which
/// stays open, and it opens again once [reach] hears the server after a drop
/// ([Reach.heardAgain]), as each new version of the server comes by a restart.
/// Without a [reach], which alone hears that, it ends.
///
/// One that ends as the phone's PC was found nearer ([ServerMoved]; A435)
/// opens again at once, where the PC is now, with its [dropped] event, as
/// what it told starts over: [reach] hears nothing of it, as the server
/// never went.
///
/// While [rests] is true, as with the window minimised, nothing is open and
/// nothing waits (A653): what was goes, with its [dropped] event, [reach]
/// hearing nothing of it, and it opens again as [rests] turns.
Stream<T> reconnecting<T>(
  Stream<T> Function() open, {
  Duration Function(int attempt) wait = backoff,
  T Function()? dropped,
  bool Function(T event)? last,
  bool Function(Refused refused)? transient,
  Reach? reach,
  Future<void> Function()? repaired,
  ValueListenable<bool>? rests,
  Duration stands = const Duration(seconds: 30),
}) => Stream.multi((listener) {
  StreamSubscription<T>? current;
  Timer? waiting;
  var attempt = 0;
  // The attempt its waits grow from, and how many times [reach] had begun
  // them anew by then.
  var first = 0;
  var anew = reach?.anew ?? 0;
  // How many times in a row it failed by itself, and how long it has stood open.
  var failures = 0;
  final standing = clock.stopwatch();
  var over = false;
  // What opens it again once the server that lacks it is back.
  void Function()? whenBack;
  // Whether it brought something since it last opened.
  var heard = false;
  // Which opening is the one that counts: one a rest ended says nothing more.
  var opening = 0;
  late final void Function() connect;

  bool ends(Object error) =>
      error is Refused && !(transient?.call(error) ?? false);

  /// Whether [reach] began its waits anew since its last try, which then
  /// grow from the first.
  bool beginsAnew() {
    if (reach == null || reach.anew == anew) return false;
    anew = reach.anew;
    first = attempt;
    return true;
  }

  /// It stands open no more: what failed before it counts no more where it stood
  /// long enough.
  void stood() {
    if (standing.elapsed >= stands) failures = 0;
    standing
      ..stop()
      ..reset();
  }

  void again({bool gone = false, bool byItself = true}) {
    if (over) return;
    if (dropped != null) listener.add(dropped());
    final atOnce = beginsAnew() && heard;
    final after = switch (byItself) {
      _ when atOnce => Duration.zero,
      true => failureBackoff(failures, wait: wait),
      false => wait(attempt - first),
    };
    reach?.waits(
      listener,
      after: after,
      gone: gone,
      byItself: byItself,
      now: () {
        if (!(waiting?.isActive ?? false)) return;
        waiting?.cancel();
        // The try it's given as the phone is back.
        beginsAnew();
        connect();
      },
    );
    if (byItself) {
      failures++;
    } else if (!atOnce) {
      attempt++;
    }
    waiting = Timer(after, connect);
  }

  void waitsForAnother(Reach reach) {
    reach.forget(listener);
    void back() {
      reach.heardAgain.removeListener(back);
      whenBack = null;
      connect();
    }

    reach.heardAgain.addListener(whenBack = back);
  }

  void turn() {
    // One the server lacks waits for another server, rest or none.
    if (whenBack != null) return;
    if (!rests!.value) return connect();
    opening++;
    stood();
    waiting?.cancel();
    reach?.forget(listener);
    unawaited(current?.cancel());
    current = null;
    attempt = first = 0;
    if (dropped != null) listener.add(dropped());
  }

  void end([Object? error, StackTrace? stack]) {
    over = true;
    rests?.removeListener(turn);
    reach?.forget(listener);
    unawaited(current?.cancel());
    if (error != null) listener.addError(error, stack);
    listener.close();
  }

  connect = () {
    if (over || (rests?.value ?? false)) return;
    final here = ++opening;
    reach?.connects(listener);
    heard = false;
    // Asked before it opens: a pairing after a refused opening opens it
    // again, however soon after it came.
    final pairedSince = repaired?.call();
    var refused = false;
    var moved = false;
    var gone = false;
    var lacked = false;
    // Whether what it ended with is nothing of its own.
    var line = false;
    standing
      ..reset()
      ..start();
    final Stream<T> stream;
    try {
      stream = open();
    } catch (error, stack) {
      stood();
      return ends(error) ? end(error, stack) : again();
    }
    current = stream.listen(
      (event) {
        attempt = first = 0;
        heard = true;
        reach?.answered(listener);
        listener.add(event);
        if (last?.call(event) ?? false) end();
      },
      onError: (Object error, StackTrace stack) {
        line = isLineGone(error) || isTokenRefusal(error) || error is Refused;
        if (error is ServerMoved) {
          moved = true;
        } else if (pairedSince != null && isTokenRefusal(error)) {
          refused = true;
        } else if (error is ServerGone) {
          gone = true;
        } else if (error is ServerLacks) {
          lacked = true;
          listener.addError(error, stack);
        } else if (ends(error)) {
          end(error, stack);
        }
      },
      onDone: () {
        if (over || here != opening) return;
        stood();
        if (moved) {
          if (dropped != null) listener.add(dropped());
          connect();
        } else if (refused) {
          pairedSince!.then((_) {
            if (here == opening) connect();
          }).ignore();
        } else if (lacked) {
          reach == null ? end() : waitsForAnother(reach);
        } else {
          again(gone: gone, byItself: !line);
        }
      },
    );
  };

  rests?.addListener(turn);
  connect();
  listener.onCancel = () {
    over = true;
    rests?.removeListener(turn);
    reach?.forget(listener);
    if (whenBack case final back?) reach?.heardAgain.removeListener(back);
    waiting?.cancel();
    return current?.cancel();
  };
});
