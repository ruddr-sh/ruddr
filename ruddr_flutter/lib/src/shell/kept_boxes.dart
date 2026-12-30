import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart' show ChatDraft, ChatId;
import 'draft_sync.dart';
import 'image_marks.dart' show KeptPicture, picturesOf;

// A box you write in, by the place it stands in (S748; chat.md, *Your draft
// follows you*): what every message box is known by, so that what you've
// begun in it, wherever that is, is the server's.

/// Keeps a box's draft on the server, with which of this device's writes it is,
/// and when it was typed where this device held it for a while, and answers with
/// the one there from then on ([Backend.setDraft]).
typedef KeepsDraft =
    Future<ChatDraft> Function(BoxDraft draft, DraftTyped? typed);

/// What a message box is known by where it's no chat's composer: its words
/// ([composerDraftsProvider]), its pictures, its title and what it keeps
/// beside them stand by it, and [DraftSync] writes and takes them all by a
/// chat's draft's rules.
@immutable
abstract class KeptBox {
  const KeptBox();

  /// What it's known by among the boxes' words ([composerDraftsProvider]).
  Object? get known => this;

  /// Where it stands, as this device keeps what you typed in it while the
  /// server can't be reached ([KeepsSends.keepBox]); null where nothing does.
  DraftPlace? get place;

  /// What keeps the draft it's given as what the box holds, as it stands
  /// now, and answers with what the server stored; none while the server
  /// has nowhere to keep it.
  KeepsDraft? keeper(Ref ref);

  /// Whether each of its pictures goes by a send of its own, as a note's does
  /// (A608): none goes up with its draft, which names each by
  /// [YourImage.placement].
  bool get sendsPictures => false;

  /// Whether nothing tells it what the server has but the place it stands in,
  /// as a note's or an issue's: what you typed there goes once the server is
  /// heard again, that place open or not, where it can say what was typed last.
  bool get goesUntold => false;

  /// Whether this device keeps what you typed in it while the server doesn't
  /// have it.
  bool keepsHere(Ref ref) => true;

  /// The pictures it lays as it takes [draft]: [kept], where this device kept
  /// them, else as the server has them.
  List<KeptPicture> lays(Ref ref, BoxDraft draft, List<KeptPicture>? kept) =>
      kept ?? picturesOf(draft);

  /// The side its words are on, as this device keeps it with them, where the
  /// server keeps that by a call of its own: an issue's, a note or a comment.
  String? keptSide(Ref ref) => null;

  /// It took what this device kept of it, its words on [side] ([keptSide]).
  void tookKept(Ref ref, String? side) {}

  /// You typed in it.
  void typed(Ref ref) {}

  /// It took what another device wrote.
  void took(Ref ref) {}
}

/// A box the server keeps by its [place] among your drafts (S748): a note
/// on a decision or a page, a thread's reply, a new thread, a new chat, or
/// any other. Two on one place are one, on every device.
final class PlaceBox extends KeptBox {
  const PlaceBox(this.place);

  @override
  final DraftPlace place;

  @override
  KeepsDraft keeper(Ref ref) {
    final backend = ref.read(backendProvider);
    return (draft, typed) => backend.setBoxDraft(place, draft, typed: typed);
  }

  @override
  bool operator ==(Object other) => other is PlaceBox && other.place == place;

  @override
  int get hashCode => Object.hash(PlaceBox, place);

  @override
  String toString() => 'PlaceBox($place)';
}

/// A chat's composer's box, as [MessageBox] knows it: what it holds stands by
/// what its chat is known by, [known], the chat's id or its new chat's box,
/// and is the chat's own draft ([DraftSync]).
final class ChatBox extends KeptBox {
  const ChatBox(Object this.known);

  @override
  final Object? known;

  @override
  DraftPlace? get place => switch (known) {
    final ChatId chat => DraftPlace.chat(chat, ''),
    KeptBox(:final place) => place,
    _ => null,
  };

  @override
  KeepsDraft? keeper(Ref ref) => null;
}

