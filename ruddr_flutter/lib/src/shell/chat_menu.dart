import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart' show AgentPage, PageId;
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../phone/phone_shell.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/toast.dart';
import '../widgets/touch_target.dart';
import '../widgets/zoom.dart';
import '../widgets/tip.dart';
import 'call_toast.dart';
import 'chat_list.dart';
import 'chat_threads.dart' show newThreadAskProvider;
import 'live_terminal.dart' show hasLiveTerminal;
import 'decisions_state.dart' show sidePanelProvider;
import 'open_chat.dart';
import 'pause.dart';
import 'menu_toast.dart';
import 'review_state.dart' show reviewPlaceProvider;
import 'role_menu.dart';
import 'roles_view.dart';
import 'save_template.dart';
import 'status_bar.dart';
import 'team.dart';
import 'time.dart';
import 'web_page_pane.dart' show LiveNewPage, liveNewPageProvider;
import 'window_keys.dart' show Keys;

// A chat's menu and what it does (agents.md, *A chat's menu*; design page
// 17): New thread, Rename, Role… with its menu and toast, Start fresh with
// its toast, Pause, Archive and Delete with its sheet, and the archived
// chats at the list's foot, each with Reopen.

/// Asks a chat's name to open as its field, as Rename in its menu does: the
/// chat, until its name in its header takes the ask ([ChatName]).
final renameAskProvider = NotifierProvider<RenameAsk, ChatId?>(RenameAsk.new);

class RenameAsk extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Asks [chat]'s name to open as its field.
  void ask(ChatId chat) => state = chat;

  /// [chat]'s name took the ask.
  void taken(ChatId chat) {
    if (state == chat) state = null;
  }
}

/// The chat whose Start fresh's toast shows, while it does, with how many
/// times one has, so that another fresh start shows its own.
final freshToastProvider =
    NotifierProvider<FreshToast, ({ChatId chat, int shown})?>(FreshToast.new);

class FreshToast extends Notifier<({ChatId chat, int shown})?> {
  var _shown = 0;

  @override
  ({ChatId chat, int shown})? build() => null;

  /// Shows [chat]'s toast.
  void show(ChatId chat) => state = (chat: chat, shown: ++_shown);

  /// Takes [chat]'s toast down, if it shows.
  void hide(ChatId chat) {
    if (state?.chat == chat) state = null;
  }
}

/// What a chat's menu asks of the server, each refusal reported.
final chatActionsProvider = Provider<ChatActions>(ChatActions.new);

class ChatActions {
  ChatActions(this._ref);

  final Ref _ref;

  /// A new session in [chat], its name, face, place and role kept; its
  /// toast shows once the server has started it.
  void startFresh(ChatId chat) => _ask(
    (backend) => backend.startFresh(chat),
    'while starting a chat fresh',
    then: () => _ref.read(freshToastProvider.notifier).show(chat),
  );

  /// Takes [chat]'s latest Start fresh back, its earlier session resuming,
  /// and its toast down.
  void undoFresh(ChatId chat) {
    _ref.read(freshToastProvider.notifier).hide(chat);
    _ask(
      (backend) => backend.undoFresh(chat),
      "while undoing a chat's fresh start",
    );
  }

  /// Archives [chat], its agent paused, a coordinator's members with it.
  void archive(ChatId chat) =>
      _ask((backend) => backend.archive(chat), 'while archiving a chat');

  /// Reopens archived [chat], resuming its session.
  void reopen(ChatId chat) =>
      _ask((backend) => backend.reopen(chat), 'while reopening a chat');

  /// Has Ruddr forget [chat], a coordinator's members with it.
  void delete(ChatId chat) =>
      _ask((backend) => backend.deleteChat(chat), 'while deleting a chat');

  /// New thread (threads.md, *Threads is the chat's third door*; L162):
  /// shows [chat], then its Threads at the list, as its door opens it, the
  /// box at the foot asked to take the cursor; on the phone, the chat's
  /// threads screen. With no thread yet, the list is empty over the box.
  void newThread(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(sidePanelProvider.notifier).listThreads(chat);
    _ref.read(newThreadAskProvider.notifier).ask(chat);
  }

