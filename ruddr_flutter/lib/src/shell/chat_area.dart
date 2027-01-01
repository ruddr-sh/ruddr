import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/thread.dart' show Bubble;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/centred_column.dart' show SliverCentredColumn;
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/glide_size.dart';
import '../widgets/in_column.dart';
import '../widgets/least_height.dart';
import '../widgets/own_layer.dart';
import '../widgets/pending_dim.dart';
import '../widgets/popover.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/state_fade.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/laid_out.dart';
import 'agent_card.dart';
import 'bring_in.dart';
import 'bring_in_view.dart';
import 'answered_bar.dart';
import 'chat_avatar.dart' show FaceOf;
import 'chat_composer.dart';
import 'chat_name.dart';
import 'chat_doors.dart';
import 'chat_draws.dart';
import 'chat_menu.dart';
import 'composer.dart';
import 'decisions_state.dart'
    show PanelKind, panelOwnerProvider, sidePanelProvider;
import 'empty_states.dart';
import 'first_minutes.dart';
import 'glance_pane.dart' show GlancePane;
import 'in_turn.dart';
import 'input_while_shown.dart';
import 'issue_view.dart' show issueInPlace;
import 'kept_places.dart';
import 'kept_views.dart';
import 'last_acted.dart';
import 'mentions.dart';
import 'new_chat.dart';
import 'new_chat_face.dart';
import 'news.dart';
import 'open_chat.dart';
import 'pane_room.dart' show InPanesMiddle;
import 'pause.dart';
import 'project_choice_menu.dart';
import 'project_rename.dart' show ChatProjectName, RenamingAfter;
import 'project_view.dart';
import 'project_work.dart' show codeShowsProvider;
import 'projects_rail.dart' show ProjectDot;
import 'rail_state.dart';
import 'roles_view.dart';
import 'screen_view.dart';
import 'staged_tab.dart';
import 'state_panel.dart';
import 'state_strip.dart';
import 'team.dart';
import 'thread_state.dart';
import 'thread_view.dart';
import 'time.dart' show clockProvider;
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
  return !teamStrip && ref.watch(stateShowsProvider(chat.id));
});

/// The chat area: the open chat, which fades in as it opens, a new chat, one
/// of the open project's views in Projects, or the empty state while none is
/// open. A member's chat opened from its coordinator's is another view in
/// place of it, which fades in from below, and its coordinator's, as you go
/// back, from above; so is a project's view opened from another of its
/// views, from below when it is further down the rail's list of them, and
/// from above when it is higher up (motion.md). The views of the chats it
/// left last stay built out of sight with what stands beside them, and come back so
/// ([ChatPlaces]; A811).
class ChatArea extends HookConsumerWidget {
  const ChatArea({super.key});

  /// How tall the header row of each of its views is: a chat's, its agent's
  /// screen's and a project's view's.
  static const header = 49.0;

  /// How far a chat's head stands its row in from its sides, its avatar
  /// first, on whose edge a new chat's card stands (A262).
  static const side = 20.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newChatProvider);
    final page = ref.watch(openPageProvider);
    // Which chat is open, and whose member it is: its view reads the rest.
    final chat = page == null
        ? ref.watch(
            openChatProvider.select(
              (chat) => chat == null
                  ? null
                  : (id: chat.id, coordinator: chat.coordinator),
            ),
          )
        : null;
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
    // Each chat's view as it was built last comes again, so that none of it
    // is built anew as the chat area builds, or as it comes back (A131).
    final built = useRef(<Object?, _ChatOrScreen>{});
    // A project's view as it was built last comes again while its project
    // and page stand as they did, so that going back to Projects builds
    // none of it anew (A181).
    final pageView = useRef<ProjectPageView?>(null);
    _ChatOrScreen viewOf(ChatId chat) {
      final known = keys[chat] ?? chat;
      final key = previewKeys.value[known] ?? ValueKey<Object?>(known);
      return switch (built.value[known]) {
        final last? when last.chat == chat && last.key == key => last,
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
    final first = ref.watch(firstMinutesProvider);
    final none = ref.watch(noneOpenProvider);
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
        chat: draft.chat.id,
        draft: draft,
      ),
      _ when page != null => pageView.value = switch (pageView.value) {
        final last? when last.project == page.$1 && last.page == page.$2 =>
          last,
        _ => ProjectPageView(
          key: ValueKey((page.$1.id, page.$2)),
          project: page.$1,
          page: page.$2,
        ),
      },
      // A first start's minutes, in the chat's place until they're done,
      // under what you open meanwhile, which they come back from as it goes
      // (startup.md, *The first minutes*).
      _ when first != null => FirstMinutesView(
        key: const ValueKey(FirstMinutesView),
        minutes: first,
      ),
      (null, final chat?) => viewOf(chat.id),
      (null, null) => KeyedSubtree(
        key: ValueKey(none),
        child: EmptyStates.chat(context, none),
      ),
    };
    // The window's body says it first, for what stands beside it to go by.
    final places = ref.watch(chatPlacesProvider)
      ..turns(
        ref.watch(panelOwnerProvider),
        ref.read(sidePanelProvider),
        atOnce: atOnce,
      );
    // The view that comes moves, when it rises or comes down; the one that
    // goes only fades. Each keeps its shape, so neither is built anew as the
    // other comes, and a chat's view that goes stays built where it is,
    // while the window keeps its place ([ChatPlaces]), as a project's
    // Overview does, the one left last, so that going between Chats and
    // Projects builds neither anew (A181). Its other pages go as they
    // leave, which saves what a page left unsaved and reads it afresh as
    // it comes back.
    return ActsHere(
      within: ActedIn.chat,
      child: GlancePane(
        under: header,
        shows: _glancedOverProvider,
        child: KeptSwitcher(
          known: view is _ChatOrScreen ? view.known : null,
          keeps: view is ProjectPageView && view.page == ProjectPage.overview,
          rise: rise.value,
          atOnce: atOnce,
          places: places,
          owner: switch (view) {
            _ChatOrScreen(:final chat, draft: null) => chat,
            _ChatOrScreen(:final draft?) => draft.started,
            _ => null,
          },
          // The chat you pressed is named in the press's own frame.
          ahead: switch (view) {
            _ChatOrScreen(:final chat, draft: null) => (arrives) => _HeadAhead(
              chat: chat,
              arrives: arrives,
            ),
            _ => null,
          },

          child: view,
        ),
      ),
    );
  }
}

