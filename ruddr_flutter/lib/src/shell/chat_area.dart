import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/glide_size.dart';
import '../widgets/least_height.dart';
import '../widgets/pending_dim.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import 'agent_card.dart';
import 'bring_in.dart';
import 'bring_in_view.dart';
import 'chat_avatar.dart';
import 'chat_name.dart';
import 'chat_doors.dart';
import 'chat_menu.dart';
import 'chat_models.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'context_donut.dart';
import 'empty_states.dart';
import 'input_while_shown.dart';
import 'kept_views.dart';
import 'mentions.dart';
import 'new_chat.dart';
import 'news.dart';
import 'open_chat.dart';
import 'pause.dart';
import 'pause_all.dart';
import 'project_rename.dart' show ChatProjectName, RenamingAfter;
import 'project_view.dart';
import 'rail_state.dart';
import 'role_menu.dart';
import 'roles_view.dart';
import 'screen_view.dart';
import 'staged.dart';
import 'staged_tab.dart';
import 'state_panel.dart';
import 'state_strip.dart';
import 'team.dart';
import 'thread_state.dart';
import 'thread_view.dart';
import 'warm_chat.dart';
import 'window_bar.dart';

/// How far a view that comes rises from below, or comes down from above, as
/// a share of its height (motion.md): another chat's, a project's view, or
/// the next decision the side panel passes on to (design page 2's round 2).
const viewRise = .02;

/// Whether the chat area shows a chat's state under its header: an open
/// chat's, not a new chat's, its agent's screen's or a project's view's,
/// while it has a state and its team's strip isn't open in its place. The
/// side panel's bar beside it ends where the state does (L99).
final stateUnderHeaderProvider = Provider.autoDispose<bool>((ref) {
  if (ref.watch(newChatProvider) != null) return false;
  if (ref.watch(openPageProvider) != null) return false;
  final chat = ref.watch(openChatProvider);
  if (chat == null || ref.watch(openScreenProvider) == chat.id) return false;
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final teamStrip =
      ref.watch(openTeamStripProvider) == chat.id &&
      membersOf(chat, chats).isNotEmpty;
  return !teamStrip && stateShows(ref.watch(stateViewProvider(chat.id)));
});

/// The chat area: the open chat, which fades in as it opens, a new chat, one
/// of the open project's views in Projects, or the empty state while none is
/// open. A member's chat opened from its coordinator's is another view in
/// place of it, which fades in from below, and its coordinator's, as you go
/// back, from above; so is a project's view opened from another of its
/// views, from below when it is further down the rail's list of them, and
/// from above when it is higher up (motion.md). The views of the chats it
/// left last stay built out of sight, and come back as they stood (A131).
class ChatArea extends HookConsumerWidget {
  const ChatArea({super.key});

  /// How tall the header row of each of its views is: a chat's, its agent's
  /// screen's and a project's view's.
  static const header = 49.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newChatProvider);
    final page = ref.watch(openPageProvider);
    final chat = page == null ? ref.watch(openChatProvider) : null;
    final keys = ref.watch(chatKeysProvider);
    // A chat that warmed as the pointer rested on its row comes in as it
    // stood, its view known by its key while it stays open; one kept from
    // its preview takes its place at once, as the preview showed it, its
    // view the only one (A65).
    final opened = ref.watch(
      warmChatProvider.select((warmth) => warmth.opened),
    );
    final fromPreview = ref.watch(
      warmChatProvider.select((warmth) => warmth.kept),
    );
    final keptFrom = useRef<Warm?>(null);
    final atOnce = fromPreview && opened != null && keptFrom.value != opened;
    if (atOnce) keptFrom.value = opened;
    // The key each chat's view went by last that its preview gave it, which
    // it keeps while it is kept (A131).
    final previewKeys = useRef(<Object?, Key>{});
    if (opened != null) {
      previewKeys.value[keys[opened.chat] ?? opened.chat] = opened.view;
    }
    // Each chat's view as it was built last comes again while its chat
    // stands as it did, so that none of it is built anew as the chat area
    // builds, or as it comes back (A131).
    final built = useRef(<Object?, _ChatOrScreen>{});
    _ChatOrScreen viewOf(Chat chat) {
      final known = keys[chat.id] ?? chat.id;
      final key = previewKeys.value[known] ?? ValueKey<Object?>(known);
      return switch (built.value[known]) {
        final last? when identical(last.chat, chat) && last.key == key => last,
        _ => built.value[known] = _ChatOrScreen(
          key: key,
          known: known,
          chat: chat,
        ),
      };
    }

    // Where what shows came from, as it came: up from below, as a member
    // from its coordinator or a view from one above it, down from above,
    // back the other way, or neither.
    final _Shown? shown = draft == null
        ? (
            chat: chat?.id,
            coordinator: chat?.coordinator,
            page: switch (page) {
              (final project, final page) => (project.id, page),
              null => null,
            },
          )
        : null;
    final last = useRef<_Shown?>(null);
    final rise = useRef(0.0);
    if (shown != last.value) rise.value = _riseOf(last.value, shown);
    last.value = shown;
    final bringing = ref.watch(
      bringInProvider.select((shown) => shown != null),
    );
    final roles = ref.watch(rolesViewProvider.select((shown) => shown != null));
    final Widget view = switch ((draft, chat)) {
      // Bring in, in place of a chat, a new one or a project's view, which
      // it leaves as it opens (design page 17, A first start).
      _ when bringing => const BringInView(key: ValueKey(BringInView)),
      // Roles and teams alike (design page 17, Roles and teams).
      _ when roles => const RolesTeamsView(key: ValueKey(RolesTeamsView)),
      // A new chat keeps its key once it starts, so its chat carries on in
      // place: the same key, of the same type.
      (final draft?, _) => _ChatOrScreen(
        key: ValueKey<Object?>(draft.key),
        known: draft.key,
        chat: draft.chat,
        draft: draft,
      ),
      _ when page != null => ProjectPageView(
        key: ValueKey((page.$1.id, page.$2)),
        project: page.$1,
        page: page.$2,
      ),
      (null, final chat?) => viewOf(chat),
      (null, null) => KeyedSubtree(
        key: const ValueKey<ChatId?>(null),
        child: EmptyStates.chat(context),
      ),
    };
    // The view that comes moves, when it rises or comes down; the one that
    // goes only fades. Each keeps its shape, so neither is built anew as the
    // other comes, and a chat's view that goes stays built where it is,
    // while it is one of the chats left last (A131).
    return KeptSwitcher(
      known: view is _ChatOrScreen ? view.known : null,
      keeps: view is _ChatOrScreen && view.draft == null,
      rise: rise.value,
      atOnce: atOnce,
      modelOf: (known) => switch (known is ChatId
          ? known
          : keys.entries
                .where((each) => each.value == known)
                .firstOrNull
                ?.key) {
        final chat? => ref.read(chatModelsProvider)[chat],
        null => null,
      },
      child: view,
    );
  }
}

