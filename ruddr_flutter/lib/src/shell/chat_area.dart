import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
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
import '../widgets/least_height.dart';
import '../widgets/popover.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'chat_name.dart';
import 'composer.dart';
import 'context_donut.dart';
import 'empty_states.dart';
import 'input_while_shown.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'pause.dart';
import 'screen_view.dart';
import 'team.dart';
import 'thread_state.dart';
import 'thread_view.dart';

/// The chat area: the open chat, which fades in as it opens, a new chat, or
/// the empty state while none is open. A member's chat opened from its
/// coordinator's is another view in place of it, which fades in from below,
/// and its coordinator's, as you go back, from above (motion.md).
class ChatArea extends HookConsumerWidget {
  const ChatArea({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newChatProvider);
    final chat = ref.watch(openChatProvider);
    final keys = ref.watch(chatKeysProvider);
    // Where the chat shown came from, as it came: up from below, as a member
    // from its coordinator, down from above, back to it, or neither.
    final shown = draft == null ? chat : null;
    final last = useRef<Chat?>(null);
    final rise = useRef(0.0);
    if (shown?.id != last.value?.id) {
      rise.value = switch ((last.value, shown)) {
        (final from?, final to?) when to.coordinator == from.id =>
          _ChatOrScreen._rise,
        (final from?, final to?) when from.coordinator == to.id =>
          -_ChatOrScreen._rise,
        _ => 0,
      };
    }
    last.value = shown;
    final Widget view = switch ((draft, chat)) {
      // A new chat keeps its key once it starts, so its chat carries on in
      // place: the same key, of the same type.
      (final draft?, _) => _ChatOrScreen(
        key: ValueKey<Object?>(draft.key),
        known: draft.key,
        chat: draft.chat,
        draft: draft,
      ),
      (null, final chat?) => _ChatOrScreen(
        key: ValueKey<Object?>(keys[chat.id] ?? chat.id),
        known: keys[chat.id] ?? chat.id,
        chat: chat,
      ),
      (null, null) => KeyedSubtree(
        key: const ValueKey<ChatId?>(null),
        child: EmptyStates.chat(context),
      ),
    };
    return AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      // The view that comes moves, when it rises or comes down; the one that
      // goes only fades. Each keeps its shape, so neither is built anew as
      // the other comes.
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, child.key == view.key ? rise.value : 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: view,
    );
  }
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

  /// How far a view that comes rises or comes down, as a share of its
  /// height.
  static const _rise = .02;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The chat's thread holds while its screen shows in its place, so the
    // lines of the keys you press there, which come only to whoever watches
    // then (SPEC §12.3), are in it when you come back.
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
                  ? _rise
                  : -_rise,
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
/// the team and its title, muted.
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
  static const header = 49.0;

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
    final strip = ref.watch(
      teamStripsProvider.select((open) => open.contains(chat.id)),
    );
    // Nothing typed or clicked reaches its chat once it leaves: for another
    // chat or a new one, for its agent's screen, as its chat goes from the
    // list, or as its view takes its new chat's key.
    return InputWhileShown(
      shows: (ref) => chatAreaShows(ref, known),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: header,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: palette.page,
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
            child: Row(
              children: [
                if (coordinator != null) ...[
                  Button(
                    label: coordinator.name,
                    glyph: Glyphs.back,
                    look: ButtonLook.ghost,
                    small: true,
                    onPressed: () => ref
                        .read(openChatIdProvider.notifier)
                        .open(coordinator.id),
                  ),
                  const SizedBox(width: 8),
                ],
                ChatAvatar(
                  chat: chat,
                  size: 24,
                  dot: false,
                  ring: palette.page,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: switch ((draft, coordinator)) {
                    (final draft?, _) => _NewChatHeader(draft: draft),
                    (null, final coordinator?) => _MemberName(
                      name: teamNameOf(chat, coordinator),
                      member: chat,
                    ),
                    (null, null) => _Name(chat: chat),
                  },
                ),
                if (members.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  TeamButton(
                    members: members,
                    onTap: () =>
                        ref.read(teamStripsProvider.notifier).toggle(chat.id),
                  ),
                ],
                // Pause, or Resume once paused, after its team (the shell
                // page, pauseone, note 1).
                if (draft == null)
                  PauseButton(chat: chat, coordinator: coordinator, gap: 10),
              ],
            ),
          ),
          Fold(
            child: strip && members.isNotEmpty
                ? TeamStrip(coordinator: chat, members: members)
                : null,
          ),
          Expanded(
            child: ChatBody(known: known, chat: chat, draft: draft),
          ),
        ],
      ),
    );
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
        ? ThreadView(chat: chat)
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
      // What you send shows in the thread at once, on its way (chat.md,
      // *Your message shows as you send it*); a new chat's first message
      // starts its agent, and shows once the server has it.
      onSend: draft == null
          ? (text) => ref.read(threadProvider(chat.id).notifier).send(text)
          : (text) => ref.read(newChatProvider.notifier).send(draft.key, text),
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
      // Its agent's context, once the server knows it (SPEC §22).
      beside: switch (chat.context) {
        final context? when draft == null => ContextDonut(
          chat: chat.id,
          agentContext: context,
        ),
        _ => null,
      },
    );
    // The composer grows only into the room the thread can give it, and
    // then what you write scrolls inside it. Given less than its least, as
    // over a keyboard that leaves little, it keeps its foot whole, and its
    // top goes out of sight under what is above.
    // The thread is drawn over the composer, so that what floats at its
    // foot, as the button to the latest does, casts its shadow on the
    // composer, as the chat page's `.jumps` do.
    return CustomMultiChildLayout(
      delegate: _ComposerUnderThread(),
      children: [
        LayoutId(
          id: _ChatPart.composer,
          child: LeastHeight(least: Composer.least(context), child: composer),
        ),
        LayoutId(id: _ChatPart.thread, child: thread),
      ],
    );
  }
}

