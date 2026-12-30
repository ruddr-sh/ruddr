import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/field_drag.dart';
import '../widgets/glyph.dart';
import '../widgets/menu_keys.dart' show KeepsKeys;
import '../widgets/own_menu.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';

// A folder on the server's machine, typed (agents.md, *Its folder*): New
// project's Another folder…, a new chat's, and where a project's folder is now.

/// A row under a path you type: the [folder] it takes, and whether that's one
/// to be [made].
typedef FolderRow = ({String folder, bool made});

/// A path you type, as it stands: what you [typed], the folders that
/// complete it, the path the server last listed them for, null while it
/// hasn't, and the row of [offered] ↑ or ↓ moved to since you last typed;
/// null while none did.
@immutable
class FolderPath {
  const FolderPath({
    this.typed = '',
    this.fromWindows = false,
    this.completions = const [],
    this.listedFor,
    this.moved,
    this.makes = true,
  });

  final String typed;

  /// Whether the path typed came as Windows names it, and reads as the
  /// server's machine does since (L697).
  final bool fromWindows;
  final List<String> completions;
  final String? listedFor;
  final int? moved;

  /// Whether a folder that isn't there can be made of it, as New project
  /// does; where a project's folder went is one that's there already (A631).
  final bool makes;

  /// Whether the path typed is a folder to be made, which its list then
  /// ends with (L697): the server listed the folders that start as it does,
  /// and none has its name. One ending in its `/` is taken as typed.
  bool get offersNew {
    final listedFor = this.listedFor;
    if (!makes || listedFor == null || _isFolder(typed)) return false;
    final parent = _parentOf(typed);
    final name = typed.substring(parent.length).trim();
    return (parent.startsWith('/') || parent.startsWith('~/')) &&
        !const {'', '.', '..'}.contains(name) &&
        _parentOf(listedFor) == parent &&
        typed.startsWith(listedFor) &&
        !completions.contains(typed);
  }

  /// The rows under the path: the folders that complete it, then the one
  /// typed while it's to be made ([offersNew]).
  List<String> get offered => [...completions, if (offersNew) typed];

  /// Whether the row [at] is the folder to be made.
  bool isNew(int at) => at == completions.length;

  /// The row highlighted, which Enter takes: the one ↑ or ↓ moved to,
  /// else the first that completes the name typed. None is while the path
  /// typed is a folder already, as `~/quay/`, until you move to one in it:
  /// Enter takes that folder (L615).
  int? get highlighted =>
      moved ?? (completions.isEmpty || _isFolder(typed) ? null : 0);

  /// The row Tab writes: the one highlighted, else the first folder; null
  /// with none.
  int? get tabbed => highlighted ?? (completions.isEmpty ? null : 0);

  /// The folder it names: the row ↑ or ↓ moved to, else the path as typed,
  /// never a folder it only begins (L697); null while nothing is typed.
  String? get chosen => switch (moved) {
    final at? => trimmed(offered[at]),
    null => trimmed(typed),
  };

  /// What Enter takes: the row highlighted, else the path as typed; null
  /// while nothing is.
  FolderRow? get entered => switch ((highlighted, trimmed(typed))) {
    (final at?, _) => rowAt(at),
    (null, final folder?) => (folder: folder, made: offersNew),
    _ => null,
  };

  /// What the row [at] takes, pressed.
  FolderRow? rowAt(int at) => switch (trimmed(offered[at])) {
    final folder? => (folder: folder, made: isNew(at)),
    null => null,
  };

  /// What Tab makes of it: the row it completes with, a `/` after it, so
  /// that its own folders complete next; null with none.
  String? get completed => switch (tabbed) {
    final at? => '${offered[at]}/',
    null => null,
  };