/// [warm]'s view of [chat], known by [known] as the chat area knows it, out
/// of sight or in its preview (A65): the view the chat area shows once the
/// chat opens, which moves into it by its key, as it stood.
Widget warmChatView(Warm warm, Chat chat, {required Object? known}) =>
    _ChatOrScreen(key: warm.view, known: known, chat: chat);

/// What the chat area shows, as far as where the next view comes from: a
/// chat, with its coordinator when it is a member's, or one of a project's
/// views.
typedef _Shown = ({
  ChatId? chat,
  ChatId? coordinator,
  (ProjectId, ProjectPage)? page,
});

/// How far what shows rises as it comes after [from], as a share of its
/// height: up from below as a member's chat after its coordinator's, or as
/// a project's view after one above it in the rail; down from above going
/// back; otherwise not at all.
double _riseOf(_Shown? from, _Shown? to) {
  if (from == null || to == null) return 0;
  if (from.chat != null && to.chat != null) {
    if (to.coordinator == from.chat) return viewRise;
    if (from.coordinator == to.chat) return -viewRise;
    return 0;
  }
  return switch ((from.page, to.page)) {
    ((final project, final above)?, (final same, final page)?)
        when same == project && page != above =>
      page.index > above.index ? viewRise : -viewRise,
    _ => 0,
  };
}

/// An open chat, or its agent's screen in its place: another view, which
/// fades in from below as you open it, and from above as you go back
/// (motion.md).
class _ChatOrScreen extends ConsumerWidget {
  const _ChatOrScreen({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [_ChatView.known].
  final Object? known;

  final Chat chat;

  /// The new chat it is, until its agent starts, which has no screen yet.
  final NewChat? draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The chat's thread holds while its screen shows in its place, so the
    // lines that come only to whoever watches then (SPEC §12.3) are in it
    // when you come back.
    if (draft == null) ref.listen(threadProvider(chat.id), (_, _) {});
    final screen = draft == null && ref.watch(openScreenProvider) == chat.id;
    final Widget view = screen
        ? ScreenView(key: const ValueKey(ScreenView), known: known, chat: chat)
        : _ChatView(
            key: const ValueKey(_ChatView),
            known: known,
            chat: chat,
            draft: draft,
          );
    return AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      // The view that comes moves too; the one that goes only fades. Each
      // keeps its shape, so neither is built anew as the other comes.
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(
              0,
              child.key != view.key
                  ? 0
                  : screen
                  ? viewRise
                  : -viewRise,
            ),
            end: Offset.zero,
          ).animate(animation),
          // Over a keyboard that leaves little, each keeps what it can't do
          // without, standing on it: the screen view where you type under
          // its header, and a chat its header, its body giving way under it.
          child: LeastHeight(
            least: child.key == const ValueKey(ScreenView)
                ? ScreenView.least
                : _ChatView.header,
            child: child,
          ),
        ),
      ),
      child: view,
    );
  }
}

/// An open chat: its header over its thread, and the composer under it. A
/// new chat has its folder and what it runs on in its header, and the hint
/// that your first message starts it in place of its thread.
///
/// A coordinator's header has its team's button, which opens its team's
/// strip under it, growing from it (the team state). A member's has Back to
/// its coordinator's chat, named after it, then its own avatar, its name in
/// the team and its title, muted. Pause follows the name, apart from Pages
/// and the team at the row's end.
class _ChatView extends ConsumerWidget {
  const _ChatView({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [ChatBody.known].
  final Object? known;

  final Chat chat;
  final NewChat? draft;

  /// How tall its header is.
  static const header = ChatArea.header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = this.draft;
    final chats = draft == null
        ? ref.watch(chatsProvider).value ?? const <Chat>[]
        : const <Chat>[];
    final coordinator = switch (chat.coordinator) {
      final id? => chats.where((each) => each.id == id).firstOrNull,
      null => null,
    };
    final members = membersOf(chat, chats);
    final strip = ref.watch(openTeamStripProvider) == chat.id;
    // Nothing typed or clicked reaches its chat once it leaves: for another
    // chat or a new one, for its agent's screen, as its chat goes from the
    // list, or as its view takes its new chat's key. What its boxes and its
    // thread name with an @ is for its agent, the open chat or a preview.
    final view = InputWhileShown(
      shows: (ref) => chatAreaShows(ref, known),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WindowDrag(
            child: _ChatHead(
              chat: chat,
              draft: draft,
              coordinator: coordinator,
              members: members,
            ),
          ),
          // It slides down from under the header, and back up as it closes
          // (motion.md, The state and the team strip).
          Fold(
            slides: true,
            child: strip && members.isNotEmpty
                ? TeamStrip(coordinator: chat, members: members)
                : null,
          ),
          // The chat's state, which gives its place to the team's strip
          // while that shows.
          if (draft == null)
            StateStrip(chat: chat.id, folded: strip && members.isNotEmpty),
          Expanded(
            child: ChatBody(known: known, chat: chat, draft: draft),
          ),
        ],
      ),
    );
    // A new chat's names no team until its agent starts; its view stays one
    // as it does, so that its composer keeps the keyboard.
    return MentionsFor(
      chat: draft == null ? chat.id : draft.started,
      child: view,
    );
  }
}

