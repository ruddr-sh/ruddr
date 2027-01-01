import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/field_drag.dart';
import '../widgets/floating.dart';
import '../widgets/held_here.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/labeled_field.dart';
import '../widgets/own_menu.dart';
import '../widgets/popover.dart' show PopPanel;
import '../widgets/said_aloud.dart' show SaidAloud;
import '../widgets/touch_target.dart';
import '../widgets/whole_or_none.dart' show WholeOrElse;
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import '../widgets/tip.dart';
import 'chat_acts.dart' show naming;
import 'chat_draws.dart' show HeadDraws, HeadIssues;
import 'chat_menu.dart';
import 'new_chat.dart';
import 'warm_chat.dart';
import 'window_keys.dart' show Keys;

/// [name] as the server keeps a chat's name: its runs of whitespace one
/// space, and trimmed.
String foldedName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// A chat's name in its header, which a click or a tap turns into a field
/// in its place that renames the chat ([NameInPlace]; shell.md, *Names are
/// yours to change*). Kept blank, the chat goes back to its agent's latest
/// title. A name kept shows at once wherever the chat does, its row as you
/// keep it ([naming]; A426), and goes back if the server
/// refuses it. Rename in the chat's menu opens the field as a click does
/// ([renameAskProvider]).
class ChatName extends ConsumerWidget {
  const ChatName({
    super.key,
    required this.chat,
    required this.name,
    required this.titled,
    required this.style,
    this.untitled,
  });

  final ChatId chat;
  final String name;

  /// Whether its agent has titled it, or you named it ([Chat.titled]).
  final bool titled;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// The name's colour while its agent hasn't titled the chat, when it
  /// differs, as until then the name stands in for one.
  final Color? untitled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = chat;
    return NameInPlace(
      name: name,
      // Nothing for a chat its agent hasn't titled, whose name stands in
      // for one.
      opening: titled ? name : '',
      style: style,
      shownStyle: !titled ? style.copyWith(color: untitled) : null,
      onKeep: (typed) => ref.read(chatActionsProvider).rename(id, typed),
      asked: ref.watch(renameAskProvider.select((ask) => ask == id)),
      onAskTaken: () => ref.read(renameAskProvider.notifier).taken(id),
    );
  }
}

/// A chat's name in its head, [ChatName], the issues Start gave it after
/// it, muted ([HeadIssues]). Where the head doesn't hold them all, they
/// give way before the name does, to the oldest and how many more, which
/// screen readers hear whole still; then the name is cut short.
class ChatNameWithIssues extends StatelessWidget {
  const ChatNameWithIssues({
    super.key,
    required this.chat,
    required this.head,
    required this.style,
    this.untitled,
  });

  final ChatId chat;
  final HeadDraws head;
  final TextStyle style;
  final Color? untitled;

  /// The room between the name and its issues.
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final name = ChatName(
      chat: chat,
      name: head.name,
      titled: head.titled,
      style: style,
      untitled: untitled,
    );
    final given = head.issues;
    if (given == null) return name;
    final (:all, :short) = given;
    final muted = style.copyWith(
      fontWeight: FontWeight.w400,
      color: Palette.of(context).ink3,
    );
    Text issues(String words) => Text(
      words,
      semanticsLabel: all,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: muted,
    );
    final least = _gap + lineWidthOf(context, short, style: muted);
    return WidthBuilder(
      builder: (context, width) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          // As wide as it is, up to what its issues leave it at their least.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0, width - least)),
            child: name,
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: _gap),
              child: WholeOrElse(
                between: false,
                whole: issues(all),
                instead: issues(short),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A new chat's name in its header, New chat until you give it one, which a
/// click or a tap turns into a field in its place as a chat's name does
/// ([ChatName]), and F2 too ([renameAskProvider], by [NewChat.id]). Its
/// first message starts its chat with the name you kept, which its agent's
/// titles never replace; left as New chat, its agent titles it (agents.md,
/// *A new chat takes its name as you make it*; L178).
class NewChatName extends ConsumerWidget {
  const NewChatName({
    super.key,
    required this.draft,
    required this.style,
    this.untitled,
  });

  final NewChat draft;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// New chat's colour while you haven't named it, when it differs.
  final Color? untitled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = draft.name;
    return NameInPlace(
      name: name ?? 'New chat',
      // Nothing while you haven't named it, as for a chat its agent
      // hasn't titled.
      opening: name ?? '',
      style: style,
      shownStyle: name == null ? style.copyWith(color: untitled) : null,
      onKeep: ref.read(newChatProvider.notifier).keepName,
      asked: ref.watch(renameAskProvider.select((ask) => ask == NewChat.id)),
      onAskTaken: () => ref.read(renameAskProvider.notifier).taken(NewChat.id),
    );
  }
}

/// A name's field as it edits in its place ([useNameEdit]).
final class NameEdit {
  const NameEdit._({
    required this.editing,
    required this.field,
    required this.focus,
    required this.open,
    required this._refusal,
    required this._enter,
    required this._close,
  });

