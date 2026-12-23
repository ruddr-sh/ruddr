import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backend.dart' show Refused;

// What you do shows as you do it (A425; motion.md: "Motion never delays an
// action: a tap, a key or a Send acts at once"). An act of yours makes what
// the app holds of what the server tells what it will be, in the frame of
// the press, and keeps it so until the server answered it and what the
// server tells brought it: from then on the server's word stands, and it
// draws what the act drew already. What the server tells meanwhile stands
// too, but for what an act sets. One refused takes back what it set alone,
// the acts beside it standing; one whose answer was lost stays on its way,
// going again under its id, and says so once [Acts.wait] passed. Acts are
// this window's alone, and go with it: words on their way come back as
// their boxes keep them, and nothing else is remembered.

/// A kind of what the server tells whose things an act can change, each
/// known by a key of its own: a decision by its id, a chat's thread by its.
final class ActsOn<T extends Object> {
  const ActsOn(this.name);

  /// What it is, as a failure names it.
  final String name;

  @override
  String toString() => 'ActsOn($name)';
}

/// What an act makes of one thing of [on], known by [key]: [makes] sets
/// what it sets over the thing as the server tells it, every other part as
/// the server tells it; [shows] says whether the thing, as the server
/// tells it, holds what the act set, which is how the server's word brings
/// it. One that [adds] a thing the server holds none of yet, under a key of
/// its own, as a thread you start, stands with the rest until the server
/// tells the thing: by its key, the one [Acts.act]'s answer gives it, or,
/// before the answer comes, the first of those the server tells that
/// [finds] says is its.
final class Touch<T extends Object> {
  const Touch(
    this.on,
    this.key, {
    required this._makes,
    required this._shows,
    this.adds,
    this._finds,
  });

  final ActsOn<T> on;
  final Object? key;
  final T Function(T held) _makes;
  final bool Function(T held) _shows;
  final bool Function(T held)? _finds;

  /// The thing it adds, while the server tells none of it.
  final T? adds;

  /// What it makes of [held].
  T over(T held) => _makes(held);

  /// Whether [held] holds what it set.
  bool shownBy(T held) => _shows(held);

  /// Whether [held], told before the answer came, is the thing it adds.
  bool isAdded(T held) => _finds?.call(held) ?? false;
}

/// One act of yours on its way: what it changes, each [touches]' own, and
/// what it is for those who read it ([what]), as a decision's answer is.
@immutable
final class Act {
  const Act._(
    this.number,
    this.touches, {
    this.what,
    this.answered = false,
    this.lost = false,
    this.late = false,
    this.brought = const {},
    this.found = const {},
    this.onFound,
  });

  /// What hears the key of the thing a touch of it adds, as the server
  /// told the thing before the answer came ([Touch.isAdded]).
  final void Function(Object? key)? onFound;

  /// Its place among the acts, the first made the lowest: acts on one
  /// thing apply in this order.
  final int number;

  final List<Touch<Object>> touches;

  final Object? what;

  /// Whether the server answered it, taking it.
  final bool answered;

  /// Whether its answer was lost, as the connection dropped under it: it
  /// stays on its way, saying so past [Acts.wait], until the server tells
  /// what it set (A425's answer 2).
  final bool lost;

  /// Whether it has been on its way longer than [Acts.wait] with no answer.
  final bool late;

  /// Its touches, by their places, whose things the server told as they
  /// set them.
  final Set<int> brought;

  /// The keys of the things the server told that its touches that add one
  /// found as theirs before the answer came, by the touches' places.
  final Map<int, Object?> found;

  bool get _settles => (answered || lost) && brought.length == touches.length;

  Act _with({
    List<Touch<Object>>? touches,
    bool? answered,
    bool? lost,
    bool? late,
    Set<int>? brought,
    Map<int, Object?>? found,
  }) => Act._(
    number,
    touches ?? this.touches,
    what: what,
    answered: answered ?? this.answered,
    lost: lost ?? this.lost,
    late: late ?? this.late,
    brought: brought ?? this.brought,
    found: found ?? this.found,
    onFound: onFound,
  );

  /// Whether it touches [key] of [on].
  bool touchesKey(ActsOn<Object> on, Object? key) =>
      touches.any((touch) => identical(touch.on, on) && touch.key == key);
}

/// The acts of yours on their way, in the order you made them ([Acts]).
final actsProvider = NotifierProvider<Acts, List<Act>>(Acts.new);

class Acts extends Notifier<List<Act>> {
  /// How long an act waits for its answer before it says it's on its way,
  /// as a message of yours waits for its copy (chat.md, *Your message
  /// shows as you send it*).
  static const wait = Duration(seconds: 10);

  var _made = 0;

  /// What the server told last of each kind an act touched, by the things'
  /// keys: what an act made now is held to.
  final _told = <ActsOn<Object>, Map<Object?, Object>>{};

  final _waits = <int, Timer>{};