/// A chat's head on the desktop, under the window's drag: its agent's
/// avatar, its name and project, Pause, its doors, its team's faces and ⋯
/// on one line; or, where one line would cut its name short of the whole
/// of it, or of its first [_nameRoom] characters for a longer one, in the
/// phone's two rows (phone.md, *A chat's head, in two rows*; L188): its
/// name over its project with Pause and ⋯ at the first's end, and its
/// team's faces and doors in a [DoorsRow] under it. It takes one line
/// again once the name has [_margin] to spare there, so that a window
/// dragged across the point never turns it back and forth. The rows
/// change with no motion, the frame after a layout leaves the name more
/// room or less: what it reads, the widths of its parts, comes from that
/// layout. A chat
/// with neither a team nor a door, and a new chat, keep one line.
class _ChatHead extends ConsumerStatefulWidget {
  const _ChatHead({
    required this.chat,
    required this.draft,
    required this.coordinator,
    required this.members,
  });

  final Chat chat;
  final NewChat? draft;
  final Chat? coordinator;
  final List<Chat> members;

  /// How many of a long name's characters one line must show.
  static const _nameRoom = 26;

  /// How much room past what its name needs one line must leave it before
  /// two rows turn back into one.
  static const _margin = 12.0;

  /// The name's type, as [_Name] and [_MemberName] draw it.
  static const _nameStyle = TextStyle(
    fontSize: FontSizes.l,
    fontWeight: FontWeight.w600,
  );

  /// The gap before each door, as [NameAndDoors] puts it on the line.
  static const _doorGap = 10.0;

  @override
  ConsumerState<_ChatHead> createState() => _ChatHeadState();
}

class _ChatHeadState extends ConsumerState<_ChatHead> {
  /// Pause's width and the team's faces', as last laid out.
  var _pause = 0.0;
  var _team = 0.0;

  /// What all three doors take on a line at their narrowest, their icons
  /// and widest counts, with the gaps before them, as last laid out
  /// ([NameAndDoors]).
  var _doors = 0.0;

  /// What one line leaves its name, Pause and doors ([NameAndDoors]), as
  /// the head last laid out: on one line, their room itself; in two rows,
  /// the first row's room for its name, with Pause and the team's faces
  /// put back onto the line.
  var _room = 0.0;

  /// What its name needs whole, and whether it has the second row's team
  /// or doors.
  var _needs = 0.0;
  var _rows = false;

  /// What [name] needs on its line: all of it, or its first [_nameRoom]
  /// characters for a longer one.
  double _needsOf(BuildContext context, String name) {
    final shown = name.characters.length > _ChatHead._nameRoom
        ? name.characters.take(_ChatHead._nameRoom).toString()
        : name;
    final painter = TextPainter(
      text: TextSpan(
        text: shown,
        style: DefaultTextStyle.of(context).style.merge(_ChatHead._nameStyle),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Whether the head stands in two rows, as the form that stands, in two
  /// rows when [two], has just laid out: whether one line leaves its name
  /// less than it needs, beside Pause and all three doors at their
  /// narrowest, or, in two rows already, less than that and the margin. As
  /// all three doors count, each at its widest, whatever comes late, a
  /// count or a door, changes in place (A131).
  bool _twoAfter(bool two) {
    if (!_rows) return false;
    final room = _room - _doors - _pause;
    return room < _needs + (two ? _ChatHead._margin : 0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final _ChatHead(:chat, :draft, :coordinator, :members) = widget;
    final paused = draft == null && !chat.archived;
    if (!paused) _pause = 0;
    if (members.isEmpty) _team = 0;
    final doors = [if (draft == null) ...chatDoorsOf(ref, chat.id)];
    _rows = draft == null && (members.isNotEmpty || doors.isNotEmpty);
    _needs = switch ((draft, coordinator)) {
      (_?, _) => 0,
      (null, final coordinator?) => _needsOf(
        context,
        teamNameOf(chat, coordinator),
      ),
      (null, null) => _needsOf(context, chat.name),
    };

    Widget nameOf({required bool over}) => switch ((draft, coordinator)) {
      (final draft?, _) => _NewChatHeader(draft: draft),
      (null, final coordinator?) => _MemberName(
        name: teamNameOf(chat, coordinator),
        member: chat,
        over: over,
      ),
      (null, null) => _Name(chat: chat, over: over),
    };
    final lead = [
      if (coordinator != null) ...[
        Button(
          label: coordinator.name,
          glyph: Glyphs.back,
          look: ButtonLook.ghost,
          small: true,
          onPressed: () =>
              ref.read(openChatIdProvider.notifier).open(coordinator.id),
        ),
        const SizedBox(width: 8),
      ],
      // Its agent's, which opens its card (design page 12); a new chat's
      // third chip does before its first message.
      if (draft == null)
        AgentAvatar(chat: chat, ring: palette.page)
      else
        ChatAvatar(chat: chat, size: 24, dot: false, ring: palette.page),
      const SizedBox(width: 10),
    ];
    // Its preview's, as the pointer rests on its row (design page 6, *A
    // chat on hover*, A).
    final preview = [
      if (WarmScope.of(context) != null) ...[
        const SizedBox(width: 10),
        const _PreviewTag(),
      ],
    ];
    // Pause, or Resume once paused, right after the name and its folder,
    // apart from what ends the row, so that a click for a door, the team
    // or the panel never meets it (L68: the owner, 2026-11-12). An archived
    // chat has none: Reopen is at its foot (design page 17, archived).
    final pause = paused
        ? _Measure(
            onLaidOut: (box) => _pause = box.size.width,
            child: PauseButton(chat: chat, coordinator: coordinator, gap: 10),
          )
        : null;
    Widget team() => _Measure(
      onLaidOut: (box) => _team = box.size.width,
      child: TeamButton(
        members: members,
        onTap: () {
          ref.read(openTeamStripProvider.notifier).toggle(chat.id);
          // The team's strip and the chat's state share the place under
          // the header (quiet.md, One under the header at a time).
          ref.read(openStateProvider.notifier).close();
        },
      ),
    );
    // Its menu, at the row's end (design page 17, menu).
    final menu = [
      if (draft == null) ...[
        const SizedBox(width: 6),
        ChatMenuButton(chat: chat.id),
      ],
    ];
    final decoration = BoxDecoration(
      color: palette.page,
      border: PixelBorder.of(context, bottom: BorderSide(color: palette.line)),
    );
    // The doors, then the team, end the row (navigation.md, One door per
    // kind), the doors' names folding away before the chat's name is cut
    // short.
    Widget oneLine() => Container(
      height: _ChatView.header,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: decoration,
      child: WindowRow(
        children: [
          ...lead,
          Expanded(
            child: _Measure(
              onLaidOut: (box) {
                _room = box.size.width;
              },
              child: NameAndDoors(
                name: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: nameOf(over: false)),
                    ...preview,
                    ?pause,
                  ],
                ),
                doors: doors,
                onWidest: (width) => _doors = width,
              ),
            ),
          ),
          if (members.isNotEmpty) ...[const SizedBox(width: 10), team()],
          ...menu,
        ],
      ),
    );
    // Its name over its project, Pause and ⋯ at the first row's end, and
    // its team's faces and doors in the phone's row under it. What one line
    // would leave its name, Pause and doors is what the name's room is here,
    // Pause and the team's faces moved back onto the line.
    Widget twoRows() => DecoratedBox(
      decoration: decoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: _ChatView.header,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WindowRow(
              children: [
                ...lead,
                Expanded(
                  child: _Measure(
                    onLaidOut: (box) {
                      final team = members.isEmpty
                          ? 0
                          : _ChatHead._doorGap + _team;
                      _room = box.size.width <= 0
                          ? 0
                          : box.size.width + _pause - team;
                    },
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: nameOf(over: true)),
                          ...preview,
                        ],
                      ),
                    ),
                  ),
                ),
                ?pause,
                ...menu,
              ],
            ),
          ),
          DoorsRow(
            sides: 20,
            gap: _ChatHead._doorGap,
            glides: false,
            phone: false,
            onWidest: (width) => _doors = width,
            team: members.isEmpty ? null : team(),
            doors: doors,
          ),
        ],
      ),
    );
    return _HeadForms(
      twoAfter: _twoAfter,
      builder: (context, two) => two ? twoRows() : oneLine(),
    );
  }
}

