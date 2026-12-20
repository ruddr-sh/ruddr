import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../model/thread.dart';
import '../model/shortcuts.dart';
import 'bring_in.dart';
import 'chat_name.dart' show keptNamesProvider;
import 'composer.dart' show MessageBox, composerDraftsProvider;
import 'composer_images.dart' show composerImagesProvider;
import 'draft_sync.dart';
import 'goal_box.dart' show boxAimsProvider;
import 'image_marks.dart' show withoutImageMarks;
import 'open_chat.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'time.dart';

/// A chat you opened with +, until its first message starts its agent (the
/// shell page, new). There's no form: it opens at once in the project open
/// in Projects, else the open chat's, or with none known in No project
/// (agents.md, *Chats with no project*), with no role unless you choose one
/// (phone.md, *New chat*; L130).
/// An empty one you leave goes away; one you leave with words in its box
/// keeps a row of its own until they're gone (shell.md, *A new chat's
/// draft keeps its row*; A206).
@immutable
class NewChat {
  const NewChat({
    required this.key,
    required this.seed,
    this.project,
    required this.folder,
    required this.at,
    this.kind,
    this.role,
    this.roles,
    this.rolesUnread = false,
    this.roleChosen = false,
    this.kindChosen = false,
    this.pickedModel,
    this.pickedEffort,
    this.started,
    this.starting,
    this.name,
    this.row,
    this.wrote,
  });

  /// What [copyWith] takes for a field it leaves as it is.
  static const _same = Object();

  /// What it stands in for in the window: a chat's id no chat has.
  static const id = ChatId(-1);

  /// What its row and its view are known by, which its chat keeps once it
  /// starts, so neither opens again.
  final Object key;

  /// What its avatar is drawn from, at random, for its agent's life: until
  /// its first message goes, another face draws it again
  /// ([NewChatNotifier.anotherFace]; A177).
  final String seed;

  /// The project it starts in, which the project chip changes until you
  /// send; null for a folder you typed, which the server places, and for
  /// No project ([inNoProject]).
  final Project? project;

  /// Where its agent starts: its project's folder, one you typed, or No
  /// project's own ([noProjectFolder]), where the server makes it one of
  /// its own.
  final String folder;

  /// Whether it starts in No project (agents.md, *Chats with no project*):
  /// in No project's own folder, which names it as it starts.
  bool get inNoProject => project == null && folder == noProjectFolder;

  /// When it opened, which places its row.
  final DateTime at;

  /// What its agent runs on, which Runs on changes until you send: the agent
  /// you chose, else the one its role's file names; null for neither, for
  /// the registry's default, which it stands on once the registry is read,
  /// and starts on, waiting for it ([agentOn]; A147's ruling).
  final AgentKind? kind;

  /// The role its agent starts in, a role's name, or null for none, which the
  /// role chip changes until you send: none unless you choose one, on both
  /// devices (the owner, 2026-11-14, on design page 21; L130).
  final String? role;

  /// The roles it can take in its project, its own first, as the server
  /// listed them as it opened or moved there: null until they come, and
  /// while the server can't be reached.
  final List<Role>? roles;

  /// Whether the server couldn't give [roles], as while it can't be
  /// reached: nothing more comes of that read, so its Role offers
  /// Coordinator and No role with no still bars (A345).
  final bool rolesUnread;

  /// Whether you chose [role], which the server's roles then leave as it is.
  final bool roleChosen;

  /// Whether you chose [kind] since you last chose a role, which the agent
  /// that role's file names then leaves as it is.
  final bool kindChosen;

  /// The model you picked for it, until you send, by the id its tab
  /// showed ([AgentModels.pickOf]; A350), which its start carries, so a
  /// list read meanwhile never points it at another model; by its name
  /// where the lists tell no ids, before L428. Null for what its role's
  /// file names for [kind], else [kind]'s own ([modelOf]). Another role or
  /// agent takes it back.
  final String? pickedModel;

  /// The effort you picked for it, likewise ([effortOf]).
  final String? pickedEffort;

  /// Whether you picked its model or its effort.
  bool get picked => pickedModel != null || pickedEffort != null;