/// What a Glance over the chat area stands over ([GlancePane.shows]): the chat,
/// or its agent's screen, or the project's view, with the issue in its list's
/// place, or its Work or its Files, or what takes the place of them all.
final _glancedOverProvider = Provider<Object?>((ref) {
  final owner = ref.watch(panelOwnerProvider);
  return (
    owner: owner,
    issue: issueInPlace(ref.watch, owner)?.issue,
    code: switch (owner) {
      (final ProjectId project, ProjectPage.code) => ref.watch(
        codeShowsProvider(project),
      ),
      _ => null,
    },
    screen: ref.watch(openScreenProvider),
    bringing: ref.watch(bringInProvider.select((shown) => shown != null)),
    roles: ref.watch(rolesViewProvider.select((shown) => shown != null)),
  );
});

/// [warm]'s view of its chat, known by [known] as the chat area knows it, out
/// of sight or in its preview (A65): the view the chat area shows once the
/// chat opens, which moves into it by its key, as it stood.
Widget warmChatView(Warm warm, {required Object? known}) =>
    _ChatOrScreen(key: warm.view, known: known, chat: warm.chat);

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
class _ChatOrScreen extends HookConsumerWidget {
  const _ChatOrScreen({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [_ChatView.known].
  final Object? known;

  final ChatId chat;

  /// The new chat it is, until its agent starts, which has no screen yet.
  final NewChat? draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The chat's thread holds while its screen shows in its place, so the
    // lines that come only to whoever watches then (SPEC §12.3) are in it
    // when you come back.
    if (draft == null) ref.listen(threadProvider(chat), (_, _) {});
    final screen =
        draft == null &&
        ref.watch(openScreenProvider.select((open) => open == chat));
    // How tall its message box last stood, held here so that the chat comes
    // back from its agent's screen with its team's strip as it stood, from
    // its first frame.
    final box = useValueNotifier(0.0);
    final Widget view = screen
        ? OfChat(
            key: const ValueKey(ScreenView),
            chat: chat,
            builder: (context, chat) => ScreenView(known: known, chat: chat),
          )
        : _ChatView(
            key: const ValueKey(_ChatView),
            known: known,
            chat: chat,
            draft: draft,
            box: box,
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
///
/// Its head, its team's strip and its thread each read the chat, and paint in
/// a layer of their own, so that one that changes builds and paints alone
/// (A507).
class _ChatView extends HookConsumerWidget {
  const _ChatView({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
    required this.box,
  });

  /// What the chat is known by, as [ChatBody.known].
  final Object? known;

  final ChatId chat;
  final NewChat? draft;

  /// How tall its message box stands, which its team's strip leaves its
  /// room, told once the frame it was laid out in ends.
  final ValueNotifier<double> box;

  /// How tall its header is.
  static const header = ChatArea.header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = this.draft;
    // Whether its team's strip shows in place of its state.
    final team = useDrawn(
      ref,
      teamProvider(chat).select((team) => team?.isNotEmpty),
    );
    final strip =
        draft == null &&
        ref.watch(openTeamStripProvider.select((open) => open == chat)) &&
        (team ?? false);
    final row = useDrawn(ref, drawnOf(chat, (chat) => (inTeam: chat.inTeam)));
    final inTeam = draft == null && (row?.inTeam ?? false);
    void boxStands(Size size) {
      if (size.height == box.value) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) box.value = size.height;
      });
    }

    // Where its column starts in a chat [width] wide, its thread's and its
    // message box's.
    final Sizes(:threadPadding, :threadColumn) = Sizes.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    double columnIn(double width) => switch (threadColumn) {
      final column? => SliverCentredColumn.startIn(
        width,
        padding: threadPadding,
        column: column,
        ratio: ratio,
      ),
      null => 0,
    };
    // Its body draws none of its team, and stays as it was built as the
    // team or its strip changes (A181).
    final body = useMemoized(
      () => OwnLayer(
        child: ChatBody(
          known: known,
          chat: chat,
          draft: draft,
          onBoxLaidOut: boxStands,
        ),
      ),
      [known, chat, draft],
    );
    // Nothing typed or clicked reaches its chat once it leaves: for another
    // chat or a new one, for its agent's screen, as its chat goes from the
    // list, or as its view takes its new chat's key. What its boxes and its
    // thread name with an @ is for its agent, the open chat or a preview.
    final view = InputWhileShown(
      shows: (ref) => chatAreaShows(ref, known),
      takesDrops: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draft == null) DoorsTold(chat: chat),
          OwnLayer(
            child: WindowDrag(
              // After its rows, as the chat opens (A687).
              child: InTurn(
                part: Part.head,
                height: header,
                child: _ChatHead(chat: chat, draft: draft),
              ),
            ),
          ),
          Expanded(
            child: CustomMultiChildLayout(
              delegate: _UnderHead(box),
              children: [
                // It slides down from under the header, and back up as it
                // closes (motion.md, The state and the team strip).
                LayoutId(
                  id: _Under.team,
                  child: Fold(
                    slides: true,
                    child: strip
                        ? OwnLayer(child: TeamStrip(coordinator: chat))
                        : null,
                  ),
                ),
                // The chat's state, which gives its place to the team's
                // strip while that shows.
                if (draft == null)
                  LayoutId(
                    id: _Under.state,
                    child: StateStrip(chat: chat, team: inTeam, folded: strip),
                  ),
                LayoutId(
                  id: _Under.body,
                  child: InPanesMiddle(startIn: columnIn, child: body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // A new chat's names no team until its agent starts; its view stays one
    // as it does, so that its composer keeps the keyboard.
    return MentionsFor(chat: draft == null ? chat : draft.started, child: view);
  }
}

/// What stands under an open chat's header, from its top down: its team's
/// strip, its state's, and its thread over its message box.
enum _Under { team, state, body }

/// Its strips as tall as they need, one under the other, and its thread and
/// message box in all they leave. The team's takes at most half the room
/// between the header and the message box, [box] tall, past which its rows
/// scroll in it (L599).
class _UnderHead extends MultiChildLayoutDelegate {
  _UnderHead(this.box) : super(relayout: box);

  final ValueListenable<double> box;

  @override
  void performLayout(Size size) {
    var under = 0.0;
    void stand(_Under strip, double most) {
      if (!hasChild(strip)) return;
      final height = layoutChild(
        strip,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: math.max(0, most),
        ),
      ).height;
      positionChild(strip, Offset(0, under));
      under += height;
    }

    stand(_Under.team, (size.height - box.value) / 2);
    stand(_Under.state, size.height - under);
    layoutChild(
      _Under.body,
      BoxConstraints.tight(Size(size.width, size.height - under)),
    );
    positionChild(_Under.body, Offset(0, under));
  }

  @override
  bool shouldRelayout(_UnderHead oldDelegate) => box != oldDelegate.box;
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
    this.ahead = false,
  });

  final ChatId chat;
  final NewChat? draft;

  /// Whether it only names its chat, before the chat's view stands
  /// ([_HeadAhead]).
  final bool ahead;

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

  /// Each door's place, the same on one line and in two rows: the first
  /// door to come can bring the second row, and opens there, as the last one
  /// to go folds away on the line it leaves (A632).
  final _places = {for (final kind in PanelKind.doors) kind: GlobalKey()};

  /// What one line leaves its name, Pause and doors ([NameAndDoors]), as
  /// the head last laid out: on one line, their room itself; in two rows,
  /// the first row's room for its name, with Pause and the team's faces
  /// put back onto the line.
  var _room = 0.0;

  /// What it drew of its chat last, and of its team, which it keeps as it
  /// leaves once its chat is gone.
  HeadDraws? _head;
  var _members = ChatIds.none;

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
    final room = _room - _doors - _pause;
    final after = _rows && room < _needs + (two ? _ChatHead._margin : 0);
    ref.read(_headsStoodProvider).stood(widget.chat, two: after);
    return after;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final _ChatHead(:chat, :draft, :ahead) = widget;
    final head = draft == null
        ? _head = ref.watch(headOf(chat)) ?? _head
        : null;
    final members = draft == null && !ahead
        ? _members = ref.watch(teamProvider(chat)) ?? _members
        : ChatIds.none;
    final coordinator = head?.coordinator;
    final paused = head != null && !head.archived && !ahead;
    if (!paused) _pause = 0;
    if (members.isEmpty) _team = 0;
    final doors = [if (draft == null && !ahead) ...chatDoorsOf(ref, chat)];
    _rows = draft == null && (members.isNotEmpty || doors.isNotEmpty);
    _needs = head == null ? 0 : _needsOf(context, head.name);

    Widget nameOf({required bool over}) => switch ((draft, head)) {
      (final draft?, _) => _NewChatHeader(draft: draft),
      (null, final head?) when head.coordinator != null => _MemberName(
        name: head.name,
        project: head.projectId,
      ),
      (null, final head?) => _Name(chat: chat, head: head, over: over),
      (null, null) => const SizedBox.shrink(),
    };
    final lead = [
      if (coordinator != null) ...[
        Button(
          label: coordinator.name,
          glyph: Glyphs.back,
          look: ButtonLook.ghost,
          small: true,
          onPressed: () =>
              ref.read(openChatIdProvider.notifier).open(coordinator.chat),
        ),
        const SizedBox(width: 8),
      ],
      // Its agent's, which opens its card (picker.md, *It lives with the
      // agent*); a new chat's draws it another face before its first
      // message, its card standing in its chat area (polish.md, *6*; A262).
      if (ahead)
        FaceOf(chat: chat, size: 24, ring: palette.page)
      else if (draft == null)
        AgentAvatar(chat: chat, ring: palette.page)
      else
        NewChatFace(draft: draft, ring: palette.page),
      const SizedBox(width: 10),
    ];
    final decoration = BoxDecoration(
      color: palette.page,
      border: PixelBorder.of(context, bottom: BorderSide(color: palette.line)),
    );
    // Where the head to come has them, in the form it stood in last.
    if (ahead) {
      final over = ref.read(_headsStoodProvider).twoOf(chat);
      return Container(
        height: _ChatView.header,
        padding: const EdgeInsets.symmetric(horizontal: ChatArea.side),
        decoration: over ? null : decoration,
        child: WindowRow(
          children: [
            ...lead,
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: nameOf(over: over),
              ),
            ),
          ],
        ),
      );
    }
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
        ? LaidOut(
            onLaidOut: (size) => _pause = size.width,
            child: PauseButton(chat: chat, gap: 10),
          )
        : null;
    Widget team() => LaidOut(
      onLaidOut: (size) => _team = size.width,
      child: TeamButton(
        members: members.ids,
        onTap: () {
          ref.read(openTeamStripProvider.notifier).toggle(chat);
          // The team's strip and the chat's state share the place under
          // the header (quiet.md, One under the header at a time).
          ref.read(openStateProvider.notifier).close();
        },
      ),
    );
    // Its menu, at the row's end (design page 17, menu), with no Pause, which
    // stands beside its name (navigation.md, rule 2; small-r4/p2 A).
    final menu = [
      if (draft == null) ...[
        const SizedBox(width: 6),
        ChatMenuButton(chat: chat, pauses: false),
      ],
    ];
    // The doors, then the team, end the row (navigation.md, One door per
    // kind), each its icon at every width (newchat/p1 A).
    Widget oneLine() => Container(
      height: _ChatView.header,
      padding: const EdgeInsets.symmetric(horizontal: ChatArea.side),
      decoration: decoration,
      child: WindowRow(
        children: [
          ...lead,
          Expanded(
            child: LaidOut(
              onLaidOut: (size) {
                _room = size.width;
              },
              child: NameAndDoors(
                chat: chat,
                name: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: nameOf(over: false)),
                    ...preview,
                    ?pause,
                  ],
                ),
                doors: doors,
                places: _places,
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
            padding: const EdgeInsets.symmetric(horizontal: ChatArea.side),
            child: WindowRow(
              children: [
                ...lead,
                Expanded(
                  child: LaidOut(
                    onLaidOut: (size) {
                      final team = members.isEmpty
                          ? 0
                          : _ChatHead._doorGap + _team;
                      _room = size.width <= 0 ? 0 : size.width + _pause - team;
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
            chat: chat,
            sides: 20,
            gap: _ChatHead._doorGap,
            phone: false,
            places: _places,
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

/// The form each chat's head stood in last ([_ChatHead]), so that what names
/// a chat before its head is there ([_HeadAhead]) has its name where the head
/// brings it.
final _headsStoodProvider = Provider((ref) => _HeadsStood());

class _HeadsStood {
  final _two = <ChatId, bool>{};
  var _last = false;

  void stood(ChatId chat, {required bool two}) => _last = _two[chat] = two;

  /// Whether [chat]'s stood in two rows, or, before its first, whether the
  /// last of any did, in the same window.
  bool twoOf(ChatId chat) => _two[chat] ?? _last;
}

/// Chat [chat]'s head with its name and face alone, over the head of the chat
/// it opens in place of, from the press's own frame until the chat's view
/// has come over it ([KeptSwitcher.ahead]; A687). As a view that moves
/// [arrives], this one gives its place to the one the view brings.
class _HeadAhead extends StatelessWidget {
  const _HeadAhead({required this.chat, required this.arrives});

  final ChatId chat;
  final Animation<double>? arrives;

  @override
  Widget build(BuildContext context) {
    final head = _ChatHead(chat: chat, draft: null, ahead: true);
    return ColoredBox(
      color: Palette.of(context).page,
      child: switch (arrives) {
        final arrives? => FadeTransition(
          opacity: ReverseAnimation(arrives),
          child: head,
        ),
        null => head,
      },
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

/// An open chat's thread, or a new chat's hint that your first message
/// starts it in its place, over the composer: what a chat holds under its
/// header, in the window's chat area as on the phone. It is handed its
/// [chat]'s id, and each of them reads what it draws of it (A524).
class ChatBody extends HookConsumerWidget {
  const ChatBody({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
    this.onBoxLaidOut,
  });

  /// What the chat is known by, which a new chat's chat keeps, and with it
  /// what its composer holds.
  final Object? known;

  final ChatId chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  /// Told its message box's size, or what stands in its place, each time
  /// it's laid out.
  final ValueChanged<Size>? onBoxLaidOut;

  /// How far a new chat's card stands under its head, and in from the
  /// phone's sides (design page 70's `.ncard.inl`; A262); on the desktop its
  /// left edge is on its avatar's, [ChatArea.side] in.
  static const cardTop = 16.0;
  static const phoneSide = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = this.draft;
    final phone = FormFactor.of(context) == FormFactor.phone;
    // A new chat's card stands under its head from the start, with no click
    // (picker.md, *A new chat*; design page 70, section 1), until its first
    // message starts its agent, and then it folds away as what leaves does
    // (motion.md), the thread gliding up into its room. Its fold is one,
    // by its key, which the chat carries on with as its agent starts, as
    // soon as that comes, so that it folds whole in either.
    final cardFold = useMemoized(GlobalKey.new);
    // Whether one of its fields has the focus, as its model's search does
    // as you type in it.
    final inCard = useValueNotifier(false);
    final row = useDrawn(
      ref,
      drawnOf(chat, (chat) => (archived: chat.archived)),
    );
    if (draft == null && row == null) return const SizedBox.shrink();
    final cardPlaced = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        phone ? phoneSide : ChatArea.side,
        cardTop,
        phone ? phoneSide : 0,
        0,
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) => inCard.value = focused,
          child: const NewChatCard(),
        ),
      ),
    );
    final card = Fold(
      key: cardFold,
      child: draft == null || draft.starting != null
          ? null
          : phone
          // In what you read and write in, on a tablet (A655).
          ? InColumn(around: phoneSide, child: cardPlaced)
          : cardPlaced,
    );
    final overThread = Expanded(
      child: StateOverThread(
        chat: chat,
        child: ShowsWhole(
          fades: phone,
          child: InTurn(
            part: Part.newest,
            child: ScrolledIn(
              view: ScrolledView.chat,
              child: ThreadView(chat: chat),
            ),
          ),
        ),
      ),
    );
    final thread = draft == null
        // The chat's state opens over its thread. With the phone's text
        // larger, its card, taller than the room as it begins to fold away,
        // is cut at the room's foot (A497).
        ? TextSize.larger(context)
              ? LayoutBuilder(
                  builder: (context, room) => Column(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: room.maxHeight),
                        child: SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: card,
                        ),
                      ),
                      overThread,
                    ],
                  ),
                )
              : Column(children: [card, overThread])
        // The hint that your first message starts it stands at the foot.
        // Where the room under the head is less than it and the card need,
        // as over the phone's keyboard, they scroll together. The room is
        // read as it is laid out, never asked of what it holds, which your
        // message, laid out to the room it has, couldn't answer.
        : LayoutBuilder(
            builder: (context, room) => GlideScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: room.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    card,
                    Padding(
                      padding: Sizes.of(context).threadPadding,
                      // Centred on whole pixels, as the thread's column is.
                      child: WholePixelAlign(
                        alignment: Alignment.bottomCenter,
                        // It names the role the message starts, as the page
                        // names the coordinator, and fades to another's as it
                        // is chosen.
                        child: AnimatedSwitcher(
                          duration: Motion.of(context).short,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.reverseCurve,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.bottomCenter,
                            children: [...previous, ?current],
                          ),
                          // Once it went, your first message stands there on
                          // its way, as its chat's thread will hold it (A425).
                          // It stands in the thread's column, over the line
                          // it waits by there, so that its place is its own
                          // from the first (L602).
                          child: switch (draft.going) {
                            final going? => SizedBox(
                              key: const ValueKey(#going),
                              width:
                                  Sizes.of(context).threadColumn ??
                                  double.infinity,
                              // What you sent after it stands under it.
                              child: GlideColumn(
                                gap: Sizes.of(context).threadGap,
                                children: [
                                  for (final message in [going, ...draft.after])
                                    BubbleView(
                                      key: ValueKey(message.id),
                                      chat: null,
                                      bubble: Bubble([message]),
                                      now: ref.watch(clockProvider).now(),
                                      line: WaitLine(label: heldLabel(null)),
                                    ),
                                ],
                              ),
                            ),
                            null => Text(
                              "Your first message starts this chat's ${draft.role ?? 'agent'}.",
                              key: ValueKey(draft.role),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: FontSizes.s,
                                color: palette.ink3,
                              ),
                            ),
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
    final composer = ChatComposer(
      known: known,
      chat: chat,
      draft: draft,
      // Its row in the rail puts you in it on the desktop.
      typeIn: draft == null
          ? ref.watch(
              typeInProvider.select(
                (ask) => ask?.chat == chat && ask?.thread == null ? ask : null,
              ),
            )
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
    final archived = draft == null && (row?.archived ?? false);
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
                child: BoxAtFoot(
                  under: Sizes.of(context).composerMargin.bottom,
                  // The thread keeps its last line in sight over the box.
                  leaves: draft == null ? BubbleView.lastLineIn(context) : 0,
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
    // Whether its state covers all of it, full screen (L148).
    final full = draft == null && fullStateIn(context, ref, chat);
    // What's staged waits in its tab on the box's top edge, drawn over the
    // thread, while the composer stands (design page 22, 2).
    final tab = draft == null && !archived && !full
        ? StagedTab(chat: chat)
        : null;
    // Where its agent answered you stands over the box with it, the
    // thread giving it its room (review-threads/p2 B).
    final answered = tab == null ? null : AnsweredBar(chat: chat);
    // Dimmed in its preview with the composer, and taking nothing.
    Widget quiet(Widget part) => IgnorePointer(
      ignoring: inert,
      child: StateFade(
        on: inert,
        builder: (context, t, drawn) =>
            Opacity(opacity: lerpDouble(1, PendingDim.dim, t)!, child: drawn),
        child: part,
      ),
    );
    return SeesChat(
      chat: draft == null ? chat : draft.started,
      covered: full,
      child: CustomMultiChildLayout(
        delegate: ComposerUnder(),
        children: [
          // Its state full screen on a phone turned sideways, the composer
          // slides down out of sight as the thread's room takes its place,
          // and back up as the state comes back (L148); what it held stays
          // in its draft.
          // The chat under its header is the box's place, half of which it
          // grows to with the caret (polish.md, *4*).
          LayoutId(
            id: ComposerPart.composer,
            child: LaidOut(
              onLaidOut: (size) => onBoxLaidOut?.call(size),
              child: BoxPlace(
                child: _BoxFold(gone: full, inCard: inCard, child: foot),
              ),
            ),
          ),
          if (answered != null)
            LayoutId(id: ComposerPart.over, child: quiet(answered)),
          LayoutId(
            id: ComposerPart.above,
            child: draft == null ? thread : ThreadKeyboard(child: thread),
          ),
          if (tab != null) LayoutId(id: ComposerPart.staged, child: quiet(tab)),
        ],
      ),
    );
  }
}

/// A chat's box, [child], folding out of sight while it is [gone], and
/// opening again as it comes back: its state full screen on a phone turned
/// sideways (L148), or, while a field of a new chat's card has the focus
/// with the keyboard up, [inCard], as its model's search does as you type
/// in it, so that the card has the room over the keyboard, upright or
/// sideways (picker.md, *A new chat*; A262). What it held stays in its
/// draft. Only it hears the keyboard's steps, so that they build nothing
/// else (A178).
class _BoxFold extends StatelessWidget {
  const _BoxFold({
    required this.gone,
    required this.inCard,
    required this.child,
  });

  final bool gone;
  final ValueNotifier<bool> inCard;
  final Widget child;

  // The same pieces before its chat starts and after, so that its box
  // carries on as it was, the keyboard's focus too.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: inCard,
    builder: (context, typing, _) => Fold(
      cutsOpen: false,
      child: gone || (typing && MediaQuery.viewInsetsOf(context).bottom > 0)
          ? null
          : child,
    ),
  );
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
        borderRadius: BorderRadius.circular(Radii.round),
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
/// under it in the head's two rows ([over]; L188): none for a chat in no
/// project, which names none (design page 64, pin 6).
class _Name extends StatelessWidget {
  const _Name({required this.chat, required this.head, this.over = false});

  final ChatId chat;
  final HeadDraws head;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return _NameAndUnder(
      over: over,
      name: ChatNameWithIssues(
        chat: chat,
        head: head,
        style: _ChatHead._nameStyle.copyWith(color: palette.ink),
        // Muted until its agent titles it.
        untitled: palette.ink3,
      ),
      under: head.inNoProject
          ? null
          : ProjectLink(project: head.projectId, name: head.project),
    );
  }
}

/// A head's [name] and what names it further, [under]: its project, or
/// nothing. On one line, the name takes the room it needs and [under] the
/// rest, so a long project is cut short before the name is, and what
/// follows them comes right after; in the head's two rows ([over]; L188),
/// [under] stands under it, as on the phone.
class _NameAndUnder extends StatelessWidget {
  const _NameAndUnder({
    required this.over,
    required this.name,
    required this.under,
  });

  final bool over;
  final Widget name;
  final Widget? under;

  @override
  Widget build(BuildContext context) {
    final under = this.under;
    if (under == null) return name;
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
  const ProjectLink({super.key, required this.project, required this.name});

  /// Its project once the server placed it in one, and its [name], or its
  /// folder's before.
  final ProjectId? project;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final project = this.project;
    // While its project renames, the name it takes, then Renaming….
    Widget named(Color? color) => ChatProjectName(
      project: project,
      name: name,
      style: TextStyle(fontSize: FontSizes.s, color: color),
    );
    if (project == null) return named(palette.ink3);
    void open() => ref.read(railProvider.notifier).openProject(project);
    return TouchTarget.heard(
      child: Semantics(
        link: true,
        label: name,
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
                  named(Color.lerp(palette.ink3, palette.ink, t)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A member's name in its team, alone, as its row has it: its first prompt
/// or its transcript's title names nothing, and the team's name isn't the
/// app's to change, so no field renames it (L232). While its project
/// renames, Renaming… after it, as after a chat's project.
class _MemberName extends StatelessWidget {
  const _MemberName({required this.name, required this.project});

  final String name;
  final ProjectId? project;

  @override
  Widget build(BuildContext context) => RenamingAfter(
    project: project,
    style: TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink3),
    child: Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _ChatHead._nameStyle,
    ),
  );
}

/// A new chat's header after its avatar (the shell page, new): its name,
/// New chat and muted until you give one, which renames it as a chat's
/// does ([NewChatName]; L178), its project chip, and how it will be named,
/// until you name it, which gives way first in a narrow window
/// ([NameThenProject]).
class _NewChatHeader extends StatelessWidget {
  const _NewChatHeader({required this.draft});

  final NewChat draft;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const gap = NameThenProject.gap;
    return NameThenProject(
      draft: draft,
      name: NewChatName(
        draft: draft,
        style: TextStyle(
          fontSize: FontSizes.l,
          fontWeight: FontWeight.w600,
          color: palette.ink,
        ),
        untitled: palette.ink3,
      ),
      keeps: gap,
      after: draft.name == null
          ? Padding(
              padding: const EdgeInsets.only(left: gap),
              child: Text(
                'named after your first message',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            )
          : null,
    );
  }
}

/// A new chat's [name] in its head, then its project's chip, on the desktop
/// and the phone (phone.md, *New chat*; A820). A long name takes half the room
/// at the most, then the chip gives way, its project's name ending in …, and
/// then the name, so that the chip never runs over (A649). What stands [after]
/// the chip takes the rest, short of which the chip [keeps] some free.
///
/// Its chat started, [draft] is null, and the chip folds away as it fades
/// (motion.md), the chat's [name] taking its room. The head may have less room
/// by then, as ⋮ comes: the name keeps at least what it had, and the chip
/// folds in the rest.
class NameThenProject extends StatefulWidget {
  const NameThenProject({
    super.key,
    required this.draft,
    required this.name,
    this.large = false,
    this.keeps = 0,
    this.after,
  });

  final NewChat? draft;
  final Widget name;

  /// Whether its chip is at the phone's size ([NewChatProjectChip.large]).
  final bool large;

  final double keeps;
  final Widget? after;

  /// How far its chip stands after its name.
  static const gap = 10.0;

  @override
  State<NameThenProject> createState() => _NameThenProjectState();
}

class _NameThenProjectState extends State<NameThenProject> {
  final _name = GlobalKey();
  final _chip = GlobalKey();

  /// How wide its name and its chip stood as its chat started, which they go by
  /// as the chip folds.
  var _named = 0.0;
  var _stood = 0.0;

  @override
  void didUpdateWidget(NameThenProject oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.draft != null || oldWidget.draft == null) return;
    _named = _widthOf(_name);
    _stood = _widthOf(_chip);
  }

  static double _widthOf(GlobalKey key) =>
      switch (key.currentContext?.findRenderObject()) {
        final RenderBox box => box.size.width,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final NameThenProject(:draft, :name, :large, :keeps, :after) = widget;
    const gap = NameThenProject.gap;
    final least = draft == null
        ? 0.0
        : HeaderChip.leastWidthIn(
            context,
            NewChatProjectChip.labelOf(draft),
            leading: draft.inNoProject ? NewChatProjectChip.dot : null,
            large: large,
          );
    return LayoutBuilder(
      builder: (context, head) => Row(
        children: [
          // Beside its chip, the name takes its room first; once that goes,
          // what it leaves.
          Flexible(
            flex: draft == null ? 1 : 0,
            child: ConstrainedBox(
              key: _name,
              constraints: BoxConstraints(
                maxWidth: draft == null
                    ? double.infinity
                    : math.max(
                        0,
                        math.min(
                          head.maxWidth / 2,
                          head.maxWidth - least - gap - keeps,
                        ),
                      ),
              ),
              child: name,
            ),
          ),
          Flexible(
            flex: draft == null ? 0 : 1,
            child: LayoutBuilder(
              builder: (context, room) => Row(
                mainAxisSize: draft == null
                    ? MainAxisSize.min
                    : MainAxisSize.max,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: draft == null
                          ? math.min(
                              _stood,
                              math.max(0, head.maxWidth - _named),
                            )
                          : math.max(0, room.maxWidth - keeps),
                    ),
                    // Folding in less than it needs at its least, it's cut
                    // there, from its first frame.
                    child: ClipRect(
                      clipBehavior: draft == null ? Clip.hardEdge : Clip.none,
                      child: Fold(
                        key: _chip,
                        axis: Axis.horizontal,
                        corner: true,
                        fades: true,
                        cutsOpen: false,
                        child: draft == null
                            ? null
                            : LayoutBuilder(
                                builder: (context, room) => OverflowBox(
                                  alignment: AlignmentDirectional.centerStart,
                                  fit: OverflowBoxFit.deferToChild,
                                  minWidth: 0,
                                  maxWidth: math.max(
                                    least + gap,
                                    room.maxWidth,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: gap),
                                    child: NewChatProjectChip(
                                      draft: draft,
                                      large: large,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (after != null) Expanded(child: after),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A new chat's project chip (the shell page, new): the project it starts
/// in, or No project after no project's grey dot (design page 64, pin 3),
/// opening its menu. Its role and what it runs on are its card's, standing
/// in its chat area ([NewChatCard]; picker.md, *A new chat*; A262).
///
/// Its menu reads what it shows itself, so a choice shows in the frame it
/// is made, in the phone's sheet too, which comes again with its chip only
/// a frame later.
class NewChatProjectChip extends ConsumerWidget {
  const NewChatProjectChip({
    super.key,
    required this.draft,
    this.large = false,
  });

  final NewChat draft;

  /// Whether it stands at the phone's size, as in New chat's head there
  /// (design page 21, New chat; L128; A820).
  final bool large;

  /// How wide No project's dot is.
  static const dot = 7.0;

  /// What it says of [draft]: its project's name.
  static String labelOf(NewChat draft) => switch (draft) {
    NewChat(project: final project?) => project.name,
    NewChat(inNoProject: true) => 'No project',
    NewChat(:final folder) => projectOf(folder),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(newChatProvider.notifier);
    return Popover(
      anchor: (context, toggle) => HeaderChip(
        label: labelOf(draft),
        leading: draft.inNoProject
            ? const ProjectDot(ProjectPalette.noProject, size: dot)
            : null,
        large: large,
        onTap: toggle,
      ),
      panel: (context, close) => _ProjectMenu(
        onChosen: (project) {
          notifier.moveTo(project);
          close();
        },
        onNoProject: () {
          notifier.moveToNoProject();
          close();
        },
        onTyped: (folder) {
          notifier.moveToFolder(folder);
          close();
        },
      ),
    );
  }
}

/// The new chat's project chip's menu ([ProjectChoiceMenu]), with No project and
/// Another folder…: it reads what is chosen itself, which stays while the
/// menu goes with a chat that started.
class _ProjectMenu extends ConsumerStatefulWidget {
  const _ProjectMenu({
    required this.onChosen,
    required this.onNoProject,
    required this.onTyped,
  });

  /// Takes the project chosen.
  final ValueChanged<Project> onChosen;

  /// Takes No project, chosen.
  final VoidCallback onNoProject;

  /// Takes the folder whose path you typed.
  final ValueChanged<String> onTyped;

  @override
  ConsumerState<_ProjectMenu> createState() => _ProjectMenuState();
}

class _ProjectMenuState extends ConsumerState<_ProjectMenu> {
  ProjectId? _chosen;
  var _noProject = false;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(newChatProvider) case final draft?) {
      _chosen = draft.project?.id;
      _noProject = draft.inNoProject;
    }
    return ProjectChoiceMenu(
      chosen: _chosen,
      onChosen: widget.onChosen,
      noProject: _noProject,
      onNoProject: widget.onNoProject,
      onTyped: widget.onTyped,
    );
  }
}