/// The head in the form [twoAfter] chooses as it lays out, in the frame it
/// first draws (A131): it lays out the form that stood, one line at first,
/// asks [twoAfter] with what that form measured, and where that calls for
/// the other form, builds that one and lays it out in the same frame. So
/// its form comes from its width alone, from its first frame, with no
/// frame in the other.
class _HeadForms extends RenderObjectWidget {
  const _HeadForms({required this.builder, required this.twoAfter});

  /// The head in two rows, when its argument says, else on one line.
  final Widget Function(BuildContext context, bool two) builder;

  /// Whether the head stands in two rows, as the form that stands, in two
  /// rows when its argument says, has just laid out.
  final bool Function(bool two) twoAfter;

  @override
  RenderObjectElement createElement() => _HeadFormsElement(this);

  @override
  _RenderHeadForms createRenderObject(BuildContext context) =>
      _RenderHeadForms(twoAfter);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeadForms renderObject,
  ) => renderObject.twoAfter = twoAfter;
}

/// Builds a [_HeadForms]'s form as it lays out, as a [LayoutBuilder]'s
/// element builds, in a scope of its own: what in it rebuilds asks for its
/// layout at once, as a widget's setState asks for a frame, and never
/// through a frame callback of its own, as a [LayoutBuilder] does between
/// frames, which reads as an animation running where nothing moves.
class _HeadFormsElement extends RenderObjectElement {
  _HeadFormsElement(_HeadForms super.widget);

  @override
  _RenderHeadForms get renderObject => super.renderObject as _RenderHeadForms;

  Element? _child;

  @override
  BuildScope get buildScope => _buildScope;

  late final BuildScope _buildScope = BuildScope(
    scheduleRebuild: () => renderObject.scheduleLayoutCallback(),
  );

  /// Whether its form is to be built again, and the one it built last.
  var _needsBuild = true;
  bool? _built;

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child case final child?) visitor(child);
  }

  @override
  void forgetChild(Element child) {
    assert(child == _child);
    _child = null;
    super.forgetChild(child);
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    renderObject.build = _build;
  }

  @override
  void update(_HeadForms newWidget) {
    super.update(newWidget);
    renderObject.build = _build;
    _needsBuild = true;
    renderObject.scheduleLayoutCallback();
  }

  @override
  void markNeedsBuild() {
    renderObject.scheduleLayoutCallback();
    _needsBuild = true;
  }

  @override
  void performRebuild() {
    renderObject.scheduleLayoutCallback();
    _needsBuild = true;
    super.performRebuild();
  }

  @override
  void unmount() {
    renderObject.build = null;
    super.unmount();
  }

  /// Builds its form, in [two] rows or on one line, unless it stands built.
  void _build(bool two) => owner!.buildScope(
    this,
    _needsBuild || two != _built
        ? () {
            _child = updateChild(
              _child,
              (widget as _HeadForms).builder(this, two),
              null,
            );
            _needsBuild = false;
            _built = two;
          }
        : null,
  );

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) =>
      renderObject.child = child as RenderBox;

  @override
  void moveRenderObjectChild(
    RenderObject child,
    Object? oldSlot,
    Object? newSlot,
  ) {
    assert(false);
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) =>
      renderObject.child = null;
}

class _RenderHeadForms extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin {
  _RenderHeadForms(this.twoAfter);

  bool Function(bool two) twoAfter;

  /// Builds its form, in two rows or on one line, as it lays out.
  void Function(bool two)? build;

  /// Whether it stands in two rows.
  var _two = false;

