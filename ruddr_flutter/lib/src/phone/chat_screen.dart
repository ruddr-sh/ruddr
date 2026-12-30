import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../shell/agent_card.dart';
import '../shell/box_first.dart';
import '../shell/chat_area.dart';
import '../shell/chat_name.dart';
import '../shell/chat_doors.dart';
import '../shell/chat_find_view.dart';
import '../shell/chat_draws.dart';
import '../shell/chat_menu.dart';
import '../shell/in_turn.dart';
import '../shell/new_chat.dart';
import '../shell/new_chat_face.dart';
import '../shell/project_rename.dart' show ChatProjectName, RenamingAfter;
import '../shell/state_strip.dart';
import '../shell/system_drops.dart' show DropArea;
import '../shell/team.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/fold.dart';
import '../widgets/head_ground.dart';
import '../widgets/least_height.dart' show GiveWay;
import '../widgets/own_layer.dart';
import '../widgets/over_keyboard.dart';
import '../widgets/menu_keys.dart' show MenuEntry;
import '../widgets/popover.dart';
import 'app_bar.dart';
import 'phone_page.dart' show PhoneRoute;

/// A chat pushed over Home (the shell page's phone, Chat): its app bar, with
/// ←, the chat's avatar, and its name over its project, muted; then its
/// thread and the composer as the desktop has them, at the phone's sizes,
/// standing on the keyboard when one is up. A new chat's app bar has New
/// chat, muted, over its chips, whose menus rise as sheets.
///
/// The app bar ends in the chat's ⋮, which holds Pause…, asking first, or
/// Resume once its agent paused, with the rest of its menu (page 21,
/// phone/p1 A; small-r4/p2 A). A
/// member's chat comes over its coordinator's, and its app bar has its
/// name in the team over its title, muted. Under the app bar, the chat's
/// doors take a row of their own: a coordinator's team's avatars at its
/// start, which open its team's strip as a sheet (the phone page's chat,
/// note 1), and Pages, Decisions and Threads at its end, each listing what
/// it holds on a screen of its own (navigation.md, *The phone*), each its
/// icon, its name in its tip and its count a badge on its corner, as the
/// desktop's are (L436). A chat with neither has no such row. From
/// [FormFactor.desktopFrom] wide, whatever its height, as on a phone
/// turned sideways, they stand on the app bar's line instead, in the
/// desktop head's order: its title over its project, then its doors, its
/// icons, then its team's faces, then ⋮ (the owner, 2026-11-15; L140). With the chat's state open
/// over its thread, Back closes it, and the next Back leaves the chat. Put
/// full screen from that width, the state takes the whole screen, the app
/// bar, the strip and the composer gone and the phone's bars hidden, until
/// its button again, Back, or the window narrowing brings it back
/// (state.md, *Today and Next on the phone*; L148).
///
/// Its app bar, its team's faces and its thread each read the chat, and
/// paint in a layer of their own, as on the desktop (A507).
class ChatScreen extends HookConsumerWidget {
  const ChatScreen({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [ChatBody.known].
  final Object? known;

  final ChatId chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = this.draft;
    // What you pick for a new chat ends as you send it: the sheets open over
    // the screen for it go then, as its chip and its card do. Any other
    // stands until you close it ([Popover]; A570).
    final unsent = draft != null && draft.starting == null;
    useValueChanged<bool, void>(unsent, (was, _) {
      if (!was) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Navigator.of(context).popUntil((route) => route is! PopupRoute);
      });
    });
    // A new chat's app bar is its draft's, until the window lists its chat.
    final listed = useDrawn(ref, headOf(chat));
    final head = draft == null ? listed : null;
    final theirs = useDrawn(ref, teamProvider(chat));
    final members = draft == null ? theirs ?? ChatIds.none : ChatIds.none;
    final inTeam =
        useDrawn(ref, drawnOf(chat, (chat) => (inTeam: chat.inTeam)))?.inTeam ??
        false;
    // The app bar's first line, and the muted one under it (`.ab-t`).
    const title = TextStyle(
      fontSize: _titleSize,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
    final under = TextStyle(
      fontSize: FontSizes.s,
      height: 1.25,
      color: palette.ink3,
    );
    final stateOpen = ref.watch(
      openStateProvider.select((open) => open == chat),
    );
    // At one its Find found, its head is Find's alone, with no doors nor
    // state under it (A550; design page 129's `#phone-at`).
    final found = useFoundInChat(ref, chat);
    // Its doors come after its rows and what they count ([DoorsTold]), as the
    // chat opens (A687).
    final doorsCome = useTurn(Part.head);
    final doors = draft == null && doorsCome
        ? chatDoorsOf(ref, chat, phone: true)
        : const <Widget>[];
    // From the desktop's width its doors and team stand on its app bar's
    // line, whatever its height; only the frame goes by its height too
    // (L122).
    final oneLine = FormFactor.wideOf(context);
    // Its state full screen, from the desktop's width alone: narrower, it
    // comes back, and stays back as the window widens again.
    final fullState = ref.watch(
      fullStateProvider.select((full) => full == chat),
    );
    final full = oneLine && fullState;
    if (fullState && !oneLine) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) ref.read(fullStateProvider.notifier).leave();
      });
    }
    // Whether its box takes all the room the keyboard leaves.
    final givesAll = useValueNotifier(false);
    final boxHasAll = useValueListenable(givesAll);
    // The team's faces, which open its strip as a sheet.
    final team = draft == null && members.isNotEmpty
        ? Popover(
            anchor: (context, toggle) =>
                TeamButton(members: members.ids, onTap: toggle, doors: true),
            panel: (context, close) =>
                _TeamSheet(coordinator: chat, onOpened: close),
          )
        : null;
    // A chat with neither a team nor a door has no doors row, and one on a
    // single line none either.
    final doorsRow =
        !oneLine &&
        !found &&
        draft == null &&
        (members.isNotEmpty || doors.isNotEmpty);
    // On a single line, its title with its doors after it, their icons; its
    // title stands in it with none, so that it stays itself as its first
    // door comes.
    Widget onTheLine(Widget name) {
      if (!oneLine) return name;
      const gap = 2.0;
      return NameAndDoors(
        chat: chat,
        gap: gap,
        phone: true,
        name: HeadTitleGap(
          gap: doors.isEmpty ? (draft == null ? PhoneAppBar.gap : 0) : gap,
          child: name,
        ),
        doors: doors,
      );
    }

    void back() => PhoneRoute.of(context).back();
    final appBar = PhoneAppBar(
      isHead: false,
      onBack: back,
      // With its state open, it closes that first.
      stays: stateOpen,
      actions: [
        // On a single line, its team's faces before ⋮, as the
        // desktop head has them.
        if (oneLine && team != null) team,
        // Its menu, Pause among its items, none beside it (page
        // 21, phone/p1 A).
        if (draft == null) ChatMenuButton(chat: chat, appBar: true),
      ],
      title: Row(
        children: [
          // Its agent's, which opens its card as a sheet (picker.md, *It
          // lives with the agent*); a new chat's draws it another face
          // before its first message, its card standing in its chat area
          // (polish.md, *6*; A262).
          Builder(
            builder: (context) => draft == null
                ? AgentAvatar(chat: chat, ring: HeadGround.of(context))
                : NewChatFace(draft: draft, ring: HeadGround.of(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: onTheLine(
              ScreenHeadLines(
                // The chat's name renames it; a member's name in its
                // team stays, alone: its first prompt or its
                // transcript's title names nothing (L232).
                title: ScreenHeading(
                  child: draft != null
                      // A new chat's, which a tap names (L178).
                      ? NewChatName(
                          draft: draft,
                          style: title.copyWith(color: palette.ink),
                          untitled: palette.ink3,
                        )
                      : head == null
                      ? const SizedBox.shrink()
                      : head.coordinator == null
                      ? ChatNameWithIssues(
                          chat: chat,
                          head: head,
                          style: title.copyWith(color: palette.ink),
                          // Muted until its agent titles it.
                          untitled: palette.ink3,
                        )
                      // While its project renames, Renaming… after it, as
                      // after a chat's project.
                      : RenamingAfter(
                          project: head.projectId,
                          style: under,
                          child: Text(
                            head.name,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: title.copyWith(color: palette.ink),
                          ),
                        ),
                ),
                // A new chat's project chip takes a row of its own
                // under it (design page 21, New chat); a chat in no
                // project names none (design page 64, pin 6).
                // While its project renames, the name it takes, then
                // Renaming….
                under:
                    head != null &&
                        head.coordinator == null &&
                        !head.inNoProject
                    ? ChatProjectName(
                        project: head.projectId,
                        name: head.project,
                        style: under,
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
    final top = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (found) ...[
          FoundInChatBar(
            chat: chat,
            builder: (words, steps) =>
                PhoneAppBar(onBack: back, title: words, actions: steps),
          ),
          const ScreenHeadRule(),
        ] else ...[
          // Its state full screen, the app bar slides up out of sight, the
          // strip with it, and the state glides up to the screen's top;
          // they slide back down as the state comes back (motion.md, *The
          // state and the team strip*; L148).
          ScreenHead(
            shown: !full,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Fold(
                  slides: true,
                  child: full ? null : OwnLayer(child: appBar),
                ),
                // Its doors in a row of their own: the team's faces at its
                // start, which open its team as a sheet, and Pages, Decisions and
                // Threads at its end, their icons (L436). It opens as a chat
                // gains its first door and
                // folds away as it loses its last, the thread gliding under it
                // (motion.md). On a single line, as the phone turns sideways, it
                // goes at once, as its doors move up onto the line, and comes
                // back at once as it turns upright.
                if (!oneLine)
                  Fold(
                    // Those it opens with stand there as they come.
                    key: ValueKey(doorsCome),
                    child: !doorsRow || !doorsCome
                        ? null
                        : ShowsWhole(
                            child: DoorsRow(
                              chat: chat,
                              team: team,
                              doors: doors,
                            ),
                          ),
                  ),
                // A new chat's project chip, the app's own at the phone's size, in
                // a row of its own 10 px under its name, over the thread's top
                // border (design page 21, New chat; L128), which folds away as its
                // chat starts (motion.md), its project under its name then.
                Fold(
                  child: draft == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(
                            ChatBody.phoneSide,
                            10,
                            ChatBody.phoneSide,
                            12,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: NewChatProjectChip(
                              draft: draft,
                              large: true,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
          // The chat's state under the app bar, which draws the thread's top
          // border, or that border alone (the quiet page's phone, Chat).
          // While it's open, Back closes it, as Back closes what's over a
          // screen, and the next Back leaves the chat; full screen, Back
          // first brings it back under the app bar, its strip with it.
          if (draft == null)
            PopScope(
              canPop: !stateOpen,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (full) {
                  ref.read(fullStateProvider.notifier).leave();
                } else {
                  ref.read(openStateProvider.notifier).close();
                }
              },
              // It stands under its doors, which come in turn.
              child: ShowsWhole(
                child: Fold(
                  slides: true,
                  child: full
                      ? null
                      : StateStrip(
                          chat: chat,
                          team: inTeam,
                          rule: const ScreenHeadRule(),
                        ),
                ),
              ),
            )
          else
            const ScreenHeadRule(),
        ],
        // What its doors count, before they come. Last, so that what's over it
        // stays as its draft starts.
        if (draft == null) ...[
          DoorsTold(chat: chat),
          BackgroundRises(chat: chat),
        ],
      ],
    );
    // Over a keyboard that leaves little, as on a phone turned sideways, its
    // thread gives way first, then its box's lines down to one, and then
    // all that stands over the thread, which slides out of sight, kept as it
    // was, until the keyboard goes (phone.md; A418): your words and Send
    // stand on the keyboard throughout ([BoxAtFoot]). Meanwhile, and where
    // you write in its head, the head keeps what room there is by its foot
    // (L122). The keyboard's steps lay it out again, and build none of it
    // (A178).
    final screen = OverKeyboard(
      child: GiveWay(
        top: Fold(slides: true, keeps: true, child: boxHasAll ? null : top),
        // The same thread whichever head stands over it.
        body: BoxFirst(
          givesAll: givesAll,
          child: OwnLayer(
            child: ChatBody(known: known, chat: chat, draft: draft),
          ),
        ),
        foot: const SizedBox.shrink(),
      ),
    );
    // What's dropped anywhere on it goes in its box, in a desktop's narrow
    // window (A541).
    return DropArea(child: screen);
  }
}

/// The team's strip as the phone's sheet: a row per member, which says of it
/// what the desktop's strip does, but its units' dots, opens its chat over its
/// coordinator's and closes the sheet. It reads who the members are, and each
/// row its own, so the rows follow the team while it's open; once the last
/// has gone, it shows them as it last did.
class _TeamSheet extends HookConsumerWidget {
  const _TeamSheet({required this.coordinator, required this.onOpened});

  final ChatId coordinator;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useDrawn(ref, teamProvider(coordinator)) ?? ChatIds.none;
    final members = useAsItStood(now, leaving: now.isEmpty);
    return TeamWordsColumn(
      coordinator: coordinator,
      child: MenuPanel(
        children: [
          for (final member in members.ids)
            // A layer of its own, so that one that changes paints alone.
            OwnLayer(
              key: ValueKey(member),
              child: Consumer(
                builder: (context, ref, _) {
                  final row = StripRow(
                    member: member,
                    coordinator: coordinator,
                    ground: palette.surface,
                    onOpened: onOpened,
                  );
                  return MenuEntry(
                    label: ref.watch(
                      stripDrawsProvider((
                        member: member,
                        coordinator: coordinator,
                      )).select((draws) => draws?.name ?? ''),
                    ),
                    onPress: () => row.open(ref),
                    child: row,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
