import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/in_column.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'decision_text.dart';
import '../model/chat.dart' show ChatId;
import 'message_text.dart';
import 'named_files.dart' show SaidIn, saidIn;
import 'decision_thread.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'find_field.dart';
import 'time.dart';
import 'trail.dart' show PlaceKind;
import 'on_its_way.dart';

/// What the Find of decision [DecisionId]'s history looks for, while it
/// shows.
final historyFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, DecisionId>((_) => FindText());

/// A decision's history, in the side panel in its place (the decisions
/// page's history state, How it behaves 1 to 3; decisions-app.md, A38's
/// answers 1 to 3): its header, with Back to Decisions (L115), its code,
/// History, its version and where it stands; its question; then, newest
/// first, each version its agent's patches made, with what each changed and
/// after what, when, the blocks it left, and the changed block's old words
/// struck through above the new; your notes, your answers and the settle
/// among them; and last, as its agent opened it, v1. Replies and links
/// aren't listed. Show opens a version as it was, read-only. What comes in
/// the thread opens in at its place (motion.md). Find is its first row,
/// over the question, as every list's (navigation.md, *Doors, menus and
/// keys*, rule 4): it narrows the lines to those whose words hold what you
/// type ([HistoryFind]), the question staying. Without its [bar], as on
/// the phone, whose app bar says what it is and holds its Find, and where
/// Show opens the version on a screen of its own over it
/// ([PanelPage.history]; A114).
class DecisionHistory extends HookConsumerWidget {
  const DecisionHistory({
    super.key,
    required this.id,
    this.expanded = false,
    this.bar = true,
    this.owner,
  });

  /// Whether it has its header.
  final bool bar;

  /// What the panel it stands in belongs to, whose way back its ‹ says
  /// ([trailBackOf]).
  final Object? owner;

  final DecisionId id;

  /// Whether the panel has the whole window.
  final bool expanded;