  /// New page (design page 23, Menus): shows [chat], then asks for a new
  /// page in it, as Ctrl+T there and + in the head of its Pages do
  /// ([LiveNewPage.ask]).
  void newPage(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(liveNewPageProvider.notifier).ask(chat);
  }

  /// Review its work (A101, A116; review.md, *Round 3*): opens the review
  /// of [chat]'s work in its Pages, beside the chat, the chat shown first;
  /// on the phone over it. One the server refuses, as a chat whose folders
  /// hold no change of its own yet, says why in the menu's toast, in the
  /// server's words.
  void review(ChatId chat) => _openReview(chat);

  /// Terminal (A124; shell.md, *The agent's live terminal*): shows
  /// [chat], then its agent's live terminal in its thread's place, as Open
  /// screen on an Allow?'s card does, on both devices.
  void terminal(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(openScreenProvider.notifier).open(chat);
  }

  /// Review on a unit's card in the state strip (A117; review.md, *Round
  /// 3*, a team's work): opens coordinator [chat]'s team's review, given
  /// the window on the desktop, over the chat on the phone, on unit
  /// [unit]'s row, its files in the code, as Review its work opens the
  /// chat's.
  void reviewUnit(ChatId chat, String unit) => _openReview(chat, unit: unit);

  /// Opens the review of [chat]'s work, the chat shown first: beside it,
  /// or given the window on [unit]'s row; one the server refuses says why
  /// in the menu's toast.
  void _openReview(ChatId chat, {String? unit}) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _reviewIn(
      chat,
      expand: unit != null,
      unit: unit,
      open: (backend) => backend.openReview(chat),
      doing: "while opening a chat's review",
    );
  }

  /// Opens a review of [chat]'s, the one [open] gives, in the panel it's
  /// asked in, the chat's or Code's: its place there says it's on its way
  /// meanwhile, given the window first when [expand], as the opening's
  /// own request (A132). Its answer lands in that panel, shown or not, as
  /// wide as it is then, on [unit]'s row when given; one the server refuses
  /// says why in the menu's toast. Once its panel closed, or a page, a web
  /// page or another review took its place, or a Back left it, its answer,
  /// a refusal too, lands nowhere.
  void _reviewIn(
    ChatId chat, {
    required bool expand,
    String? unit,
    required Future<PageId> Function(Backend backend) open,
    required String doing,
  }) {
    final toast = _ref.read(menuToastProvider.notifier);
    final asked = _ref
        .read(sidePanelProvider.notifier)
        .reviewOnItsWay(chat, expand: expand);
    bool lands({PageId? page}) =>
        _ref.read(sidePanelProvider.notifier).reviewLands(asked, page: page);
    _ask((backend) async {
      final PageId page;
      try {
        page = await open(backend);
      } on Refused catch (refusal) {
        if (!lands()) return;
        final name = _chatIn(_ref.read(chatsProvider).value, chat)?.name;
        toast.show(
          'No review of ${name ?? 'this chat'} yet',
          line: refusal.reason,
        );
        return;
      } on Object {
        lands();
        rethrow;
      }
      // Its row, which says it's a review, comes with the pages' list.
      await _listed(page);
      if (!lands(page: page)) return;
      if (unit != null) {
        _ref.read(reviewPlaceProvider(page).notifier).showUnit(unit);
      }
    }, doing);
  }

  /// Role… (A119): gives [chat] [role], a role's name or null for none,
  /// and says so in the menu's toast once the server has it: that the chat
  /// takes it at its next idle moment, or as it resumes when paused; that
  /// it stays in its own, picked again; or that it keeps its role, and why
  /// the server refused, in its words. A member goes by its team's name for
  /// it, as Start fresh's toast names it.
  void setRole(ChatId chat, String? role) {
    final chats = _ref.read(chatsProvider).value;
    final row = _chatIn(chats, chat);
    if (row == null) return;
    final coordinator = switch (row.coordinator) {
      final id? => _chatIn(chats, id),
      null => null,
    };
    final name = teamNameOf(row, coordinator);
    final toast = _ref.read(menuToastProvider.notifier);
    _ask((backend) async {
      try {
        await backend.setRole(chat, role);
      } on Refused catch (refusal) {
        toast.show(
          row.role == null
              ? '$name stays with no role'
              : '$name keeps its role',
          line: refusal.reason,
        );
        return;
      }
      if (role == row.role) {
        toast.show(
          role == null
              ? '$name stays with no role'
              : '$name stays in ${Role.labelOf(role)}',
        );
        return;
      }
      toast.show(
        '$name takes ${role == null ? 'no role' : Role.labelOf(role)}',
        line: row.paused
            ? 'As it resumes, on its own session.'
            : 'At its next idle moment, on its own session.',
      );
    }, 'while giving a chat a role');
  }

  /// A row of a project's Code (A115; review.md, *Round 3*): opens its
  /// review given the window, in Code's own panel, whose ‹ comes back to
  /// Code ([pagesBackToView]): [page], once one is open, else the review of
  /// [chat]'s work, which the server opens; one it refuses says why in the
  /// menu's toast, as Review's does. Its answer lands in Code's panel,
  /// Code shown or not, unless that panel closed, or a later row's opening
  /// or a page took its place ([_reviewIn]): the last one asked for stays,
  /// whichever the server answers first.
  void reviewWork(ChatId chat, {PageId? page}) => _reviewIn(
    chat,
    expand: true,
    open: (backend) async => page ?? await backend.openReview(chat),
    doing: "while opening a work's review",
  );

  /// Writes coordinator [chat]'s team as team template [name] in [place];
  /// Roles and teams, while it shows, lists it once it's written, and New
  /// team's From as it opens.
  void saveAsTemplate(ChatId chat, String name, TemplatePlace place) => _ask(
    (backend) => backend.saveTeamFrom(chat, name, place),
    'while saving a team as a template',
    then: () => _ref.read(rolesViewProvider.notifier).reread(),
  );

  /// Once the pages' list holds [page], at most 5 s on.
  Future<void> _listed(PageId page) async {
    bool holds(AsyncValue<List<AgentPage>> pages) =>
        pages.value?.any((each) => each.id == page) ?? false;
    if (holds(_ref.read(agentPagesProvider))) return;
    final listed = Completer<void>();
    final listening = _ref.listen(agentPagesProvider, (_, pages) {
      if (holds(pages) && !listed.isCompleted) listed.complete();
    });
    try {
      await listed.future.timeout(const Duration(seconds: 5), onTimeout: () {});
    } finally {
      listening.close();
    }
  }

  void _ask(
    Future<void> Function(Backend backend) call,
    String doing, {
    VoidCallback? then,
  }) => unawaited(
    call(_ref.read(backendProvider)).then(
      (_) => then?.call(),
      onError: (Object error, StackTrace stack) => FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      ),
    ),
  );
}

