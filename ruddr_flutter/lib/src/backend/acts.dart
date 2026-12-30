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
// going again under its id, and says so once [Acts.wait] passed, or as it
// waits for the server. Acts are this window's alone, and go with it: words
// on their way come back as their boxes keep them, and nothing else is
// remembered.

/// A kind of what the server tells whose things an act can change, each
/// known by a key of its own: a decision by its id, a chat's thread by its.
final class ActsOn<T extends Object> {
  const ActsOn(this.name, {this.goesAgain = false});

  /// What it is, as a failure names it.
  final String name;

  /// Whether an act on it goes again once the server is heard after a drop,
  /// as `sendOnce` has it: what the server lists all again then can come
  /// before it takes the act, so it has no word on one it hasn't answered,
  /// which stands until the server tells it (A663).
  final bool goesAgain;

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
/// [finds] says is its. One that [reads] what it sets lets the server move
/// past it once it answered ([readOf]).
final class Touch<T extends Object> {
  const Touch(
    this.on,
    this.key, {
    required T Function(T held) this._makes,
    required bool Function(T held) this._shows,
    this.adds,
    this.goesAgain = false,
    this._finds,
    this._reads,
  }) : _fromTold = null,
       removes = false;

  /// One whose [makes] sets what it sets from the thing as the server
  /// tells it, `told`, over what the acts before it `made` of it: a name
  /// you clear shows the server's again, over a rename of yours still on
  /// its way (A426).
  const Touch.fromTold(
    this.on,
    this.key, {
    required T Function(T made, T told) makes,
    required bool Function(T held) this._shows,
  }) : _makes = null,
       _fromTold = makes,
       _finds = null,
       _reads = null,
       adds = null,
       goesAgain = false,
       removes = false;

  /// One that takes the thing away, as the server will, as a chat you
  /// delete: the server brings it once it tells the thing no more (A426).
  const Touch.removes(this.on, this.key)
    : _makes = null,
      _fromTold = null,
      _shows = null,
      _finds = null,
      _reads = null,
      adds = null,
      goesAgain = false,
      removes = true;

  final ActsOn<T> on;
  final Object? key;
  final T Function(T held)? _makes;
  final T Function(T made, T told)? _fromTold;
  final bool Function(T held)? _shows;
  final bool Function(T held)? _finds;
  final Object? Function(T held)? _reads;

  /// The thing it adds, while the server tells none of it.
  final T? adds;

  /// Whether its act goes again once the server is heard after a drop, where
  /// the others on what it touches don't, as an Allow does among what you do to
  /// a chat ([ActsOn.goesAgain]; A785).
  final bool goesAgain;

  /// Whether it takes the thing away.
  final bool removes;

  /// What it makes of [made], what the acts before it made of the thing
  /// the server tells as [told], or of [made] itself when none did.
  T over(T made, {T? told}) => switch (_fromTold) {
    final fromTold? => fromTold(made, told ?? made),
    null => _makes?.call(made) ?? made,
  };

  /// Whether [held] holds what it set: never, for one that takes it away.
  bool shownBy(T held) => _shows?.call(held) ?? false;

  /// Whether [held], told before the answer came, is the thing it adds.
  bool isAdded(T held) => _finds?.call(held) ?? false;

  /// Whether it reads what it sets from what the server tells ([reads]).
  bool get _readsBack => _reads != null;

  /// What it sets, as [held] has it, when it [reads] it: once the server
  /// answered it, what the server tells reading otherwise than it did at
  /// the answer, and not as it set it, has moved past it, as another
  /// device's choice made since, and brings it, as a plan you pick on a
  /// subscription's row (A426).
  Object? readOf(T held) => _reads?.call(held);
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
    this.read = const {},
    this.relisted = const {},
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

  /// Whether it has been on its way longer than [Acts.wait] with no answer,
  /// or waits for the server, as its send said ([Acts.actThatWaits]).
  final bool late;

  /// Its touches, by their places, whose things the server told as they
  /// set them.
  final Set<int> brought;

  /// The keys of the things the server told that its touches that add one
  /// found as theirs before the answer came, by the touches' places.
  final Map<int, Object?> found;

  /// What its touches that read what they set read of their things as the
  /// server told them when it answered ([Touch.readOf]), by their places.
  final Map<int, Object?> read;

  /// The kinds of what it touches the server listed all again while it was
  /// on its way, not as it set them: its answer settles them as the server
  /// listed them, whose word stands (A426).
  final Set<ActsOn<Object>> relisted;

