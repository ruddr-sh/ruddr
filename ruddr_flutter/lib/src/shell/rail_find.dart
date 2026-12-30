import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show projectsProvider;
import '../model/chat.dart';
import '../model/project.dart';
import '../theme/motion.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/lent_keys.dart';
import '../widgets/shown_fade.dart';
import '../widgets/wheel_glide.dart';
import 'bring_in.dart' show bringInProvider;
import 'chat_find.dart';
import 'chat_find_view.dart' show openFoundIn;
import 'chat_list.dart';
import 'chat_menu.dart' show ArchivedChats;
import 'decisions_state.dart' show sidePanelProvider;
import 'find_field.dart' show FindKeys;
import 'found_words.dart' show FoundWords;
import 'keys_place.dart' show keysPlaceProvider;
import 'last_acted.dart' show ActedIn;
import 'messages_find_state.dart' show messagesWaitOf;
import 'new_chat.dart' show newChatDraftsProvider, newChatProvider;
import 'on_its_way.dart' show WaitsFor;
import 'open_chat.dart';
import 'open_item.dart' show openHome;
import 'phone_line.dart' show phoneFrameProvider;
import 'projects_rail.dart' show projectsFound;
import 'rail.dart' show LensTabs;
import 'rail_choices.dart';
import 'rail_state.dart';
import 'window_keys.dart' show Keys, boxHasCursor;

// The rail's Find (design page 129, state go, rules 5 and 6; L646): the
// magnifier over the lists, Ctrl+F with the keys in them, and Ctrl+K from
// anywhere turn the rail's head into its field, the one Home has on the
// phone ([ListFind]). What it finds shows over the rail's views, which stand
// under it as you left them, for as it closes. The first one found is
// ready: Enter opens it, ↑ and ↓ go to another, and Escape or × closes it,
// the keys and the cursor back where they were.

/// The rail's Find while it's open.
@immutable
class RailFind {
  const RailFind({required this.view, this.whole, this.row, this.project});

  /// What it finds in: Chats, from Projects too by Ctrl+K, or Projects.
  final RailView view;

  /// The side that had the whole window, over the rail, as it opened, the
  /// panel or Threads' lane, which has it again as it closes; null for none.
  final ActedIn? whole;

  /// The one ↑ and ↓ went to; none while the first one found is ready.
  final FoundRow? row;
  final ProjectId? project;

  RailFind _on({FoundRow? row, ProjectId? project}) =>
      RailFind(view: view, whole: whole, row: row, project: project);
}

/// The rail's Find, null while it's closed.
final railFindProvider = NotifierProvider<RailFindNotifier, RailFind?>(
  RailFindNotifier.new,
);

class RailFindNotifier extends Notifier<RailFind?> {
  /// The node its words take the keys on.
  final keys = FocusNode(debugLabel: "The rail's Find");