  /// The model it starts on, given [kind]'s models and efforts [lists]:
  /// what you picked, by its name in [lists] as they are now
  /// ([AgentModels.nameOfPicked]; A350), else what its role's file names
  /// for [kind], else [kind]'s own, each by its name as the server gives
  /// it; null where none is known, as before the server lists them, and
  /// while it knows no agent's own.
  String? modelOf(AgentModels? lists) => switch ((lists, pickedModel)) {
    (null, _) => null,
    (final lists?, final picked?) => lists.nameOfPicked(picked),
    (final lists?, null) => roleFile?.model ?? lists.own?.model,
  };

  /// The effort it starts on, as [modelOf] finds its model; none for an
  /// effort that model doesn't take ([AgentModels.effortAt]).
  String? effortOf(AgentModels? lists) => lists?.effortAt(
    modelOf(lists),
    pickedEffort ?? roleFile?.effort ?? lists.own?.effort,
  );

  /// Its role's file while it names [kind], whose model and effort, each
  /// alone, it starts on unless you pick others.
  Role? get roleFile {
    final file = roles?.where((file) => file.name == role).firstOrNull;
    return file?.agent == kind ? file : null;
  }

  /// Its chat, once the first message started the agent.
  final ChatId? started;

  /// The start its first message set off, which later messages wait for.
  /// From then on its face is its own, as are its project, its role and
  /// what it runs on (A177).
  final Future<ChatId>? starting;

  /// The name you gave it, which its chat starts with and its agent's own
  /// titles never replace, as after a rename; null for none, New chat until
  /// its agent titles it (agents.md, *A new chat takes its name as you make
  /// it*; L178).
  final String? name;

  /// What its row among the chats goes by once you've left it with words in
  /// its box (A206): an id of its own, below [id], which no chat has, and
  /// which it keeps as you open it again, so its row stays where it stands;
  /// null until you first leave it so.
  final ChatId? row;

  /// When you last wrote in its box, as you last left it, which places its
  /// row among the chats (A206); null while you never left it with words.
  final DateTime? wrote;

  /// It as the chat's header draws it, and its row on top while you've
  /// never left it with words: in its project's colours, with a folder you
  /// typed, in its name and teal until its chat's row names its project,
  /// and in No project, in its greys, naming none.
  Chat get chat => chatAs(id);

  /// [chat] as the row of [row] draws it, the id it goes by, by when you
  /// last wrote in it ([wrote]); the row reads its box's words itself, as
  /// they are ([draftWordsOf]).
  Chat chatAs(ChatId row) => Chat(
    id: row,
    name: name ?? 'New chat',
    titled: name != null,
    project: project?.name ?? (inNoProject ? '' : projectOf(folder)),
    projectId: project?.id,
    palette:
        project?.palette ??
        (inNoProject ? ProjectPalette.noProject : ProjectPalette.teal),
    latest: 'Not started',
    latestAt: wrote ?? at,
    seed: seed,
    folder: folder,
  );

  /// It with the roles the server [listed] for its project, those it can
  /// take ([rolesToTake]), in the role you chose while it can take it there,
  /// else in none, as one moved out of the project whose role it was, and
  /// on the agent its role's file names, unless you chose another since.
  /// The server starts none in a role it has no file of. A model and an
  /// effort you picked stay while it stands on the same agent, of the
  /// registry's [agents], as they override its role's for the chat (A345):
  /// the default Claude it stood on, and the Claude the file names, are
  /// one.
  NewChat withRoles(List<Role> listed, Agents? agents) {
    final roles = rolesToTake(listed);
    final file = roles.where((file) => file.name == role).firstOrNull;
    final kind = kindChosen ? this.kind : file?.agent ?? this.kind;
    final same = agentOn(kind, agents) == agentOn(this.kind, agents);
    return copyWith(
      roles: List.unmodifiable(roles),
      role: file?.name,
      kind: kind,
      // A pick of another agent's goes with it.
      pickedModel: same ? pickedModel : null,
      pickedEffort: same ? pickedEffort : null,
    );
  }

