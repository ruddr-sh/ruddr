import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show lineWordsOf;

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/escape_order.dart';
import '../widgets/floating.dart';
import '../widgets/glyph.dart';
import '../widgets/keys_ask.dart';
import '../widgets/lent_keys.dart';
import '../widgets/own_menu.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import '../widgets/toast.dart';
import 'box_lists.dart' show listsForChat;
import 'composer.dart';
import 'composer_images.dart';
import 'image_marks.dart';
import 'message_text.dart';
import 'new_chat.dart';
import 'notes_state.dart';
import 'open_chat.dart';
import 'project_choice_menu.dart';
import 'rail_state.dart';
import 'window_keys.dart' show Keys;
import '../widgets/primary_key.dart';
import 'draft_sync.dart';
import 'kept_boxes.dart';

// A note from anywhere in Ruddr (design page 20, v2; shell.md, *A note from
// anywhere*): Ctrl+Shift+N opens a small dialog at the window's bottom
// right, over nothing else, which files into the project you're in; kept,
// it folds into its notification. No button opens it (the owner's n15 on
// design page 97; A394).

/// The project you're in: the one of the new chat, the project's view or
/// the chat the chat area shows, or the one open in Projects; none where no
/// project is in view.
final projectInViewProvider = Provider<ProjectId?>((ref) {
  final draft = ref.watch(newChatProvider);
  if (draft != null) return draft.project?.id;
  if (ref.watch(openPageProvider) case (final project, _)?) return project.id;
  if (ref.watch(openChatProvider)?.projectId case final id?) return id;
  if (ref.watch(railProvider).view == RailView.projects) {
    return ref.watch(openProjectProvider)?.id;
  }
  return null;
});

/// What the note dialog's words are kept by, among the message boxes'
/// ([composerDraftsProvider]): each note its own, by an id of its own, so
/// that the one kept keeps its words as it folds into its notification, as
/// the next starts empty; and what you've begun in one, on this device or
/// another, is the dialog's as it next opens (A533).
const _noteKey = 'note:';

PlaceBox _nextNote() =>
    PlaceBox(DraftPlace(DraftPlaceKind.project, 0, '$_noteKey${newSendId()}'));

bool _isNote(Object? box) => switch (box) {
  PlaceBox(
    place: DraftPlace(kind: DraftPlaceKind.project, id: 0, :final key),
  ) =>
    key.startsWith(_noteKey),
  _ => false,
};

/// The project the dialog's chip chose, by the box's name for it
/// ([BoxBeside]).
const _projectBeside = 'project';

/// A note the dialog kept, which its notification shows: where it went, its
/// title and what its text's line says ([lineWordsOf]), and the words its
/// dialog kept them by.
@immutable
class KeptNote {
  const KeptNote({
    required this.project,
    required this.id,
    required this.title,
    required this.line,
    required this.draft,
  });

  final Project project;

  /// Its id, in [project]'s notes.
  final String id;

  final String title;
  final String line;
  final PlaceBox draft;
}

/// The note dialog: whether it is open; the project its chip chose, which
/// stays with what you write until you keep it, and the one you used last,
/// in view or chosen; its title, and what keeps its text; and the note it
/// kept last, while its notification shows.
@immutable
class QuickNote {
  const QuickNote({
    this.open = false,
    this.picked,
    this.last,
    this.title = '',
    required this.draft,
    this.kept,
  });

  final bool open;
  final ProjectId? picked;
  final ProjectId? last;
  final String title;
  final PlaceBox draft;
  final KeptNote? kept;

  QuickNote _with({
    bool? open,
    ProjectId? picked,
    ProjectId? last,
    String? title,
  }) => QuickNote(
    open: open ?? this.open,
    picked: picked ?? this.picked,
    last: last ?? this.last,
    title: title ?? this.title,
    draft: draft,
    kept: kept,
  );

