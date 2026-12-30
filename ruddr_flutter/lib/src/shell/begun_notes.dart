import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/message_words.dart' show lineWordsOf;

import '../model/box_draft.dart';
import '../model/files.dart' show FilesWorktree;
import '../model/page.dart' show PageId;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart' show withoutImageMarks;
import 'kept_boxes.dart';
import 'margin.dart' show CardShift, Grow;
import 'mentions.dart' show mentionMarksProvider;
import 'message_text.dart' show MessageLine;
import 'thread_fold.dart';
import 'time.dart' show clockProvider;

// A note you begin stays on what you began it on (A704; page 142): each line,
// element or place has a box of its own, and one you leave with words in it
// stands there as a row, until you write on or empty it.

/// What new notes begin on: a page, a review and an issue among them, or a
/// file in Files. Each place there keeps its new note in its own box
/// ([boxOf]).
@immutable
final class NotesOn {
  /// Those begun on [page].
  NotesOn.page(PageId page) : this._(DraftPlace.page(page), 'begun:');

  /// Those begun in Files on the file at [path] in [worktree]. It has no id of
  /// the server's: its path names it, shortened where it's longer than a
  /// place's key.
  factory NotesOn.file(FilesWorktree worktree, String path) {
    final key = 'file:${worktree.path}:$path';
    final short = _short(key);
    return NotesOn._(
      DraftPlace.app(key.length <= DraftPlace.longestKey ? key : 'file:$short'),
      'begun-file:$short:',
    );
  }

  const NotesOn._(this._one, this._each);

  /// Where the one box stands that an app from before A704 kept its new note
  /// in, whatever it was on.
  final DraftPlace _one;

  /// What starts the key of each place's own.
  final String _each;

  static String _short(String key) => '${sha256.convert(utf8.encode(key))}';

  /// The box of an app from before A704: what it holds is begun where it says
  /// it is, or, kept with no place, goes with the next note you begin.
  PlaceBox get one => PlaceBox(_one);

  /// The box of a new note on the place [id] names here.
  PlaceBox boxOf(String id) =>
      PlaceBox(DraftPlace(_one.kind, _one.id, '$_each${_short(id)}'));

  /// Whether [box] is a new note's here.
  bool has(Object? box) => switch (box) {
    PlaceBox(:final place) =>
      place == _one ||
          place.kind == _one.kind &&
              place.id == _one.id &&
              place.key.startsWith(_each),
    _ => false,
  };

  @override
  bool operator ==(Object other) => other is NotesOn && other._one == _one;

  @override
  int get hashCode => Object.hash(NotesOn, _one);
}

/// A note you've begun: its [box], which holds its words, and what it's [on],
/// as the box keeps it beside them ([noteOn]).
@immutable
final class BegunNote {
  const BegunNote({required this.box, required this.on, this.left});

  final PlaceBox box;
  final Object on;

  /// When you left its box ([noteLeft]); null for one left open, on any device.
  final int? left;

  /// What its row is known by among its place's threads.
  String get key => '$_key${box.place.key}';

  static const _key = 'begun:';

  /// Whether [key] is a begun note's row's.
  static bool isKey(String key) => key.startsWith(_key);

  @override
  bool operator ==(Object other) =>
      other is BegunNote &&
      other.box == box &&
      other.left == left &&
      jsonEncode(other.on) == jsonEncode(on);

  @override
  int get hashCode => Object.hash(box, left);
}

/// The notes you've begun on [NotesOn], in the order you left their boxes, one
/// left open last.
final begunNotesProvider = Provider.autoDispose
    .family<List<BegunNote>, NotesOn>((ref, notes) {
      final beside = ref.watch(boxBesideProvider);
      final begun = [
        for (final box in ref.watch(_holdingProvider(notes)).boxes)
          if (beside[box] case {noteOn: final Object on} && final kept)
            BegunNote(
              box: box,
              on: on,
              left: switch (kept[noteLeft]) {
                final int left => left,
                _ => null,
              },
            ),
      ];
      return begun..sort(
        (a, b) => switch ((a.left, b.left)) {
          (final a?, final b?) => a.compareTo(b),
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
        },
      );
    });

/// The new notes' boxes on [NotesOn] that hold anything of yours, which a key
/// typed in one changes only as it's the first or takes the last.
final _holdingProvider = Provider.autoDispose.family<_Boxes, NotesOn>((
  ref,
  notes,
) {
  final boxes = {
    ...ref.watch(composerDraftsProvider).keys,
    ...ref.watch(composerImagesProvider).keys,
    ...ref.watch(boxTitlesProvider).keys,
  };
  return _Boxes({
    for (final box in boxes.whereType<PlaceBox>())
      if (notes.has(box) && _holds(ref.read, box)) box,
  });
});