  NewChat copyWith({
    String? seed,
    Object? project = _same,
    String? folder,
    AgentKind? kind,
    Object? role = _same,
    List<Role>? roles,
    bool? rolesUnread,
    bool? roleChosen,
    bool? kindChosen,
    Object? pickedModel = _same,
    Object? pickedEffort = _same,
    ChatId? started,
    Object? starting = _same,
    Object? name = _same,
    ChatId? row,
    DateTime? wrote,
  }) => NewChat(
    key: key,
    seed: seed ?? this.seed,
    project: identical(project, _same) ? this.project : project as Project?,
    folder: folder ?? this.folder,
    at: at,
    kind: kind ?? this.kind,
    role: identical(role, _same) ? this.role : role as String?,
    roles: roles ?? this.roles,
    rolesUnread: rolesUnread ?? this.rolesUnread,
    roleChosen: roleChosen ?? this.roleChosen,
    kindChosen: kindChosen ?? this.kindChosen,
    pickedModel: identical(pickedModel, _same)
        ? this.pickedModel
        : pickedModel as String?,
    pickedEffort: identical(pickedEffort, _same)
        ? this.pickedEffort
        : pickedEffort as String?,
    started: started ?? this.started,
    starting: identical(starting, _same)
        ? this.starting
        : starting as Future<ChatId>?,
    name: identical(name, _same) ? this.name : name as String?,
    row: row ?? this.row,
    wrote: wrote ?? this.wrote,
  );
}

/// Draws a new avatar's seed at random, as the shell page does.
final seedProvider = Provider<String Function()>((ref) {
  final random = math.Random();
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  return () =>
      'a${List.generate(3, (_) => digits[random.nextInt(digits.length)]).join()}';
});

/// What each started chat's row and view are known by: the key its new chat
/// had, so that it carries on in place instead of opening again.
final chatKeysProvider = NotifierProvider<ChatKeys, Map<ChatId, Object>>(
  ChatKeys.new,
);

class ChatKeys extends Notifier<Map<ChatId, Object>> {
  @override
  Map<ChatId, Object> build() => const {};

  void keep(ChatId chat, Object key) => state = {...state, chat: key};
}

/// Where a new chat starts, from Chats' + or Ctrl+N (the shell page, new,
/// note 4; navigation.md, *One + per page*): the project open in Projects,
/// else the one Roles and teams shows, [viewing], while it does, else the
/// open chat's, else the latest chat's; and that chat, whose folder a new
/// chat takes while no project is known (A90).
({Project? project, Chat? from}) startsIn(Ref ref, {Project? viewing}) {
  final chats = ref.read(chatsProvider).value ?? const <Chat>[];
  final from = ref.read(openChatProvider) ?? byActivity(chats).firstOrNull;
  final project = switch (ref.read(railProvider).view) {
    RailView.projects => ref.read(openProjectProvider),
    RailView.chats => viewing ?? projectOfChat(ref, from),
  };
  return (project: project, from: from);
}

/// [chat]'s project, as the server lists it, or as its row names it while
/// the projects aren't listed yet, as on a phone that hasn't read them;
/// none for a chat the server hasn't placed.
Project? projectOfChat(Ref ref, Chat? chat) {
  final id = chat?.projectId;
  final folder = chat?.folder;
  if (chat == null || id == null) return null;
  final projects = ref.read(projectsProvider).value ?? const <Project>[];
  return projects.where((each) => each.id == id).firstOrNull ??
      (folder == null
          ? null
          : Project(
              id: id,
              name: chat.project,
              folder: folder,
              palette: chat.palette,
            ));
}

/// The new chat in the window, or null while there is none.
final newChatProvider = NotifierProvider<NewChatNotifier, NewChat?>(
  NewChatNotifier.new,
);

class NewChatNotifier extends Notifier<NewChat?> {
  /// Its reads of the roles a new chat can take (SPEC §12.5), at the new
  /// chat it was read for and the project it starts in.
  late final _roles = KeyedReads<Symbol>(
    (_) => (key: state?.key, project: state?.project?.id),
  );

  /// When you last wrote in its box, since it opened, which places its row
  /// once you leave it with words there (A206): your last edit there
  /// ([edited]), never a write of the app's.
  DateTime? _wrote;