  /// It with no note kept, as its notification goes.
  QuickNote get _unkept => QuickNote(
    open: open,
    picked: picked,
    last: last,
    title: title,
    draft: draft,
  );
}

/// The note dialog, kept from the start (Shell), so that the project you
/// used last is known wherever you are as it opens.
final quickNoteProvider = NotifierProvider<QuickNotes, QuickNote>(
  QuickNotes.new,
);

/// Each time Ctrl+Shift+N asks for the note dialog, pressed in the window
/// or handed on from inside a page's view (navigation.md, *Doors, menus and
/// keys*, rule 5), which its corner hears ([QuickNoteCorner]): it opens the
/// dialog, or puts you back in its box.
final quickNoteAskProvider = NotifierProvider<QuickNoteAsk, int>(
  QuickNoteAsk.new,
);

class QuickNoteAsk extends Notifier<int> {
  @override
  int build() => 0;

  /// Asks for the dialog, as Ctrl+Shift+N does.
  void ask() => state++;
}

class QuickNotes extends Notifier<QuickNote> {
  @override
  QuickNote build() {
    ref.listen(projectInViewProvider, (_, project) {
      if (project != null && project != state.last) {
        state = state._with(last: project);
      }
    });
    // What you'd begun is the dialog's again, with its title and its
    // project, while it holds nothing of its own.
    ref
      ..listen(composerDraftsProvider, (_, _) => _takeBegun())
      ..listen(boxTitlesProvider, (_, _) => _takeBegun())
      ..listen(boxBesideProvider, (_, _) => _takeBegun());
    return QuickNote(last: ref.read(projectInViewProvider), draft: _nextNote());
  }

  void _takeBegun() {
    final drafts = ref.read(composerDraftsProvider);
    final titles = ref.read(boxTitlesProvider);
    bool holds(Object? box) =>
        (drafts[box] ?? '').isNotEmpty || titles.containsKey(box);
    var draft = state.draft;
    if (!holds(draft)) {
      final begun = [...drafts.keys, ...titles.keys]
          .whereType<PlaceBox>()
          .where((box) => _isNote(box) && box != state.kept?.draft)
          .where(holds)
          .firstOrNull;
      draft = begun ?? draft;
    }
    final title = titles[draft] ?? '';
    final picked = switch (ref
        .read(boxBesideProvider.notifier)
        .of(draft, _projectBeside)) {
      final int project => ProjectId(project),
      _ => null,
    };
    if (draft == state.draft &&
        title == state.title &&
        (picked == null || picked == state.picked)) {
      return;
    }
    state = QuickNote(
      open: state.open,
      picked: picked ?? state.picked,
      last: state.last,
      title: title,
      draft: draft,
      kept: state.kept,
    );
  }

  /// Opens the dialog, in place of the notification of the note it kept
  /// last, whose words go with it.
  void open() {
    if (state.open) return;
    if (state.kept case final kept?) _forget(kept);
    state = state._unkept._with(open: true);
    _takeBegun();
  }

  /// Puts the dialog away with what you wrote, for the next time it opens.
  void close() {
    if (!state.open) return;
    state = QuickNote(
      picked: state.picked,
      last: state.last,
      title: state.title,
      draft: state.draft,
    );
  }

  /// Files the note into [project], as its chip does.
  void pick(Project project) {
    state = state._with(picked: project.id, last: project.id);
    ref
        .read(boxBesideProvider.notifier)
        .put(state.draft, _projectBeside, project.id.value);
  }

  /// Keeps [title] as the note's title, as you write it.
  void write(String title) {
    state = state._with(title: title);
    ref.read(boxTitlesProvider.notifier).write(state.draft, title);
  }