  /// Whether its field stands in the name's place.
  final bool editing;
  final TextEditingController field;
  final FocusNode focus;

  /// Puts the field in the name's place, holding the value given.
  final ValueChanged<TextEditingValue> open;

  final String? _refusal;
  final VoidCallback _enter;
  final VoidCallback _close;

  /// The name as it's [shown], or its field ([NameField]) in the name's
  /// [style], set as [placed] has it, with why what you wrote can't be the
  /// name under it, or [refusal], why the server refused it.
  Widget draw({
    required Widget shown,
    required TextStyle style,
    NameFieldLook look = NameFieldLook.well,
    Widget Function(Widget field)? placed,
    String? refusal,
  }) {
    // A refusal's words grow from the field and fold back into it, the
    // field's place keeping them as it turns back into the name.
    if (!editing) return RefusalUnder(words: null, child: shown);
    final field = NameField(
      field: this.field,
      focus: focus,
      style: style,
      look: look,
      onKeep: _enter,
      onLeave: _close,
    );
    return RefusalUnder(
      words: _refusal ?? refusal,
      child: placed?.call(field) ?? field,
    );
  }
}

/// The names open in their fields under an [OpenNamesScope], for the button
/// that acts on them all, as New team's Start the team.
class OpenNames {
  final _open = <Object, bool Function()>{};

  /// Keeps what's written in each, as Enter does. False where one can't be the
  /// name: its field stays with why under it, the cursor in it.
  bool take() {
    var taken = true;
    for (final take in [..._open.values]) {
      if (!take()) taken = false;
    }
    return taken;
  }
}

/// Holds [names] for the names that edit in [child] ([useNameEdit]).
class OpenNamesScope extends InheritedWidget {
  const OpenNamesScope({super.key, required this.names, required super.child});

  final OpenNames names;