  @override
  void layoutCallback() => build?.call(_two);

  @override
  void performLayout() {
    runLayoutCallback();
    child!.layout(constraints, parentUsesSize: true);
    final two = twoAfter(_two);
    if (two != _two) {
      _two = two;
      runLayoutCallback();
      child!.layout(constraints, parentUsesSize: true);
    }
    size = constraints.constrain(child!.size);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child?.getDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }
}

/// Hands [onLaidOut] its box as it lays out, for a parent that reads the
/// sizes of its parts after they lay out ([_ChatHead]).
class _Measure extends SingleChildRenderObjectWidget {
  const _Measure({required this.onLaidOut, super.child});

  final void Function(RenderBox box) onLaidOut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasure(onLaidOut);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure renderObject) =>
      renderObject.onLaidOut = onLaidOut;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onLaidOut);

  void Function(RenderBox box) onLaidOut;

  @override
  void performLayout() {
    super.performLayout();
    onLaidOut(this);
  }
}

/// An open chat's thread, or a new chat's hint that your first message
/// starts it in its place, over the composer: what a chat holds under its
/// header, in the window's chat area as on the phone.
class ChatBody extends ConsumerWidget {
  const ChatBody({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, which a new chat's chat keeps, and with it
  /// what its composer holds.
  final Object? known;

  final Chat chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = this.draft;
    final thread = draft == null
        // The chat's state opens over its thread.
        ? StateOverThread(
            chat: chat,
            child: ThreadView(chat: chat),
          )
        : Padding(
            padding: Sizes.of(context).threadPadding,
            // Centred on whole pixels, as the thread's column is.
            child: WholePixelAlign(
              alignment: Alignment.bottomCenter,
              // It names the role the message starts, as the page names the
              // coordinator, and fades to another's as it is chosen.
              child: AnimatedSwitcher(
                duration: Motion.of(context).short,
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.reverseCurve,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.bottomCenter,
                  children: [...previous, ?current],
                ),
                child: Text(
                  "Your first message starts this chat's ${draft.role ?? 'agent'}.",
                  key: ValueKey(draft.role),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
              ),
            ),
          );
    final composer = Composer(
      draft: known,
      hint: draft == null
          ? 'Message ${chat.name}…'
          : 'What should this chat work on?',
      autofocus: draft != null,
      // Its row in the rail puts you in it on the desktop.
      typeIn: draft == null
          ? ref.watch(
              typeInProvider.select((ask) => ask?.chat == chat.id ? ask : null),
            )
          : null,
      // What you send shows in the thread at once, on its way (chat.md,
      // *Your message shows as you send it*); a new chat's first message
      // starts its agent, and shows once the server has it. Its images go
      // with it.
      onSend: draft == null
          ? (text, images) => ref
                .read(threadProvider(chat.id).notifier)
                .send(text, images: images)
          : (text, images) => ref
                .read(newChatProvider.notifier)
                .send(draft.key, text, images: images),
      ready: draft == null ? null : ref.read(newChatProvider.notifier).ready,
      // Ctrl+Enter's stop key goes only to an agent at work, and never cuts
      // the turn end a pause waits on.
      interrupt: switch (chat) {
        Chat(state: AgentState.working, pausing: false, paused: false)
            when draft == null =>
          () => pressStopKey(ref, chat.id),
        _ => null,
      },
      queued: () => ref
          .read(threadProvider(chat.id))
          .items
          .any((item) => item is YourMessage && item.queued && !item.held),
      // Up takes back what you queued (shell.md, *Up takes the queue back*),
      // with its images.
      pull: draft == null
          ? () => pullBackFrom(ref.read(backendProvider), chat.id)
          : null,
      // What you wrote stages on the chat's list, and comes back from it
      // (chat.md, *Stage a message, send another, bring it back*): a new
      // chat's, kept on this device alone until its agent starts, stages
      // nothing.
      stage: draft == null
          ? () => ref.read(stagedProvider.notifier).stage(chat.id)
          : null,
      bringBack: draft == null
          ? () => ref.read(stagedProvider.notifier).bringBack(chat.id)
          : null,
      // Its agent's context, once the server knows it (SPEC §22).
      beside: switch (chat.context) {
        final context? when draft == null => ContextDonut(
          chat: chat.id,
          agentContext: context,
        ),
        _ => null,
      },
      // Paused by Pause all, it says so, and brings this chat back alone
      // (the shell page, paused).
      over: draft == null && chat.inPauseAll && chat.paused
          ? PausedWithAll(chat: chat)
          : null,
    );
    // The composer grows only into the room the thread can give it, and
    // then what you write scrolls inside it. Given less than its least, as
    // over a keyboard that leaves little, it keeps its foot whole, and its
    // top goes out of sight under what is above.
    // The thread is drawn over the composer, so that what floats at its
    // foot, as the button to the latest does, casts its shadow on the
    // composer, as the chat page's `.jumps` do.
    // You see the chat while its thread is on screen, for the list's dot
    // (round 2 of design page 2, rlist 4 and 5).
    // Dimmed in its preview, which takes no keys, and full once it opens
    // (design page 6, *A chat on hover*, A).
    final inert = WarmScope.of(context) != null;
    // An archived chat has Reopen at its foot in the composer's place, each
    // cross-fading into the other as it is archived and reopened (design
    // page 17, archived), the foot gliding from the one's height to the
    // other's, the thread's foot with it (motion.md). The one going stands
    // on the foot without taking room, so that the foot's height is the
    // one coming's from the start; the composer's own growth is its own
    // glide.
    final archived = draft == null && chat.archived;
    final foot = GlideSize(
      alignment: Alignment.bottomCenter,
      glidesOn: archived,
      child: AnimatedSwitcher(
        duration: Motion.of(context).short,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            for (final going in previous)
              Align(
                key: going.key,
                alignment: Alignment.bottomCenter,
                heightFactor: 0,
                child: going,
              ),
            if (current != null)
              Align(
                key: current.key,
                alignment: Alignment.bottomCenter,
                heightFactor: 1,
                child: current,
              ),
          ],
        ),
        child: archived
            ? KeyedSubtree(
                key: const ValueKey(ArchivedBar),
                child: ArchivedBar(chat: chat),
              )
            : KeyedSubtree(
                key: const ValueKey(Composer),
                child: LeastHeight(
                  least: Composer.least(context),
                  child: StateFade(
                    on: inert,
                    builder: (context, t, drawn) => Opacity(
                      opacity: lerpDouble(1, PendingDim.dim, t)!,
                      child: drawn,
                    ),
                    child: composer,
                  ),
                ),
              ),
      ),
    );
    // What's staged waits in its tab on the box's top edge, drawn over the
    // thread, while the composer stands (design page 22, 2).
    final tab =
        draft == null && !archived && !fullStateIn(context, ref, chat.id)
        ? StagedTab(chat: chat.id)
        : null;
    return SeesChat(
      chat: draft == null ? chat.id : draft.started,
      child: CustomMultiChildLayout(
        delegate: _ComposerUnderThread(),
        children: [
          // Its state full screen on a phone turned sideways, the composer
          // slides down out of sight as the thread's room takes its place,
          // and back up as the state comes back (L148); what it held stays
          // in its draft.
          LayoutId(
            id: _ChatPart.composer,
            child: Fold(
              cutsOpen: false,
              child: draft == null && fullStateIn(context, ref, chat.id)
                  ? null
                  : foot,
            ),
          ),
          LayoutId(id: _ChatPart.thread, child: thread),
          if (tab != null)
            LayoutId(
              id: _ChatPart.staged,
              // Dimmed in its preview with the composer, and taking nothing.
              child: IgnorePointer(
                ignoring: inert,
                child: StateFade(
                  on: inert,
                  builder: (context, t, drawn) => Opacity(
                    opacity: lerpDouble(1, PendingDim.dim, t)!,
                    child: drawn,
                  ),
                  child: tab,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _ChatPart { thread, composer, staged }

/// The composer on the chat's foot, as tall as it needs up to all the room,
/// the thread in what it leaves, and what's staged standing on the
/// composer's top edge, over the thread's foot.
class _ComposerUnderThread extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final composer = layoutChild(
      _ChatPart.composer,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    final thread = math.max(0.0, size.height - composer.height);
    layoutChild(
      _ChatPart.thread,
      BoxConstraints.tight(Size(size.width, thread)),
    );
    positionChild(_ChatPart.composer, Offset(0, thread));
    if (hasChild(_ChatPart.staged)) {
      final staged = layoutChild(
        _ChatPart.staged,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: thread,
        ),
      );
      positionChild(
        _ChatPart.staged,
        Offset(0, thread - staged.height + StagedTab.under),
      );
    }
  }

  @override
  bool shouldRelayout(_ComposerUnderThread oldDelegate) => false;
}

/// Preview, by the name of a chat shown as the pointer rests on its row
/// (design page 6's `.pv-tag`): muted, on the well, as a pill.
class _PreviewTag extends StatelessWidget {
  const _PreviewTag();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Preview',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: FontSizes.xs,
          fontWeight: FontWeight.w500,
          height: 1,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// A chat's name, which renames it, and its project muted after it, or
/// under it in the head's two rows ([over]; L188).
class _Name extends StatelessWidget {
  const _Name({required this.chat, this.over = false});

  final Chat chat;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return _NameAndUnder(
      over: over,
      name: ChatName(
        chat: chat,
        style: _ChatHead._nameStyle.copyWith(color: palette.ink),
        // Muted until its agent titles it.
        untitled: palette.ink3,
      ),
      under: ProjectLink(chat: chat),
    );
  }
}

/// A head's [name] and what names it further, [under]: its project, or a
/// member's chat's title. On one line, the name takes the room it needs and
/// [under] the rest, so a long project is cut short before the name is, and
/// what follows them comes right after; in the head's two rows ([over];
/// L188), [under] stands under it, as on the phone.
class _NameAndUnder extends StatelessWidget {
  const _NameAndUnder({
    required this.over,
    required this.name,
    required this.under,
  });

  final bool over;
  final Widget name;
  final Widget under;

  @override
  Widget build(BuildContext context) {
    if (over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [name, under],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: name,
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: under,
            ),
          ),
        ],
      ),
    );
  }
}

/// A chat's project, muted after its name in its header (app.css's
/// `.ch-proj`), which opens the project in Projects, on its Overview (the
/// shell page, chat, note 2). Hovered, it darkens to ink, as a small change
/// of state does (motion.md). A chat the server hasn't placed in a project
/// yet names its folder, which opens nothing. While its project renames,
/// it names the name it takes, then Renaming… ([ChatProjectName]).
class ProjectLink extends HookConsumerWidget {
  const ProjectLink({super.key, required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final project = chat.projectId;
    // While its project renames, the name it takes, then Renaming….
    Widget name(Color? color) => ChatProjectName(
      chat: chat,
      style: TextStyle(fontSize: FontSizes.s, color: color),
    );
    if (project == null) return name(palette.ink3);
    void open() => ref.read(railProvider.notifier).openProject(project);
    return Semantics(
      link: true,
      label: chat.project,
      onTap: open,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, _) =>
                name(Color.lerp(palette.ink3, palette.ink, t)),
          ),
        ),
      ),
    );
  }
}