  /// Keeps the note as Notes writes one, in the project its chip names,
  /// with the images its box holds (L114), and puts the dialog away as its
  /// notification; nothing while it holds no words and no image, or there
  /// is no project to file it in.
  void keep() {
    final project = _filesInto(
      ref.read,
      picked: state.picked,
      last: state.last,
    );
    final title = state.title.trim();
    final (:text, :images) = keptForm(
      ref.read(composerDraftsProvider)[state.draft] ?? '',
      ref.read(composerImagesProvider)[state.draft] ?? const [],
    );
    if (!state.open || project == null) return;
    if (title.isEmpty && text.trim().isEmpty) return;
    final id = ref
        .read(notesProvider(project.id).notifier)
        .keep(
          title: title,
          text: text,
          images: [for (final image in images) image.image],
          box: state.draft,
        );
    ref.read(draftSyncProvider).sent(state.draft);
    state = QuickNote(
      last: project.id,
      draft: _nextNote(),
      kept: KeptNote(
        project: project,
        id: id,
        title: title,
        line: lineWordsOf(text, images.length),
        draft: state.draft,
      ),
    );
  }

  /// Takes [kept]'s notification down, once its time is up.
  void gone(KeptNote kept) {
    if (state.kept != kept) return;
    _drop(kept);
  }

  /// Opens [kept] in its project's Notes, as its notification's Open does,
  /// and the notification goes.
  void openKept(KeptNote kept) {
    if (state.kept != kept) return;
    ref
        .read(railProvider.notifier)
        .openProjectPage(kept.project.id, ProjectPage.notes);
    ref.read(notesProvider(kept.project.id).notifier).open(kept.id);
    _drop(kept);
  }

  /// [kept]'s notification goes, and the words it was kept by with it.
  void _drop(KeptNote kept) {
    _forget(kept);
    state = state._unkept;
  }

  /// The words [kept] was kept by go, as its notification does, and their
  /// images.
  void _forget(KeptNote kept) {
    ref.read(composerDraftsProvider.notifier).take(kept.draft, '');
    ref.read(boxTitlesProvider.notifier).take(kept.draft, '');
    ref.read(boxBesideProvider.notifier).take(kept.draft, null);
    ref.read(composerImagesProvider.notifier).take(kept.draft, '');
  }
}

/// The project the note dialog files into, as its chip names it: the one
/// its chip chose, else the one you're in, else the one you used last, else
/// the project of the chat at the top of the rail; none while the server
/// lists no project.
final quickNoteProjectProvider = Provider<Project?>((ref) {
  final (picked, last) = ref.watch(
    quickNoteProvider.select((note) => (note.picked, note.last)),
  );
  return _filesInto(ref.watch, picked: picked, last: last);
});

/// The project a note files into, its chip having chosen [picked] and [last]
/// the one you used last, as [look] reads the rest: the dialog's notifier
/// reads it as it keeps the note, and its chip watches it. One you archived
/// takes it only while you look at it, or picked it.
Project? _filesInto(
  T Function<T>(ProviderListenable<T> provider) look, {
  required ProjectId? picked,
  required ProjectId? last,
}) {
  final projects = look(projectsProvider).value ?? const <Project>[];
  final away = look(archivedProjectsProvider);
  final id =
      picked ??
      look(projectInViewProvider) ??
      (away.contains(last) ? null : last) ??
      byActivity(
        look(chatsProvider).value ?? const [],
      ).where((chat) => !away.contains(chat.projectId)).firstOrNull?.projectId;
  return projects.where((project) => project.id == id).firstOrNull;
}

/// The note dialog's place, at the status bar's end or the window's, and
/// the dialog over it (design page 20, v2): Ctrl+Shift+N anywhere in Ruddr
/// opens it, with no button for it (the owner's n15 on design page 97;
/// A394), nothing dimmed and what's under it still working, its box taking
/// the keys; Ctrl+Shift+N again puts you back in its box. × or Escape puts
/// it away, folding back into its place, with its words for the next time;
/// Ctrl+Enter or Keep keeps the note, and it folds into its notification
/// where it stood, which goes after its 6 s. Either gives the keys back to
/// what had them, if they're still its. It stands on the one placer
/// ([Floating]), as a popover's menu does, and grows from its place as a
/// popover does from its control (motion.md, *Sheets, menus and
/// popovers*), or [rises]; it isn't a popover, which a click outside
/// closes.
class QuickNoteCorner extends ConsumerStatefulWidget {
  const QuickNoteCorner({super.key, this.rises = false});