  @override
  List<Act> build() {
    ref.onDispose(() {
      for (final waiting in _waits.values) {
        waiting.cancel();
      }
      _waits.clear();
    });
    return const [];
  }

  /// Makes the act of [touches] on its way, at once, then gives it to the
  /// server with [send], and answers what [send] answered. Once it's
  /// answered, [landed], when given, says what it touches from then on, as
  /// a thing it added under a key of its own then has the server's; before
  /// that, [found] hears the server's key of a thing it added that the
  /// server told before the answer came. The server's refusal ([Refused])
  /// takes back what it set, and throws on. Any other failure [send]
  /// throws, as a connection that dropped, loses its answer: it stays on
  /// its way, late past [wait], until the server tells what it set, and
  /// throws on.
  Future<T> act<T>(
    List<Touch<Object>> touches,
    Future<T> Function() send, {
    Object? what,
    List<Touch<Object>> Function(T answer)? landed,
    void Function(Object? key)? found,
  }) async {
    final number = ++_made;
    final open = {
      for (final act in state)
        for (final touch in act.touches) (touch.on, touch.key),
    };
    state = [
      ...state,
      Act._(
        number,
        touches,
        what: what,
        onFound: found,
        // What the server tells already as the act sets it, with no other
        // act on it before, has been brought.
        brought: {
          for (final (at, touch) in touches.indexed)
            if (!open.contains((touch.on, touch.key)) && _shownNow(touch)) at,
        },
      ),
    ];
    _waits[number] = Timer(wait, () => _late(number));
    final T answer;
    try {
      answer = await send();
    } on Refused {
      _drop(number);
      rethrow;
    } catch (_) {
      _lost(number);
      rethrow;
    }
    _answered(number, landed?.call(answer));
    return answer;
  }

  /// Whether what the server told last of [touch]'s thing holds what it
  /// sets.
  bool _shownNow(Touch<Object> touch) => switch (_told[touch.on]?[touch.key]) {
    final held? => touch.shownBy(held),
    null => false,
  };

  /// Whether an act touches anything of [on].
  bool touchesAny(ActsOn<Object> on) =>
      state.any((act) => act.touches.any((touch) => identical(touch.on, on)));

  /// Whether an act not answered yet touches [key] of [on].
  bool going(ActsOn<Object> on, Object? key) =>
      state.any((act) => !act.answered && act.touchesKey(on, key));

  /// What the latest act on its way on [key] of [on] is for ([Act.what]);
  /// null with none.
  Object? whatOf(ActsOn<Object> on, Object? key) =>
      state.reversed.where((act) => act.touchesKey(on, key)).firstOrNull?.what;

  /// [held], what the server tells of [on], each thing known by [keyOf], as
  /// the acts on their way make it: each thing as they set it, in the order
  /// they were made, then the things they add that the server doesn't tell
  /// yet, those [holds] says [held]'s list holds when it's one of several,
  /// as a chat's threads are. [held] itself while none touches it.
  List<T> over<T extends Object>(
    ActsOn<T> on,
    List<T> held,
    Object? Function(T thing) keyOf, {
    bool Function(T added)? holds,
  }) {
    final touching = [
      for (final act in state)
        for (final (at, touch) in act.touches.indexed)
          if (identical(touch.on, on)) (act, at, touch),
    ];
    if (touching.isEmpty) return held;
    // A thing the server tells that an added one found stands under its
    // key, as what it set does on it.
    Object? keyIn(Act act, int at, Touch<Object> touch) =>
        act.found[at] ?? touch.key;
    // Each touch is of [on]'s kind, whatever the type it was made under.
    T make(T thing, Object? key) {
      var made = thing;
      for (final (act, at, touch) in touching) {
        if (keyIn(act, at, touch) == key) made = touch.over(made) as T;
      }
      return made;
    }

    final keys = {for (final thing in held) keyOf(thing)};
    return [
      for (final thing in held) make(thing, keyOf(thing)),
      for (final (act, at, touch) in touching)
        if (touch.adds case final T added
            when !act.found.containsKey(at) &&
                !keys.contains(touch.key) &&
                (holds?.call(added) ?? true))
          make(added, touch.key),
    ];
  }

  /// The server told [held] of [on], each thing known by [keyOf]: each act
  /// whose thing it tells as the act set it has been brought there, and one
  /// both answered and brought leaves, the server's word standing.
  ///
  /// Where [held] is one of the places that show a thing, and a place that
  /// doesn't hold it has nothing to bring, [absentBrings]: a touch on a
  /// thing it no longer holds has been brought there, as a chat's model
  /// dropped from the window holds nothing to wait for.
  void heard<T extends Object>(
    ActsOn<T> on,
    List<T> held,
    Object? Function(T thing) keyOf, {
    bool absentBrings = false,
  }) {
    final byKey = {for (final thing in held) keyOf(thing): thing};
    _told[on] = byKey;
    if (state.isEmpty) return;
    var changed = false;
    final now = <Act>[];
    for (final act in state) {
      final heard = _hear(act, on, byKey, held, keyOf, absentBrings);
      if (!identical(heard, act)) changed = true;
      // What a touch that adds found as its own, told as the hearing ends.
      if (heard.onFound case final onFound?) {
        for (final MapEntry(key: at, value: key) in heard.found.entries) {
          if (!act.found.containsKey(at)) scheduleMicrotask(() => onFound(key));
        }
      }
      if (heard._settles) {
        _waits.remove(act.number)?.cancel();
        continue;
      }
      now.add(heard);
    }
    if (changed) state = List.unmodifiable(now);
  }

