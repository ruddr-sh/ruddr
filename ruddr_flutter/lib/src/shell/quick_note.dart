import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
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
import '../widgets/popover.dart';
import '../widgets/toast.dart';
import 'chat_area.dart';
import 'chat_menu.dart' show FreshToastLayer;
import 'composer.dart';
import 'composer_images.dart';
import 'image_marks.dart';
import 'message_text.dart';
import 'new_chat.dart';
import 'notes_state.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'window_keys.dart' show Keys;

// A note from anywhere in Ruddr (design page 20, v2; shell.md, *A note from
// anywhere*): the note button on the status bar, or Ctrl+Shift+N, opens a
// small dialog at the window's bottom right, over nothing else, which files
// into the project you're in; kept, it folds into its notification.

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
/// ([composerDraftsProvider]): each note its own, so that the one kept
/// keeps its words as it folds into its notification, as the next starts
/// empty.
@immutable
class QuickNoteDraft {
  const QuickNoteDraft(this.number);

  final int number;

  /// The next note's.
  QuickNoteDraft get next => QuickNoteDraft(number + 1);

  @override
  bool operator ==(Object other) =>
      other is QuickNoteDraft && other.number == number;

  @override
  int get hashCode => Object.hash(QuickNoteDraft, number);
}

/// A note the dialog kept, which its notification shows: where it went, its
/// title and text, and the words its dialog kept them by.
@immutable
class KeptNote {
  const KeptNote({
    required this.project,
    required this.id,
    required this.title,
    required this.text,
    required this.draft,
  });

  final Project project;

  /// Its id, in [project]'s notes.
  final String id;