  /// The latest read of the roles it can take where it starts ([_readRoles]),
  /// which its first message waits for while it's in a role, so that it
  /// starts in the role that read settles there ([_launch]).
  Future<void> _rolesRead = Future.value();

  @override
  NewChat? build() {
    // Once its chat is in the list, the chat takes its place.
    ref.listen(chatsProvider, (_, chats) => _settle(chats.value));
    // Its roles again as a write of Roles and teams is asked, read once it
    // lands, as its Role's teams are (A234): on the phone it stays under
    // Roles and teams, and what was made, moved or changed there is in its
    // Role as Back comes to it, and in what its first message starts on,
    // though it's sent before the write lands ([_launch]).
    ref.listen(templateWritesProvider, (_, _) {
      if (state case final draft?) _rolesRead = _readRoles(draft.project?.id);
    });
    return null;
  }

  /// You edited the box of the new chat known by [key], open now: a key, a
  /// paste, a cut, or an image you paste or drop ([MessageBox.onEdited]),
  /// which is when you last wrote in it (A206's ruling). The app's own
  /// writes to the box never come here: a failed send's words put back,
  /// words restored, or the box emptied as its message goes.
  void edited(Object key) {
    if (state?.key == key) _wrote = ref.read(clockProvider).now();
  }

  /// Opens a new chat in the project open in Projects, else in the open
  /// chat's, else in the latest chat's (the shell page, new, note 4), in its
  /// folder; with no project known, in that chat's folder, else in No
  /// project, as on a first start (agents.md, *Chats with no project*). One
  /// from a chat in no project starts in No project's own folder, never in
  /// that chat's, which is that chat's alone. It asks the server for its
  /// roles at once, and for its agents' lists again: their own defaults
  /// move when a pick in another chat saves one (picker.md, *Other chats
  /// keep theirs*).
  void open() {
    if (state != null) return;
    final (:project, :from) = startsIn(
      ref,
      viewing: ref.read(rolesViewProvider)?.project,
    );
    final draft = NewChat(
      key: Object(),
      seed: ref.read(seedProvider)(),
      project: project,
      folder:
          project?.folder ??
          switch (from) {
            Chat(inNoProject: false, :final folder?) => folder,
            _ => noProjectFolder,
          },
      at: ref.read(clockProvider).now(),
    );
    _show(draft);
  }

  /// Opens again the new chat known by [key] that you left with words in
  /// its box (A206), as a click on its row does: its words, its chips and
  /// its images as you left them, in its box, its row staying where it
  /// stands, as an opened chat's does. One open now is left first, as
  /// opening a chat leaves it, keeping its own row while it holds words.
  void reopen(Object key) {
    if (state?.key == key) return;
    leave();
    final draft = ref
        .read(newChatDraftsProvider)
        .where((each) => each.key == key)
        .firstOrNull;
    if (draft != null) _show(draft);
  }

  /// Shows [draft] in the window, in place of what it showed, asking the
  /// server for the roles it can take.
  void _show(NewChat draft) {
    _wrote = null;
    final project = draft.project;
    state = draft;
    ref.read(openChatIdProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
    ref.read(bringInProvider.notifier).leave();
    ref.read(rolesViewProvider.notifier).leave();
    ref.invalidate(agentModelsProvider);
    _rolesRead = _readRoles(project?.id);
  }

  /// Gives the new chat the roles it can take in [project], as the server
  /// has them once what Roles and teams wrote has landed, the newest read
  /// alone, while the same new chat starts in [project] still ([_roles]); a message that didn't start it goes
  /// again with what they settle. Without them, as while the server can't be reached, it
  /// keeps the role it has, and its menu offers Coordinator and No role.
  Future<void> _readRoles(ProjectId? project) async {
    final read = _roles.begin(#roles);
    // A read under way again: its Role waits for it (A345).
    if (state case final draft? when draft.rolesUnread) {
      state = draft.copyWith(rolesUnread: false);
    }
    final List<Role> roles;
    try {
      // Never older than a change Roles and teams made.
      await ref.read(rolesViewProvider.notifier).landed;
      roles = await ref.read(backendProvider).roles(project: project);
    } catch (_) {
      // Nothing more comes of it: its Role stops waiting (A345).
      final draft = state;
      if (ref.mounted && draft != null && read.lands) {
        state = draft.copyWith(rolesUnread: true);
      }
      return;
    }
    final draft = state;
    if (!ref.mounted || draft == null || !read.lands) return;
    state = draft.withRoles(roles, ref.read(agentsProvider).value);
  }

  /// Starts it in [project] instead, in its folder, until you send, with
  /// the roles it can take there.
  void moveTo(Project project) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(project: project, folder: project.folder);
    _rolesRead = _readRoles(project.id);
  }

  /// Starts it in No project instead, until you send (agents.md, *Chats
  /// with no project*): in No project's own folder, where the server makes
  /// it one of its own. It takes your roles alone.
  void moveToNoProject() => moveToFolder(noProjectFolder);

  /// Starts it in [folder] instead, a folder you typed, until you send: the
  /// server places its chat in a project. It takes your roles alone.
  void moveToFolder(String folder) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(project: null, folder: folder);
    _rolesRead = _readRoles(null);
  }