/// [chat] among [chats], when it is there.
Chat? _chatIn(List<Chat>? chats, ChatId chat) =>
    chats?.where((each) => each.id == chat).firstOrNull;

/// A chat's menu (design page 17's `.menu.row`; agents.md, *A chat's
/// menu*; design page 23, Menus), from its row, its header and the phone's
/// ⋮ alike, the same items in the same groups on both devices
/// ([menuGroups]; navigation.md, *Doors, menus and keys*, rule 2): New
/// thread (threads.md, L162), New page, Rename, Role…, which opens its
/// menu ([onRole]; A119), Save as a template… for a coordinator with
/// members, which asks in its sheet ([onSaveAsTemplate]), Start fresh,
/// Review its work (A116), Terminal while its agent has one (A124), Pause
/// or Resume as its header's Pause offers them, then under a line Archive,
/// and Delete… in red, which
/// asks in Delete's sheet first ([onDelete]). An archived chat's holds
/// Reopen and Delete… (the Overview's `.arm`). Each item closes it. On the
/// phone's sheet the chat's name and its project title it (design page 21,
/// A menu; L128). It reads the chat itself, as the phone's sheet comes a
/// frame after the control that opened it.
class ChatMenuPanel extends ConsumerWidget {
  const ChatMenuPanel({
    super.key,
    required this.chat,
    required this.close,
    required this.onDelete,
    required this.onSaveAsTemplate,
    required this.onRole,
  });

  final ChatId chat;
  final VoidCallback close;