  bool get _settles => (answered || lost) && brought.length == touches.length;

  Act _with({
    List<Touch<Object>>? touches,
    bool? answered,
    bool? lost,
    bool? late,
    Set<int>? brought,
    Map<int, Object?>? found,
    Map<int, Object?>? read,
    Set<ActsOn<Object>>? relisted,
  }) => Act._(
    number,
    touches ?? this.touches,
    what: what,
    answered: answered ?? this.answered,
    lost: lost ?? this.lost,
    late: late ?? this.late,
    brought: brought ?? this.brought,
    found: found ?? this.found,
    read: read ?? this.read,
    relisted: relisted ?? this.relisted,
    onFound: onFound,
  );

  /// Whether it goes again after a drop, so that what the server lists of [on]
  /// then has no word on it until it's answered.
  bool _goesAgain(ActsOn<Object> on) =>
      on.goesAgain ||
      touches.any((touch) => identical(touch.on, on) && touch.goesAgain);

  /// Whether it touches [key] of [on].
  bool touchesKey(ActsOn<Object> on, Object? key) =>
      touches.any((touch) => identical(touch.on, on) && touch.key == key);

  /// The key of the thing its touch at [at] touches: the one it found as
  /// its own, for one that adds a thing, else its own.
  Object? _keyAt(int at) => found[at] ?? touches[at].key;

  /// Whether one of its touches touches [key] of [on], by the key it
  /// found as its own for one that adds a thing.
  bool _touchesThing(ActsOn<Object> on, Object? key) => touches.indexed.any(
    (each) => identical(each.$2.on, on) && _keyAt(each.$1) == key,
  );

  /// It, every touch of [on] brought, as what the server lists all again
  /// has the last word on what it answered (A426).
  Act _broughtOn(ActsOn<Object> on) {
    final all = {
      for (final (at, touch) in touches.indexed)
        if (identical(touch.on, on)) at,
    };
    return brought.containsAll(all)
        ? this
        : _with(brought: {...brought, ...all});
  }

  /// It, its touches of what [later] touches brought: once a later act
  /// stands as the server tells it, the server took what this one set
  /// there before it (A426), as it took them in turn.
  Act _broughtUnder(Act later) {
    final under = {
      for (final (at, touch) in touches.indexed)
        if (!brought.contains(at) && later._touchesThing(touch.on, _keyAt(at)))
          at,
    };
    return under.isEmpty ? this : _with(brought: {...brought, ...under});
  }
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

  /// What tells each kind that nobody tells as it changes ([toldBy]).
  final _tellers = <ActsOn<Object>, void Function()>{};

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

  /// Whether the server, as it last told [on], holds the thing known by
  /// [key], whatever an act on its way makes of it.
  bool tells(ActsOn<Object> on, Object? key) =>
      _told[on]?.containsKey(key) ?? false;

  /// [tell] tells [on] whole ([heard]) as an act that touches it is made, for
  /// one whose holder tells it only while an act does ([touchesAny]), as the
  /// chats' models: what they hold is gone through for your acts alone, never
  /// at each line an agent writes (A653).
  void toldBy(ActsOn<Object> on, void Function() tell) => _tellers[on] = tell;

