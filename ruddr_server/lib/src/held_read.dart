import 'dart:async';

import 'decisions/ref_follow.dart';
import 'projects/kept_reads.dart';

/// What a read made of files on disk, held for whoever asks, and read again
/// as they change (S808): an ask is answered from what's held, and never
/// comes back for the disk through a loop that's busy. The first ask starts
/// following them, then reads; from then on what's held stands until
/// they're told to have moved, and an ask that comes while they're read
/// again takes that read's answer. However many ask, they're read once.
///
/// It stands only while every write is told ([RefFollow.hearsAll]): where
/// their folder isn't there, on a drive Windows writes, or where they can't
/// be followed, each ask reads them.
///
/// A write is told some milliseconds after it: what must act on a file as
/// it stands this instant reads it itself.
final class HeldRead<T> {
  HeldRead({
    required this._follow,
    required this._read,
    this._holds,
    this._changed,
  });

  /// Follows the files, calling `moved` as they may have changed and once
  /// as it starts.
  final Future<RefFollow> Function(void Function() moved) _follow;

  final Future<T> Function() _read;

  /// Whether what was read stands until they change: not one that couldn't
  /// be read just now, which the next ask reads again. All do without it.
  final bool Function(T value)? _holds;

  /// Told what a read made of them, with what the one before did.
  final void Function(T was, T now)? _changed;

  late final _reads = KeptReads<Null, T>((_) => _readNow());

  Future<RefFollow>? _following;

  /// What follows them, once it does.
  RefFollow? _followed;

  /// The newest read, under way or done; null for none that stands.
  Future<T>? _newest;

  ({T value})? _last;
  var _closed = false;

  /// What the files hold, as last read, or once they're read, the first
  /// time, as they changed, and where nobody tells when they do.
  Future<T> get now => _newest ?? _asked();

  Future<T> _asked() async {
    if (_closed) return _reads.next(null);
    final following = _following ??= _follow(moved);
    final RefFollow follow;
    try {
      follow = await following;
    } on Object {
      // The next ask follows them anew, as this one's read says what's wrong.
      if (identical(_following, following)) _following = null;
      return _reads.next(null);
    }
    if (_closed) return _reads.next(null);
    _followed = follow;
    if (follow.hearsAll) return _newest ?? _again();
    unawaited(follow.looks());
    return _reads.next(null);
  }

  /// The files may have changed: they're read again. Who writes one says so
  /// here, before its write is told, and the next ask has it.
  void moved() {
    final follow = _followed;
    if (follow == null || _closed) return;
    if (follow.hearsAll) {
      _again();
    } else {
      _newest = null;
      // For who's told of the change alone: each ask reads them.
      _reads.next(null).ignore();
    }
  }

  Future<T> _again() {
    final read = _newest = _reads.next(null);
    void drop() {
      if (identical(_newest, read)) _newest = null;
    }

    read.then<void>((value) {
      if (!(_holds?.call(value) ?? true)) drop();
    }, onError: (Object _) => drop());
    return read;
  }

  Future<T> _readNow() async {
    final value = await _read();
    final was = _last;
    _last = (value: value);
    if (was != null && !_closed) _changed?.call(was.value, value);
    return value;
  }

  /// Follows them no more: an ask from then on reads them.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _newest = null;
    try {
      await (await _following)?.stop();
    } on Object {
      // They were never followed.
    }
  }
}