enum _ChatPart { thread, composer }

/// The composer on the chat's foot, as tall as it needs up to all the room,
/// and the thread in what it leaves.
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
  }

  @override
  bool shouldRelayout(_ComposerUnderThread oldDelegate) => false;
}

/// A chat's name, which renames it, and its project muted after it.
class _Name extends StatelessWidget {
  const _Name({required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The name takes the room it needs and the project the rest, so a long
    // project is cut short before the name is.
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: ChatName(
              chat: chat,
              style: TextStyle(
                fontSize: FontSizes.l,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
              // Muted until its agent titles it.
              untitled: palette.ink3,
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                chat.project,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A member's name in its team, and its chat's title muted after it, which
/// renames its chat: the team's name for it stays.
class _MemberName extends StatelessWidget {
  const _MemberName({required this.name, required this.member});

  final String name;
  final Chat member;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The name takes the room it needs and the title the rest, as a chat's
    // name and project do.
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.l,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ChatName(
                chat: member,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A new chat's header after its avatar (the shell page, new): New chat,
/// muted, its chips, and how it will be named. In a narrow window how it
/// will be named gives way first, then the folder chip.
class _NewChatHeader extends StatelessWidget {
  const _NewChatHeader({required this.draft});

  final NewChat draft;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      children: [
        Text(
          'New chat',
          style: TextStyle(
            fontSize: FontSizes.l,
            fontWeight: FontWeight.w600,
            color: palette.ink3,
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
            ),
          ),
        ),
      ],
    );
  }
}

/// A new chat's chips (the shell page, new): the chip of the folder it
/// starts in, then the chip of what starts, its role, each opening its menu.
/// Given less room than both need, the folder chip gives way first, its name
/// ending in …, down to half the room; then the chip of what starts gives way
/// too, as a long role's does on the phone.
///
/// Each menu reads what it shows itself, so a choice shows in the frame it
/// is made, in the phone's sheet too, which comes again with its chip only
/// a frame later.
class NewChatChips extends ConsumerWidget {
  const NewChatChips({super.key, required this.draft});

  final NewChat draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(newChatProvider.notifier);
    return _Chips(
      folder: Popover(
        // It asks again each time a message waits for its folder.
        openOn: draft.asks,
        anchor: (context, toggle) => HeaderChip(
          label: switch (draft.folder) {
            final folder? => projectOf(folder),
            null => 'Which folder?',
          },
          onTap: toggle,
        ),
        panel: (context, close) => _FolderMenu(
          onChosen: (folder) {
            notifier.moveTo(folder);
            close();
          },
        ),
      ),
      role: Popover(
        // What starts: a role, or none, on Claude or Codex.
        anchor: (context, toggle) => HeaderChip(
          label: switch (draft.role) {
            final role? => Role.labelOf(role),
            null => 'No role',
          },
          onTap: toggle,
        ),
        panel: (context, close) => _RoleMenu(
          onChosen: (role) {
            notifier.chooseRole(role);
            close();
          },
        ),
      ),
    );
  }
}

/// The folder chip, then the role chip, side by side, each as wide as it
/// needs. Given less room, the role chip takes what it needs, up to what the
/// folder chip leaves or half the room, whichever is more, and the folder
/// chip the rest.
class _Chips extends MultiChildRenderObjectWidget {
  _Chips({required Widget folder, required Widget role})
    : super(children: [folder, role]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderChips();
}

class _ChipData extends ContainerBoxParentData<RenderBox> {}

class _RenderChips extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChipData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChipData> {
  /// The room between the chips.
  static const _gap = 10.0;

  RenderBox get _folder => firstChild!;
  RenderBox get _role => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipData) child.parentData = _ChipData();
  }

  /// The most the role chip takes of [room], the chips' room past the gap:
  /// what the folder chip leaves it, or half the room if that is less.
  double _roleRoom(double room) =>
      math.max(room - _folder.getMaxIntrinsicWidth(double.infinity), room / 2);

  /// The chips' size, each chip laid out by [lay]: the role chip first, in
  /// all the room it may take, since its width glides to another role's,
  /// then the folder chip in what the role chip leaves.
  Size _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox chip, BoxConstraints constraints) lay,
  ) {
    final room = math.max(0.0, constraints.maxWidth - _gap);
    final role = lay(
      _role,
      BoxConstraints(
        maxWidth: _roleRoom(room),
        maxHeight: constraints.maxHeight,
      ),
    );
    final folder = lay(
      _folder,
      BoxConstraints(
        maxWidth: math.max(0.0, room - role.width),
        maxHeight: constraints.maxHeight,
      ),
    );
    return constraints.constrain(
      Size(
        folder.width + _gap + role.width,
        math.max(folder.height, role.height),
      ),
    );
  }