/// A member's name in its team, and its chat's title muted after it, or
/// under it in the head's two rows ([over]; L188), which renames its chat:
/// the team's name for it stays.
class _MemberName extends StatelessWidget {
  const _MemberName({
    required this.name,
    required this.member,
    this.over = false,
  });

  final String name;
  final Chat member;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final under = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return _NameAndUnder(
      over: over,
      name: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _ChatHead._nameStyle,
      ),
      // While its project renames, Renaming… after it, as after a chat's
      // project.
      under: RenamingAfter(
        chat: member,
        style: under,
        child: ChatName(chat: member, style: under),
      ),
    );
  }
}

/// A new chat's header after its avatar (the shell page, new): its name,
/// New chat and muted until you give one, which renames it as a chat's
/// does ([NewChatName]; L178), its chips, and how it will be named, until
/// you name it. In a narrow window how it will be named gives way first,
/// then the project chip; a long name takes half the room at most.
class _NewChatHeader extends StatelessWidget {
  const _NewChatHeader({required this.draft});

  final NewChat draft;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return LayoutBuilder(
      builder: (context, header) => Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: header.maxWidth / 2),
            child: NewChatName(
              draft: draft,
              style: TextStyle(
                fontSize: FontSizes.l,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
              untitled: palette.ink3,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) => Row(
                children: [
                  // The chips take what they need of the room, short of the
                  // gap after them; how it will be named, the rest.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(0.0, room.maxWidth - 10),
                    ),
                    child: NewChatChips(draft: draft),
                  ),
                  if (draft.name == null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'named after your first message',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A new chat's chips (the shell page, new; design page 12, new): the chip
/// of the project it starts in, the chip of what starts, its role, each
/// opening its menu, then the chip of what it runs on, opening its card
/// ([RunsOnChip]). Given less room than they need, what it runs on stays
/// whole, up to half the room. Of the rest, the shorter of the project's
/// and the role's chips stands whole while it leaves the other a quarter,
/// the other's name ending in …, as a long folder's does beside Coordinator
/// on the phone; past that, each takes half.
///
/// Each menu reads what it shows itself, so a choice shows in the frame it
/// is made, in the phone's sheet too, which comes again with its chip only
/// a frame later.
class NewChatChips extends ConsumerWidget {
  const NewChatChips({super.key, required this.draft, this.large = false});

  final NewChat draft;

  /// Whether they stand at the phone's size, 8 px apart, in their row of
  /// their own under New chat's name there (design page 21, New chat; L128).
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(newChatProvider.notifier);
    final phone = large;
    return _Chips(
      gap: phone ? 8 : 10,
      project: Popover(
        // It asks again each time a message waits for its folder.
        openOn: draft.asks,
        anchor: (context, toggle) => HeaderChip(
          label: switch ((draft.project, draft.folder)) {
            (final project?, _) => project.name,
            (null, final folder?) => projectOf(folder),
            (null, null) => 'Which folder?',
          },
          large: phone,
          onTap: toggle,
        ),
        panel: (context, close) => _ProjectMenu(
          onChosen: (project) {
            notifier.moveTo(project);
            close();
          },
          onTyped: (folder) {
            notifier.moveToFolder(folder);
            close();
          },
        ),
      ),
      role: Popover(
        // What starts: a role, or none.
        anchor: (context, toggle) => HeaderChip(
          label: switch (draft.role) {
            final role? => Role.labelOf(role),
            null => 'No role',
          },
          large: phone,
          onTap: toggle,
        ),
        panel: (context, close) => _RoleMenu(
          onChosen: (role) {
            notifier.chooseRole(role);
            close();
          },
        ),
      ),
      runsOn: RunsOnChip(draft: draft, large: phone),
    );
  }
}

/// The project chip, the role chip, then the chip of what it runs on, side
/// by side, each as wide as it needs. Given less room, the last takes what
/// it needs up to half the room; of the rest, the shorter of the other two
/// takes what it needs while that leaves the other a quarter, and the other
/// what remains; past that, each takes half.
class _Chips extends MultiChildRenderObjectWidget {
  _Chips({
    required this.gap,
    required Widget project,
    required Widget role,
    required Widget runsOn,
  }) : super(children: [project, role, runsOn]);

  /// The room between them.
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderChips(gap: gap);

  @override
  void updateRenderObject(BuildContext context, _RenderChips renderObject) {
    renderObject.gap = gap;
  }
}

class _ChipData extends ContainerBoxParentData<RenderBox> {}

class _RenderChips extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChipData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChipData> {
  _RenderChips({required double gap}) : _gapBetween = gap;

  double _gapBetween;

  /// The room between the chips: 8 px on the phone, in their row of their
  /// own (design page 21, New chat; L128), and 10 on the desktop.
  double get gap => _gapBetween;
  set gap(double value) {
    if (value == _gapBetween) return;
    _gapBetween = value;
    markNeedsLayout();
  }

  RenderBox get _project => firstChild!;
  RenderBox get _role => childAfter(_project)!;
  RenderBox get _runsOn => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipData) child.parentData = _ChipData();
  }