  /// The floating panel, shared by the dialog and its kept-note message.
  static const panelKey = ValueKey('quick-note-panel');

  /// Its room from the window's end, and over the status bar.
  static const margin = 10.0;
  static const gap = 12.0;

  /// How wide the dialog is, inside its line.
  static const width = 404.0;

  /// Whether the dialog rises from behind the bar its place stands on and
  /// sinks back into it, as Providers and This PC do from the status bar
  /// (design page 67, rule 1; [Floating.rises]), rather than growing from
  /// its place.
  final bool rises;

  @override
  ConsumerState<QuickNoteCorner> createState() => _QuickNoteCornerState();
}

class _QuickNoteCornerState extends ConsumerState<QuickNoteCorner>
    with TickerProviderStateMixin {
  final _entry = FloatingEntry();

  /// How far it has grown from its place.
  late final _growth = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isDismissed) _hide();
    });
  late final _growing = Motion.curved(_growth);

  /// How much of the notification shows, as it fades out at its time's end.
  late final _shown = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status.isDismissed) _hide();
    });
  late final _showing = Motion.curved(_shown);

  /// The open dialog's box, and the whole of it.
  final _focus = _DialogFocus();

  /// The note its notification shows, as it fades out too.
  KeptNote? _kept;

  /// Asks the box for the keys, at each opening.
  var _typeIn = KeysAsk();

  /// The keys, lent to the dialog while it's open by what had them.
  late final _lent = LentKeys(
    within: () => _focus.within,
    tab: TabStays.whileThere,
  );

  /// Leaves [EscapeOrder], which it joins while the dialog is open.
  VoidCallback? _leaveEscapes;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    // A dialog or a notification that stood as the bar went, as the window
    // narrowed to the phone's and widened again, stands as it was.
    final note = ref.read(quickNoteProvider);
    if (note.open || note.kept != null) {
      _growth.value = 1;
      _kept = note.open ? null : note.kept;
      _float();
      if (note.open) _joinEscapes();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _growth
      ..duration = widget.rises ? motion.long : motion.short
      ..reverseDuration = widget.rises ? motion.medium : null;
    _shown.duration = motion.short;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _entry.hide();
    _lent.leave();
    _leaveEscapes?.call();
    _growing.dispose();
    _growth.dispose();
    _showing.dispose();
    _shown.dispose();
    super.dispose();
  }

  /// Its key ([Keys.newNote]), Ctrl+Shift+N or ⇧⌘N on macOS, wherever the
  /// keys are in the window, asks for the dialog ([quickNoteAskProvider]).
  bool _key(KeyEvent event) {
    final key = Keys.newNote;
    if (event is! KeyDownEvent || event.logicalKey != key.trigger || !mounted) {
      return false;
    }
    if (!heldAsIn(key)) return false;
    ref.read(quickNoteAskProvider.notifier).ask();
    return true;
  }

  /// Ctrl+Shift+N asked for the dialog: it opens, or puts you back in its
  /// box.
  void _asked() {
    if (ref.read(quickNoteProvider).open) {
      _focus.box?.requestFocus();
    } else {
      ref.read(quickNoteProvider.notifier).open();
    }
  }

  /// Moves as the dialog opens, closes or keeps its note, and as the
  /// notification goes.
  void _heard(QuickNote? was, QuickNote now) {
    final wasOpen = was?.open ?? false;
    if (now.open && !wasOpen) {
      _lent.borrow();
      _kept = null;
      _typeIn = KeysAsk();
      _shown.value = 1;
      _float();
      _growth.forward();
      _joinEscapes();
    } else if (!now.open && wasOpen) {
      _leaveEscapes?.call();
      _leaveEscapes = null;
      // On the phone, only those the dialog has still: given back once its
      // keyboard went down, they'd bring it up again.
      final up = _focus.within?.hasFocus ?? false;
      ref.read(onPhoneProvider) && !up ? _lent.leave() : _lent.giveBack();
      if (now.kept case final kept?) {
        // It folds into its notification where it stood.
        _kept = kept;
      } else {
        _growth.reverse();
        // A reverse that takes no time doesn't report it ended.
        if (_growth.isDismissed) _hide();
      }
    } else if (!now.open && now.kept == null && was?.kept != null) {
      // The notification fades out where it stands.
      _shown.reverse();
      if (_shown.isDismissed) _hide();
    }
  }

  /// Joins [EscapeOrder] as it opens, as the last to: Escape puts it away
  /// first, wherever the keys are.
  void _joinEscapes() {
    _leaveEscapes?.call();
    _leaveEscapes = EscapeOrder.join(() {
      if (!ref.read(quickNoteProvider).open) return false;
      ref.read(quickNoteProvider.notifier).close();
      return true;
    });
  }

  void _hide() {
    if (!mounted || !_entry.isShowing) return;
    final note = ref.read(quickNoteProvider);
    // Opened again as it went.
    if (note.open || note.kept != null) return;
    _entry.hide();
    _kept = null;
    _growth.value = 0;
    _shown.value = 1;
  }

  void _float() => _entry.show(context, (_) {
    final target = context.findRenderObject();
    return Consumer(
      builder: (context, ref, _) {
        final note = ref.watch(quickNoteProvider);
        // The draft changes when Keep succeeds. Read it with the result of
        // Keep so the switch runs once, straight from the dialog to its toast.
        final kept = note.open ? null : note.kept ?? _kept;
        return FloatingRouteSemantics(
          active: kept == null,
          dialog: true,
          child: FloatingAt.control(
            target: target is RenderBox ? target : null,
            place: const FloatOverEnd(gap: QuickNoteCorner.gap),
            margin: QuickNoteCorner.margin,
            growth: _growing,
            rises: widget.rises,
            child: FadeTransition(
              key: QuickNoteCorner.panelKey,
              opacity: _showing,
              child: _Corner(
                draft: note.draft,
                kept: kept,
                focus: _focus,
                typeIn: _typeIn,
              ),
            ),
          ),
        );
      },
    );
  });

  @override
  Widget build(BuildContext context) {
    ref.listen(quickNoteProvider, _heard);
    ref.listen(quickNoteAskProvider, (_, _) => _asked());
    _entry.rebuild();
    // Its place shows nothing: what it stands on spans it.
    return const SizedBox.shrink();
  }
}