  @override
  bool updateShouldNotify(OpenNamesScope oldWidget) => names != oldWidget.names;
}

/// How a name edits in its place, a chat's, a project's, a team's agent's and
/// a session's to bring in alike (L726): once its field is open, Enter keeps
/// what you typed ([onKeep]), and so does the focus as it leaves, for a click
/// or a touch elsewhere; Esc leaves the name as it was. One that can't be the
/// name, as [refuses] says, stays in its field with why under it, until you
/// change it, or Esc. [onEdited] is told as you type, and as the field closes.
/// Under an [OpenNamesScope], its button takes it too ([OpenNames.take]).
NameEdit useNameEdit({
  required String debugLabel,
  required ValueChanged<String> onKeep,
  String? Function(String typed)? refuses,
  VoidCallback? onEdited,
}) {
  final editing = useState(false);
  final refusal = useState<String?>(null);
  final field = useTextEditingController();
  final focus = useFocusNode(debugLabel: debugLabel);
  final edited = useRef(onEdited)..value = onEdited;
  // What it held last, as its cursor's moves are no change.
  final held = useRef('');

  void close() {
    editing.value = false;
    refusal.value = null;
    edited.value?.call();
  }

  void keep() {
    if (!editing.value) return;
    refusal.value = refuses?.call(field.text);
    if (refusal.value != null) return;
    close();
    onKeep(field.text);
  }

  // The focus leaves with the latest of what the field knows.
  final keeping = useRef(keep)..value = keep;
  useEffect(() {
    void moved() {
      if (!focus.hasFocus) keeping.value();
    }

    focus.addListener(moved);
    return () => focus.removeListener(moved);
  }, [focus]);

  // Typing takes a refusal away.
  useEffect(() {
    void typed() {
      if (!editing.value || field.text == held.value) return;
      held.value = field.text;
      refusal.value = null;
      edited.value?.call();
    }

    field.addListener(typed);
    return () => field.removeListener(typed);
  }, [field]);

  void enter() {
    keep();
    // A phone's Done lets the keys go, and so does a click on a button.
    if (refusal.value != null) focus.requestFocus();
  }

  final names = useContext()
      .dependOnInheritedWidgetOfExactType<OpenNamesScope>()
      ?.names;
  final entering = useRef(enter)..value = enter;
  useEffect(() {
    if (names == null || !editing.value) return null;
    final open = Object();
    names._open[open] = () {
      entering.value();
      return refusal.value == null;
    };
    return () => names._open.remove(open);
  }, [names, editing.value]);

  return NameEdit._(
    editing: editing.value,
    field: field,
    focus: focus,
    open: (value) {
      held.value = value.text;
      field.value = value;
      editing.value = true;
    },
    refusal: refusal.value,
    enter: enter,
    close: close,
  );
}

/// A name that a click or a tap turns into a field in its place
/// ([NameField]) to rename what it names: a chat's in its header
/// ([ChatName]), a thread's in its card's head, a project's in its
/// Overview's ([ProjectName]). Enter, a click or a touch elsewhere keeps
/// what you typed, and Esc leaves the name as it was; what was in the field
/// as it opened, kept as it was, changes nothing, or [unchanged] when
/// given. On the desktop its tip says Rename. [asked] opens the field as a
/// click does, once the name shows, not warming out of sight, and tells
/// [onAskTaken]. The field takes the cursor as it opens, from whatever box
/// held it. While the field is open, [refusal] floats under it in the
/// negative's ink, until you type or it closes, which it tells [onEdited].
class NameInPlace extends HookWidget {
  const NameInPlace({
    super.key,
    required this.name,
    required this.opening,
    required this.style,
    required this.onKeep,
    this.shownStyle,
    this.asked = false,
    this.onAskTaken,
    this.unchanged,
    this.refuses,
    this.refusal,
    this.onEdited,
    this.takeTap,
  });

  /// The name shown.
  final String name;

  /// What the field starts with as it opens.
  final String opening;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// The name's type while it shows, when it differs.
  final TextStyle? shownStyle;

  /// Keeps what you typed, its runs of whitespace one space and trimmed,
  /// when it isn't what the field opened with: the one given as the field
  /// opened, so that it renames what it named then.
  final ValueChanged<String> onKeep;

  final bool asked;
  final VoidCallback? onAskTaken;

  /// What keeping changes nothing from, when it isn't what the field opens
  /// with: the name as it is, while the field opens again holding a name
  /// refused.
  final String? unchanged;

  /// Why what you typed can't be its name, which the window knows itself, said
  /// under the field, which stays ([useNameEdit]); null as it can.
  final String? Function(String typed)? refuses;

  /// Why what was kept last was refused, in the server's words.
  final String? refusal;

  /// Tells once you type in the field, or as it closes.
  final VoidCallback? onEdited;

  /// Whether a tap on the shown name has already been handled.
  final bool Function()? takeTap;

  @override
  Widget build(BuildContext context) {
    // What the field renames, and what keeping changes nothing from.
    final renaming = useRef((onKeep: onKeep, refuses: refuses));
    final same = useRef('');
    bool changes(String typed) => typed != foldedName(same.value);
    final edit = useNameEdit(
      debugLabel: 'Name',
      refuses: (typed) => changes(foldedName(typed))
          ? renaming.value.refuses?.call(foldedName(typed))
          : null,
      onKeep: (typed) {
        final kept = foldedName(typed);
        if (changes(kept)) renaming.value.onKeep(kept);
      },
      onEdited: onEdited,
    );

    void startEditing() {
      renaming.value = (onKeep: onKeep, refuses: refuses);
      same.value = unchanged ?? opening;
      edit.open(
        TextEditingValue(
          text: opening,
          selection: TextSelection(baseOffset: 0, extentOffset: opening.length),
        ),
      );
      // The cursor comes to the field, once it's in the tree, from whatever
      // box held it: the field's own autofocus yields to any focus in its
      // scope, so F2 pressed in the composer, a card's box, the note's or a
      // page's view opened it without the cursor, and Escape went to that
      // box, up a level (A393). From a page's view, the window takes the
      // keyboard back from it as the focus comes into the window.
      edit.focus.requestFocus();
    }

    // An ask opens it as the click does, the name shown, not warming out of
    // sight.
    final warm = WarmScope.of(context) != null;
    final starting = useRef(startEditing)..value = startEditing;
    final taking = useRef(onAskTaken)..value = onAskTaken;
    useEffect(() {
      if (!asked || warm) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        taking.value?.call();
        starting.value();
      });
      return null;
    }, [asked, warm]);

