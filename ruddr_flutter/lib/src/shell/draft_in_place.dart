import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/waits_for_post.dart' show editsBeside;

import '../model/chat.dart' show ChatId;
import '../model/project.dart' show ProjectId;
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import '../model/thread.dart' show YourImage;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/keys_ask.dart';
import 'composer.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'github_words.dart' show WordsForGitHub;
import 'kept_boxes.dart';
import 'margin.dart' show OwnClick;
import 'page_pane.dart' show BoxPreview, CardFoot, boxPreviewsProvider;

// A draft for GitHub edited where it stands (L727; the owner, 2026-12-28:
// "Instead of editing on the draft box in place, it opens a second one that
// can slide over the draft"): its own card turns into the box, wherever it
// waits, in a review's thread, on Your review and on an issue's reply. Its
// words are kept in a box of the draft's own, apart from its thread's, by a
// box's draft's rules, on every device (A533).

/// What a draft's box keeps beside its words ([BoxBeside]), next to the draft
/// you're editing, by its id, while its box stands open ([editsBeside]): the
/// one you had begun to edit, once you left it, its words waiting there; and
/// what the draft read as you began, which tells what you changed.
const _begunBeside = 'begun';
const _fromBeside = 'from';

/// The draft the box it's edited in, by its key, stands open over, by the
/// id it had as you began; null while it shows its words.
final draftEditedIn = Provider.autoDispose.family<String?, Object>(
  (ref, box) => ref.watch(
    boxBesideProvider.select((all) => all[box]?[editsBeside] as String?),
  ),
);

/// The edits of your drafts for GitHub, by the box each is edited in, and
/// each ask of a pencil's to take you into it ([MessageBox.typeIn]).
final draftEditsProvider = NotifierProvider<DraftEdits, Map<Object, KeysAsk>>(
  DraftEdits.new,
);

/// An edit of a draft as its box had it: the draft, by its id, and what it read
/// as you began.
typedef DraftBegun = ({String? draft, String? from});

class DraftEdits extends Notifier<Map<Object, KeysAsk>> {
  @override
  Map<Object, KeysAsk> build() => const {};

  BoxBeside get _beside => ref.read(boxBesideProvider.notifier);
  ComposerDrafts get _drafts => ref.read(composerDraftsProvider.notifier);

  /// Edit on [draft], which reads [words]: its box opens in its place, on
  /// what you had begun there, whatever its agent wrote since, else on its
  /// words, and takes you in.
  void edit(KeptBox box, String draft, String words) {
    final begun = _drafts.wordsIn(box).trim().isEmpty
        ? null
        : _beside.of(box, _begunBeside);
    if (begun == null) {
      _drafts.write(box, words);
      _beside.put(box, _fromBeside, words);
    }
    _beside
      ..put(box, _begunBeside, null)
      ..put(box, editsBeside, begun ?? draft);
    state = {...state, box: KeysAsk()};
  }

  /// Whether what [box] holds is a change of yours to the draft it was opened
  /// on.
  bool _changed(KeptBox box) {
    final held = _drafts.wordsIn(box).trim();
    final from = _beside.of(box, _fromBeside) as String?;
    return held.isNotEmpty && held != from?.trim();
  }

  /// Cancel, and Escape: the draft shows again as it was, [stood], and what
  /// you had changed waits in its box for its next Edit.
  void leave(KeptBox box, String stood) {
    if (!_changed(box) || _drafts.wordsIn(box).trim() == stood.trim()) {
      return _empty(box);
    }
    _beside
      ..put(box, _begunBeside, _beside.of(box, editsBeside))
      ..put(box, editsBeside, null);
    ref.read(boxPreviewsProvider.notifier).done(box);
  }

  /// Its words went: the draft shows, theirs on their way. Gives what [again]
  /// needs, should they come back.
  DraftBegun saved(KeptBox box) {
    final begun = (
      draft: _beside.of(box, editsBeside) as String?,
      from: _beside.of(box, _fromBeside) as String?,
    );
    _beside
      ..put(box, editsBeside, null)
      ..put(box, _fromBeside, null);
    ref.read(boxPreviewsProvider.notifier).done(box);
    return begun;
  }

  /// Its words came back, as they weren't taken: still the edit you had
  /// [begun].
  void again(KeptBox box, DraftBegun begun) => _beside
    ..put(box, editsBeside, begun.draft)
    ..put(box, _fromBeside, begun.from);

  /// The draft you were editing went, posted or deleted on another device or
  /// by its agent: what you had changed of it goes to [into], its thread's
  /// box, over what that holds. Whether any did.
  bool gone(KeptBox box, KeptBox into) {
    final held = _drafts.wordsIn(box);
    final changed = _beside.of(box, editsBeside) != null && _changed(box);
    _empty(box);
    if (!changed) return false;
    // Another device that shows it may have put them there already, as
    // [ComposerDrafts.restore] does.
    final there = _drafts.wordsIn(into);
    if (there != held && !there.startsWith('$held\n\n')) {
      _drafts.restore(into, held);
    }
    return true;
  }

  void _empty(KeptBox box) {
    _beside
      ..put(box, _begunBeside, null)
      ..put(box, _fromBeside, null)
      ..put(box, editsBeside, null);
    ref.read(composerNotSentProvider.notifier).sent(box);
    ref.read(boxPreviewsProvider.notifier).done(box);
    _drafts.write(box, '');
  }
}