  /// How wide its lines are at the most, expanded, as the expanded field.
  static const widest = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final read = ref.watch(decisionViewProvider(id));
    final view = read.value;
    // A line's time changes at midnight at the most.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    final lines = ref.watch(_historyLinesProvider(id));
    // Until it's in, Ruddr's face once it has been on its way a while, and
    // it fades in as the face goes (loading.md).
    if (decision == null || view == null || lines == null) {
      return WaitsFor(
        wait:
            waitOf(
              read,
              reading: 'Reading its history',
              failed: "Couldn't read its history",
              again: () => ref.invalidate(decisionViewProvider(id)),
            ) ??
            const ViewReading('Reading its history'),
        frame: (face) => ColoredBox(color: palette.page, child: face),
        builder: (_) => const SizedBox(),
      );
    }
    final find = ref.watch(historyFindProvider(id));
    final sides = expanded ? 28.0 : 16.0;
    final said = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (bar) HistoryFind(id: id),
        DecisionQuestion(view.question),
        GlideColumn(
          children: [
            for (final line in lines)
              if (_shows(line, find)) line.draw(now),
          ],
        ),
      ],
    );
    return WaitsFor(
      wait: null,
      builder: (_) => ColoredBox(
        color: palette.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (bar)
              DecisionHeader(
                head: DecisionHead.history(ref, decision),
                expanded: expanded,
                back: trailBackOf(ref, owner, (PlaceKind.decision, id)),
              ),
            Expanded(
              child: GlideScrollView(
                scrollbar: true,
                padding: EdgeInsets.fromLTRB(sides, 14, sides, 18),
                // The phone's as wide as its screen, or a tablet's column in
                // its middle, as its decision is (A655, L724).
                child: FormFactor.of(context) == FormFactor.phone
                    ? InColumn(child: said)
                    : Align(
                        alignment: Alignment.topLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: expanded ? widest : double.infinity,
                          ),
                          child: said,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The older versions [view]'s history reads: each patch's own and the
  /// one before it, for its diff, and v1, for what it opened with.
  static Set<int> _olderVersionsOf(DecisionView view) => {
    1,
    for (final entry in view.thread)
      if (entry case DecisionEntry(
        kind: DecisionEntryKind.patch,
        version: final number?,
      ) when number <= view.version) ...[
        number,
        number - 1,
      ],
  }..removeWhere((number) => number < 1 || number == view.version);

  /// What brought about the patch at [at] in [thread]: your note or your
  /// answer, the latest since the patch before it, if any.
  static _Cause? _causeOf(List<DecisionEntry> thread, int at) {
    for (var before = at - 1; before >= 0; before--) {
      switch (thread[before].kind) {
        case DecisionEntryKind.patch:
          return null;
        case DecisionEntryKind.note:
          return _Cause.note;
        case DecisionEntryKind.answer:
          return _Cause.answer;
        case DecisionEntryKind.reply ||
            DecisionEntryKind.settle ||
            DecisionEntryKind.link ||
            DecisionEntryKind.delete ||
            DecisionEntryKind.send ||
            DecisionEntryKind.withdraw ||
            DecisionEntryKind.edit:
          continue;
      }
    }
    return null;
  }
}

/// A line of a decision's history: its words as it shows them, which its
/// Find looks in ([HistoryFind]), whether they're as read as they will be,
/// a version's before and after it having come or been refused, and what
/// draws it, its time as of now.
typedef _HistoryLine = ({
  List<String> words,
  bool read,
  Widget Function(DateTime now) draw,
});

/// The lines of decision [DecisionId]'s history once it and its view are
/// read, null until then: read once for the history and its Find, and again
/// only as what they're read from changes, never as you type in Find.
final _historyLinesProvider = Provider.autoDispose
    .family<List<_HistoryLine>?, DecisionId>((ref, id) {
      final decision = ref.watch(
        decisionsProvider.select(
          (decisions) =>
              decisions.value?.where((each) => each.id == id).firstOrNull,
        ),
      );
      final view = ref.watch(decisionViewProvider(id)).value;
      return decision == null || view == null
          ? null
          : _linesOf(ref, decision, view);
    });

/// Whether [line] shows while Find looks for [find]: its words hold it, or
/// they aren't all read yet, and might.
bool _shows(_HistoryLine line, String find) =>
    !line.read || findsIn(find, line.words);

/// The lines of [decision]'s history as [view] holds them, the newest
/// first, and last v1, as its agent opened it: each version a patch made,
/// your notes, your answers and the settle; replies and links aren't
/// listed. It reads the older versions it needs as it goes.
List<_HistoryLine> _linesOf(Ref ref, Decision decision, DecisionView view) {
  // Each version's blocks: the latest's from the decision's view, and the
  // older ones' as the history reads them, once read. One the server
  // couldn't give is as read as it will be: its lines show without it, and
  // Find looks in what they show.
  final versions = <int, DecisionView?>{view.version: view};
  final settled = <int>{view.version};
  for (final number in DecisionHistory._olderVersionsOf(view)) {
    final read = ref.watch(decisionVersionProvider((decision.id, number)));
    versions[number] = read.value;
    if (read.hasValue || read.hasError) settled.add(number);
  }
  final thread = view.thread;
  final lines = <_HistoryLine>[];
  for (var at = thread.length - 1; at >= 0; at--) {
    final entry = thread[at];
    switch (entry) {
      // A patch whose version hasn't come yet waits for it: the server
      // tells of the patch in the thread first (decisions.get).
      case DecisionEntry(
            kind: DecisionEntryKind.patch,
            version: final number?,
            :final block?,
          )
          when number <= view.version:
        final patch = _Patch(
          entry: entry,
          block: block,
          before: versions[number - 1],
          after: versions[number],
          cause: DecisionHistory._causeOf(thread, at),
          read: settled.containsAll([number - 1, number]),
        );
        lines.add((
          words: patch.words,
          read: patch.read,
          draw: (now) => _PatchLine(
            key: ValueKey('v$number'),
            chat: decision.chat,
            patch: patch,
            now: now,
          ),
        ));
      case DecisionEntry(kind: DecisionEntryKind.note):
        final words = entry.text?.trim() ?? '';
        final what = 'Your note, ${pinnedLabel(entry.pin ?? 'q')}';
        lines.add((
          draw: (now) => _Line(
            key: ValueKey('note ${entry.id ?? at}'),
            label: 'note',
            what: what,
            at: entry.at,
            now: now,
            under: [if (words.isNotEmpty) _Quoted(words)],
          ),
          words: ['note', what, messageWordsOf(words)],
          read: true,
        ));
      case DecisionEntry(kind: DecisionEntryKind.answer):
        final words = entry.text?.trim() ?? '';
        final answered = answeredLabel(decision, entry.options);
        final what = decision.kind == DecisionKind.check
            ? answered
            : 'You $answered';
        lines.add((
          draw: (now) => _Line(
            key: ValueKey('answer ${entry.id ?? at}'),
            label: 'answer',
            what: what,
            at: entry.at,
            now: now,
            under: [if (words.isNotEmpty) _Quoted(words)],
          ),
          words: ['answer', what, messageWordsOf(words)],
          read: true,
        ));
      case DecisionEntry(kind: DecisionEntryKind.settle):
        final what = settledLabel(decision, entry.options);
        lines.add((
          draw: (now) => _Line(
            key: ValueKey('settle $at'),
            label: 'settle',
            what: what,
            at: entry.at,
            now: now,
          ),
          words: ['settle', what],
          read: true,
        ));
      case DecisionEntry():
        continue;
    }
  }
  final opened = versions[1];
  final blocks = opened == null
      ? null
      : 'Blocks ${_listed([for (final b in opened.blocks) b.id])}';
  lines.add((
    draw: (now) => _Line(
      key: const ValueKey('v1'),
      label: 'v1',
      what: 'Opened',
      at: decision.openedAt,
      now: now,
      under: [if (blocks != null) _Muted(blocks), const _ShowLink(1)],
    ),
    words: ['v1', 'Opened', ?blocks],
    read: settled.contains(1),
  ));
  return lines;
}

/// The Find of decision [id]'s history, its first row over its question
/// in the side panel, and in the phone's app bar over it: "Find in its
/// history", which narrows its lines to those whose words, as they show,
/// hold what you type as you type it ([_linesOf]), how many it found while
/// it looks, once every line's words are known, and × or Escape clearing it,
/// as wide as the history, or as the bar leaves it.
class HistoryFind extends ConsumerWidget {
  const HistoryFind({super.key, required this.id});

  final DecisionId id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(historyFindProvider(id));
    final lines = find.trim().isEmpty
        ? null
        : ref.watch(_historyLinesProvider(id));
    return FindField(
      hint: 'Find in its history',
      text: find,
      onChanged: ref.read(historyFindProvider(id).notifier).look,
      // None while a line's words aren't all read (loading.md, *No empty
      // state before the view knows*).
      found: lines == null || lines.any((line) => !line.read)
          ? null
          : lines.where((line) => _shows(line, find)).length,
      maxWidth: double.infinity,
    );
  }
}

/// What brought about a patch: your note, or your answer.
enum _Cause { note, answer }

/// [ids] as a line of the history lists them: `q, ctx, A and B`.
String _listed(List<String> ids) => switch (ids) {
  [] => '',
  [final one] => one,
  [...final rest, final last] => '${rest.join(', ')} and $last',
};

/// A version a patch made, as its line in the history says it: the block
/// it changed, by its id, the versions before it and its own, once read,
/// and what brought it about.
@immutable
class _Patch {
  const _Patch({
    required this.entry,
    required this.block,
    required this.before,
    required this.after,
    required this.cause,
    required this.read,
  });

  final DecisionEntry entry;
  final String block;
  final DecisionView? before;
  final DecisionView? after;
  final _Cause? cause;

  /// Whether the versions its line reads, before it and its own, are as
  /// read as they will be: each came, or the server couldn't give it.
  final bool read;

  /// The block as the version before had it, once read; null for an option
  /// it added.
  DecisionBlock? get old =>
      before?.blocks.where((each) => each.id == block).firstOrNull;

  /// The block as it made it, once read.
  DecisionBlock? get made =>
      after?.blocks.where((each) => each.id == block).firstOrNull;

  /// What it changed, and after what.
  String get what {
    // An option a patch appends is added; one it replaces, rewritten.
    final added = before != null && old == null;
    final what = switch (block) {
      'q' => 'The question rewritten',
      'ctx' => 'The context rewritten',
      _ when added => 'Option $block added',
      _ => 'Block $block rewritten',
    };
    final because = switch (cause) {
      _Cause.note => ', after your note',
      _Cause.answer => ', after your answer',
      null => '',
    };
    return '$what$because';
  }

  /// What it left as it was, as its line says it, while it left any.
  String? get left {
    final left = [
      if (after case final after?)
        for (final each in after.blocks)
          if (each.id != block) each.id,
    ];
    return left.isEmpty ? null : '${_listed(left)} unchanged';
  }

  /// Its line's words as it shows them, which Find looks in: its version,
  /// what it changed, what it left, and the block's title and words as they
  /// were and as it made them, with no marks ([decisionWordsOf]).
  List<String> get words {
    final (old, made) = (this.old, this.made);
    final (before, after) = (this.before, this.after);
    // The question is a title, read as its line; the rest Markdown, as the
    // panel draws it, with the lines of its code references ([_Diff]).
    String shown(String text, DecisionView version) => block == 'q'
        ? messageWordsOf(text)
        : decisionWordsOf(text, code: version.codeIn(block));
    return [
      'v${entry.version}',
      what,
      ?left,
      if (made != null && before != null && after != null) ...[
        if (old?.title case final title?) messageWordsOf(title),
        if (old != null) shown(old.text, before),
        if (made.title case final title?) messageWordsOf(title),
        shown(made.text, after),
      ],
    ];
  }
}

/// A version a patch made, [patch], as its line in the history says it
/// (the history state's `.hrow`, How it behaves 1 and 2): what it changed
/// and after what, when, the blocks it left as they were, the block's old
/// title and words struck through above its new ones, and Show.
class _PatchLine extends StatelessWidget {
  const _PatchLine({
    super.key,
    required this.chat,
    required this.patch,
    required this.now,
  });

  /// The chat whose decision it is.
  final ChatId chat;
  final _Patch patch;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final number = patch.entry.version!;
    final (before, after, block) = (patch.before, patch.after, patch.block);
    final old = patch.old;
    final made = patch.made;
    final left = patch.left;
    return _Line(
      label: 'v$number',
      what: patch.what,
      at: patch.entry.at,
      now: now,
      under: [
        if (left != null) _Muted(left),
        if (made != null && before != null)
          _Diff(
            block: block,
            old: old,
            made: made,
            oldCode: before.codeIn(block),
            madeCode: after!.codeIn(block),
            said: saidIn(chat, at: patch.entry.at),
          ),
        _ShowLink(number),
      ],
    );
  }
}

/// A line of the history (the history state's `.hrow`): what it is, as
/// `v2` or `note`, on one line in a column that holds `answer` and `settle`
/// whole, what happened, its time, and under them [under]. In too narrow a
/// place for a long word, what happened stands under its label and its time. A line over it
/// sets it off from the one before.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.label,
    required this.what,
    required this.at,
    required this.now,
    this.under = const [],
  });

  final String label;
  final String what;
  final DateTime? at;
  final DateTime now;
  final List<Widget> under;

  /// How wide its label's column is: six letters of its type.
  static const _column = 44.0;

  /// How wide its words' column stands, as they grow with the phone's text.
  static double _columnIn(BuildContext context) =>
      _column * TextSize.times(context, 11.5);

  /// How far apart its label, what happened and its time are.
  static const _gap = 10.0;

  /// The least room what happened takes beside its label and its time, for a
  /// long word: with less, as on a narrow phone with its text large, it
  /// stands under them (A649).
  static const _least = 120.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final at = this.at;
    final stamp = at == null ? null : stampLabel(at, now, hours);
    final stamped = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11,
      height: 1.4,
      color: palette.ink3,
    );
    final named = Text(
      label,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: palette.ink2,
      ),
    );
    final happened = Text(
      what,
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: LayoutBuilder(
        builder: (context, room) {
          final beside =
              room.maxWidth -
              _columnIn(context) -
              _gap -
              (stamp == null
                  ? 0
                  : _gap + lineWidthOf(context, stamp, style: stamped));
          final over = beside < _least * TextSize.times(context, FontSizes.s);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  if (over)
                    Expanded(child: named)
                  else ...[
                    SizedBox(width: _columnIn(context), child: named),
                    const SizedBox(width: _gap),
                    Expanded(child: happened),
                  ],
                  if (stamp != null) ...[
                    const SizedBox(width: _gap),
                    Text(stamp, style: stamped),
                  ],
                ],
              ),
              if (over) happened,
              for (final each in under)
                Padding(
                  // Past its label's column, where it has one.
                  padding: EdgeInsets.only(
                    left: over ? 0 : _columnIn(context) + _gap,
                  ),
                  child: each,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A line's muted words under what happened (the history state's `.hs`).
class _Muted extends StatelessWidget {
  const _Muted(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    style: TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink3),
  );
}