  /// Opens Delete's sheet.
  final VoidCallback onDelete;

  /// Opens Role…'s menu.
  final VoidCallback onRole;

  /// Opens Save as a template's sheet.
  final VoidCallback onSaveAsTemplate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(
      chatsProvider.select((chats) => _chatIn(chats.value, this.chat)),
    );
    final saves = ref.watch(
      chatsProvider.select(
        (chats) => switch (_chatIn(chats.value, this.chat)) {
          final chat? => savesAsTemplate(chat, chats.value!),
          null => false,
        },
      ),
    );
    if (chat == null) return const MenuPanel(children: []);
    final actions = ref.read(chatActionsProvider);
    final rename = ref.read(renameAskProvider.notifier);
    final opening = ref.read(openChatIdProvider.notifier);
    final pauses = ref.read(keptPausesProvider.notifier);
    final asked = ref.watch(keptPausesProvider.select((kept) => kept[chat.id]));
    VoidCallback then(VoidCallback does) => () {
      close();
      does();
    };
    // On the phone's sheet, its name over its items, its project under it
    // (design page 21, A menu).
    final title = SheetTitle(title: Text(chat.name), under: chat.project);
    final delete = MenuItem(
      glyph: Glyphs.trash,
      label: 'Delete…',
      negative: true,
      onTap: then(onDelete),
    );
    if (chat.archived) {
      return MenuPanel(
        sheetTitle: title,
        children: [
          MenuItem(
            glyph: Glyphs.archive,
            label: 'Reopen',
            onTap: then(() => actions.reopen(chat.id)),
          ),
          const MenuDivider(),
          delete,
        ],
      );
    }
    final pause = switch (pauseOfferOf(chat, asked)) {
      PauseOffer.pause => MenuItem(
        glyph: Glyphs.pause,
        label: 'Pause',
        onTap: then(() => pauses.pause(chat.id)),
      ),
      PauseOffer.resume => MenuItem(
        glyph: Glyphs.resume,
        label: 'Resume',
        onTap: then(() => pauses.resume(chat.id)),
      ),
      PauseOffer.pausing => const MenuItem(
        glyph: Glyphs.pause,
        label: 'Pausing',
      ),
      PauseOffer.resuming => const MenuItem(
        glyph: Glyphs.resume,
        label: 'Resuming',
      ),
      PauseOffer.none => null,
    };
    // Its items in their groups, one list for every way it opens, on both
    // devices (design page 23, Menus and The phone).
    final made = [
      MenuItem(
        glyph: Glyphs.thread,
        label: 'New thread',
        onTap: then(() => actions.newThread(chat.id)),
      ),
      MenuItem(
        glyph: Glyphs.web,
        label: 'New page',
        keys: Keys.newPage,
        onTap: then(() => actions.newPage(chat.id)),
      ),
      MenuItem(
        glyph: Glyphs.rename,
        label: 'Rename',
        keys: Keys.rename,
        onTap: then(() {
          // It shows the chat first, whose header's name takes the ask:
          // from its row, opening it, and from behind a project's view or
          // its agent's screen, which leave it, as opening it does.
          opening.open(chat.id);
          rename.ask(chat.id);
        }),
      ),
      MenuItem(glyph: Glyphs.role, label: 'Role…', onTap: then(onRole)),
      if (saves)
        MenuItem(
          glyph: Glyphs.role,
          label: 'Save as a template…',
          onTap: then(onSaveAsTemplate),
        ),
      MenuItem(
        glyph: Glyphs.fresh,
        label: 'Start fresh',
        onTap: then(() => actions.startFresh(chat.id)),
      ),
      // The review of its work, on both devices (A101, A116).
      MenuItem(
        glyph: Glyphs.review,
        label: 'Review its work',
        onTap: then(() => actions.review(chat.id)),
      ),
      // Its agent's live terminal, while it has one (A124).
      if (hasLiveTerminal(chat))
        MenuItem(
          glyph: Glyphs.terminal,
          label: 'Terminal',
          keys: Keys.terminal,
          onTap: then(() => actions.terminal(chat.id)),
        ),
      ?pause,
    ];
    final archive = MenuItem(
      glyph: Glyphs.archive,
      label: 'Archive',
      onTap: then(() => actions.archive(chat.id)),
    );
    return MenuPanel(
      sheetTitle: title,
      children: menuGroups([
        made,
        [archive, delete],
      ]),
    );
  }
}