  Act _hear<T extends Object>(
    Act act,
    ActsOn<T> on,
    Map<Object?, T> byKey,
    List<T> held,
    Object? Function(T thing) keyOf,
    bool absentBrings,
  ) {
    var brought = act.brought;
    var found = act.found;
    for (final (at, touch) in act.touches.indexed) {
      if (!identical(touch.on, on) || brought.contains(at)) continue;
      final typed = touch;
      var key = found[at] ?? typed.key;
      var thing = byKey[key];
      // A thing it adds, told before its answer named it: the first the
      // server tells that it finds its own, and that no other act found.
      if (thing == null && typed.adds != null && !act.answered) {
        final taken = {
          for (final other in state)
            if (other.number != act.number) ...other.found.values,
        };
        thing = held
            .where(
              (each) => !taken.contains(keyOf(each)) && typed.isAdded(each),
            )
            .firstOrNull;
        if (thing != null) {
          key = keyOf(thing);
          found = {...found, at: key};
        }
      }
      if (thing == null
          ? absentBrings && typed.adds == null
          : typed.shownBy(thing)) {
        brought = {...brought, at};
      }
    }
    if (identical(brought, act.brought) && identical(found, act.found)) {
      return act;
    }
    return act._with(brought: brought, found: found);
  }

  void _answered(int number, List<Touch<Object>>? landed) {
    if (!ref.mounted) return;
    _waits.remove(number)?.cancel();
    final act = state.where((each) => each.number == number).firstOrNull;
    if (act == null) return;
    var answered = act._with(answered: true, late: false);
    if (landed != null) {
      // What it touches from now on: each brought already as the server
      // tells it now.
      answered = answered._with(
        touches: landed,
        found: const {},
        brought: {
          for (final (at, touch) in landed.indexed)
            if (_shownNow(touch)) at,
        },
      );
    }
    state = List.unmodifiable([
      for (final each in state)
        if (each.number != number) each else if (!answered._settles) answered,
    ]);
  }

  void _lost(int number) {
    if (!ref.mounted) return;
    final act = state.where((each) => each.number == number).firstOrNull;
    if (act == null) return;
    final lost = act._with(lost: true);
    if (lost._settles) return _drop(number);
    state = List.unmodifiable([
      for (final each in state) each.number == number ? lost : each,
    ]);
  }

  void _late(int number) {
    _waits.remove(number);
    if (!ref.mounted) return;
    state = List.unmodifiable([
      for (final act in state)
        act.number == number && !act.answered ? act._with(late: true) : act,
    ]);
  }

  void _drop(int number) {
    _waits.remove(number)?.cancel();
    if (!ref.mounted) return;
    state = List.unmodifiable([
      for (final act in state)
        if (act.number != number) act,
    ]);
  }
}

/// Whether an act on [key] of [on] has been on its way past [Acts.wait],
/// its answer not come: what it set shows "On its way" (A425).
bool lateIn(List<Act> acts, ActsOn<Object> on, Object? key) =>
    acts.any((act) => act.late && act.touchesKey(on, key));

/// [listed], what the server tells of [on], each thing known by [keyOf], as
/// the acts on their way make it ([Acts.over]): told to the acts as it
/// comes, as their word on what they brought, and again as they change.
Stream<List<T>> listedWithActs<T extends Object>(
  Ref ref,
  ActsOn<T> on,
  Stream<List<T>> listed,
  Object? Function(T thing) keyOf, {
  List<T> Function(List<T> made, List<T> held)? keeps,
}) {
  // At once, so that each list comes when the backend's does.
  final shown = StreamController<List<T>>(sync: true);
  List<T>? last;
  List<T>? sent;
  var hearing = false;
  void show(List<T> held) {
    final made = ref.read(actsProvider.notifier).over(on, held, keyOf);
    final kept = identical(made, held) ? held : keeps?.call(made, held) ?? made;
    if (identical(kept, sent)) return;
    sent = kept;
    shown.add(kept);
  }

  ref.listen(actsProvider, (_, _) {
    if (hearing) return;
    if (last case final held?) show(held);
  });
  final told = listed.listen((held) {
    last = held;
    hearing = true;
    try {
      ref.read(actsProvider.notifier).heard(on, held, keyOf);
    } finally {
      hearing = false;
    }
    sent = null;
    show(held);
  }, onError: shown.addError);
  ref.onDispose(() {
    told.cancel();
    shown.close();
  });
  return shown.stream;
}