  /// It as you typed it on to [written], a path that came from Windows with
  /// the machine's own slashes. Until its own folders come, those listed for
  /// the path before that still complete this one stay; the others go. The
  /// highlight goes back to the first, so that a name typed whole, which
  /// comes first, is the one Enter takes.
  FolderPath typing(String written) {
    final typed = fromWindows ? _slashed(written) : written;
    return FolderPath(
      typed: typed,
      fromWindows: fromWindows && typed.isNotEmpty,
      // The server completes with the folders right in the typed path's own
      // folder: those listed stay only while that folder is theirs.
      completions: [
        if (typed.isNotEmpty && _parentOf(typed) == _parentOf(this.typed))
          for (final path in completions)
            if (path.startsWith(typed)) path,
      ],
      listedFor: listedFor,
      makes: makes,
    );
  }

  /// It as [here], the machine's own name for what came from Windows.
  FolderPath turned(String here) =>
      FolderPath(typed: here, fromWindows: true, makes: makes);

  /// It with [completions], as the server listed them for [listedFor], null
  /// where it couldn't: the row you moved to stays highlighted, if it's still
  /// there.
  FolderPath completedBy(List<String> completions, {String? listedFor}) {
    FolderPath listed([int? moved]) => FolderPath(
      typed: typed,
      fromWindows: fromWindows,
      completions: completions,
      listedFor: listedFor,
      moved: moved,
      makes: makes,
    );
    final at = switch (moved) {
      final at? => listed().offered.indexOf(offered[at]),
      null => -1,
    };
    return listed(at < 0 ? null : at);
  }

  /// It with the highlight moved [by] a row, ↑ and ↓, round from either
  /// end: with none highlighted, ↓ to the first and ↑ to the last.
  FolderPath movedBy(int by) {
    final count = offered.length;
    if (count == 0) return this;
    final from = highlighted ?? (by > 0 ? -1 : count);
    return FolderPath(
      typed: typed,
      fromWindows: fromWindows,
      completions: completions,
      listedFor: listedFor,
      moved: (from + by) % count,
      makes: makes,
    );
  }

  /// Whether [typed] is a folder whole, those in it completing it: it ends
  /// with its `/`, or is `~`, your home.
  static bool _isFolder(String typed) => typed == '~' || typed.endsWith('/');

  /// The folder [typed] names a folder in, as the server reads it: up to
  /// its last `/`, and `~` your home's.
  static String _parentOf(String typed) =>
      typed == '~' ? '~/' : typed.substring(0, typed.lastIndexOf('/') + 1);

  /// [path] with no space around it and no `/` at its end; null with
  /// nothing left.
  static String? trimmed(String path) {
    final trimmed = path.trim().replaceFirst(RegExp(r'(?<=.)/+$'), '');
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The name of the folder at [path].
  static String nameOf(String path) {
    final slashed = isWindows(path) ? trimmed(_slashed(path)) ?? '' : path;
    return slashed.substring(slashed.lastIndexOf('/') + 1);
  }

  /// Whether [typed] is a folder as Windows names it, from its drive or a
  /// computer's name, WSL's own among them, in quotes or not, as Explorer
  /// copies it.
  static bool isWindows(String typed) =>
      RegExp(r'^\s*"?(?:[A-Za-z]:[\\/]|\\\\)').hasMatch(typed);

  /// What's typed on after a path from Windows, with the machine's slashes
  /// and no quotes.
  static String _slashed(String typed) =>
      typed.replaceAll('"', '').replaceAll(RegExp(r'[\\/]+'), '/');
}

/// What reads, of the server, what a path you type needs, for whoever holds
/// it: the folders that complete it, and the machine's own name for one
/// pasted from Windows (L697). Each read lands only while the path it was
/// asked for is still the one typed.
class FolderPathReads {
  FolderPathReads({
    required this.backend,
    required this.path,
    required this.takes,
  });

  final Backend Function() backend;

  /// The path as it stands; null once it's typed no more.
  final FolderPath? Function() path;

  /// Takes the path as it stands next.
  final ValueChanged<FolderPath> takes;

  late final _reads = KeyedReads<void>((_) => path()?.typed);

  /// Takes [written] as the path, and asks for the folders that complete it
  /// ([FolderPath.typing]). One as Windows names it turns into the machine's
  /// own first ([_turn]).
  void type(String written) {
    final now = path();
    if (now != null) _goesTo(now.typing(written));
  }