/// A chat's one menu ([ChatMenuPanel]; navigation.md, *Doors, menus and
/// keys*, rule 2), with the sheets its Delete… and Save as a template…
/// open, growing from where it stands, and Role…'s menu, where it stood
/// ([ChatRolePopover]): opened by [anchor]'s toggle, as its header's ⋯ and
/// the phone's ⋮ open it, or with none, under the pointer as [openOn]
/// changes, as a right-click on its row does. It tells [onOpen] while it,
/// Role…'s menu or one of its sheets shows, as the row keeps its ground
/// then.
class ChatMenu extends HookWidget {
  const ChatMenu({
    super.key,
    required this.chat,
    this.anchor,
    this.openOn,
    this.onOpen,
  });

  final ChatId chat;
  final Widget Function(BuildContext context, VoidCallback toggle)? anchor;
  final Object? openOn;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    final deleting = useState(0);
    final saving = useState(0);
    final roleAsks = useMemoized(PopoverAsks.new);
    useEffect(() => roleAsks.dispose, [roleAsks]);
    final menu = useRef(false);
    final sheet = useRef(false);
    final template = useRef(false);
    final roles = useRef(false);
    void told() => onOpen?.call(
      menu.value || sheet.value || template.value || roles.value,
    );
    final anchor = this.anchor;
    final chatMenu = Popover(
      toEnd: anchor != null,
      gap: anchor != null ? 6 : 0,
      openOn: openOn,
      onOpen: (open) {
        menu.value = open;
        told();
      },
      anchor: anchor ?? (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) => ChatMenuPanel(
        chat: chat,
        close: close,
        onDelete: () => deleting.value++,
        onSaveAsTemplate: () => saving.value++,
        onRole: roleAsks.ask,
      ),
    );
    final roleMenu = ChatRolePopover(
      chat: chat,
      asks: roleAsks,
      over: anchor != null,
      onOpen: (open) {
        roles.value = open;
        told();
      },
    );
    final parts = [
      // Over its anchor's place, so that it opens as the chat's menu does.
      if (anchor != null)
        Stack(
          children: [
            chatMenu,
            Positioned.fill(child: IgnorePointer(child: roleMenu)),
          ],
        )
      else ...[
        chatMenu,
        roleMenu,
      ],
      DeleteSheetPopover(
        chat: chat,
        asked: deleting.value,
        onOpen: (open) {
          sheet.value = open;
          told();
        },
      ),
      SaveTemplatePopover(
        chat: chat,
        asked: saving.value,
        onOpen: (open) {
          template.value = open;
          told();
        },
      ),
    ];
    return anchor != null
        ? Row(mainAxisSize: MainAxisSize.min, children: parts)
        : Stack(clipBehavior: Clip.none, children: parts);
  }
}

/// ⋯ at a chat's header's end, and ⋮ in the phone's app bar ([appBar]),
/// which opens its menu under it, its end on the button's, or the phone's
/// sheet ([ChatMenu]); Delete… in it opens Delete's sheet, growing from the
/// button.
class ChatMenuButton extends StatelessWidget {
  const ChatMenuButton({super.key, required this.chat, this.appBar = false});

  final ChatId chat;

  /// Whether it is in the phone's app bar, at the bar's buttons' size.
  final bool appBar;

  @override
  Widget build(BuildContext context) => ChatMenu(
    chat: chat,
    anchor: (context, toggle) => Tip(
      tip: 'More',
      child: IconButtonGhost(
        glyph: Glyphs.more,
        label: 'More',
        small: !appBar,
        onPressed: toggle,
      ),
    ),
  );
}

/// Role…'s menu ([ChatRoleMenu]), opening as [asks] asks where the
/// chat's menu stood, at once, its end state the next frame under reduced
/// motion: [over] the chat's ⋯, filling its place, its end on the ⋯'s
/// end, as that one opens it, or under the pointer, taking no room, as a
/// right-click on its row opens it; on the phone, a sheet of its own.
/// Its menu stays the same while its chat does, so that the chat's other
/// changes, which build the chat's ⋯ again, build none of it.
class ChatRolePopover extends HookWidget {
  const ChatRolePopover({
    super.key,
    required this.chat,
    required this.asks,
    required this.over,
    this.onOpen,
  });