    final shown = TouchTarget(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (takeTap?.call() != true) startEditing();
            },
            child: Text(
              name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: shownStyle ?? style,
            ),
          ),
        ),
      ),
    );
    return edit.draw(
      style: style,
      refusal: refusal,
      shown: FormFactor.of(context) == FormFactor.phone
          ? shown
          : Tip(tip: 'Rename', keys: Keys.rename, child: shown),
    );
  }
}

/// [child] with [words] floating under it, why what you asked of it last
/// didn't go, in the negative's ink: the server's on a name you kept in a
/// field (agents.md, *Rename*), or why a clip attached nothing. Where there's
/// no room under it, as at a composer's foot or over the phone's keyboard,
/// they float over it. They're on
/// the one placer for what floats from an anchor ([Floating]). They grow from
/// it from the frame after they come, once it's laid out, and fold back
/// into it as they go, null, as menus and popovers do (motion.md); words
/// that change show in place.
class RefusalUnder extends HookWidget {
  const RefusalUnder({
    super.key,
    required this.words,
    this.pressesPass = false,
    required this.child,
  });

  final String? words;

  /// Whether a press on its words is one on what they stand over, as on a
  /// box's field, which they cover as they say to paste in it.
  final bool pressesPass;

  final Widget child;

  /// How wide its words run at the most.
  static const width = 320.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final portal = useMemoized(OverlayPortalController.new);
    final growth = useAnimationController(duration: motion.short);
    growth.duration = motion.short;
    final growing = useMemoized(() => Motion.curved(growth), [growth]);
    useEffect(() => growing.dispose, [growing]);
    // Folded back, the words go: after the frame, when they folded in its
    // build, as a fold that takes no time does with reduced motion, since
    // an overlay can't hide while the tree is being built.
    void hide() {
      if (!portal.isShowing) return;
      if (SchedulerBinding.instance.schedulerPhase !=
          SchedulerPhase.persistentCallbacks) {
        portal.hide();
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && growth.isDismissed && portal.isShowing) {
          portal.hide();
        }
      });
    }

    useEffect(() {
      void ended(AnimationStatus status) {
        if (status.isDismissed) hide();
      }

      growth.addStatusListener(ended);
      return () => growth.removeStatusListener(ended);
    }, [growth]);
    // The words it shows, kept as they fold back.
    final shown = useRef(words);
    if (words != null) shown.value = words;
    final coming = words != null;
    useEffect(() {
      if (coming) {
        // From the frame after they come, once the field is laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted || growth.status.isForwardOrCompleted) return;
          portal.show();
          unawaited(growth.forward());
        });
      } else if (portal.isShowing) {
        unawaited(growth.reverse());
        // A reverse that takes no time doesn't report it ended.
        if (growth.isDismissed) hide();
      }
      return null;
    }, [coming]);
    return Floating(
      controller: portal,
      place: (floated) =>
          FloatBelow(gap: 6, foot: floatingFootOf(floated), orAbove: true),
      growth: growing,
      heard: coming,
      floating: (context) => SaidAloud(
        words: words,
        asks: true,
        // Its words wrap, whatever the name's place cuts to one line.
        child: IgnorePointer(
          ignoring: pressesPass,
          child: DefaultTextStyle(
            style: DefaultTextStyle.of(context).style,
            child: PopPanel(
              width: RefusalUnder.width,
              children: [
                Text(
                  shown.value ?? '',
                  style: TextStyle(
                    fontSize: FontSizes.xs,
                    height: 1.4,
                    color: palette.negative,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// How a [NameField] is drawn.
enum NameFieldLook {
  /// On the well inside the line, as wide as what is in it: a chat's name
  /// in its header.
  well,

  /// On the page inside the accent's ring, as wide as what is in it: a
  /// session's in Bring in's list (design page 17's `.nm.ed`).
  ringed,

  /// A box as wide as its place and 30 high, on the page inside the second
  /// line: the machine's name in Pair a phone (design page 84's `.nw-in`).
  boxed,

  /// A box as wide as its place and 30 high, on the well with no line: a
  /// login to add in the Collaborators list (design page 98's `.inp-like`).
  inWell,
}

/// The field a name turns into as you rename it, in its place, drawn as
/// its [look] says: a chat's in its header, a session's in Bring in's list,
/// or the machine's in Pair a phone, which stands as a field, as a login to
/// add in the Collaborators list does, its [hint] while it's empty. Enter keeps
/// what you typed, and so does a touch elsewhere, as a click does; Esc
/// leaves the name as it was. Its owner keeps what you typed as the focus
/// leaves it. It takes the focus as it comes when [autofocus], as a name
/// turning into it does.
class NameField extends HookWidget {
  const NameField({
    super.key,
    required this.field,
    required this.focus,
    required this.style,
    required this.onKeep,
    required this.onLeave,
    this.look = NameFieldLook.well,
    this.autofocus = true,
    this.hint,
  });

  final TextEditingController field;
  final FocusNode focus;

  /// The name's own type, which the field keeps.
  final TextStyle style;

  /// Keeps what was typed.
  final VoidCallback onKeep;

  /// Leaves the name as it was.
  final VoidCallback onLeave;

  final NameFieldLook look;
  final bool autofocus;

  /// What it says while it's empty, in the third ink, as Add a login… does.
  final String? hint;

  /// A boxed one's height.
  static const boxHeight = 30.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The name you're typing, until it's kept or left.
    final opened = useMemoized(() => field.text, [field]);
    useHeldHere(() => field.text != opened);
    final text = FieldDrag(
      child: TextField(
        controller: field,
        focusNode: focus,
        selectionWidthStyle: BoxWidthStyle.tight,
        contextMenuBuilder: fieldMenu,
        autofocus: autofocus,
        maxLines: 1,
        onSubmitted: (_) => onKeep(),
        // A touch elsewhere keeps it, as a click does: a field keeps
        // its focus through a touch outside it.
        onTapOutside: (_) => focus.unfocus(),
        cursorColor: palette.ink,
        // The name's own type, not the field's from the theme.
        style: style.copyWith(letterSpacing: 0, height: 1.2),
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: style.copyWith(
            letterSpacing: 0,
            height: 1.2,
            color: palette.ink3,
          ),
          hintFadeDuration: Duration.zero,
        ),
      ),
    );
    final boxed = look == NameFieldLook.boxed || look == NameFieldLook.inWell;
    return CallbackShortcuts(
      bindings: {
        // A keyboard's Enter, as well as the soft keyboard's Done.
        const SingleActivator(LogicalKeyboardKey.enter): onKeep,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): onKeep,
        const SingleActivator(LogicalKeyboardKey.escape): onLeave,
      },
      child: Container(
        height: boxed ? boxHeight : null,
        alignment: boxed ? Alignment.centerLeft : null,
        padding: switch (look) {
          NameFieldLook.well => const EdgeInsets.symmetric(horizontal: 6),
          NameFieldLook.ringed => const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 2,
          ),
          NameFieldLook.boxed ||
          NameFieldLook.inWell => const EdgeInsets.symmetric(horizontal: 10),
        },
        decoration: ControlDecoration(
          color: switch (look) {
            NameFieldLook.well || NameFieldLook.inWell => palette.well,
            NameFieldLook.ringed || NameFieldLook.boxed => palette.page,
          },
        ),
        foregroundDecoration: ControlDecoration(
          border: switch (look) {
            NameFieldLook.well => PixelBorder.allOf(
              context,
              color: palette.line,
            ),
            NameFieldLook.ringed => Border.all(
              color: palette.accent,
              width: 1.5,
            ),
            NameFieldLook.boxed => PixelBorder.allOf(
              context,
              color: palette.line2,
            ),
            NameFieldLook.inWell => null,
          },
        ),
        child: Material(
          type: MaterialType.transparency,
          child: LabeledField(
            label: 'Name',
            child: boxed ? text : IntrinsicWidth(child: text),
          ),
        ),
      ),
    );
  }
}