  /// Makes the act of [touches] on its way, at once, then gives it to the
  /// server with [send], and answers what [send] answered. Once it's
  /// answered, [landed], when given, says what it touches from then on, as
  /// a thing it added under a key of its own then has the server's, or,
  /// null, that it touches what it did, and none for one the answer
  /// settles; before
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
    List<Touch<Object>>? Function(T answer)? landed,
    void Function(Object? key)? found,
  }) => actThatWaits(
    touches,
    (_) => send(),
    what: what,
    landed: landed,
    found: found,
  );

  /// [act], its [send] given what it says by that the act waits for the
  /// server, as it can't be reached: the act is late from then on, until
  /// it's answered, whatever the connection does meanwhile (A568).
  Future<T> actThatWaits<T>(
    List<Touch<Object>> touches,
    Future<T> Function(void Function() waits) send, {
    Object? what,
    List<Touch<Object>>? Function(T answer)? landed,
    void Function(Object? key)? found,
  }) async {
    for (final on in {for (final touch in touches) touch.on}) {
      if (!touchesAny(on)) _tellers[on]?.call();
    }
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
      answer = await send(() => _late(number));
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

  /// Whether what the server told last of [touch]'s thing, the one [key]
  /// names when given, holds what it sets: for one that takes it away,
  /// that the server, which told the thing's kind, tells it no more.
  bool _shownNow(Touch<Object> touch, {Object? key}) {
    final told = _told[touch.on];
    if (told == null) return false;
    return switch (told[key ?? touch.key]) {
      final held? => !touch.removes && touch.shownBy(held),
      null => touch.removes,
    };
  }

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
    // Each touch is of [on]'s kind, whatever the type it was made under;
    // one that takes the thing away leaves none of it.
    T? make(T thing, Object? key) {
      T? made = thing;
      for (final (act, at, touch) in touching) {
        if (made == null || keyIn(act, at, touch) != key) continue;
        made = touch.removes ? null : touch.over(made, told: thing) as T;
      }
      return made;
    }

    final keys = {for (final thing in held) keyOf(thing)};
    return [
      for (final thing in held) ?make(thing, keyOf(thing)),
      for (final (act, at, touch) in touching)
        if (touch.adds case final T added
            when !act.found.containsKey(at) &&
                !keys.contains(touch.key) &&
                (holds?.call(added) ?? true))
          ?make(added, touch.key),
    ];
  }

  /// The server told [held] of [on], each thing known by [keyOf]: each act
  /// whose thing it tells as the act set it has been brought there, and one
  /// both answered and brought leaves, the server's word standing. Behind
  /// another act on the thing, a touch is brought only as the server's word
  /// changes to what it sets, since what it told before can predate that
  /// act's; and once the server [relisted] everything of [on] again, as it
  /// does after a dropped connection, what it lists has the last word on
  /// every act it answered or lost, and on one still on its way once its
  /// answer comes (A426), but where such an act goes again after the drop
  /// ([ActsOn.goesAgain], [Touch.goesAgain]).
  ///
  /// Where [held] is one of the places that show a thing, and a place that
  /// doesn't hold it has nothing to bring, [absentBrings]: a touch on a
  /// thing it no longer holds has been brought there, as a chat's model
  /// dropped from the window holds nothing to wait for.
  ///
  /// Where each telling lists every thing of [on] as the server holds it
  /// then, as a machine's reading does its subscriptions, [whole]: the
  /// first since an act's answer was lost is the server's word on it, and
  /// brings it, as a listing of everything again does (A426).
  void heard<T extends Object>(
    ActsOn<T> on,
    List<T> held,
    Object? Function(T thing) keyOf, {
    bool absentBrings = false,
    bool relisted = false,
    bool whole = false,
  }) {
    final byKey = {for (final thing in held) keyOf(thing): thing};
    final before = _told[on];
    _told[on] = byKey;
    if (state.isEmpty) return;
    final now = <Act>[];
    for (final act in state) {
      var heard = _hear(
        act,
        on,
        byKey,
        before,
        held,
        keyOf,
        absentBrings,
        ahead: now,
      );
      if ((relisted && heard.answered) || ((relisted || whole) && heard.lost)) {
        heard = heard._broughtOn(on);
      } else if (relisted &&
          !heard._goesAgain(on) &&
          !heard.relisted.contains(on)) {
        heard = heard._with(relisted: {...heard.relisted, on});
      }
      // What a touch that adds found as its own, told as the hearing ends.
      if (heard.onFound case final onFound?) {
        for (final MapEntry(key: at, value: key) in heard.found.entries) {
          if (!act.found.containsKey(at)) scheduleMicrotask(() => onFound(key));
        }
      }
      now.add(heard);
    }
    final settled = _settled(now);
    if (!listEquals(settled, state)) state = List.unmodifiable(settled);
  }

  Act _hear<T extends Object>(
    Act act,
    ActsOn<T> on,
    Map<Object?, T> byKey,
    Map<Object?, Object>? before,
    List<T> held,
    Object? Function(T thing) keyOf,
    bool absentBrings, {
    required List<Act> ahead,
  }) {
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
      final shows = thing == null
          ? typed.removes || (absentBrings && typed.adds == null)
          : !typed.removes && typed.shownBy(thing);
      // What the server tells since its answer, read otherwise than it was
      // then, has moved past what it set.
      if (!shows &&
          thing != null &&
          act.read.containsKey(at) &&
          typed.readOf(thing) != act.read[at]) {
        brought = {...brought, at};
        continue;
      }
      if (!shows) continue;
      final behind = ahead.any((other) => other._touchesThing(on, key));
      final shownBefore = switch (before?[key]) {
        final was? => !typed.removes && typed.shownBy(was),
        null => typed.removes && before != null,
      };
      if (!behind || !shownBefore) brought = {...brought, at};
    }
    if (identical(brought, act.brought) && identical(found, act.found)) {
      return act;
    }
    return act._with(brought: brought, found: found);
  }

  /// [acts], each that settled gone: answered, or lost, and brought
  /// wherever it touches, the server's word standing from then on. One that
  /// goes brings what the acts before it that the server answered, or
  /// lost, set on what it touches, as the server took them before it; and
  /// a touch that no act before it touches any more has been brought where
  /// what the server told last holds what it sets (A426).
  List<Act> _settled(List<Act> acts) {
    var now = acts;
    for (;;) {
      final at = now.indexWhere((act) => act._settles);
      if (at >= 0) {
        final going = now[at];
        _waits.remove(going.number)?.cancel();
        now = [
          for (final (index, act) in now.indexed)
            if (index < at && (act.answered || act.lost))
              act._broughtUnder(going)
            else if (index != at)
              act,
        ];
        continue;
      }
      final shown = _shownFirst(now);
      if (identical(shown, now)) return now;
      now = shown;
    }
  }

  /// [acts], each touch that no act before it touches brought where what
  /// the server told last holds what it sets; [acts] itself where none is.
  List<Act> _shownFirst(List<Act> acts) {
    var changed = false;
    final shown = <Act>[];
    for (final act in acts) {
      final now = {
        for (final (at, touch) in act.touches.indexed)
          if (!act.brought.contains(at) &&
              !shown.any(
                (before) => before._touchesThing(touch.on, act._keyAt(at)),
              ) &&
              _shownNow(touch, key: act._keyAt(at)))
            at,
      };
      if (now.isEmpty) {
        shown.add(act);
      } else {
        changed = true;
        shown.add(act._with(brought: {...act.brought, ...now}));
      }
    }
    return changed ? shown : acts;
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
    for (final relisted in answered.relisted) {
      answered = answered._broughtOn(relisted);
    }
    answered = answered._with(
      read: {
        for (final (at, touch) in answered.touches.indexed)
          if (touch._readsBack)
            if (_told[touch.on]?[answered._keyAt(at)] case final held?)
              at: touch.readOf(held),
      },
    );
    state = List.unmodifiable(
      _settled([
        for (final each in state) each.number == number ? answered : each,
      ]),
    );
  }

  void _lost(int number) {
    if (!ref.mounted) return;
    final act = state.where((each) => each.number == number).firstOrNull;
    if (act == null) return;
    final lost = act._with(lost: true);
    state = List.unmodifiable(
      _settled([for (final each in state) each.number == number ? lost : each]),
    );
  }

  void _late(int number) {
    _waits.remove(number)?.cancel();
    if (!ref.mounted ||
        !state.any(
          (act) => act.number == number && !act.answered && !act.late,
        )) {
      return;
    }
    state = List.unmodifiable([
      for (final act in state)
        act.number == number ? act._with(late: true) : act,
    ]);
  }

  void _drop(int number) {
    _waits.remove(number)?.cancel();
    if (!ref.mounted) return;
    state = List.unmodifiable(
      _settled([
        for (final act in state)
          if (act.number != number) act,
      ]),
    );
  }
}