  final ChatId chat;
  final PopoverAsks asks;
  final bool over;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    final kept = useRef<ChatRoleMenu?>(null);
    return Popover(
      toEnd: over,
      gap: over ? 6 : 0,
      asks: asks,
      onOpen: onOpen,
      anchor: (context, toggle) =>
          over ? const SizedBox.expand() : const SizedBox.shrink(),
      panel: (context, close) => switch (kept.value) {
        final menu? when menu.chat == chat && menu.close == close => menu,
        _ => kept.value = ChatRoleMenu(chat: chat, close: close),
      },
    );
  }
}

/// Role…'s menu (A119), New chat's role list ([RoleMenuPanel]) with No
/// role at its head, then a line, then the roles New chat offers in the
/// chat's project ([rolesToTake]), Coordinator first while the server has
/// it, each by its label, the chat's role marked. A pick closes it and
/// gives the chat that role ([ChatActions.setRole]). It reads the chat's
/// name, project and role and its roles itself, those that come while it's
/// open opening in place; Role titles the phone's sheet, over the chat's
/// name. Unread, as while the server can't be reached, it offers No role
/// alone.
class ChatRoleMenu extends HookConsumerWidget {
  const ChatRoleMenu({super.key, required this.chat, required this.close});

  final ChatId chat;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What of the chat it shows, so that nothing else of it builds it
    // again.
    final row = ref.watch(
      chatsProvider.select(
        (chats) => switch (_chatIn(chats.value, chat)) {
          final row? => (
            name: row.name,
            project: row.projectId,
            role: row.role,
          ),
          null => null,
        },
      ),
    );
    final project = row?.project;
    final reading = useMemoized(() => _rolesIn(ref, project), [project]);
    final roles = useFuture(reading).data ?? const <Role>[];
    if (row == null) return const MenuPanel(children: []);
    return RoleMenuPanel(
      roles: roles,
      chosen: row.role,
      noRoleFirst: true,
      sheetTitle: SheetTitle(title: const Text('Role'), under: row.name),
      onChosen: (role) {
        close();
        ref.read(chatActionsProvider).setRole(chat, role);
      },
    );
  }

  /// The roles a chat can take in [project], as New chat reads them once
  /// what Roles and teams wrote has landed; none while the server can't be
  /// reached.
  static Future<List<Role>> _rolesIn(WidgetRef ref, ProjectId? project) async {
    final backend = ref.read(backendProvider);
    final landed = ref.read(rolesViewProvider.notifier).landed;
    try {
      await landed;
      return rolesToTake(await backend.roles(project: project));
    } catch (_) {
      return const [];
    }
  }
}

/// Delete's sheet, opening as [asked] changes from where it stands, which
/// takes no room.
class DeleteSheetPopover extends StatelessWidget {
  const DeleteSheetPopover({
    super.key,
    required this.chat,
    required this.asked,
    this.onOpen,
  });

  final ChatId chat;
  final int asked;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) => Popover(
    sheetWidth: DeleteSheet.width,
    openOn: asked,
    onOpen: onOpen,
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => DeleteSheet(chat: chat, close: close),
  );
}

/// Delete's sheet (design page 17, delete; agents.md, *Delete*): what
/// Ruddr forgets of the chat, and a coordinator's members with it, what
/// stays with its project, and that its sessions stay their agents', where
/// Bring in finds them; Cancel, and Delete on the negative, which forgets
/// it. It reads the chat itself, and closes once the chat is gone.
class DeleteSheet extends ConsumerWidget {
  const DeleteSheet({super.key, required this.chat, required this.close});

  final ChatId chat;
  final VoidCallback close;