  @override
  void performLayout() {
    size = _arrange(constraints, (chip, constraints) {
      chip.layout(constraints, parentUsesSize: true);
      return chip.size;
    });
    // Each chip on the middle of the line, the folder chip first.
    void place(RenderBox chip, double left) =>
        (chip.parentData! as _ChipData).offset = Offset(
          left,
          (size.height - chip.size.height) / 2,
        );
    place(_folder, 0);
    place(_role, _folder.size.width + _gap);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _arrange(
    constraints,
    (chip, constraints) => chip.getDryLayout(constraints),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _folder.getMinIntrinsicWidth(height) +
      _gap +
      _role.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _folder.getMaxIntrinsicWidth(height) +
      _gap +
      _role.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    _folder.getMinIntrinsicHeight(width),
    _role.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    _folder.getMaxIntrinsicHeight(width),
    _role.getMaxIntrinsicHeight(width),
  );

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

/// The folder chip's menu: the chats' folders, the latest first, then
/// Another folder…, a path you type, `~` for your home. With no folder known
/// it is the path at once. It reads the folders and the one chosen itself.
class _FolderMenu extends ConsumerStatefulWidget {
  const _FolderMenu({required this.onChosen});

  final ValueChanged<String> onChosen;

  @override
  ConsumerState<_FolderMenu> createState() => _FolderMenuState();
}

class _FolderMenuState extends ConsumerState<_FolderMenu> {
  late var _typing = _folders(ref.read(chatsProvider)).isEmpty;

  /// The folder chosen, which stays while the menu goes with a chat that
  /// started.
  String? _chosen;

  static List<String> _folders(AsyncValue<List<Chat>> chats) =>
      foldersOf(chats.value ?? const <Chat>[]);

  @override
  Widget build(BuildContext context) {
    final folders = _folders(ref.watch(chatsProvider));
    if (ref.watch(newChatProvider) case final draft?) _chosen = draft.folder;
    return MenuPanel(
      // As wide as a path needs, so that Another folder… gives way to its
      // field in place.
      width: 300,
      children: [
        for (final folder in folders)
          MenuItem(
            label: projectOf(folder),
            chosen: folder == _chosen,
            onTap: () => widget.onChosen(folder),
          ),
        if (folders.isNotEmpty) const MenuDivider(),
        Fold(
          child: _typing
              ? null
              : MenuItem(
                  label: 'Another folder…',
                  onTap: () => setState(() => _typing = true),
                ),
        ),
        Fold(child: _typing ? _PathField(onChosen: widget.onChosen) : null),
      ],
    );
  }
}

/// The role chip's menu (the shell page, new, note 5): Coordinator, while
/// the server has its role or hasn't said, No role, the server's other roles
/// by name, and what it runs on, Claude or Codex. It reads them and what is
/// chosen itself: the roles that come while it's open open in place, and
/// Coordinator folds away when they come without it.
class _RoleMenu extends ConsumerStatefulWidget {
  const _RoleMenu({required this.onChosen});

  /// Takes the role chosen, by name, or null for No role.
  final ValueChanged<String?> onChosen;

  @override
  ConsumerState<_RoleMenu> createState() => _RoleMenuState();
}

class _RoleMenuState extends ConsumerState<_RoleMenu> {
  // What it shows, which stays while the menu goes with a chat that started.
  String? _role = Role.coordinator;
  List<Role>? _roles;
  var _kind = AgentKind.claude;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(newChatProvider) case final draft?) {
      _role = draft.role;
      _roles = draft.roles;
      _kind = draft.kind;
    }
    final roles = _roles;
    final coordinator =
        roles == null || roles.any((role) => role.name == Role.coordinator);
    final others = [
      for (final role in roles ?? const <Role>[])
        if (role.name != Role.coordinator) role,
    ];
    return MenuPanel(
      width: 232,
      children: [
        Fold(
          child: coordinator
              ? MenuItem(
                  label: Role.labelOf(Role.coordinator),
                  chosen: _role == Role.coordinator,
                  onTap: () => widget.onChosen(Role.coordinator),
                )
              : null,
        ),
        MenuItem(
          label: 'No role',
          chosen: _role == null,
          onTap: () => widget.onChosen(null),
        ),
        Fold(
          child: others.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MenuDivider(),
                    for (final role in others)
                      MenuItem(
                        label: role.label,
                        chosen: _role == role.name,
                        onTap: () => widget.onChosen(role.name),
                      ),
                  ],
                ),
        ),
        const MenuDivider(),
        MenuItem(
          label: 'Runs on',
          trailing: Tabs<AgentKind>(
            values: AgentKind.values,
            chosen: _kind,
            labelOf: (kind) => kind.label,
            onChosen: ref.read(newChatProvider.notifier).runOn,
          ),
        ),
      ],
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
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: palette.line),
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