/// The open dialog's box, which Ctrl+Shift+N puts you back in, and the whole
/// of it, which tells whether the keys are in it. Each dialog has its own,
/// as the one that kept its note fades out while the next one opens.
final class _DialogFocus {
  FocusNode? box;
  FocusNode? within;
}

/// The dialog, or the notification of the note it kept, at the corner: as
/// it keeps its note, the dialog folds into the corner, fading, as the
/// notification fades in where it stood (motion.md, *Toast*), on a
/// popover's short motion; opened again over the notification, the reverse.
class _Corner extends StatelessWidget {
  const _Corner({
    required this.draft,
    required this.kept,
    required this.focus,
    required this.typeIn,
  });

  final PlaceBox draft;
  final KeptNote? kept;
  final _DialogFocus focus;
  final KeysAsk typeIn;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final kept = this.kept;
    return AnimatedSwitcher(
      duration: motion.short,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curve,
      // What leaves stands against the corner too, in the room it stood in,
      // so that it folds as large as it was; the corner stands by its foot
      // and end, so what comes stands where it does alone.
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomRight,
        clipBehavior: Clip.none,
        children: [
          for (final child in previous)
            ExcludeSemantics(key: child.key, child: child),
          if (current != null)
            ExcludeSemantics(
              key: current.key,
              excluding: false,
              child: current,
            ),
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        // A dialog, known by its words' key, folds; a notification fades.
        child: child.key is ValueKey<PlaceBox>
            ? ScaleTransition(
                scale: animation,
                alignment: Alignment.bottomRight,
                child: child,
              )
            : child,
      ),
      child: kept != null
          ? ToastFrame(
              key: ValueKey<String>(kept.id),
              child: _KeptToast(kept: kept),
            )
          : ToastFrame(
              key: ValueKey<PlaceBox>(draft),
              child: _NoteDialog(draft: draft, focus: focus, typeIn: typeIn),
            ),
    );
  }
}