/// Whether an act on [key] of [on] has been on its way past [Acts.wait], or
/// waits for the server, its answer not come: what it set shows "On its
/// way" (A425; A568).
bool lateIn(List<Act> acts, ActsOn<Object> on, Object? key) =>
    acts.any((act) => act.late && act.touchesKey(on, key));

/// [held], what the server tells of the thing of [on] known by [key], as
/// the acts on their way make it ([Acts.over]), for a provider that reads
/// it from what holds many, as a chat's model holds its decisions and its
/// pages: worked out again only as such an act comes or goes. [held] itself
/// while none touches it.
T actedOn<T extends Object>(Ref ref, ActsOn<T> on, Object? key, T held) {
  // What it makes of it changes only as such an act comes or goes.
  final touching = ref.watch(
    actsProvider.select(
      (acts) => [
        for (final act in acts)
          if (act.touchesKey(on, key)) act.number,
      ].join(' '),
    ),
  );
  if (touching.isEmpty) return held;
  return ref.read(actsProvider.notifier).over(on, [
        held,
      ], (_) => key).firstOrNull ??
      held;
}

/// As [actedOn], for a provider that reads many things of [on] at one go: what
/// each, known by its key, is as the acts on their way make it. Worked out
/// again as an act on any of [on] comes or goes.
T Function(Object? key, T held) actedOnEach<T extends Object>(
  Ref ref,
  ActsOn<T> on,
) {
  final touching = ref.watch(
    actsProvider.select(
      (acts) => [
        for (final act in acts)
          if (act.touches.any((touch) => identical(touch.on, on))) act.number,
      ].join(' '),
    ),
  );
  if (touching.isEmpty) return (_, held) => held;
  final acts = ref.read(actsProvider);
  final notifier = ref.read(actsProvider.notifier);
  return (key, held) => acts.any((act) => act.touchesKey(on, key))
      ? notifier.over(on, [held], (_) => key).firstOrNull ?? held
      : held;
}