/// A box whose words aren't begun and waiting to go, as [MessageBox] knows
/// it, by [known]: an answer's own words that Send feedback quotes. Any box you
/// write in is kept, by its place ([PlaceBox]).
final class OwnWordsBox extends KeptBox {
  const OwnWordsBox(Object this.known);

  @override
  final Object? known;

  @override
  DraftPlace? get place => null;

  @override
  KeepsDraft? keeper(Ref ref) => null;
}

/// What a new note's box keeps what its note is on by, beside its words
/// ([BoxBeside]), while its card is open: with none, its card was put away,
/// and its words wait for the next note there.
const noteOn = 'on';

/// What a new note's box on a review keeps the lines its suggestion was put in
/// on by, beside its words ([BoxBeside]; A723): as a comment GitHub takes on
/// fewer of the note's lines, it goes on those alone where it was put in on
/// them.
const suggestedOn = 'suggests';

/// What the new note you'd begun in [box] is on ([noteOn]), for its card to
/// open on again (A533); null for none begun, and while its place shows
/// something else, [taken]: it waits then, its words and what it's on kept
/// (L692).
Object? begunOn(
  T Function<T>(ProviderListenable<T> provider) read,
  KeptBox box, {
  required bool taken,
}) => taken || !read(draftSyncProvider).holds(box).holds
    ? null
    : read(boxBesideProvider.notifier).of(box, noteOn);

/// How many times your boxes were told what they hold: none yet, what this
/// device kept, then what the server has, and each time one took back what
/// the last start left on its way and didn't go (A517). What stood open over
/// what you'd begun, as a new note's card, opens on it again then, never as
/// you write in it on another device ([useBegun]).
final boxesToldProvider = NotifierProvider<BoxesTold, int>(BoxesTold.new);

class BoxesTold extends Notifier<int> {
  var _whole = false;

  @override
  int build() => 0;

  /// What this device kept of them is in them.
  void left() {
    if (state == 0) state = 1;
  }

  /// The server told them all.
  void whole() {
    if (_whole) return;
    _whole = true;
    state++;
  }

  /// One took back what didn't go.
  void back() => state++;
}

/// Calls [open] as its place opens, or as the window first learns what your
/// boxes hold, where [box] holds what you'd begun: its card opens on it again
/// (A533).
void useBegun(WidgetRef ref, KeptBox? box, void Function() open) {
  final context = useContext();
  final told = ref.watch(boxesToldProvider);
  useEffect(() {
    if (told == 0 || box == null) return null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && ref.read(draftSyncProvider).holds(box).holds) {
        open();
      }
    });
    return null;
  }, [box, told]);
}

/// The title each new thread's box holds, by its box: yours, as you typed
/// it, part of what you've begun there. None for one with none.
final boxTitlesProvider = NotifierProvider<BoxTitles, Map<Object?, String>>(
  BoxTitles.new,
);

class BoxTitles extends Notifier<Map<Object?, String>> {
  @override
  Map<Object?, String> build() => const {};

  /// [box]'s title; empty for none.
  String of(Object? box) => state[box] ?? '';

  /// Keeps [title] as you typed it in [box]'s, which goes to the server as
  /// its words do.
  void write(Object? box, String title) {
    if ((state[box] ?? '') == title) return;
    take(box, title);
    ref.read(draftSyncProvider).typed(box);
  }

  /// [box]'s title is [title], as the server keeps it, or none, as its
  /// thread went.
  void take(Object? box, String title) {
    if ((state[box] ?? '') == title) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != box) key: value,
      if (title.isNotEmpty) box: title,
    };
  }
}

