import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../shell/agent_card.dart';
import '../shell/chat_area.dart';
import '../shell/chat_name.dart';
import '../shell/chat_doors.dart';
import '../shell/chat_menu.dart';
import '../shell/new_chat.dart';
import '../shell/new_chat_face.dart';
import '../shell/project_rename.dart' show ChatProjectName, RenamingAfter;
import '../shell/state_strip.dart';
import '../shell/team.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/over_keyboard.dart';
import '../widgets/popover.dart';
import 'app_bar.dart';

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
class ChatScreen extends ConsumerWidget {
  const ChatScreen({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [ChatBody.known].
  final Object? known;

  final Chat chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = this.draft;
    final chats = draft == null
        ? ref.watch(chatsProvider).value ?? const <Chat>[]
        : const <Chat>[];
    final coordinator = switch (chat.coordinator) {
      final id? => chats.where((each) => each.id == id).firstOrNull,
      null => null,
    };
    final members = membersOf(chat, chats);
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
    final stateOpen = ref.watch(openStateProvider) == chat.id;
    final doors = draft == null
        ? chatDoorsOf(ref, chat.id, phone: true)
        : const <Widget>[];
    // From the desktop's width its doors and team stand on its app bar's
    // line, whatever its height; only the frame goes by its height too
    // (L122).
    final oneLine = FormFactor.wideOf(context);
    // Its state full screen, from the desktop's width alone: narrower, it
    // comes back, and stays back as the window widens again.
    final fullState = ref.watch(fullStateProvider) == chat.id;
    final full = oneLine && fullState;
    if (fullState && !oneLine) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) ref.read(fullStateProvider.notifier).leave();
      });
    }
    // The team's faces, which open its strip as a sheet.
    final team = draft == null && members.isNotEmpty
        ? Popover(
            anchor: (context, toggle) =>
                TeamButton(members: members, onTap: toggle, doors: true),
            panel: (context, close) =>
                _TeamSheet(coordinator: chat.id, onOpened: close),
          )
        : null;
    // A chat with neither a team nor a door has no doors row, and one on a
    // single line none either.
    final doorsRow =
        !oneLine && draft == null && (members.isNotEmpty || doors.isNotEmpty);
    final doorsHeight = doorsRow ? DoorsRow.height : 0.0;
    // On a single line, its title with its doors after it, their icons; its
    // title stands in it with none, so that it stays itself as its first
    // door comes.
    Widget onTheLine(Widget name) => oneLine
        ? NameAndDoors(gap: 2, phone: true, name: name, doors: doors)
        : name;
    final appBar = PhoneAppBar(
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        // On a single line, its team's faces before ⋮, as the
        // desktop head has them.
        if (oneLine && team != null) team,
        // Its menu, Pause among its items, none beside it (page
        // 21, phone/p1 A).
        if (draft == null) ChatMenuButton(chat: chat.id, appBar: true),
      ],
      title: Row(
        children: [
          // Its agent's, which opens its card as a sheet (picker.md, *It
          // lives with the agent*); a new chat's draws it another face
          // before its first message, its card standing in its chat area
          // (polish.md, *6*; A262).
          if (draft == null)
            AgentAvatar(chat: chat, ring: palette.page)
          else
            NewChatFace(draft: draft, ring: palette.page),
          const SizedBox(width: 10),
          Expanded(
            child: onTheLine(
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The chat's name renames it; a member's name in its
                  // team stays, alone: its first prompt or its
                  // transcript's title names nothing (L232).
                  if (draft == null && coordinator == null)
                    ChatNameWithIssues(
                      chat: chat,
                      style: title.copyWith(color: palette.ink),
                      // Muted until its agent titles it.
                      untitled: palette.ink3,
                    )
                  // A new chat's, which a tap names (L178).
                  else if (draft != null)
                    NewChatName(
                      draft: draft,
                      style: title.copyWith(color: palette.ink),
                      untitled: palette.ink3,
                    )
                  else if (coordinator != null)
                    // While its project renames, Renaming… after it, as
                    // after a chat's project.
                    RenamingAfter(
                      chat: chat,
                      style: under,
                      child: Text(
                        teamNameOf(chat, coordinator),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: title.copyWith(color: palette.ink),
                      ),
                    ),
                  // A new chat's project chip takes a row of its own
                  // under it (design page 21, New chat); a chat in no
                  // project names none (design page 64, pin 6).
                  if (draft == null && coordinator == null && !chat.inNoProject)
                    // While its project renames, the name it takes, then
                    // Renaming….
                    ChatProjectName(chat: chat, style: under),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    // Over a keyboard that leaves it less room than its app bar, its doors
    // and the state's strip, as on a phone turned sideways (L122), it keeps
    // them standing on the keyboard, its top going out of sight, as the
    // agent's screen does, and its body gives way under them. The keyboard's
    // steps lay it out again, and build none of it (A178).
    return OverKeyboard(
      least:
          (full ? 0 : PhoneAppBar.heightOf(context) + StateStrip.height) +
          doorsHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its state full screen, the app bar slides up out of sight, the
          // strip with it, and the state glides up to the screen's top;
          // they slide back down as the state comes back (motion.md, *The
          // state and the team strip*; L148).
          Fold(slides: true, child: full ? null : appBar),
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
              child: !doorsRow ? null : DoorsRow(team: team, doors: doors),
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
                      child: NewChatProjectChip(draft: draft, large: true),
                    ),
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
              child: Fold(
                slides: true,
                child: full
                    ? null
                    : StateStrip(chat: chat.id, team: chat.inTeam, rule: true),
              ),
            )
          else
            Container(height: 1, color: palette.line),
          Expanded(
            child: ChatBody(known: known, chat: chat, draft: draft),
          ),
        ],
      ),
    );
  }
}

/// The team's strip as the phone's sheet: a row per member, which opens its
/// chat over its coordinator's and closes the sheet. It reads the team
/// itself, so the rows follow it while it's open.
class _TeamSheet extends ConsumerWidget {
  const _TeamSheet({required this.coordinator, required this.onOpened});

  final ChatId coordinator;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((each) => each.id == coordinator).firstOrNull;
    return chat == null
        ? const MenuPanel(children: [])
        : _TeamSheetRows(
            coordinator: chat,
            members: membersOf(chat, chats),
            onOpened: onOpened,
          );
  }
}

/// The rows of [_TeamSheet], which say of each of [members] what the desktop's
/// strip does, but its units' dots ([useTeamRows]).
class _TeamSheetRows extends HookConsumerWidget {
  const _TeamSheetRows({
    required this.coordinator,
    required this.members,
    required this.onOpened,
  });

  final Chat coordinator;
  final List<Chat> members;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final rows = useTeamRows(
      context,
      ref,
      coordinator: coordinator,
      members: members,
    );
    return MenuPanel(
      children: [
        for (final member in members)
          StripRow(
            key: ValueKey(member.id),
            member: member,
            name: teamNameOf(member, coordinator),
            ground: palette.surface,
            waits: rows.waitsOf(teamNameOf(member, coordinator)),
            word: rows.word,
            onOpened: onOpened,
          ),
      ],
    );
  }
}