  /// How wide it is over the window, as drawn.
  static const width = 520.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = ref.watch(chatsProvider).value;
    final chat = _chatIn(chats, this.chat);
    if (chat == null) return const SizedBox.shrink();
    final members = membersOf(chat, chats ?? const []);
    final phone = Popover.inSheet(context);
    final whose = switch ({
      chat.kind,
      for (final member in members) member.kind,
    }) {
      final kinds when kinds.length > 1 => "Claude's and Codex's",
      final kinds => "${kinds.single.label}'s",
    };
    final (forgets, stays) = members.isEmpty
        ? (
            'Ruddr forgets the chat: its messages here, its name and its '
                'avatar. Its pages and decisions stay with ${chat.project}.',
            'Its session stays $whose, where it ran, and Bring in can find '
                'it again.',
          )
        : (
            'Ruddr forgets the chat and '
                '${members.length == 1 ? 'its member' : 'its ${members.length} members'}: '
                'their messages here, their names and their avatars. Their '
                'pages and decisions stay with ${chat.project}.',
            'Their sessions stay $whose, where they ran, and Bring in can '
                'find them again.',
          );
    final lead = TextStyle(
      fontSize: FontSizes.s,
      height: 1.5,
      color: palette.ink3,
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: Glyphs.trash, title: 'Delete ${chat.name}?'),
          Text(forgets, style: lead),
          Text(stays, style: lead),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                Button(
                  label: 'Delete',
                  look: ButtonLook.negative,
                  tall: phone,
                  onPressed: () {
                    close();
                    ref.read(chatActionsProvider).delete(chat.id);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The toast of a chat started fresh (design page 17, fresh): that it did,
/// that its earlier session stays its agent's, and Undo, which takes the
/// fresh start back, its earlier session resuming. At the window's foot, at
/// its end, over the status bar, as drawn; on the phone where a call's
/// stands, under the app bar. It rises in and fades out as a call's does,
/// after as long.
class FreshToastLayer extends ConsumerWidget {
  const FreshToastLayer({super.key});

  /// Its room from the window's end and from the status bar, as drawn.
  static const margin = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final fresh = ref.watch(freshToastProvider);
    final chats = ref.watch(chatsProvider).value;
    final chat = fresh == null ? null : _chatIn(chats, fresh.chat);
    final coordinator = switch (chat?.coordinator) {
      final id? => _chatIn(chats, id),
      null => null,
    };
    final showing = chat == null ? null : ValueKey(('fresh', fresh!.shown));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: switch (chat) {
        final chat? => ToastStay(
          key: showing,
          shown: fresh!.shown,
          onGone: () => ref.read(freshToastProvider.notifier).hide(chat.id),
          child: ToastFrame(
            child: ToastBody(
              head: Text(
                '${teamNameOf(chat, coordinator)} started fresh',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              line: Text(
                "Its earlier session stays ${chat.kind.label}'s.",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
              ),
              action: 'Undo',
              onOpen: () => ref.read(chatActionsProvider).undoFresh(chat.id),
            ),
          ),
        ),
        null => const SizedBox.shrink(),
      },
    );
    return placedAtFoot(context, ref, toast);
  }

  /// [toast], a toast of something you just did, where Start fresh's
  /// stands: at the window's foot, at its end, over the status bar, as
  /// drawn; on the phone where a call's stands, under the app bar. A deleted
  /// note's stands there too (L133).
  static Widget placedAtFoot(
    BuildContext context,
    WidgetRef ref,
    Widget toast,
  ) {
    if (FormFactor.of(context) == FormFactor.phone) {
      return Positioned(
        top: phoneToastTop(context, ref),
        left: CallToastLayer.phoneMargin,
        right: CallToastLayer.phoneMargin,
        child: Zoom(factor: PhoneShell.zoom, child: toast),
      );
    }
    return Positioned(
      right: margin,
      bottom: StatusBar.height + margin,
      width: ToastFrame.width + 2 * ToastFrame.line,
      child: toast,
    );
  }
}

/// What an archived chat holds at its foot in place of the composer
/// (design page 17's `.arch-bar`): when it was archived, that Reopen
/// resumes its session where it stopped, a coordinator's with its members',
/// and Reopen.
class ArchivedBar extends HookConsumerWidget {
  const ArchivedBar({super.key, required this.chat});

  final Chat chat;

  /// How wide it is at the most, as the thread's column.
  static const _most = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    final at = chat.archivedAt ?? now;
    final team = chat.members.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(phone ? 12 : 24, 0, phone ? 12 : 24, 14),
      // As tall as it is, the thread taking the rest above it.
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _most),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              spacing: 12,
              children: [
                Glyph(Glyphs.archive, size: 14, color: palette.ink3),
                Expanded(
                  child: Text(
                    'Archived ${archivedAgoLabel(at, now)}. Reopen resumes '
                    '${team ? 'their sessions where they' : 'its session where it'} '
                    'stopped.',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
                Button(
                  label: 'Reopen',
                  look: ButtonLook.primary,
                  tall: phone,
                  onPressed: () =>
                      ref.read(chatActionsProvider).reopen(chat.id),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The archived chats at the list's foot (design page 17, archived;
/// agents.md, *Archived chats wait at the list's foot*): Archived and how
/// many, which a click opens downward, the latest archived first, each a
/// row as the list's, its avatar dimmed as a paused one's, with when it was
/// archived, and folds back up. The open chat's row is selected, the
/// selection gliding to it. A chat archived opens in at its place, one
/// reopened or deleted folds away, and none archived, it folds away whole.
/// In Projects, it holds the open [project]'s, their rows without its name
/// as the list's are, and folds back up as another project opens, or Chats
/// does (the owner, 2026-11-15, L143).
class ArchivedChats extends HookConsumerWidget {
  const ArchivedChats({super.key, required this.chats, this.project});

  /// The chats the list shows, members among them: every one in Chats, the
  /// open project's in Projects.
  final List<Chat> chats;

  /// The project open in Projects, whose chats [chats] are; null in Chats.
  final ProjectId? project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The list it was opened in, so that another's starts folded.
    final openIn = useState<({ProjectId? project})?>(null);
    final open = openIn.value == (project: project);
    final openChat = ref.watch(openChatIdProvider);
    final archived = [
      for (final chat in listedChats(chats))
        if (chat.archivedAt != null) chat,
    ]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    final selected = archived.where((chat) => chat.id == openChat).firstOrNull;
    return Fold(
      fades: true,
      child: archived.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ArchivedFoot(
                  count: archived.length,
                  open: open,
                  onTap: () => openIn.value = open ? null : (project: project),
                ),
                Fold(
                  child: open
                      ? GlideColumn(
                          gap: Sizes.of(context).rowsGap,
                          selected: selected == null
                              ? null
                              : ValueKey(selected.id),
                          selection: const RowSelection(),
                          children: [
                            for (final chat in archived)
                              ChatRow(
                                key: ValueKey(chat.id),
                                chat: chat,
                                selected: chat.id == selected?.id,
                                showsProject: project == null,
                              ),
                          ],
                        )
                      : null,
                ),
              ],
            ),
    );
  }
}

/// The archived chats' foot (design page 17's `.lfoot`): the archive's
/// icon, Archived, and how many at its end, then a chevron down while it is
/// [open], its words in the second ink then; on the hover's ground under
/// the pointer.
class ArchivedFoot extends HookWidget {
  const ArchivedFoot({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: TouchTarget(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Semantics(
              button: true,
              expanded: open,
              child: StateFade(
                on: hovered.value,
                builder: (context, t, row) => Container(
                  height: 36,
                  padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
                  decoration: BoxDecoration(
                    color: palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * t,
                    ),
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: row,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: StateFade(
                        on: open,
                        builder: (context, t, _) {
                          final ink = Color.lerp(
                            palette.ink3,
                            palette.ink2,
                            t,
                          )!;
                          return Row(
                            children: [
                              Glyph(Glyphs.archive, size: 14, color: ink),
                              const SizedBox(width: 10),
                              Text(
                                'Archived',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  color: ink,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  fontWeight: FontWeight.w500,
                                  color: ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                        child: const SizedBox.shrink(),
                      ),
                    ),
                    // Its chevron opens in after the count as it opens, and
                    // folds away as it closes.
                    Fold(
                      axis: Axis.horizontal,
                      fades: true,
                      child: open
                          ? Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Glyph(
                                Glyphs.chevronDown,
                                size: 12,
                                color: palette.ink3,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