/// A set of boxes, the same as another of the same ones.
@immutable
final class _Boxes {
  const _Boxes(this.boxes);

  final Set<PlaceBox> boxes;

  @override
  bool operator ==(Object other) =>
      other is _Boxes &&
      other.boxes.length == boxes.length &&
      other.boxes.containsAll(boxes);

  @override
  int get hashCode => Object.hashAllUnordered(boxes);
}

/// Reads a provider, as a widget's, a notifier's and a container's do.
typedef Reads = T Function<T>(ProviderListenable<T> provider);

/// Whether [box] holds anything of yours: words, a picture or a title.
bool _holds(Reads read, KeptBox box) =>
    holdsWords(read, box) || (read(boxTitlesProvider)[box] ?? '').isNotEmpty;

/// The box a new note you begin on [notes] is written in, on the place [id]
/// names: the one of the note you'd begun [here] already, as what it's on
/// says, for a caller that hasn't looked; else the last one's whose place this
/// one [takesIn], which comes with its words, nothing said (page 142's *Lines
/// that take in the ones you began on*); else the [open] one's, empty, where
/// it's taken in too; else the place's own, with what an app from before A704
/// kept with no place in it.
KeptBox boxForNote(
  Reads read,
  NotesOn notes, {
  required String id,
  bool Function(BegunNote note)? here,
  required bool Function(BegunNote note) takesIn,
  KeptBox? open,
}) {
  final begun = read(begunNotesProvider(notes));
  if (here != null) {
    if (begun.where(here).lastOrNull case final there?) return there.box;
  }
  if (begun.where(takesIn).lastOrNull case final taken?) return taken.box;
  if (open != null) return open;
  final one = notes.one;
  if (_holds(read, one) &&
      read(boxBesideProvider.notifier).of(one, noteOn) == null) {
    return one;
  }
  var box = notes.boxOf(id);
  // One begun on the lines that stood here, which stand elsewhere since.
  for (var more = 2; begun.any((each) => each.box == box); more++) {
    box = notes.boxOf('$id $more');
  }
  return box;
}

/// The note begun on [notes] whose box was left open, for it to open again
/// (A533); null for none, and while its place shows something else, [taken]:
/// it waits then, on its row (L692).
BegunNote? begunOpen(Reads read, NotesOn notes, {required bool taken}) => taken
    ? null
    : read(
        begunNotesProvider(notes),
      ).where((each) => each.left == null).lastOrNull;

/// How a new note's box says what it's on, and that it's open or left, beside
/// its words.
extension NoteBegins on BoxBeside {
  /// The box of a new note opens [on] what it notes, as JSON holds it.
  void noteOpens(KeptBox box, Object on) => this
    ..put(box, noteLeft, null)
    ..put(box, noteOn, on);

  /// You left the box of a new note, at [now]: what it holds stays where it's
  /// on.
  void noteLeaves(KeptBox box, DateTime now) =>
      put(box, noteLeft, now.millisecondsSinceEpoch);
}

/// You left the box of a new note, whose words stay on what it's on.
void leaveNote(Reads read, KeptBox box) =>
    read(boxBesideProvider.notifier).noteLeaves(box, read(clockProvider).now());

/// What [box] holds on one line, as its rows and the line over another box say
/// it, cut where they end: its title, else its words, as they'd be sent, their
/// own lines' ends as spaces.
String begunLineOf(WidgetRef ref, KeptBox box) {
  final title = ref.watch(boxTitlesProvider.select((all) => all[box] ?? ''));
  if (title.isNotEmpty) return title;
  final words = ref.watch(
    composerDraftsProvider.select((all) => all[box] ?? ''),
  );
  final images = ref.watch(
    composerImagesProvider.select((all) => all[box]?.length ?? 0),
  );
  return lineWordsOf(
    ref.read(mentionMarksProvider).writtenOut(withoutImageMarks(words)),
    images,
  ).replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// What a begun note's row says at its end.
const begunLabel = 'Begun';

/// A note you'd begun, [box] holding its words, folded to one line where it
/// is, as a resolved thread is ([ThreadFoldLine]; page 142's `.bf`): the pen,
/// its words, and Begun. A click opens its box there, [onOpen].
class BegunFold extends ConsumerWidget {
  const BegunFold({
    super.key,
    required this.box,
    required this.where,
    required this.onOpen,
  });

  final KeptBox box;

  /// What it's on, for a screen reader.
  final String where;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final line = begunLineOf(ref, box);
    return ThreadFoldLine(
      label: 'Your note begun on $where: $line',
      onOpen: onOpen,
      children: [
        Glyph(Glyphs.edit, size: 14, color: palette.ink3),
        Expanded(
          child: MessageLine(
            line,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
          ),
        ),
        const BegunEnd(),
      ],
    );
  }
}