  /// The chips' size, each chip laid out by [lay]. Their rooms come from
  /// the widths the chips glide to, not the ones they glide through, and
  /// while all three fit, each has the whole room: a chip's glide to
  /// another role's or model's width moves no other chip's room, which
  /// would end that chip's own glide at once ([GlideSize]).
  Size _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox chip, BoxConstraints constraints) lay,
  ) {
    final all = math.max(0.0, constraints.maxWidth - 2 * gap);
    BoxConstraints upTo(double width) => BoxConstraints(
      maxWidth: math.max(0.0, width),
      maxHeight: constraints.maxHeight,
    );
    double wants(RenderBox chip) => chip.getMaxIntrinsicWidth(double.infinity);
    final Size folder, role, runsOn;
    if (wants(_project) + wants(_role) + wants(_runsOn) <= all) {
      runsOn = lay(_runsOn, upTo(all));
      role = lay(_role, upTo(all));
      folder = lay(_project, upTo(all));
    } else {
      runsOn = lay(_runsOn, upTo(all / 2));
      final rest = math.max(0.0, all - math.min(wants(_runsOn), all / 2));
      final (project, named) = (wants(_project), wants(_role));
      role = lay(
        _role,
        upTo(switch (math.min(project, named)) {
          final shorter when shorter > rest * 3 / 4 => rest / 2,
          _ when named <= project => rest * 3 / 4,
          _ => rest - project,
        }),
      );
      folder = lay(_project, upTo(rest - role.width));
    }
    return constraints.constrain(
      Size(
        folder.width + gap + role.width + gap + runsOn.width,
        math.max(math.max(folder.height, role.height), runsOn.height),
      ),
    );
  }

  @override
  void performLayout() {
    size = _arrange(constraints, (chip, constraints) {
      chip.layout(constraints, parentUsesSize: true);
      return chip.size;
    });
    // Each chip on the middle of the line, the project chip first.
    void place(RenderBox chip, double left) =>
        (chip.parentData! as _ChipData).offset = Offset(
          left,
          (size.height - chip.size.height) / 2,
        );
    place(_project, 0);
    place(_role, _project.size.width + gap);
    place(_runsOn, _project.size.width + gap + _role.size.width + gap);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _arrange(
    constraints,
    (chip, constraints) => chip.getDryLayout(constraints),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _project.getMinIntrinsicWidth(height) +
      gap +
      _role.getMinIntrinsicWidth(height) +
      gap +
      _runsOn.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _project.getMaxIntrinsicWidth(height) +
      gap +
      _role.getMaxIntrinsicWidth(height) +
      gap +
      _runsOn.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => [
    _project.getMinIntrinsicHeight(width),
    _role.getMinIntrinsicHeight(width),
    _runsOn.getMinIntrinsicHeight(width),
  ].reduce(math.max);

  @override
  double computeMaxIntrinsicHeight(double width) => [
    _project.getMaxIntrinsicHeight(width),
    _role.getMaxIntrinsicHeight(width),
    _runsOn.getMaxIntrinsicHeight(width),
  ].reduce(math.max);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The new chat's project chip's menu ([ProjectMenu]), with Another folder…:
/// it reads the project chosen itself, which stays while the menu goes with
/// a chat that started.
class _ProjectMenu extends ConsumerStatefulWidget {
  const _ProjectMenu({required this.onChosen, required this.onTyped});

  /// Takes the project chosen.
  final ValueChanged<Project> onChosen;

  /// Takes the folder whose path you typed.
  final ValueChanged<String> onTyped;

  @override
  ConsumerState<_ProjectMenu> createState() => _ProjectMenuState();
}

class _ProjectMenuState extends ConsumerState<_ProjectMenu> {
  ProjectId? _chosen;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(newChatProvider) case final draft?) {
      _chosen = draft.project?.id;
    }
    return ProjectMenu(
      chosen: _chosen,
      onChosen: widget.onChosen,
      onTyped: widget.onTyped,
    );
  }
}