  /// Starts it in the role [name] instead, or in none when it's null, until
  /// you send. A role brings the agent its file names to Runs on; No role
  /// leaves Runs on as it is. Either brings what its file names to run on,
  /// in place of a pick.
  void chooseRole(String? name) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    final file = draft.roles?.where((file) => file.name == name).firstOrNull;
    state = draft.copyWith(
      role: name,
      roleChosen: true,
      kind: name == null ? null : file?.agent,
      kindChosen: name == null ? null : false,
      pickedModel: null,
      pickedEffort: null,
    );
  }

  /// Starts it on [kind] instead, until you send, on what its role names
  /// for it, else its own, in place of a pick (picker.md: choosing Codex
  /// redraws the rows).
  void runOn(AgentKind kind) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    // The agent it stands on already keeps what you picked for it.
    final same = agentOn(draft.kind, ref.read(agentsProvider).value) == kind;
    state = draft.copyWith(
      kind: kind,
      kindChosen: true,
      pickedModel: same ? draft.pickedModel : null,
      pickedEffort: same ? draft.pickedEffort : null,
    );
  }

  /// Starts it on [model], one of its agent's, as a pick keeps it, by the
  /// id its tab showed where the lists tell one ([AgentModels.pickOf];
  /// A350), until you send, at the effort it starts on else.
  void pickModel(String model) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(pickedModel: model);
  }

  /// Starts it at [effort], one of its agent's, until you send, on the
  /// model it starts on else.
  void pickEffort(String effort) {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(pickedEffort: effort);
  }

  /// Names it [typed], as its name's field keeps it, or leaves it New chat
  /// when [typed] is blank. Its first message starts its chat with that
  /// name; one given as that message starts it renames its chat once it
  /// has, and one given once it has, before its chat takes its place,
  /// renames that chat.
  void keepName(String typed) {
    final draft = state;
    if (draft == null) return;
    state = draft.copyWith(name: typed.isEmpty ? null : typed);
    if (draft.started case final chat?) {
      ref.read(keptNamesProvider.notifier).keep(chat, typed);
    }
  }

  /// Draws it another face, from a seed other than its own, in its
  /// project's colours still, until its first message goes and starts its
  /// agent with the face it shows (polish.md, *6*; A177).
  void anotherFace() {
    final draft = state;
    if (draft == null || draft.starting != null) return;
    final draw = ref.read(seedProvider);
    var seed = draw();
    for (var tries = 0; seed == draft.seed && tries < 8; tries++) {
      seed = draw();
    }
    state = draft.copyWith(seed: seed);
  }

  /// Leaves it. One you sent nothing to goes away, but one with words in
  /// its box keeps a row of its own, which opens it again, until you
  /// discard it or leave it empty (shell.md, *A new chat's draft keeps its
  /// row*; A206), by when you last wrote in it, which places the row. One
  /// whose first message is on its way is kept too, its row showing again
  /// with the words its box takes back should its start fail; its chat
  /// takes its place once it starts. One that goes and never started takes
  /// what its ◎ set with it (A375): a started one's box is its chat's,
  /// under the same key.
  void leave() {
    final draft = state;
    state = null;
    if (draft == null) return;
    final drafts = ref.read(newChatDraftsProvider.notifier);
    if (draft.started != null ||
        (draft.starting == null &&
            draftWordsOf(
              ref.read(composerDraftsProvider)[draft.key],
            ).isEmpty)) {
      if (draft.started == null) {
        ref.read(boxAimsProvider.notifier).clear(draft.key);
      }
      drafts._drop(draft.key);
      return;
    }
    drafts._keep(
      draft.copyWith(
        row: draft.row ?? drafts._nextRow(),
        wrote: _wrote ?? draft.wrote ?? draft.at,
      ),
    );
  }

  /// Sends [text] from the new chat known by [key], with [images]: the first
  /// message starts the agent with it, and later ones go to that agent once
  /// it has started. Once its chat has taken its place, which its composer
  /// shows from the next frame, they go to the chat, which keeps its key.
  Future<void> send(
    Object key,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
  }) async {
    final draft = state;
    if (draft == null || draft.key != key) {
      final started = ref
          .read(chatKeysProvider)
          .entries
          .where((kept) => kept.value == key)
          .firstOrNull;
      if (started == null) return;
      return ref
          .read(draftSyncProvider)
          .send(started.key, text, images: images, chips: chips);
    }
    final starting = draft.starting;
    if (starting != null) {
      final chat = await starting;
      return ref
          .read(draftSyncProvider)
          .send(chat, text, images: images, chips: chips);
    }
    final launch = _launch(draft, draft.folder, text, images, chips);
    state = draft.copyWith(starting: launch);
    final ChatId chat;
    try {
      chat = await launch;
    } catch (_) {
      // Its start failed: what it starts with is yours to change again,
      // open or left, its row showing the words its box takes back.
      if (state case final now? when identical(now.starting, launch)) {
        state = now.copyWith(starting: null);
      }
      ref.read(newChatDraftsProvider.notifier)._failed(launch);
      rethrow;
    }
    ref.read(chatKeysProvider.notifier).keep(chat, draft.key);
    final now = state;
    if (now == null || now.key != draft.key) {
      // Left as it started: its chat takes its row.
      ref.read(newChatDraftsProvider.notifier)._drop(draft.key);
      return;
    }
    // A name given as it started renames its chat, as its header would.
    if (now.name != draft.name) {
      ref.read(keptNamesProvider.notifier).keep(chat, now.name ?? '');
    }
    state = now.copyWith(started: chat);
    _settle(ref.read(chatsProvider).value);
  }

  /// Starts [draft]'s agent in [folder] with [text], its [images] and its
  /// [chips]. One in a role starts once the roles it can take there are
  /// read ([_rolesRead]), in the role, on the agent and with the picks that
  /// read settles, as one moved out of the project whose role it was starts
  /// in none ([NewChat.withRoles]); one in none starts at once, as nothing
  /// that read settles changes it. On the agent it stands on, waiting for
  /// the registry while it's read ([launchAgentOf]): never on an agent the
  /// server doesn't know.
  Future<ChatId> _launch(
    NewChat draft,
    String folder,
    String text,
    List<YourImage> images,
    List<MessageChip> chips,
  ) async {
    if (draft.role != null) await _rolesRead;
    final settled = switch (state) {
      final now? when now.key == draft.key => now,
      _ => draft,
    };
    final kind = await launchAgentOf(ref, settled.kind);
    return ref
        .read(backendProvider)
        .launch(
          kind: kind,
          folder: folder,
          task: text,
          seed: settled.seed,
          role: settled.role,
          // What you picked alone: the server takes the rest from the
          // role's file, else the agent's own. A pick by the id its tab
          // showed (L428; A350).
          model: settled.pickedModel,
          effort: settled.pickedEffort,
          images: images,
          name: draft.name,
          chips: chips,
        );
  }

  /// Opens its chat in its place once the list holds it.
  void _settle(List<Chat>? chats) {
    final started = state?.started;
    if (started == null || !(chats ?? const []).any((c) => c.id == started)) {
      return;
    }
    ref.read(openChatIdProvider.notifier).open(started);
  }
}