/// The note dialog (design page 20's `.qdlg`): its head, with the project
/// it files into, which its chip changes, and ×; a title you can leave
/// empty; the one message box, as a note's in Notes, Enter starting a new
/// line in it; and Keep, which Ctrl+Enter presses.
class _NoteDialog extends HookConsumerWidget {
  const _NoteDialog({
    required this.draft,
    required this.focus,
    required this.typeIn,
  });

  final PlaceBox draft;
  final _DialogFocus focus;
  final KeysAsk typeIn;

  /// The room at its sides.
  static const side = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final box = useFocusNode(debugLabel: 'Quick note');
    final title = useFocusNode(debugLabel: 'Quick note title');
    // Has the focus while any part of it does.
    final within = useFocusNode(canRequestFocus: false, skipTraversal: true);
    useEffect(() {
      focus
        ..box = box
        ..within = within;
      return () {
        if (focus.box != box) return;
        focus
          ..box = null
          ..within = null;
      };
    }, [box, within]);
    final notes = ref.read(quickNoteProvider.notifier);
    final named = ref.watch(quickNoteProvider.select((note) => note.title));
    final titled = useTextEditingController(text: named);
    final project = ref.watch(quickNoteProjectProvider);
    final written =
        named.trim().isNotEmpty ||
        ref.watch(
          composerDraftsProvider.select(
            (drafts) => (drafts[draft] ?? '').trim().isNotEmpty,
          ),
        );
    final keep = written && project != null ? notes.keep : null;
    // The foot's clip asks the box to pick image files (L114).
    final pick = useState<Object?>(null);
    final refused = useState<String?>(null);
    final head = Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.note, size: 15, color: palette.ink3),
        RouteTitle(
          child: Text(
            'New note',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1,
              color: palette.ink,
            ),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Popover(
                  anchor: (context, toggle) => HeaderChip(
                    label: project?.name ?? 'Which project?',
                    ground: palette.hover,
                    onTap: toggle,
                  ),
                  panel: (context, close) => ProjectChoiceMenu(
                    chosen: project?.id,
                    onChosen: (project) {
                      notes.pick(project);
                      close();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        IconButtonGhost(
          glyph: Glyphs.x,
          label: 'Close',
          color: palette.ink3,
          onPressed: notes.close,
        ),
      ],
    );
    // Ctrl+Enter, ⌘Enter on macOS, in the title keeps the note, as the
    // box's does, but not as it ends a word an input method is composing;
    // the dialog's notifier reads the title as it is now, typed in the same
    // frame too.
    KeyEventResult keepFromTitle(FocusNode node, KeyEvent event) {
      final keys = HardwareKeyboard.instance;
      if (event is KeyUpEvent ||
          (event.logicalKey != LogicalKeyboardKey.enter &&
              event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
          !primaryHeld(keys) ||
          keys.isShiftPressed ||
          titled.value.composing.isValid) {
        return KeyEventResult.ignored;
      }
      notes.keep();
      return KeyEventResult.handled;
    }

    const titleLabel = 'Title (optional)';
    final titleField = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          textCapitalization: sentenceCapitalization,
          controller: titled,
          focusNode: title,
          selectionWidthStyle: BoxWidthStyle.tight,
          contextMenuBuilder: fieldMenu,
          maxLines: 1,
          // Enter takes you to its text, as a note's title does.
          textInputAction: TextInputAction.next,
          onEditingComplete: box.requestFocus,
          onChanged: notes.write,
          cursorColor: palette.ink,
          // Material's field starts from its own type, so it is set in full.
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            height: 1.3,
            color: palette.ink,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            floatingLabelBehavior: FloatingLabelBehavior.never,
            hint: ExcludeSemantics(
              child: Text(
                titleLabel,
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w400,
                  color: palette.ink4,
                ),
              ),
            ),
            hintFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
    // Ctrl+Enter in the box keeps the note through the box's own keys,
    // which leave a word an input method is composing to it. In a window
    // too short for its most lines, it grows to as many as the room the
    // rest leaves it holds, Keep in reach under it.
    final messageBox = BoxInRoom(
      child: MessageBox(
        draft: draft,
        hint: 'Note',
        look: BoxLook.quickNote,
        // Its images wait as chips over its words, its clip at the
        // dialog's foot (design page 20; L114).
        clip: false,
        pick: pick.value,
        onRefused: (why) => refused.value = why,
        send: BoxSend.none,
        enterSends: false,
        onEnter: keep,
        ground: palette.page,
        focus: box,
        // It goes to its project's notes: that project's files, whichever
        // chat is open, `$` waiting for the chat you send it to.
        lists: listsForChat(ref, null, project: project?.id),
        typeIn: typeIn,
      ),
    );
    return Focus(
      focusNode: within,
      child: SizedBox(
        width: QuickNoteCorner.width,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(side, 10, side, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              head,
              Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: keepFromTitle,
                child: MergeSemantics(
                  child: Semantics(label: titleLabel, child: titleField),
                ),
              ),
              Flexible(child: messageBox),
              Row(
                children: [
                  AttachButton(
                    onPressed: () {
                      refused.value = null;
                      pick.value = Object();
                    },
                    refused:
                        refused.value ??
                        ref.watch(refusedPicturesProvider(draft)),
                  ),
                  const Spacer(),
                  Button(
                    label: 'Keep',
                    look: ButtonLook.ink,
                    // The phone names no key (navigation.md, *Doors, menus
                    // and keys*, rule 5).
                    keys: FormFactor.of(context) == FormFactor.phone
                        ? null
                        : Keys.sendNow,
                    onPressed: keep,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A kept note's notification (design page 20's `.toast.kept`): where it
/// went, its first words, its title's or, untitled, its text's, and Open,
/// which opens it in its project's Notes. Its project's notes stay while it
/// shows, so that Open opens it in the notes it was kept in.
class _KeptToast extends ConsumerWidget {
  const _KeptToast({required this.kept});

  final KeptNote kept;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(notesProvider(kept.project.id), (_, _) {});
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final notes = ref.read(quickNoteProvider.notifier);
    final words = TextStyle(fontSize: sizes.rowText, color: palette.ink3);
    return SizedBox(
      // As wide as the phone's toasts, there.
      width: FormFactor.of(context) == FormFactor.phone
          ? null
          : ToastFrame.width,
      child: ToastStay(
        shown: kept,
        onGone: () => notes.gone(kept),
        child: ToastBody(
          head: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.check, size: 14, color: palette.positive),
              Flexible(
                child: Text(
                  "Kept in ${kept.project.name}'s Notes",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.rowName,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
          line: kept.title.isNotEmpty
              ? Text(
                  kept.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: words,
                )
              : MessageLine(
                  kept.line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: words,
                ),
          onOpen: () => notes.openKept(kept),
        ),
      ),
    );
  }
}