/// A project chip's menu: every project, in the order of the list at the
/// rail's foot, the [chosen] one checked; then, where a folder can make one
/// ([onTyped]), as a new chat's can, Another folder…, a path you type, `~`
/// for your home, for a folder no project holds yet, which the server makes
/// one of, and with no project known the path at once. It reads the
/// projects itself.
class ProjectMenu extends ConsumerStatefulWidget {
  const ProjectMenu({
    super.key,
    required this.chosen,
    required this.onChosen,
    this.onTyped,
  });

  final ProjectId? chosen;

  /// Takes the project chosen.
  final ValueChanged<Project> onChosen;

  /// Takes the folder whose path you typed; null where only a project the
  /// server has can be chosen, as a note's.
  final ValueChanged<String>? onTyped;

  @override
  ConsumerState<ProjectMenu> createState() => _ProjectMenuListState();
}

class _ProjectMenuListState extends ConsumerState<ProjectMenu> {
  late var _typing =
      widget.onTyped != null && _projects(ref.read(projectsProvider)).isEmpty;

  static List<Project> _projects(AsyncValue<List<Project>> projects) =>
      projects.value ?? const <Project>[];

  @override
  Widget build(BuildContext context) {
    final projects = _projects(ref.watch(projectsProvider));
    final onTyped = widget.onTyped;
    return MenuPanel(
      // As wide as a path needs, so that Another folder… gives way to its
      // field in place.
      width: onTyped == null ? null : 300,
      children: [
        for (final project in projects)
          MenuItem(
            label: project.name,
            chosen: project.id == widget.chosen,
            onTap: () => widget.onChosen(project),
          ),
        if (onTyped != null) ...[
          if (projects.isNotEmpty) const MenuDivider(),
          Fold(
            child: _typing
                ? null
                : MenuItem(
                    label: 'Another folder…',
                    onTap: () => setState(() => _typing = true),
                  ),
          ),
          Fold(child: _typing ? _PathField(onChosen: onTyped) : null),
        ],
      ],
    );
  }
}

/// The role chip's menu (the shell page, new, note 5), the role list
/// ([RoleMenuPanel]) with Coordinator at its head, while the server has its
/// role or hasn't said, then No role, and the server's other roles by name;
/// what it runs on is the third chip's (design page 12). It reads them and
/// what is chosen itself: the roles that come while it's open open in
/// place, and Coordinator folds away when they come without it.
class _RoleMenu extends ConsumerStatefulWidget {
  const _RoleMenu({required this.onChosen});

  /// Takes the role chosen, by name, or null for No role.
  final ValueChanged<String?> onChosen;

  @override
  ConsumerState<_RoleMenu> createState() => _RoleMenuState();
}

class _RoleMenuState extends ConsumerState<_RoleMenu> {
  // What it shows, which stays while the menu goes with a chat that started.
  String? _role;
  List<Role>? _roles;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(newChatProvider) case final draft?) {
      _role = draft.role;
      _roles = draft.roles;
    }
    return RoleMenuPanel(
      roles: _roles,
      chosen: _role,
      onChosen: widget.onChosen,
    );
  }
}

/// Where you type a folder's path (app.css's `.inp`), which Enter takes.
class _PathField extends HookWidget {
  const _PathField({required this.onChosen});

  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Container(
        // In the phone's sheet, as tall as its rows ask a thumb for (L128).
        height: Popover.inSheet(context) ? 40 : 28,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            autofocus: true,
            onSubmitted: (path) {
              final folder = path.trim();
              if (folder.isNotEmpty) onChosen(folder);
            },
            cursorColor: palette.ink,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
              height: 1.2,
              color: palette.ink,
            ),
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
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
    );
  }
}