/// The words of a new chat's box, [text], as its row says them after
/// Draft: (A206): those you wrote, the markers of its images left out; none
/// while it holds none.
String draftWordsOf(String? text) => withoutImageMarks(text ?? '').trim();

/// The new chats you left with words in their boxes, or whose first message
/// was on its way as you left them (shell.md, *A new chat's draft keeps its
/// row*; A206), the one you left last first, and the one of them open
/// again: each keeps a row of its own among the chats, by when you last
/// wrote in it, while its box holds words, until you discard it, open it
/// again and leave it empty, or its chat starts. This device keeps them
/// while the app runs, as it keeps their words ([composerDraftsProvider]).
final newChatDraftsProvider = NotifierProvider<NewChatDrafts, List<NewChat>>(
  NewChatDrafts.new,
);

class NewChatDrafts extends Notifier<List<NewChat>> {
  /// How many rows were given an id, which the next one's follows.
  var _rows = 0;

  @override
  List<NewChat> build() => const [];

  /// An id for a row no chat has, nor another new chat's.
  ChatId _nextRow() => ChatId(NewChat.id.value - ++_rows);

  /// Keeps [draft], in place of what it kept of it.
  void _keep(NewChat draft) => state = List.unmodifiable([
    draft,
    for (final each in state)
      if (each.key != draft.key) each,
  ]);

