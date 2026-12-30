import 'dart:math' as math;

import 'chat_order.dart';
import 'thread.dart';

/// A chat's turn as its agent writes: the one it grew from, with what came
/// since, which is put in its place only once somebody reads the turn, as
/// its chat opens. So a line costs what it holds, however long the turn it
/// comes in (A653).
class GrowingTurn implements ThreadPage {
  GrowingTurn._(this._from, this._came, this._upTo, this._waiting);

  /// [turn] with what [change] brings: each item in place of the one with
  /// its id, or where the chat's transcript has it ([placeOf]; A544), those
  /// that went gone, and its answers.
  factory GrowingTurn.after(ThreadPage turn, ThreadChange change) {
    final came = (
      items: change.items,
      went: {...change.gone, ...change.pulled},
      answers: change.answers,
    );
    final more = change.items.length + change.gone.length;
    if (turn is GrowingTurn && turn._growsOn) {
      return GrowingTurn._(
        turn._from,
        turn._came..add(came),
        turn._upTo + 1,
        turn._waiting + more,
      );
    }
    return GrowingTurn._(
      turn is GrowingTurn ? turn._whole : turn,
      [came],
      1,
      more,
    );
  }

  /// How much waits at least before a turn nobody reads puts it in place.
  static const _leastPut = 64;

  final ThreadPage _from;

  /// What came since [_from], the first [_upTo] of it this turn's: the turns
  /// it grows into share it.
  final List<_Came> _came;
  final int _upTo;

  /// How many items wait to be put in place.
  final int _waiting;

  /// Whether what comes next joins what waits: not once this turn was read,
  /// nor another grew from it, nor once as much waits as it grew from holds,
  /// so that an item told again and again, as a command's as it runs, isn't
  /// kept each time.
  bool get _growsOn =>
      !_read &&
      _upTo == _came.length &&
      _waiting < math.max(_leastPut, _from.items.length);

  /// It with everything in its place, put there as it's first read.
  ThreadPage get _whole => _put.page ??= _putAll();
  final _put = _Put();

  bool get _read => _put.page != null;

  @override
  List<ThreadItem> get items => _whole.items;

  @override
  Map<String, CliAnswer> get answers => _whole.answers;

  @override
  String? get before => _from.before;

  @override
  PageLead? get lead => _from.lead;

  ThreadPage _putAll() {
    final items = [..._from.items];
    final answers = {..._from.answers};
    // Where each item stands, by its id.
    final places = <String, int>{};
    void placed(int from) {
      for (var at = items.length - 1; at >= from; at--) {
        places[items[at].id] = at;
      }
    }

    placed(0);
    for (final came in _came.take(_upTo)) {
      if (came.went.any(places.containsKey)) {
        items.removeWhere((item) => came.went.contains(item.id));
        places.clear();
        placed(0);
      }
      // A line of Ruddr's of a time before the turn, as a thread's on a
      // message far up, is its history's, and comes with its page.
      final times = TimesHeld(items, atStart: before == null);
      for (final item in came.items) {
        if (places[item.id] case final at?) {
          items[at] = item;
        } else if (!isRuddrs(item) || times.hold(item)) {
          final at = placeOf(items, item);
          items.insert(at, item);
          placed(at);
        }
      }
      answers.addAll(came.answers);
    }
    return ThreadPage(
      items: List.unmodifiable(items),
      before: before,
      answers: answers,
      lead: lead,
    );
  }
}

/// What one change of a chat's thread brings its turn.
typedef _Came = ({
  List<ThreadItem> items,
  Set<String> went,
  Map<String, CliAnswer> answers,
});

/// A turn's everything in its place, once it's read.
class _Put {
  ThreadPage? page;
}