  /// Every answer still on its way lands nowhere.
  void drop() => _reads.dropAll();

  void _goesTo(FolderPath next) {
    takes(next);
    if (next.typed.isEmpty) return drop();
    unawaited(
      FolderPath.isWindows(next.typed)
          ? _turn(next.typed)
          : _complete(next.typed),
    );
  }

  /// One the server can't turn, as on a Mac, stays as typed, and what takes
  /// the path says what one looks like there.
  Future<void> _turn(String typed) async {
    final read = _reads.begin(null);
    final String here;
    try {
      here = await backend().folderHere(typed);
    } catch (_) {
      // What takes the path asks again.
      return;
    }
    if (!read.lands || here == typed) return;
    if (path() case final now?) _goesTo(now.turned(here));
  }

  Future<void> _complete(String typed) async {
    final read = _reads.begin(null);
    var completions = const <String>[];
    String? listedFor;
    try {
      completions = await backend().completeFolder(typed);
      listedFor = typed;
    } catch (_) {
      // None to offer, nor any known to be missing.
    }
    if (!read.lands) return;
    if (path() case final now?) {
      takes(now.completedBy(completions, listedFor: listedFor));
    }
  }
}

/// Another folder… (`.fpath`): a path you type, in the mono type, `~` your
/// home, the folders under it completing it in a list under it as you
/// type, which ends with the one typed while none has its name and one can
/// be made there ([FolderPath.offersNew]; L697): New project's, a new chat's
/// in its project's menu (L732), and where a project's folder went (agents.md,
/// *A project whose folder is gone says so*). It has the keys as it opens,
/// where it [takesKeys], and the accent's ring while it has them. ↑ and ↓ move
/// through the rows, Tab writes the one highlighted, or the first while none
/// is, Enter chooses it, or the path as typed when none is, and Escape goes
/// back to what it was opened from.
class FolderPathField extends HookWidget {
  const FolderPathField({
    super.key,
    required this.path,
    required this.onType,
    required this.onMove,
    required this.onTab,
    required this.onEnter,
    required this.onChosen,
    this.onEscape,
    this.takesKeys = true,
    this.corner,
  });

  final FolderPath path;

  /// Takes what you typed.
  final ValueChanged<String> onType;

  /// Moves the highlight by a row, ↑ and ↓.
  final ValueChanged<int> onMove;

  /// Completes the path, Tab.
  final VoidCallback onTab;

  final VoidCallback onEnter;

  /// Takes a row of the list, pressed, by where it stands
  /// ([FolderPath.rowAt]).
  final ValueChanged<int> onChosen;

  /// Goes back to what it was opened from; null with nothing to.
  final VoidCallback? onEscape;

  /// Whether it takes the keys as it opens, as you asked for it.
  final bool takesKeys;