  /// The rail, which has the focus while anything in it does.
  final rail = FocusNode(
    debugLabel: 'The rail',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// The keys, which it only borrows while it's open: what had them, a box,
  /// a terminal or a code, has them again as Escape or × closes it.
  late final _lent = LentKeys(within: () => rail, tab: TabStays.nowhere);

  /// Whether the last click in the window was in the rail, which has the
  /// keys then, unless a box took them ([RailKeys]), until the window shows
  /// something else: what a click in the rail opens has them from then on,
  /// as a project's Decisions.
  var clicked = false;

  @override
  RailFind? build() {
    ref
      ..onDispose(() {
        _lent.leave();
        keys.dispose();
        rail.dispose();
      })
      // A chat you open, from its row or anywhere else, closes it, the rail
      // on Chats where that Find turned it to them.
      ..listen(openChatIdProvider, (_, chat) => _opened(chat != null))
      ..listen(typeInProvider, (_, ask) => _opened(ask != null))
      ..listen(
        newChatProvider.select((draft) => draft?.key),
        (_, key) => _opened(key != null),
      )
      ..listen(
        railProvider.select((rail) => (rail.view, rail.project)),
        (_, _) => _close(),
      )
      ..listen(railProvider, (_, _) => clicked = false)
      ..listen(bringInProvider, (_, _) => clicked = false)
      ..listen(
        sidePanelProvider.select(
          (panel) => (panel.open, panel.kind, panel.laneOpen),
        ),
        (_, _) => clicked = false,
      );
    return null;
  }

  /// Opens it in [view], the cursor in it; open there already, the cursor
  /// goes back in it, its words as they are.
  void open(RailView view) {
    final was = state;
    if (was?.view != view) _clear();
    if (was == null) _lent.borrow();
    final panel = ref.read(sidePanelProvider);
    final whole = panel.laneShown?.expanded ?? false
        ? ActedIn.lane
        : panel.open && panel.expanded
        ? ActedIn.panel
        : was?.whole;
    if (panel.fillsWindow) ref.read(sidePanelProvider.notifier).collapse();
    state = RailFind(view: view, whole: whole);
    keys.requestFocus();
  }

  /// Puts ↑ and ↓ on [row], or on [project], or on none, for the first one
  /// found.
  void pick({FoundRow? row, ProjectId? project}) =>
      state = state?._on(row: row, project: project);

  /// Closes it, as Escape and × do: the rail as it was, the keys and the
  /// cursor where they were.
  void leave() {
    final was = state;
    if (was == null) return;
    state = null;
    _clear();
    final panel = ref.read(sidePanelProvider.notifier);
    switch (was.whole) {
      case ActedIn.panel:
        panel.expand();
      case ActedIn.lane:
        panel.expandLane();
      case ActedIn.chat || null:
    }
    // Nothing had them: nothing has them now.
    rail.unfocus();
    _lent.giveBack();
  }

  /// Opens [chat], as a click on its row does.
  void openChat(Chat chat) {
    final left = ref
        .read(newChatDraftsProvider)
        .where((draft) => draft.row == chat.id)
        .firstOrNull;
    if (left != null) {
      ref.read(newChatProvider.notifier).reopen(left.key);
    } else {
      ref.read(openChatIdProvider.notifier).open(chat.id, fromRail: true);
    }
    _opened(true);
  }

  /// A row under Messages opened its chat, the one open already too.
  void openedMessage() => _opened(true);

  /// Opens [project] in Projects, as a click on its row does: in the phone's
  /// frame, its views on Home, no Overview over them.
  void openProject(ProjectId project) {
    if (ref.read(openProjectProvider)?.id != project) {
      ref
          .read(railProvider.notifier)
          .pickProject(project, overview: !ref.read(phoneFrameProvider).stands);
    }
    _close();
  }

  void _opened(bool any) {
    clicked = false;
    final was = state;
    if (was == null || !any) return;
    _close();
    if (was.view == RailView.chats) ref.read(railProvider.notifier).showChats();
  }

  /// Closes it as something else shows, as the chat you opened, which has
  /// the keys then, never what had them before.
  void _close() {
    if (state == null) return;
    state = null;
    _clear();
    _lent.leave();
    if (!keys.hasPrimaryFocus) return;
    keys.unfocus();
    ref.read(keysPlaceProvider).closed();
  }

  void _clear() {
    ref.read(chatsFindProvider.notifier).look('');
    ref.read(projectsFindProvider.notifier).look('');
  }
}

/// Does what Ctrl+K does in the window ([Keys.findChat]): opens the rail's
/// Find over your chats, from Projects too. In the phone's frame, which has no
/// rail, Home's, in Chats, from any screen (A660), the cursor in it once Home
/// shows.
void findChatHere(WidgetRef ref) {
  if (!ref.read(phoneFrameProvider).stands) {
    ref.read(railFindProvider.notifier).open(RailView.chats);
    return;
  }
  openHome(ref);
  ref.read(railProvider.notifier).showChats();
  WidgetsBinding.instance
    ..addPostFrameCallback((_) => FindKeys.find())
    ..scheduleFrame();
}

/// Opens the rail's Find in the view it shows, by Ctrl+F once a click in the
/// rail left the keys to it ([Keys.find]). Whether it did.
bool findInRail(WidgetRef ref) {
  final find = ref.read(railFindProvider.notifier);
  if (!find.clicked || boxHasCursor()) return false;
  find.open(ref.read(railProvider).view);
  return true;
}

/// The rail's keys: with the focus on something in it, Ctrl+F opens its Find
/// in the view it shows, and Escape closes it. A click in it tells
/// [findInRail], and takes no focus, which is the box's of what it opens, as a
/// new chat's; nor does one take the cursor from its Find while that's open.
class RailKeys extends ConsumerWidget {
  const RailKeys({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.read(railFindProvider.notifier);
    final open = ref.watch(railFindProvider.select((find) => find != null));
    return CallbackShortcuts(
      bindings: {
        Keys.find: () => find.open(ref.read(railProvider).view),
        if (open) const SingleActivator(LogicalKeyboardKey.escape): find.leave,
      },
      child: Focus.withExternalFocusNode(
        focusNode: find.rail,
        includeSemantics: false,
        child: TapRegion(
          onTapInside: (_) => find.clicked = true,
          onTapOutside: (_) => find.clicked = false,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child,
              // The whole rail is part of its Find's field while it's open. In
              // a region of its own that comes with it: one over the rail
              // that's turned on isn't registered until its parent lays it out
              // anew (RenderTapRegion.enabled).
              if (open)
                const Positioned.fill(
                  child: TapRegion(
                    groupId: EditableText,
                    behavior: HitTestBehavior.translucent,
                    child: SizedBox.expand(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The magnifier before Filter and group, in Chats and in Projects, which
/// opens Find in the view shown. A click on it leaves the cursor in the box
/// that has it, for Find to give it back as it closes.
class RailFindGlass extends ConsumerWidget {
  const RailFindGlass({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(railProvider.select((rail) => rail.view));
    final chats = view == RailView.chats;
    return TextFieldTapRegion(
      child: IconButtonGhost(
        glyph: Glyphs.search,
        label: chats ? 'Find a chat' : 'Find a project',
        keys: chats ? Keys.findChat : Keys.find,
        onPressed: () => ref.read(railFindProvider.notifier).open(view),
      ),
    );
  }
}

/// The rail's [head], Chats, Projects and the icons, and Find in its place
/// while it's open: it widens from the head's end over all of it as that
/// fades, and back as it closes (motion.md).
class RailFindHead extends HookConsumerWidget {
  const RailFindHead({super.key, required this.head});

  final Widget head;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(railFindProvider);
    // What it found in stays as it goes.
    final last = useRef(find);
    if (find != null) last.value = find;
    final field = last.value == null
        ? null
        : _RailFindField(find: last.value!, open: find != null);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: find == null ? 0 : 1),
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      builder: (context, t, head) => LayoutBuilder(
        builder: (context, room) => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: t == 1,
              child: IgnorePointer(
                ignoring: find != null,
                child: ExcludeSemantics(
                  excluding: find != null,
                  child: Opacity(opacity: 1 - t, child: head),
                ),
              ),
            ),
            if (t > 0 || find != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox(
                  width: lerpDouble(
                    IconButtonGhost.sideOf(small: true),
                    room.maxWidth,
                    t,
                  ),
                  child: IgnorePointer(
                    ignoring: find == null,
                    child: ExcludeSemantics(
                      excluding: find == null,
                      child: Opacity(opacity: t, child: field),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      child: head,
    );
  }
}

/// The field in the head's place, whose Enter opens the one that's ready,
/// and whose ↑ and ↓ go to the one before and after ([FoundKeys]).
class _RailFindField extends HookConsumerWidget {
  const _RailFindField({required this.find, required this.open});

  final RailFind find;

  /// Whether it's open, or on its way out.
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finds = ref.read(railFindProvider.notifier);
    final projects = find.view == RailView.projects;
    // The cursor is in it as it shows, once what covered the rail has gone,
    // as a panel that had the whole window.
    final uncovered = TickerMode.valuesOf(context).enabled;
    useEffect(() {
      if (open && uncovered) finds.keys.requestFocus();
      return null;
    }, [open, uncovered]);
    return FoundKeys(
      projects: projects,
      open: open,
      row: find.row,
      project: find.project,
      onPick: finds.pick,
      child: ListFind(
        projects: projects,
        focusNode: finds.keys,
        onClose: finds.leave,
        // The first one found is ready again for the words you type.
        onLook: finds.pick,
      ),
    );
  }
}

/// ↑, ↓ and Enter in [child], the Find over your chats or your [projects],
/// the rail's or Home's (A660): the arrows go to the one found before and
/// after the one that's ready, the picked [row] or [project] while it's found,
/// else the first ([readyIn]), and Enter opens it, as a click on it does.
class FoundKeys extends ConsumerWidget {
  const FoundKeys({
    super.key,
    required this.projects,
    this.open = true,
    required this.row,
    required this.project,
    this.firstReady = true,
    required this.onPick,
    this.onOpens,
    required this.child,
  });

  final bool projects;

  /// Whether it's open, or on its way out, when it finds nothing.
  final bool open;

  /// The one the arrows went to; null for none yet.
  final FoundRow? row;
  final ProjectId? project;

  /// Whether the first one found shows as ready before any arrow, as in the
  /// rail. Where it doesn't, an arrow goes to it first.
  final bool firstReady;

  /// Told as an arrow goes to one.
  final void Function({FoundRow? row, ProjectId? project}) onPick;

  /// Told as Enter opens one, before it does.
  final VoidCallback? onOpens;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finds = ref.read(railFindProvider.notifier);
    final words = ref.watch(
      projects ? projectsFindProvider : chatsFindProvider,
    );
    final looks = open && words.trim().isNotEmpty;
    final rows = looks && !projects ? rowsFound(ref, words) : const <Chat>[];
    final said = looks && !projects
        ? messagesListed(ref, rows)
        : const <FoundMessage>[];
    final chats = foundRows(rows, said);
    final named = looks && projects
        ? projectsFound(
            ref.watch(projectsProvider).value ?? const <Project>[],
            words,
          )
        : const <Project>[];
    final ids = [for (final project in named) project.id];

    /// The one [by] after the one that's ready in [found], or the first.
    T next<T>(List<T> found, T? picked, int by) =>
        !firstReady && (picked == null || !found.contains(picked))
        ? found.first
        : found[(found.indexOf(readyIn(found, picked) as T) + by).clamp(
            0,
            found.length - 1,
          )];

    void step(int by) {
      if (chats.isNotEmpty) {
        onPick(row: next(chats, row, by));
      } else if (ids.isNotEmpty) {
        onPick(project: next(ids, project, by));
      }
    }

    void opens() {
      if (chats.isEmpty && ids.isEmpty) return;
      onOpens?.call();
      if (chats.isEmpty) return finds.openProject(readyIn(ids, project)!);
      final at = chats.indexOf(readyIn(chats, row)!);
      if (at < rows.length) return finds.openChat(rows[at]);
      final found = said[at - rows.length];
      openFoundIn(context, ref, found.said, found.words);
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowDown:
            step(1);
          case LogicalKeyboardKey.arrowUp:
            step(-1);
          case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
            if (event is KeyDownEvent) opens();
          default:
            return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: child,
    );
  }
}

/// Where ↑ and ↓ went in Home's Find on the phone ([FoundKeys]; A660): none
/// until one is pressed, and again as you type other words.
final homeFoundProvider = NotifierProvider.autoDispose<HomeFound, HomePick>(
  HomeFound.new,
);

typedef HomePick = ({FoundRow? row, ProjectId? project});

class HomeFound extends Notifier<HomePick> {
  @override
  HomePick build() => (row: null, project: null);

  void pick({FoundRow? row, ProjectId? project}) =>
      state = (row: row, project: project);
}

/// The one of [found] that's ready: the one ↑ and ↓ went to, [picked], while
/// it's found, else the first; null with none.
T? readyIn<T>(List<T> found, T? picked) =>
    picked != null && found.contains(picked) ? picked : found.firstOrNull;

/// The rail's views, [under], and over them what its Find found in your
/// chats, as All shows them, while it looks, or, from Projects, Chats as
/// soon as Find opens (L646): the one fades into the other, and the views
/// stand under it as you left them, each list at its place.
class RailFound extends HookConsumerWidget {
  const RailFound({super.key, required this.under});

  final Widget under;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inChats = ref.watch(
      railFindProvider.select((find) => find?.view == RailView.chats),
    );
    final words = ref.watch(chatsFindProvider);
    final projects = ref.watch(
      railProvider.select((rail) => rail.view == RailView.projects),
    );
    final shows = inChats && (projects || words.trim().isNotEmpty);
    // It goes as it stood.
    final last = useRef('');
    if (shows) last.value = words;
    return Stack(
      fit: StackFit.expand,
      children: [
        ShownFade(shown: !shows, child: under),
        ShownFade(
          shown: shows,
          rest: const SizedBox.shrink(),
          child: FoundWords(
            find: last.value,
            child: FoundChats(find: last.value),
          ),
        ),
      ],
    );
  }
}

/// Chats as Find leaves it in the rail: the lenses, All raised, over what
/// [find] found, or over every chat Chats shows while it looks for nothing.
class FoundChats extends HookConsumerWidget {
  const FoundChats({super.key, required this.find});

  final String find;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scroll = useWheelGlideController();
    // Other words start at the top.
    useValueChanged<String, void>(find, (_, _) {
      if (scroll.hasClients) scroll.jumpTo(0);
    });
    final looks = find.trim().isNotEmpty;
    final (:chats, :focus) = chatsListed(ref, find);
    final picked = ref.watch(railFindProvider.select((find) => find?.row));
    final found = looks ? allFound(ref, find) : const <FoundRow>[];
    final (ready, message) = switch (readyIn(found, picked)) {
      (:final chat, message: false) => (chat, null),
      (:final chat, message: true) => (null, chat),
      null => (null, null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LensTabs(finding: looks),
        Expanded(
          child: GlideScrollView.slivers(
            bars: BarsAt.head,
            controller: scroll,
            slivers: [
              if (looks && found.isEmpty)
                switch (messagesWaitOf(ref)) {
                  final wait? => SliverFillRemaining(
                    hasScrollBody: false,
                    child: WaitsFor(
                      wait: wait,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                  null => const SliverToBoxAdapter(child: ChatFindEmpty()),
                },
              ChatList(
                chats: chats,
                grouped: ref.watch(
                  railChoicesProvider.select((rail) => rail.grouped),
                ),
                focus: focus,
                finding: true,
                picked: ready,
              ),
              if (!focus)
                SliverToBoxAdapter(
                  child: ArchivedChats(
                    chats: chats,
                    finding: looks,
                    picked: ready,
                  ),
                ),
              FoundInMessages(find: find, picked: message),
            ],
          ),
        ),
      ],
    );
  }
}