/// Your words, quoted under what you did, two lines at the most, as their
/// bubble reads them (A69).
class _Quoted extends StatelessWidget {
  const _Quoted(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: '“'),
          ...messageLineSpans(
            words,
            palette: palette,
            fontSize: FontSizes.s,
            first: false,
          ),
          const TextSpan(text: '”'),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
    );
  }
}

/// What a patch changed in a block (the history state's `.diff`): the
/// block's id, then its title and its words, each old one struck through
/// and muted above the new, a part that didn't change once; an option it
/// added, as it came.
class _Diff extends StatelessWidget {
  const _Diff({
    required this.block,
    required this.old,
    required this.made,
    required this.oldCode,
    required this.madeCode,
    required this.said,
  });

  /// The chat whose patch it is, and when.
  final SaidIn said;

  final String block;

  /// The block as the version before had it; null for an option it added.
  final DecisionBlock? old;

  /// The block as the patch made it.
  final DecisionBlock made;

  /// The lines of each one's code references.
  final List<DecisionCode> oldCode;
  final List<DecisionCode> madeCode;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final old = this.old;
    final type = TextStyle(fontSize: FontSizes.s, height: 1.45);
    final struck = type.copyWith(
      color: palette.ink3,
      decoration: TextDecoration.lineThrough,
      decorationColor: palette.ink4,
    );
    final kept = type.copyWith(color: palette.ink);
    // The question is a title, drawn as its bubble reads it (A69); the
    // context and an option's are Markdown, drawn as the panel draws them.
    Widget words(String text, List<DecisionCode> code, TextStyle style) =>
        block == 'q'
        ? MessageLine(text, style: style)
        : DefaultTextStyle.merge(
            style: style,
            child: DecisionText(text, code: code, said: said),
          );
    final title = made.title;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(color: palette.surface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Text(
            block,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              height: 1,
              color: palette.ink3,
            ),
          ),
          if (old?.title case final was? when was != title)
            MessageLine(was, style: struck),
          if (title != null) MessageLine(title, style: kept),
          if (old != null && old.text != made.text && old.text.isNotEmpty)
            words(old.text, oldCode, struck),
          if (made.text.isNotEmpty) words(made.text, madeCode, kept),
        ],
      ),
    );
  }
}

/// Show, under a version's line (the history state's `.hshow`, How it
/// behaves 3): it opens that version in the panel, read-only, and on the
/// phone on its screen over the history.
class _ShowLink extends HookConsumerWidget {
  const _ShowLink(this.version);

  final int version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    void show() => ref.read(sidePanelProvider.notifier).show(version);
    return Align(
      alignment: Alignment.centerLeft,
      child: TouchTarget(
        child: Semantics(
          button: true,
          label: 'Show v$version',
          onTap: show,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              onTap: show,
              child: StateFade(
                on: hovered.value,
                builder: (context, t, _) => Text(
                  'Show v$version',
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w500,
                    color: Color.lerp(palette.ink2, palette.ink, t),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