  /// Lets the one known by [key] go: its row with it.
  void _drop(Object key) {
    if (!state.any((each) => each.key == key)) return;
    state = List.unmodifiable([
      for (final each in state)
        if (each.key != key) each,
    ]);
  }

  /// The start [launch] of one of them failed: it opens again as one that
  /// hasn't started.
  void _failed(Future<ChatId> launch) => state = List.unmodifiable([
    for (final each in state)
      identical(each.starting, launch) ? each.copyWith(starting: null) : each,
  ]);

  /// Discards the one known by [key], as its row's menu does: its words,
  /// its images and what its ◎ set go, and its row with them; one open
  /// stays open, a new chat with nothing in its box, its row on top
  /// ([draftStands]), until you leave it.
  void discard(Object key) {
    ref.read(composerDraftsProvider.notifier).take(key, '');
    ref.read(boxAimsProvider.notifier).clear(key);
    final images = ref.read(composerImagesProvider.notifier);
    for (final image in [...?ref.read(composerImagesProvider)[key]]) {
      images.drop(key, image);
    }
    if (ref.read(newChatProvider)?.key != key) _drop(key);
  }
}

/// Whether [draft], open in the window, stands among the chats as its
/// draft's row, where it stood as you opened it again (A206): once you've
/// left it with words, while its box holds words, [written], and while its
/// first message goes on to start its chat, whose row its row becomes.
/// Emptied, its draft is gone (shell.md, *A new chat's draft keeps its
/// row*), and it's a new chat with nothing in its box, its row on top.
bool draftStands(NewChat draft, {required bool written}) =>
    draft.row != null &&
    (written || draft.starting != null || draft.started != null);

/// Whether the box of the new chat known by [key] holds words, as its row
/// reads them ([draftWordsOf]), to watch: it tells only as that changes.
ProviderListenable<bool> draftWrittenOf(Object key) => composerDraftsProvider
    .select((drafts) => draftWordsOf(drafts[key]).isNotEmpty);

/// The rows of the new chats you left with words in their boxes, as the
/// list places them among the chats (A206): each while its box holds words,
/// and the one open again while it stands there ([draftStands]), where it
/// stands until you leave it, as an opened chat's row does. The list
/// filters them as it does the chats (`listedIn`).
final draftRowsProvider = Provider<List<Chat>>((ref) {
  final open = ref.watch(newChatProvider);
  // Each as it stands: the one open as the window has it.
  final drafts = [
    for (final left in ref.watch(newChatDraftsProvider))
      left.key == open?.key ? open! : left,
  ];
  return [
    for (final draft in drafts)
      if (identical(draft, open)
          ? draftStands(draft, written: ref.watch(draftWrittenOf(draft.key)))
          : ref.watch(draftWrittenOf(draft.key)))
        draft.chatAs(draft.row!),
  ];
});