/// The field of the title [box]'s new thread holds, the two in step
/// ([boxTitlesProvider]): what you type in it is kept, and what another
/// device typed, or what comes back as its thread didn't go, comes into it.
/// It starts from [own] where the thread has a title of its own, as the first
/// words of the message it's from, which is none of yours to keep, and takes
/// it as it comes, unless you gave it a title meanwhile.
TextEditingController useBoxTitle(
  WidgetRef ref,
  KeptBox box, {
  String own = '',
}) {
  final titles = ref.read(boxTitlesProvider.notifier);
  final title = useTextEditingController(
    text: ref.read(boxTitlesProvider)[box] ?? own,
    keys: [box],
  );
  // Its own as it stands now, by which what the field holds is yours or not.
  final owns = useRef(own);
  useEffect(() {
    void typed() =>
        titles.write(box, title.text == owns.value ? '' : title.text);
    title.addListener(typed);
    return () => title.removeListener(typed);
  }, [box, title]);
  useEffect(() {
    final was = owns.value;
    owns.value = own;
    if (title.text == was && titles.of(box).isEmpty) title.text = own;
    return null;
  }, [own]);
  ref.listen(boxTitlesProvider.select((all) => all[box]), (_, told) {
    // One you emptied stays empty, though the thread has its own.
    if (told == null && own.isNotEmpty) return;
    if ((told ?? '') != title.text) title.text = told ?? '';
  });
  return title;
}

/// Sends what [box] holds with [go]: its title, and each of what you picked
/// beside its words by [picks], their names ([BoxBeside]), go with them, so
/// that what you write there next has none of it; refused, they come back
/// as its words do, but for what you gave there since.
Future<T> sendsBeside<T>(
  WidgetRef ref,
  KeptBox box,
  Future<T> Function() go, {
  List<String> picks = const [],
}) async {
  // Read now, as its card can go as it sends.
  final titles = ref.read(boxTitlesProvider.notifier);
  final beside = ref.read(boxBesideProvider.notifier);
  final title = titles.of(box);
  final given = {for (final pick in picks) pick: beside.of(box, pick)};
  titles.take(box, '');
  for (final pick in picks) {
    beside.put(box, pick, null);
  }
  try {
    return await go();
  } catch (_) {
    if (titles.of(box).isEmpty) titles.write(box, title);
    for (final MapEntry(key: pick, :value) in given.entries) {
      if (beside.of(box, pick) == null) beside.put(box, pick, value);
    }
    rethrow;
  }
}

/// What each box keeps beside its words, by its box, as its draft carries it
/// ([BoxDraft.extra]): what its ◎ set, or what a note in it is on; as JSON
/// holds it, by its name.
final boxBesideProvider =
    NotifierProvider<BoxBeside, Map<Object?, Map<String, Object?>>>(
      BoxBeside.new,
    );

class BoxBeside extends Notifier<Map<Object?, Map<String, Object?>>> {
  @override
  Map<Object?, Map<String, Object?>> build() => const {};

  /// Keeps [value] as [box]'s [name], or none, which goes to the server
  /// while the box holds anything of yours.
  void put(Object? box, String name, Object? value) {
    final had = state[box] ?? const {};
    if (_same(had[name], value)) return;
    _keep(box, {
      for (final MapEntry(:key, :value) in had.entries)
        if (key != name) key: value,
      name: ?value,
    });
    ref.read(draftSyncProvider).moved(box);
  }

  /// What [box] keeps as [name], as JSON holds it; null for none.
  Object? of(Object? box, String name) => state[box]?[name];

  /// [box] keeps [extra] beside its words, as the server had it.
  void take(Object? box, String? extra) {
    final kept = _decoded(extra);
    if (_same(state[box] ?? const <String, Object?>{}, kept)) return;
    _keep(box, kept);
  }

  /// What [box] keeps, as its draft carries it; null for none.
  String? extraOf(Object? box) => switch (state[box]) {
    final kept? => jsonEncode(kept),
    null => null,
  };

  void _keep(Object? box, Map<String, Object?> kept) => state = {
    for (final MapEntry(:key, :value) in state.entries)
      if (key != box) key: value,
    if (kept.isNotEmpty) box: Map.unmodifiable(kept),
  };

  static bool _same(Object? one, Object? other) =>
      jsonEncode(one) == jsonEncode(other);

  /// None for what this app can't read, as from a later one.
  static Map<String, Object?> _decoded(String? extra) {
    if (extra == null) return const {};
    try {
      if (jsonDecode(extra) case final Map<String, Object?> kept) return kept;
    } on FormatException {
      // Nothing it knows.
    }
    return const {};
  }
}