/// Begun, at the end of a begun note's row.
class BegunEnd extends StatelessWidget {
  const BegunEnd({super.key});

  @override
  Widget build(BuildContext context) => Text(
    begunLabel,
    style: TextStyle(fontSize: FontSizes.xs, color: Palette.of(context).ink3),
  );
}

/// The line over the box of a new note, [box], while it holds nothing and
/// another you'd begun on [notes] holds words (page 142's `.bl`): where the
/// last one is, by [whereOf] what it's on, its words, and Bring here, which
/// moves them into this box, pictures and all. It folds away as you write.
class BegunElsewhere extends ConsumerStatefulWidget {
  const BegunElsewhere({
    super.key,
    required this.notes,
    required this.box,
    required this.whereOf,
  });

  final NotesOn notes;
  final KeptBox box;
  final String Function(Object on) whereOf;

  /// What moves the words here.
  static const bringLabel = 'Bring here';

  @override
  ConsumerState<BegunElsewhere> createState() => _BegunElsewhereState();
}

class _BegunElsewhereState extends ConsumerState<BegunElsewhere> {
  /// The one it says and how, kept as it folds away.
  BegunNote? _said;
  var _line = '';
  var _gone = true;

  /// Whether its box has opened: what comes back then, once you emptied it,
  /// opens in.
  var _opened = false;

  @override
  Widget build(BuildContext context) {
    final BegunElsewhere(:notes, :box, :whereOf) = widget;
    final last = ref
        .watch(begunNotesProvider(notes))
        .where((each) => each.box != box)
        .lastOrNull;
    final writes = ref.watch(
      _holdingProvider(notes).select((held) => held.boxes.contains(box)),
    );
    final shows = last != null && !writes;
    final grows = _opened;
    _opened = true;
    if (shows) {
      _said = last;
      _line = 'Begun on ${whereOf(last.on)}: ${begunLineOf(ref, last.box)}';
      _gone = false;
    }
    final said = _said;
    if (said == null || _gone) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final style = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return Grow(
      open: shows,
      grows: grows,
      onGone: () => setState(() => _gone = true),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          spacing: 5,
          children: [
            Flexible(
              child: MessageLine(
                _line,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            HeadLink(
              label: BegunElsewhere.bringLabel,
              onPressed: () =>
                  ref.read(draftSyncProvider).movesInto(box, from: said.box),
              child: Text(
                BegunElsewhere.bringLabel,
                style: style.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A new note's card in a margin, [card], while its box is [open]: it opens in
/// where its element is, or from its [row], and once closed folds away there,
/// or, its box holding words, into its row (A704; motion.md, *The page's
/// margin*), then [onGone]. Each box needs a key of its own.
class NewNoteInMargin extends HookWidget {
  const NewNoteInMargin({
    super.key,
    required this.open,
    required this.row,
    required this.card,
    required this.onGone,
  });

  final bool open;

  /// Its row, once its box holds words; none for one that folds away.
  final Widget? row;
  final Widget card;
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context) {
    final row = this.row;
    final opensFromRow = useMemoized(() => row != null);
    final opened = useState(!opensFromRow);
    useEffect(() {
      if (opened.value) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) opened.value = true;
      });
      return null;
    }, const []);
    final folds = useAnimationController();
    folds.duration = Motion.of(context).medium;
    final gone = useRef(onGone)..value = onGone;
    final intoRow = !open && row != null;
    useEffect(() {
      if (!intoRow) return null;
      var left = false;
      folds.forward(from: 0).whenComplete(() {
        if (!left) gone.value();
      });
      return () => left = true;
    }, [intoRow]);
    return Grow(
      open: open || row != null,
      grows: !opensFromRow,
      onGone: onGone,
      child: CardShift(
        child: row != null && (intoRow || !opened.value)
            ? KeyedSubtree(key: const ValueKey('row'), child: row)
            : KeyedSubtree(key: const ValueKey('card'), child: card),
      ),
    );
  }
}