  /// Its corners and its list's, where what holds it says them, as a menu's
  /// field (look.md, *Corners*); a control's and a card's when null.
  final double? corner;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 40, height: 1.2);
    final field = useTextEditingController(text: path.typed);
    final focus = useFocusNode(debugLabel: 'Folder path');
    // It takes the keys as it opens, from what has them under the sheet too,
    // as the composer: autofocus would leave them there. They come a frame
    // after it, and its ring opens with it.
    final opens = useState(takesKeys);
    useEffect(() {
      if (!takesKeys) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        focus.requestFocus();
        opens.value = false;
      });
      return null;
    }, const []);
    // A path written for you, a folder of its list or one from Windows as the
    // machine names it, shows in place of what was typed, the caret at its
    // end.
    useEffect(() {
      if (field.text != path.typed) {
        field.value = TextEditingValue(
          text: path.typed,
          selection: TextSelection.collapsed(offset: path.typed.length),
        );
      }
      return null;
    });
    final focused = useListenableSelector(focus, () => focus.hasFocus);
    final offered = path.offered;
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        // In a menu, its list has ↑, ↓ and Tab before the menu's items.
        KeepsKeys(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  onMove(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  onMove(-1),
              const SingleActivator(LogicalKeyboardKey.tab): onTab,
              const SingleActivator(LogicalKeyboardKey.enter): onEnter,
              const SingleActivator(LogicalKeyboardKey.numpadEnter): onEnter,
              const SingleActivator(LogicalKeyboardKey.escape): ?onEscape,
            },
            child: StateFade(
              on: focused || opens.value,
              builder: (context, t, child) => Container(
                height: tall,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    corner ?? Radii.control(tall),
                  ),
                  border: Border.all(
                    color: Color.lerp(palette.line2, palette.accent, t)!,
                    width: 1 + .5 * t,
                  ),
                ),
                child: child,
              ),
              child: Row(
                children: [
                  Glyph(Glyphs.folder, size: 16, color: palette.ink3),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Material(
                      type: MaterialType.transparency,
                      child: FieldDrag(
                        child: TextField(
                          controller: field,
                          focusNode: focus,
                          selectionWidthStyle: BoxWidthStyle.tight,
                          contextMenuBuilder: fieldMenu,
                          maxLines: 1,
                          onChanged: onType,
                          onSubmitted: (_) => onEnter(),
                          cursorColor: palette.ink,
                          style: TextStyle(
                            fontFamily: Fonts.mono,
                            fontSize: FontSizes.xs,
                            letterSpacing: 0,
                            height: 1.2,
                            color: palette.ink,
                          ),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                            // It has no label to move as the keys come.
                            floatingLabelBehavior: FloatingLabelBehavior.never,
                            hintText: "A folder's path, ~ for your home",
                            hintStyle: TextStyle(
                              fontFamily: Fonts.ui,
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                            hintFadeDuration: Duration.zero,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (offered.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(_Completion.room),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(corner ?? Radii.card),
              border: Border.all(color: palette.line, width: _Completion.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 1,
              children: [
                for (final (index, folder) in offered.indexed)
                  _Completion(
                    path: folder,
                    holder: corner ?? Radii.card,
                    isNew: path.isNew(index),
                    highlighted: index == path.highlighted,
                    // The phone has no such key: a tap takes the row.
                    tabbed: !phone && index == path.tabbed,
                    onTap: () => onChosen(index),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A folder that completes the path (`.fcomp .fo`), in the mono type; the
/// one highlighted on the raised hover, and kept in sight as ↑ and ↓ move
/// to it, as @'s list keeps its row; on the desktop, the one Tab writes with
/// Tab at its end (L747). The one typed, to be made, says it's a new folder.
class _Completion extends StatelessWidget {
  const _Completion({
    required this.path,
    required this.holder,
    required this.isNew,
    required this.highlighted,
    required this.tabbed,
    required this.onTap,
  });

  final String path;

  /// How round its list is.
  final double holder;
  final bool isNew;
  final bool highlighted;
  final bool tabbed;
  final VoidCallback onTap;

  /// Its list's line, and the room inside it around its rows.
  static const line = 1.0;
  static const room = 4.0;

  /// What the one to be made says before its path.
  static const _newFolder = 'New folder ';

  @override
  Widget build(BuildContext context) =>
      KeptInSight(kept: highlighted, child: _row(context));

  Widget _row(BuildContext context) {
    final palette = Palette.of(context);
    final written = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: FontSizes.xs,
      height: 1.3,
      color: palette.ink,
    );
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: highlighted,
        label: isNew ? '$_newFolder$path' : path,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              // A row inside its list, in by its line and its room: the
              // list's corner less that (look.md, *Corners*).
              decoration: BoxDecoration(
                color: highlighted ? palette.hoverRaised : null,
                borderRadius: BorderRadius.circular(
                  Radii.inside(holder, line + room),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: isNew
                        ? Text.rich(
                            TextSpan(
                              text: _newFolder,
                              style: TextStyle(
                                fontFamily: Fonts.ui,
                                color: palette.ink3,
                              ),
                              children: [TextSpan(text: path, style: written)],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: written,
                          )
                        : Text(
                            path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: written,
                          ),
                  ),
                  if (tabbed)
                    Text(
                      'Tab',
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        height: 1,
                        color: palette.ink3,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