  final String title;
  final String text;
  final QuickNoteDraft draft;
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
    this.draft = const QuickNoteDraft(0),
    this.kept,
  });

  final bool open;
  final ProjectId? picked;
  final ProjectId? last;
  final String title;
  final QuickNoteDraft draft;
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
    return QuickNote(last: ref.read(projectInViewProvider));
  }

  /// Opens the dialog, in place of the notification of the note it kept
  /// last, whose words go with it.
  void open() {
    if (state.open) return;
    final kept = state.kept;
    state = state._unkept._with(open: true);
    if (kept != null) _forget(kept);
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
  void pick(Project project) =>
      state = state._with(picked: project.id, last: project.id);

  /// Keeps [title] as the note's title, as you write it.
  void write(String title) => state = state._with(title: title);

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
        );
    state = QuickNote(
      last: project.id,
      draft: state.draft.next,
      kept: KeptNote(
        project: project,
        id: id,
        title: title,
        text: text,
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
    ref.read(railProvider.notifier)
      ..openProject(kept.project.id)
      ..openPage(ProjectPage.notes);
    ref.read(notesProvider(kept.project.id).notifier).open(kept.id);
    _drop(kept);
  }

  /// [kept]'s notification goes, and the words it was kept by with it.
  void _drop(KeptNote kept) {
    state = state._unkept;
    _forget(kept);
  }

  /// The words [kept] was kept by go, as its notification does, and their
  /// images.
  void _forget(KeptNote kept) {
    ref.read(composerDraftsProvider.notifier).take(kept.draft, '');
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
/// reads it as it keeps the note, and its chip watches it.
Project? _filesInto(
  T Function<T>(ProviderListenable<T> provider) look, {
  required ProjectId? picked,
  required ProjectId? last,
}) {
  final projects = look(projectsProvider).value ?? const <Project>[];
  final id =
      picked ??
      look(projectInViewProvider) ??
      last ??
      byActivity(look(chatsProvider).value ?? const []).firstOrNull?.projectId;
  return projects.where((project) => project.id == id).firstOrNull;
}

/// The note button's place on the status bar, and the note dialog over the
/// bar's end (design page 20, v2): the button, or Ctrl+Shift+N anywhere in
/// Ruddr, opens it, nothing dimmed and what's under it still working, its
/// box taking the keys; Ctrl+Shift+N again puts you back in its box. ×,
/// Escape or the button again puts it away, folding back into the button,
/// with its words for the next time; Ctrl+Enter or Keep keeps the note, and
/// it folds into its notification where it stood, which goes after its 6 s.
/// Either gives the keys back to what had them, if they're still its. It
/// stands on the one placer ([Floating]), as a popover's menu does, and grows
/// from the button as a popover does (motion.md, *Sheets, menus and
/// popovers*); it isn't a popover, which a click outside closes and which
/// only folds back into its control.
class QuickNoteCorner extends ConsumerStatefulWidget {
  const QuickNoteCorner({super.key, required this.anchor});

  /// The note button, told whether the dialog is open, given what opens and
  /// closes it.
  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  anchor;

  /// Its room from the window's end, and over the status bar.
  static const margin = 10.0;
  static const gap = 12.0;

  /// How wide the dialog is, inside its line.
  static const width = 404.0;

  @override
  ConsumerState<QuickNoteCorner> createState() => _QuickNoteCornerState();
}

/// What the corner holds: the dialog, or the notification of the note kept.
enum _Holds { dialog, kept }

class _QuickNoteCornerState extends ConsumerState<QuickNoteCorner>
    with TickerProviderStateMixin {
  final _portal = OverlayPortalController();

  /// How far it has grown from the button.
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

  var _holds = _Holds.dialog;

  /// The note its notification shows, as it fades out too.
  KeptNote? _kept;

  /// Asks the box for the keys, at each opening.
  var _typeIn = Object();

  /// What had the keys as the dialog opened.
  FocusNode? _returnTo;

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
      _holds = note.open ? _Holds.dialog : _Holds.kept;
      _kept = note.open ? null : note.kept;
      _portal.show();
      if (note.open) _joinEscapes();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _growth.duration = motion.short;
    _shown.duration = motion.short;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _leaveEscapes?.call();
    _growing.dispose();
    _growth.dispose();
    _showing.dispose();
    _shown.dispose();
    super.dispose();
  }

  /// Ctrl+Shift+N, wherever the keys are in the window, asks for the dialog
  /// ([quickNoteAskProvider]).
  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyN ||
        !mounted) {
      return false;
    }
    final keys = HardwareKeyboard.instance;
    if (!keys.isControlPressed ||
        !keys.isShiftPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed) {
      return false;
    }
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

  void _toggle() {
    final notes = ref.read(quickNoteProvider.notifier);
    ref.read(quickNoteProvider).open ? notes.close() : notes.open();
  }

  /// Moves as the dialog opens, closes or keeps its note, and as the
  /// notification goes.
  void _heard(QuickNote? was, QuickNote now) {
    final wasOpen = was?.open ?? false;
    if (now.open && !wasOpen) {
      _returnTo = FocusManager.instance.primaryFocus;
      setState(() {
        _holds = _Holds.dialog;
        _typeIn = Object();
      });
      _shown.value = 1;
      _portal.show();
      _growth.forward();
      _joinEscapes();
    } else if (!now.open && wasOpen) {
      _leaveEscapes?.call();
      _leaveEscapes = null;
      _giveBackKeys();
      if (now.kept case final kept?) {
        // It folds into its notification where it stood.
        setState(() {
          _holds = _Holds.kept;
          _kept = kept;
        });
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

  /// Gives the keys back to what had them as the dialog opened, while they
  /// are still the dialog's.
  void _giveBackKeys() {
    final back = _returnTo;
    _returnTo = null;
    if (!(_focus.within?.hasFocus ?? false)) return;
    if (back != null && back.context != null) {
      back.requestFocus();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  void _hide() {
    if (!mounted || !_portal.isShowing) return;
    final note = ref.read(quickNoteProvider);
    // Opened again as it went.
    if (note.open || note.kept != null) return;
    setState(() {
      _portal.hide();
      _holds = _Holds.dialog;
      _kept = null;
    });
    _growth.value = 0;
    _shown.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(quickNoteProvider, _heard);
    ref.listen(quickNoteAskProvider, (_, _) => _asked());
    final open = ref.watch(quickNoteProvider.select((note) => note.open));
    return Floating(
      controller: _portal,
      place: const FloatOverEnd(gap: QuickNoteCorner.gap),
      margin: QuickNoteCorner.margin,
      growth: _growing,
      floating: (context) => FadeTransition(
        opacity: _showing,
        child: _Corner(
          holds: _holds,
          kept: _kept,
          focus: _focus,
          typeIn: _typeIn,
        ),
      ),
      child: widget.anchor(context, open, _toggle),
    );
  }
}

/// New note… on the phone (design page 23, The phone; A114): the note
/// dialog in the phone's sheet ([_NoteDialog]), raised as [asked] changes,
/// as Home's + asks for it. × or Keep puts it away, its sheet going down,
/// and so does pulling it down, its words kept for the next time, as the
/// corner's dialog keeps them. The note it keeps tells so where the phone's
/// toasts stand ([QuickNoteKeptLayer]).
class QuickNoteSheet extends ConsumerWidget {
  const QuickNoteSheet({super.key, required this.asked});

  final int asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    openOn: asked,
    onOpen: (open) {
      if (!open) ref.read(quickNoteProvider.notifier).close();
    },
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => _SheetNote(close: close),
  );
}

/// The note dialog in the phone's sheet, which goes down as the dialog is
/// put away, with × or Keep.
class _SheetNote extends HookConsumerWidget {
  const _SheetNote({required this.close});

  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = useMemoized(_DialogFocus.new);
    final typeIn = useMemoized(Object.new);
    ref.listen(quickNoteProvider.select((note) => note.open), (_, open) {
      if (!open) close();
    });
    final draft = ref.watch(quickNoteProvider.select((note) => note.draft));
    // On the sheet's ground, its sides where the sheet's words stand, with
    // the dialog's own room inside them.
    return SheetPanel(
      width: QuickNoteCorner.width,
      padding: EdgeInsets.zero,
      phoneSides: SheetSizes.side - _NoteDialog.side,
      child: _NoteDialog(draft: draft, focus: focus, typeIn: typeIn),
    );
  }
}

/// The notification of the note the phone's sheet kept ([QuickNoteSheet]),
/// where the phone's toasts stand, as a deleted note's does
/// ([FreshToastLayer.placedAtFoot]): where it went, its first words, and
/// Open. The desktop's stands at its corner, where the dialog stood
/// ([QuickNoteCorner]).
class QuickNoteKeptLayer extends ConsumerWidget {
  const QuickNoteKeptLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Where no corner stands: on the phone itself, in the phone's frame.
    final kept =
        FormFactor.of(context) == FormFactor.phone && ref.watch(onPhoneProvider)
        ? ref.watch(quickNoteProvider.select((note) => note.kept))
        : null;
    final showing = kept == null ? null : ValueKey(('kept', kept.id));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: kept == null
          ? const SizedBox.shrink()
          : ToastFrame(
              key: showing,
              child: _KeptToast(kept: kept),
            ),
    );
    return FreshToastLayer.placedAtFoot(context, ref, toast);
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
class _Corner extends ConsumerWidget {
  const _Corner({
    required this.holds,
    required this.kept,
    required this.focus,
    required this.typeIn,
  });

  final _Holds holds;
  final KeptNote? kept;
  final _DialogFocus focus;
  final Object typeIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final draft = ref.watch(quickNoteProvider.select((note) => note.draft));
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
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        // A dialog, known by its words' key, folds; a notification fades.
        child: child.key is ValueKey<QuickNoteDraft>
            ? ScaleTransition(
                scale: animation,
                alignment: Alignment.bottomRight,
                child: child,
              )
            : child,
      ),
      child: holds == _Holds.kept && kept != null
          ? ToastFrame(
              key: ValueKey<String>(kept.id),
              child: _KeptToast(kept: kept),
            )
          : ToastFrame(
              key: ValueKey<QuickNoteDraft>(draft),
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

  final QuickNoteDraft draft;
  final _DialogFocus focus;
  final Object typeIn;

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
    final head = Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.note, size: 15, color: palette.ink3),
        Text(
          'New note',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 1,
            color: palette.ink,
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
                  panel: (context, close) => ProjectMenu(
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
        Tooltip(
          message: 'Close',
          child: IconButtonGhost(
            glyph: Glyphs.x,
            label: 'Close',
            color: palette.ink3,
            onPressed: notes.close,
          ),
        ),
      ],
    );
    // Ctrl+Enter in the title keeps the note, as the box's does, but not
    // as it ends a word an input method is composing; the dialog's notifier
    // reads the title as it is now, typed in the same frame too.
    KeyEventResult keepFromTitle(FocusNode node, KeyEvent event) {
      final keys = HardwareKeyboard.instance;
      if (event is KeyUpEvent ||
          (event.logicalKey != LogicalKeyboardKey.enter &&
              event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
          !keys.isControlPressed ||
          keys.isShiftPressed ||
          titled.value.composing.isValid) {
        return KeyEventResult.ignored;
      }
      notes.keep();
      return KeyEventResult.handled;
    }

    final titleField = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: titled,
          focusNode: title,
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
            hintText: 'Title (optional)',
            hintStyle: TextStyle(
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w400,
              color: palette.ink4,
            ),
            hintFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
    // Ctrl+Enter in the box keeps the note through the box's own keys,
    // which leave a word an input method is composing to it. In a window
    // too short for its most lines, it grows to as many as the room the
    // rest leaves it holds, and what you write scrolls inside it past them,
    // the line you write whole at its foot, as every box's does, Keep in
    // reach under it.
    final messageBox = LayoutBuilder(
      builder: (context, room) => UnconstrainedBox(
        constrainedAxis: Axis.horizontal,
        alignment: Alignment.topLeft,
        // Shortened, the window gives it fewer lines, and it glides to them
        // as it does to any change of its lines, cut at the room's foot
        // meanwhile.
        clipBehavior: Clip.hardEdge,
        child: MessageBox(
          draft: draft,
          hint: 'Note',
          look: BoxLook.quickNote.upTo(
            BoxLook.quickNote.linesIn(
              room.maxHeight,
              MediaQuery.textScalerOf(context),
            ),
          ),
          // Its images wait as chips over its words, its clip at the
          // dialog's foot (design page 20; L114).
          clip: false,
          pick: pick.value,
          send: BoxSend.none,
          enterSends: false,
          onEnter: keep,
          ground: palette.page,
          focus: box,
          typeIn: typeIn,
        ),
      ),
    );
    return Focus(
      focusNode: within,
      child: SizedBox(
        // As wide as the phone's sheet, in it.
        width: Popover.inSheet(context) ? null : QuickNoteCorner.width,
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
                child: titleField,
              ),
              Flexible(child: messageBox),
              Row(
                children: [
                  Tooltip(
                    message: 'Attach an image',
                    child: IconButtonGhost(
                      glyph: Glyphs.clip,
                      label: 'Attach an image',
                      onPressed: () => pick.value = Object(),
                    ),
                  ),
                  const Spacer(),
                  Button(
                    label: 'Keep',
                    look: ButtonLook.primary,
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
                  kept.text,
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