/// Whether the act for [what] ([Act.what]), one that touches nothing the
/// server tells, has been on its way past [Acts.wait], its answer not come:
/// a message you stage, by its stage's token, and Draft comment on your
/// review (A509), which say "On its way" where you made them.
final actLateProvider = Provider.autoDispose.family<bool, Object>(
  (ref, what) => ref.watch(
    actsProvider.select(
      (acts) => acts.any((act) => act.late && act.what == what),
    ),
  ),
);

/// [listed], what the server tells of [on], each thing known by [keyOf], as
/// the acts on their way make it ([Acts.over]): told to the acts as it
/// comes, as their word on what they brought, and again as they change.
/// [keeps] makes the list told of what the acts made of a list of the
/// server's, [heard] as it came or drawn again as the acts changed; and
/// [relists] says of a list the server told whether it lists everything of
/// [on] again, as after a dropped connection ([Acts.heard]).
Stream<List<T>> listedWithActs<T extends Object>(
  Ref ref,
  ActsOn<T> on,
  Stream<List<T>> listed,
  Object? Function(T thing) keyOf, {
  List<T> Function(List<T> made, List<T> held, {required bool heard})? keeps,
  bool Function(List<T> held)? relists,
}) => heldWithActs(
  ref,
  on,
  listed,
  (held) => held,
  keyOf,
  withList: (held, made, {required heard}) =>
      keeps?.call(made, held, heard: heard) ?? made,
  relists: relists,
);

/// [told], what the server tells, each holding a list of [on]'s things
/// that [listOf] reads, each known by [keyOf], as the acts on their way
/// make that list, as [listedWithActs] makes a list: [withList] puts what
/// they made back in what held it, [heard] as it came or drawn again as
/// the acts changed, as a machine's reading holds its subscriptions; and
/// where each told lists them all as the server holds them then, [whole]
/// ([Acts.heard]).
Stream<H> heldWithActs<H extends Object, T extends Object>(
  Ref ref,
  ActsOn<T> on,
  Stream<H> told,
  List<T> Function(H held) listOf,
  Object? Function(T thing) keyOf, {
  required H Function(H held, List<T> made, {required bool heard}) withList,
  bool Function(H held)? relists,
  bool whole = false,
}) {
  // At once, so that each comes when the backend's does.
  final shown = StreamController<H>(sync: true);
  H? last;
  H? sent;
  // Whether what it sent last is the server's own, no act touching it.
  var asTold = false;
  var hearing = false;
  void show(H held, {required bool heard}) {
    final list = listOf(held);
    final made = ref.read(actsProvider.notifier).over(on, list, keyOf);
    final untouched = identical(made, list);
    if (untouched && asTold && !heard) return;
    // What the acts alone draw again, as the last of them goes, isn't what
    // the server told: a listing of everything again says it once, as it
    // came, never again as an act goes.
    final kept = untouched && heard ? held : withList(held, made, heard: heard);
    asTold = untouched;
    if (identical(kept, sent)) return;
    sent = kept;
    shown.add(kept);
  }

  ref.listen(actsProvider, (_, _) {
    if (hearing) return;
    if (last case final held?) show(held, heard: false);
  });
  final telling = told.listen((held) {
    last = held;
    hearing = true;
    try {
      ref
          .read(actsProvider.notifier)
          .heard(
            on,
            listOf(held),
            keyOf,
            relisted: relists?.call(held) ?? false,
            whole: whole,
          );
    } finally {
      hearing = false;
    }
    sent = null;
    show(held, heard: true);
  }, onError: shown.addError);
  ref.onDispose(() {
    telling.cancel();
    shown.close();
  });
  return shown.stream;
}