/// Follows the draft that [box] edits, for the card that holds it: whether
/// its box stands open. [draft] is the one that stands, by its id, and null
/// once none does, as it's posted or deleted: its edit ends, what you had
/// changed going [into] its thread's box, which [onBack] is told. One written anew meanwhile ends it too where you had
/// emptied its box, which would stand for nothing.
bool useDraftEdit(
  WidgetRef ref, {
  required KeptBox? box,
  required String? draft,
  required KeptBox into,
  VoidCallback? onBack,
}) {
  final context = useContext();
  final edits = ref.watch(
    boxBesideProvider.select(
      (all) => box == null ? null : all[box]?[editsBeside] as String?,
    ),
  );
  final begun = ref.watch(
    boxBesideProvider.select(
      (all) => box == null ? null : all[box]?[_begunBeside] as String?,
    ),
  );
  useEffect(() {
    final was = edits ?? begun;
    if (box == null || was == null || was == draft) return null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final beside = ref.read(boxBesideProvider.notifier);
      // Another card of the same draft ended it already.
      if (beside.of(box, edits != null ? editsBeside : _begunBeside) != was) {
        return;
      }
      final all = ref.read(draftEditsProvider.notifier);
      if (draft == null) {
        if (all.gone(box, into)) onBack?.call();
      } else if ((ref.read(composerDraftsProvider)[box] ?? '').trim().isEmpty) {
        all.leave(box, '');
      }
    });
    return null;
  }, [box, edits, begun, draft]);
  return edits != null && draft != null;
}

/// A draft for GitHub as the box that edits it, in the place of its words
/// (L727): the one message box, in its card's own type and on its ground,
/// its words where they stood, the caret at their end, growing with what you
/// write and scrolling with its thread. Under them, the box's tools, then
/// Cancel, which leaves the draft as it was, as Escape does, and Save, which
/// Enter does on the desktop: [onSave] keeps your words as the draft, which
/// come back here, saying why, where they aren't taken. Emptied, Save leaves
/// it as it was too. Where its agent, [by], wrote it anew since you began, it
/// says so, and yours stays.
class DraftInPlace extends ConsumerWidget {
  const DraftInPlace({
    super.key,
    required this.box,
    required this.draft,
    required this.stood,
    required this.by,
    required this.project,
    required this.onSave,
    this.suggestion,
  });

  /// The box its words are kept in while you edit it, its own.
  final KeptBox box;

  /// The draft that stands, by its id, what it reads, and the chat whose
  /// agent wrote it; none for yours.
  final String draft;
  final String stood;
  final ChatId? by;

  /// The project whose folders its words may name ([WordsForGitHub]).
  final ProjectId? project;
  final Future<void> Function(String words) onSave;

  /// The block its suggestion puts in ([CardFoot.suggestion]).
  final ({String block, int caret})? suggestion;

  /// What it says while empty, and what its buttons say.
  static const hint = 'Write a comment for GitHub';
  static const cancelLabel = 'Cancel';
  static const saveLabel = 'Save';

  /// What it says once [agent] wrote the draft anew under your edit.
  static String changedLabel(String agent) =>
      '$agent changed the draft. Yours stays here until you save it.';

  /// The room over its tools and buttons, and how tall they stand with it.
  static const footGap = 8.0;
  static const footHeight = footGap + Button.smallHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final edits = ref.read(draftEditsProvider.notifier);
    final began = ref.watch(draftEditedIn(box));
    final by = this.by;
    final changed = by != null && began != null && began != draft;
    void leave() => edits.leave(box, stood);
    Future<void> save(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final going = onSave(trimmedWithChips(text, chips).text);
      final begun = edits.saved(box);
      try {
        await going;
      } catch (_) {
        // Its words come back to its box ([MessageBox.onSend]).
        edits.again(box, begun);
        rethrow;
      }
    }

    return OwnClick(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.escape) {
            return KeyEventResult.ignored;
          }
          leave();
          return KeyEventResult.handled;
        },
        child: WordsForGitHub(
          project: project,
          child: MessageBox(
            draft: box,
            look: BoxLook.inPlace(
              DefaultTextStyle.of(context).style,
              foot: footHeight,
            ),
            ground: const Color(0x00000000),
            send: BoxSend.none,
            growsUp: false,
            // GitHub takes a comment's words alone (S516).
            takesImages: false,
            typeIn: ref.watch(draftEditsProvider.select((asks) => asks[box])),
            hint: hint,
            notSentLabel: 'Not saved',
            onSend: save,
            preview:
                ref.watch(
                  boxPreviewsProvider.select((all) => all.contains(box)),
                )
                ? BoxPreview(box: box)
                : null,
            footAtRest: true,
            foot: (tools) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Fold(
                  child: !changed
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(bottom: footGap),
                          child: Text(
                            changedLabel(ref.watch(agentNameProvider(by))),
                            style: TextStyle(
                              fontSize: FontSizes.xs,
                              height: 1.35,
                              color: palette.ink3,
                            ),
                          ),
                        ),
                ),
                CardFoot(
                  tools: tools,
                  pictures: false,
                  suggestion: suggestion,
                  buttons: [
                    Button(
                      label: cancelLabel,
                      look: ButtonLook.ghost,
                      small: true,
                      onPressed: leave,
                    ),
                    Button(
                      label: saveLabel,
                      look: ButtonLook.ink,
                      small: true,
                      onPressed: () =>
                          tools.written ? tools.send(save) : leave(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
