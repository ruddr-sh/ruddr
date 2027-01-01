import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/message_words.dart' show picturesLine;

import '../backend/acts.dart' show Acts;
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../model/thread.dart';
import '../model/shortcuts.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import 'bring_in.dart';
import 'chat_models.dart' show chatModelsProvider;
import 'chat_menu.dart' show chatActionsProvider;
import 'composer.dart' show MessageBox, composerDraftsProvider;
import 'composer_images.dart' show composerImagesProvider;
import 'draft_sync.dart';
import 'goal_box.dart' show BoxAim, boxAimsProvider;
import 'image_marks.dart' show waitingIn, withoutImageMarks;
import 'kept_boxes.dart';
import 'kept_sends.dart';
import 'open_chat.dart';
import 'phone_line.dart' show PhoneLineOf;
import 'rail_state.dart';
import 'roles_view.dart';
import 'send_to.dart';
import 'thread_state.dart' show threadProvider;
import 'time.dart';

/// A chat you opened with +, until its first message starts its agent (the
/// shell page, new). There's no form: it opens at once in the project open
/// in Projects, else the open chat's, or with none known in No project
/// (agents.md, *Chats with no project*), with no role unless you choose one
/// (phone.md, *New chat*; L130).
/// An empty one you leave goes away; one you leave with words or a picture
/// in its box keeps a row of its own until they're gone (shell.md, *A new
/// chat's draft keeps its row*; A206, L682).
@immutable
class NewChat {
  const NewChat({
    required this.key,
    required this.seed,
    this.project,
    this.projectId,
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
    this.going,
    this.after = const [],
    this.sendId,
    this.late = false,
    this.listed = const {},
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

  /// Where it starts, as the next start takes it (L633), and the draft it's
  /// kept by, which it opens on again.
  NewChatPlace get place => (
    project: project?.id ?? projectId,
    folder: folder,
    draft: newChatIdOf(key),
  );

  /// Its project's id, while it's set to one, as its draft brought it, that
  /// the server doesn't list here yet; [project]'s otherwise.
  final ProjectId? projectId;

  /// What it's set to, as its draft keeps it (S748).
  NewChatDraft get kept => NewChatDraft(
    project: project?.id ?? projectId,
    folder: folder,
    kind: kind,
    kindChosen: kindChosen,
    role: role,
    roleChosen: roleChosen,
    model: pickedModel,
    effort: pickedEffort,
    seed: seed,
    name: name,
  );

  /// It set to [kept], as another device or the last start left it, in
  /// [project] where the server lists it.
  NewChat setTo(NewChatDraft kept, Project? project) => NewChat(
    key: key,
    seed: kept.seed ?? seed,
    project: project,
    projectId: kept.project,
    folder: project?.folder ?? kept.folder ?? folder,
    at: at,
    kind: kept.kind,
    kindChosen: kept.kindChosen,
    role: kept.role,
    roles: roles,
    rolesUnread: rolesUnread,
    roleChosen: kept.roleChosen,
    pickedModel: kept.model,
    pickedEffort: kept.effort,
    started: started,
    starting: starting,
    going: going,
    after: after,
    sendId: sendId,
    late: late,
    listed: listed,
    name: kept.name,
    row: row,
    wrote: wrote,
  );

  /// When it opened, which places its row.
  final DateTime at;

  /// What its agent runs on, which Runs on changes until you send: the agent
  /// you chose, else the one its role's file names; null for neither. It
  /// stands and starts on it as [on] has it (A147's ruling).
  final AgentKind? kind;

  /// It as it stands, and starts, among [agents] ([agentOn]; A652): with
  /// neither chosen nor named, or that one not on the PC, on the first that
  /// is, and then on that one's own model and effort, never on what you
  /// picked for the other. While the registry isn't read, as it is.
  NewChat on(Agents? agents) {
    final stands = agentOn(kind, agents);
    if (stands == null || stands == kind) return this;
    final chosen = kind != null;
    return copyWith(
      kind: stands,
      // Its role's agent, which isn't there, takes it back no more.
      kindChosen: chosen || kindChosen,
      pickedModel: chosen ? null : pickedModel,
      pickedEffort: chosen ? null : pickedEffort,
    );
  }

  /// The agent its role's file names, where that's none of [agents] on the
  /// PC (A652), which its card says ([RunsOnCard.notHere]).
  AgentDescriptor? roleNotHere(Agents agents) => agents.notHere(
    roles?.where((file) => file.name == role).firstOrNull?.agent,
  );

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

  /// Whether its start names a model or an effort: one you picked, or one its
  /// role's file does.
  bool get namesRunsOn =>
      picked || roleFile?.model != null || roleFile?.effort != null;

  /// The model it starts on, given [kind]'s models and efforts [lists]:
  /// what you picked, by its name in [lists] as they are now
  /// ([AgentModels.nameOfPicked]; A350), else what its role's file names
  /// for [kind], else [kind]'s own, each by its name as the server gives
  /// it; null where none is known, as before the server lists them, and
  /// while it knows no agent's own.
  String? modelOf(AgentModels? lists) => switch ((lists, pickedModel)) {
    (null, _) => null,
    (final lists?, final picked?) => lists.nameOfPicked(picked),
    (final lists?, null) => roleFile?.model ?? lists.ownModel,
  };

  /// The effort it starts on, as [modelOf] finds its model; none for an
  /// effort that model doesn't take ([AgentModels.effortAt]).
  String? effortOf(AgentModels? lists) {
    final model = modelOf(lists);
    final effort = pickedEffort ?? roleFile?.effort ?? lists?.own?.effort;
    return lists?.effortForCard(model, effort);
  }

  /// The effort its start names, given [kind]'s models and efforts
  /// [lists] as its card shows them ([effortToName]).
  String? effortNamed(AgentModels? lists) => effortToName(
    lists,
    file: roleFile,
    pickedModel: pickedModel,
    pickedEffort: pickedEffort,
    model: modelOf(lists),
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

  /// Its first message, on its way as its agent starts (A425): in its
  /// thread and as its row's line from the frame you send it, as its chat
  /// will hold it, until its chat takes its place.
  final YourMessage? going;

  /// What you sent after it, in order, on its way under it until its chat
  /// takes its place (A635).
  final List<YourMessage> after;

  /// The id its start went with, made as its first message went, the same
  /// when it goes again after a drop (S629; A445): by it, the chat the list
  /// brings before the start answers is its own ([broughtFor]).
  final String? sendId;

  /// Whether its start has been on its way past [Acts.wait] with no answer
  /// from the server (A425's answer 2): its row says On its way in its
  /// time's place.
  final bool late;

  /// The chats listed as its first message went, which the chat it starts
  /// isn't one of ([broughtFor]).
  final Set<ChatId> listed;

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
  /// they are ([draftLineOf]). Once its first message goes, as its chat's
  /// row will be (A425's answer 3): at work, on its agent, your message its
  /// line since you sent it.
  Chat chatAs(ChatId row) => Chat(
    id: row,
    name: name ?? 'New chat',
    titled: name != null,
    project: project?.name ?? (inNoProject ? '' : projectOf(folder)),
    projectId: project?.id,
    palette:
        project?.palette ??
        (inNoProject ? ProjectPalette.noProject : ProjectPalette.teal),
    state: going == null ? AgentState.idle : AgentState.working,
    latest: (after.lastOrNull ?? going)?.lineText ?? 'Not started',
    latestAt: (after.lastOrNull ?? going)?.at ?? wrote ?? at,
    seed: seed,
    folder: folder,
    kind: going == null ? AgentKind.claude : kind ?? AgentKind.claude,
    role: going == null ? null : role,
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
    Object? going = _same,
    List<YourMessage>? after,
    String? sendId,
    bool? late,
    Set<ChatId>? listed,
    Object? name = _same,
    ChatId? row,
    DateTime? wrote,
  }) => NewChat(
    key: key,
    seed: seed ?? this.seed,
    project: identical(project, _same) ? this.project : project as Project?,
    projectId: identical(project, _same) ? projectId : null,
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
    going: identical(going, _same) ? this.going : going as YourMessage?,
    after: after ?? this.after,
    sendId: sendId ?? this.sendId,
    late: late ?? this.late,
    listed: listed ?? this.listed,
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

  /// The chat that the new chat known by [key] became, once it's known.
  ChatId? chatOf(Object? key) =>
      state.entries.where((each) => each.value == key).firstOrNull?.key;
}

/// Where a new chat you left open starts, handed to the next start (L633):
/// its project, or with none its folder, [noProjectFolder] for No project;
/// and the id its draft is kept by, null from a build before it.
typedef NewChatPlace = ({ProjectId? project, String folder, String? draft});

/// The id the new chat known by [key] starts with, which its box is kept by
/// among your drafts (S748); null for any other box.
String? newChatIdOf(Object? key) => switch (key) {
  PlaceBox(place: DraftPlace(kind: DraftPlaceKind.newChat, :final key)) => key,
  _ => null,
};

/// The new chat known by [key] as this device has it, open or left; none for
/// any other box.
NewChat? _newChatOf(
  T Function<T>(ProviderListenable<T> provider) read,
  Object? key,
) => switch (read(newChatProvider)) {
  final open? when open.key == key => open,
  _ => _keptAs(key, read(newChatDraftsProvider)),
};

/// The one of [drafts] known by [key], if any.
NewChat? _keptAs(Object? key, List<NewChat> drafts) =>
    drafts.where((each) => each.key == key).firstOrNull;

/// What the new chat known by [key] is set to, for its box's draft to keep
/// (S748); null for any other box, for one let go or starting, and on the
/// phone for one with nothing in its box, which nothing there would show
/// again.
NewChatDraft? newChatDraftOf(
  T Function<T>(ProviderListenable<T> provider) read,
  Object? key,
) {
  if (newChatIdOf(key) == null) return null;
  final draft = _newChatOf(read, key);
  if (draft == null || draft.starting != null || draft.started != null) {
    return null;
  }
  return read(draftWrittenOf(key!)) || !read(onPhoneProvider)
      ? draft.kept
      : null;
}

/// Whether the new chat known by [key] is its chat's from here on: its first
/// message is on its way, or the list holds its chat, started here or on
/// another device; never for any other box.
bool startsFrom(
  T Function<T>(ProviderListenable<T> provider) read,
  Object? key,
) {
  if (newChatIdOf(key) == null) return false;
  final draft = _newChatOf(read, key);
  return draft?.starting != null ||
      draft?.started != null ||
      _listsChatOf(read, key);
}

/// Whether the list holds the chat of the new one known by [key].
bool _listsChatOf(
  T Function<T>(ProviderListenable<T> provider) read,
  Object? key,
) {
  final id = newChatIdOf(key);
  return id != null &&
      (read(chatsProvider).value?.any((chat) => chat.sendId == id) ?? false);
}

/// Where a new chat starts, from Chats' + or Ctrl+N (the shell page, new,
/// note 4; navigation.md, *One + per page*): the project open in Projects,
/// else the one Roles and teams shows, [viewing], while it does, else the
/// open chat's, else the latest chat's; and that chat, whose folder a new
/// chat takes while no project is known (A90). From Chats, never in a
/// project you archived, which a new chat would bring back (agents.md, *A
/// project you're done with*).
({Project? project, Chat? from}) startsIn(Ref ref, {Project? viewing}) {
  final away = ref.read(archivedProjectsProvider);
  bool used(Chat chat) => !away.contains(chat.projectId);
  final chats = ref.read(chatsProvider).value ?? const <Chat>[];
  final from = switch (ref.read(openChatProvider)) {
    final open? when used(open) => open,
    _ => byActivity(chats).where(used).firstOrNull,
  };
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

/// The effort a start names where a card shows what it runs on (S716), a
/// new chat's or a team's agent's, given its agent's [lists], [model] the
/// one the card shows: the one you picked, or a template names; else, on a
/// [pickedModel] or the one its role's [file] names, with no effort beside
/// it, the one the card shows ([AgentModels.effortShownOn]). Null for its
/// role's, which the server takes from its file, and for the agent's own
/// model at its own effort, which it starts on by itself.
String? effortToName(
  AgentModels? lists, {
  required Role? file,
  required String? pickedModel,
  required String? pickedEffort,
  required String? model,
}) {
  if (pickedEffort != null || file?.effort != null) return pickedEffort;
  if (model == null || (pickedModel ?? file?.model) == null) return null;
  return lists?.effortShownOn(model);
}

/// The models and efforts the server lists for [agent] as they stand now,
/// which a start names its effort by as its card shows it; null for none.
AgentModels? listsNow(Ref ref, AgentKind agent) => ref
    .read(agentModelsProvider)
    .value
    ?.where((each) => each.agent == agent)
    .firstOrNull;

/// What a new chat's card picks on its draft (A392): its role, its agent,
/// its model and its effort, until it starts. The new chat's own
/// ([NewChatNotifier]), and an ask's sheet's ([AskDraft]), take them alike.
mixin NewChatPicks on Notifier<NewChat?> {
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
    final stands = draft.on(ref.read(agentsProvider).value);
    final same = stands.kind == kind;
    state = draft.copyWith(
      kind: kind,
      kindChosen: true,
      pickedModel: same ? stands.pickedModel : null,
      pickedEffort: same ? stands.pickedEffort : null,
    );
  }

  /// Starts it on [model], one of its agent's, as a pick keeps it, by the
  /// id its tab showed where the lists tell one ([AgentModels.pickOf];
  /// A350), until you send, at the effort it starts on else.
  void pickModel(String model) {
    final draft = _standing;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(pickedModel: model);
  }

  /// Starts it at [effort], one of its agent's, until you send, on the
  /// model it starts on else.
  void pickEffort(String effort) {
    final draft = _standing;
    if (draft == null || draft.starting != null) return;
    state = draft.copyWith(pickedEffort: effort);
  }

  /// The draft on the agent it stands on ([NewChat.on]), which a model or an
  /// effort picked is for: it stays on that one, whichever is the first on
  /// the PC next.
  NewChat? get _standing => state?.on(ref.read(agentsProvider).value);
}

/// Has the server look again for the agents on its computer (S864), as you
/// may have installed or removed one yourself: what it finds is in each list
/// as its reading tells it. One look at a time, and one that can't be asked,
/// as of a server before S864, changes nothing.
final agentLooksProvider = Provider<Future<void> Function()>((ref) {
  Future<void>? looking;
  Future<void> look() async {
    try {
      await ref.read(backendProvider).lookForAgents();
    } on Object {
      // The next one asks again.
    }
  }

  return () => looking ??= look().whenComplete(() => looking = null);
});

/// The new chat in the window, or null while there is none.
final newChatProvider = NotifierProvider<NewChatNotifier, NewChat?>(
  NewChatNotifier.new,
);

class NewChatNotifier extends Notifier<NewChat?> with NewChatPicks {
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

  /// Whether what it's set to comes from its draft, as another device or the
  /// last start left it, and so isn't written back.
  var _tells = false;

  @override
  NewChat? build() {
    // Once its chat is in the list, and its model ([modelCame]), the chat
    // takes its place.
    ref.listen(chatsProvider, (_, chats) => _settle(chats.value));
    // Its roles again as a write of Roles and teams is asked, read once it
    // lands, as its Role's teams are (A234): on the phone it stays under
    // Roles and teams, and what was made, moved or changed there is in its
    // Role as Back comes to it, and in what its first message starts on,
    // though it's sent before the write lands ([_launch]).
    ref.listen(templateWritesProvider, (_, _) {
      if (state case final draft?) _rolesRead = _readRoles(draft.project?.id);
    });
    // What it's set to is part of its draft (S748): each change of yours
    // goes with its words, and with none in its box too.
    listenSelf((was, now) {
      if (_tells || now == null || newChatIdOf(now.key) == null) return;
      if (was?.key == now.key && was?.kept == now.kept) return;
      ref.read(draftSyncProvider).moved(now.key);
    });
    return null;
  }

  /// The one open is set to [kept], as its draft brings it, in [project]
  /// where the server lists it, whose roles it then takes.
  void _told(NewChatDraft kept, Project? project) {
    final draft = state;
    if (draft == null || draft.starting != null || draft.kept == kept) return;
    _quietly(() => state = draft.setTo(kept, project));
    if (project?.id != draft.project?.id) {
      _rolesRead = _readRoles(project?.id);
    }
  }

  /// Makes [change] with none of it written back.
  void _quietly(void Function() change) {
    _tells = true;
    change();
    _tells = false;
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
  /// keep theirs*). One the last window left open starts [at] the place it
  /// had (L633), while its project is still there.
  /// It opens on the draft it was kept by (S748), whose words and settings
  /// come as the server tells them, or are here already.
  void open({NewChatPlace? at}) {
    if (state != null) return;
    final (:project, :folder) = _standsAt(at) ?? _startsHere();
    final again = switch (at?.draft) {
      final id? => PlaceBox(DraftPlace.newChat(id)),
      null => null,
    };
    if (again != null) {
      final kept = ref
          .read(newChatDraftsProvider)
          .where((each) => each.key == again)
          .firstOrNull;
      if (kept != null) return _quietly(() => _show(kept));
      // Its chat started, from another device: it stands in the list.
      if (_listsChatOf(ref.read, again)) return;
    }
    final draft = NewChat(
      key: again ?? PlaceBox(DraftPlace.newChat(newSendId())),
      seed: ref.read(seedProvider)(),
      project: project,
      folder: folder,
      at: ref.read(clockProvider).now(),
    );
    again == null ? _show(draft) : _quietly(() => _show(draft));
  }

  /// The project and the folder a new chat takes from where you are.
  ({Project? project, String folder}) _startsHere() {
    final (:project, :from) = startsIn(
      ref,
      viewing: ref.read(rolesViewProvider)?.project,
    );
    return (
      project: project,
      folder:
          project?.folder ??
          switch (from) {
            Chat(inNoProject: false, :final folder?) => folder,
            _ => noProjectFolder,
          },
    );
  }

  /// The project and the folder [place] names; null for none, or for a
  /// project that's gone.
  ({Project? project, String folder})? _standsAt(NewChatPlace? place) {
    if (place == null) return null;
    if (place.project == null) return (project: null, folder: place.folder);
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    for (final project in projects) {
      if (project.id == place.project) {
        return (project: project, folder: project.folder);
      }
    }
    return null;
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

  /// Shows [draft] again as Roles and teams, which it was left for, goes back
  /// (A569): the chat its first message started meanwhile, once it's listed;
  /// else itself, with its words where it had any ([reopen]), or as it stood,
  /// its picks with it and [aim], what its ◎ had set.
  void backTo(NewChat draft, {BoxAim? aim}) {
    final kept = ref.read(newChatDraftsProvider);
    if (kept.any((each) => each.key == draft.key)) return reopen(draft.key);
    if (ref.read(chatKeysProvider.notifier).chatOf(draft.key)
        case final started?) {
      return ref.read(openChatIdProvider.notifier).open(started);
    }
    _show(draft);
    if (aim != null) ref.read(boxAimsProvider.notifier).set(draft.key, aim);
  }

  /// Shows [draft] in the window, in place of what it showed, asking the
  /// server for the roles it can take.
  void _show(NewChat draft) {
    _wrote = null;
    final project = draft.project;
    ref.opening(() {
      state = draft;
      ref.read(openChatIdProvider.notifier).close();
      ref.read(railProvider.notifier).leavePage();
      ref.read(bringInProvider.notifier).leave();
      ref.read(rolesViewProvider.notifier).leave();
    });
    ref.invalidate(agentModelsProvider);
    unawaited(ref.read(agentLooksProvider)());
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
      ref.read(chatActionsProvider).rename(chat, typed);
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

  /// Leaves it. One you sent nothing to goes away, but one with words or a
  /// picture in its box keeps a row of its own, which opens it again, until
  /// you discard it or leave it empty (shell.md, *A new chat's draft keeps its
  /// row*; A206), by when you last wrote in it, which places the row. One
  /// whose first message is on its way is kept too, its row showing again
  /// with the words its box takes back should its start fail; its chat
  /// takes its place once the list holds it. One that goes and never started takes
  /// what its ◎ set with it (A375): a started one's box is its chat's,
  /// under the same key.
  void leave() {
    final draft = state;
    state = null;
    if (draft == null) return;
    final drafts = ref.read(newChatDraftsProvider.notifier);
    // One that started keeps its row until the list holds its chat, which
    // takes its place (A425).
    final listed =
        ref
            .read(chatsProvider)
            .value
            ?.any((chat) => chat.id == draft.started) ??
        false;
    if ((draft.started != null && listed) ||
        (draft.started == null &&
            draft.starting == null &&
            !ref.read(draftWrittenOf(draft.key)))) {
      if (draft.started == null) {
        ref.read(boxAimsProvider.notifier).clear(draft.key);
      }
      drafts._drop(draft.key);
      // Its draft goes with it, on every device.
      if (draft.started == null) ref.read(draftSyncProvider).typed(draft.key);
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
  /// it has started, on their way under the first until then
  /// ([NewChatDrafts._goesAfter]). Once its chat has taken its place, which its
  /// composer shows from the next frame, they go to the chat, which keeps its
  /// key.
  Future<void> send(
    Object key,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
  }) async {
    final draft = state;
    if (draft == null || draft.key != key) {
      final started = ref.read(chatKeysProvider.notifier).chatOf(key);
      if (started == null) return;
      return ref
          .read(draftSyncProvider)
          .send(started, text, images: images, chips: chips);
    }
    if (draft.starting != null) {
      final to = ToStartingChat(
        newChatIdOf(key) ?? draft.sendId ?? '',
        shown: _shownOn(ref, draft.kind, text, chips),
      );
      return ref
          .read(newChatDraftsProvider.notifier)
          ._goesAfter(
            key,
            ref
                .read(keptSendsProvider)
                .made(to, from: key, words: text, images: images, chips: chips),
            to,
            wrote: ref.read(draftSyncProvider).asSent(key),
          );
    }
    // Its draft's own id, by which the server empties its box as it makes its
    // chat, and makes one chat from however many devices (S748).
    final sendId = newChatIdOf(key) ?? newSendId();
    final launching = _launch(
      draft,
      draft.folder,
      text,
      images,
      chips,
      sendId: sendId,
    );
    // Its start, which later messages wait for: the chat the launch names,
    // or the one the list brings first ([_settle]).
    final launched = Completer<ChatId>();
    final launch = launched.future..ignore();
    _launched[launch] = launched;
    // In the frame you send it, its row and its thread show your message
    // on its way, as its chat will (A425): its chat takes its place as the
    // launch names it, or as the list brings it before that, among those
    // that weren't there as you sent it ([_settle]).
    final at = ref.read(clockProvider).now();
    final stands = draft.on(ref.read(agentsProvider).value);
    state = stands.copyWith(
      starting: launch,
      sendId: sendId,
      listed: {...?ref.read(chatsProvider).value?.map((each) => each.id)},
      going: YourMessage(
        id: 'going:${draft.seed}',
        at: at,
        text: _shownOn(ref, stands.kind, text, chips),
        sending: Sending(
          behind: false,
          images: images,
          words: text,
          chips: chips,
        ),
      ),
    );
    // Its own wait, which no other start's touches: one sent while it's
    // on its way, or after its answer was lost, has a wait of its own. It
    // ends as its launch does, or as the notifier goes.
    final late = Timer(Acts.wait, () {
      if (state case final now? when identical(now.starting, launch)) {
        if (now.started == null) state = now.copyWith(late: true);
      } else {
        ref.read(newChatDraftsProvider.notifier)._late(launch);
      }
    });
    ref.onDispose(late.cancel);
    final ChatId chat;
    try {
      chat = await launching;
    } on Refused catch (error, stack) {
      late.cancel();
      if (!launched.isCompleted) launched.completeError(error, stack);
      _refused(launch);
      rethrow;
    } catch (_) {
      // Its answer was lost on its way, as the connection dropped under
      // it, and the server may have started it: it stays on its way,
      // saying so past its wait, until the list brings its chat
      // ([broughtFor]), never as one that wasn't sent (A425's answer 2).
      return;
    }
    late.cancel();
    if (!launched.isCompleted) launched.complete(chat);
    _started(draft, chat);
  }

  /// The server refused the start [launch]: what it starts with is yours to
  /// change again, open or left, its row showing the words its box takes
  /// back, and under them what you sent after them, in order (A635).
  void _refused(Future<ChatId> launch) {
    final drafts = ref.read(newChatDraftsProvider);
    final now = switch (state) {
      final open? when identical(open.starting, launch) => open,
      _ => drafts.where((each) => identical(each.starting, launch)).firstOrNull,
    };
    if (now == null) return;
    // The words that come back stand ahead of what the box holds.
    for (final YourMessage(:text, :sending) in now.after.reversed) {
      ref
          .read(composerDraftsProvider.notifier)
          .restore(
            now.key,
            sending?.words ?? text,
            images: sending?.images ?? const [],
          );
    }
    if (identical(state?.starting, launch)) {
      state = now.copyWith(
        starting: null,
        going: null,
        after: const [],
        late: false,
      );
    }
    ref.read(newChatDraftsProvider.notifier)._failed(launch);
  }

  /// [draft], which the last start left on its way, goes on: it's open as it
  /// was then where the window opened on it (A517).
  void _goesOn(NewChat draft) {
    if (state?.key == draft.key) state = draft;
  }

  /// [message] goes after its first, where it's the one open whose start is
  /// [launch].
  void _follows(Future<ChatId> launch, YourMessage message) {
    if (state case final now? when identical(now.starting, launch)) {
      state = now.copyWith(after: [...now.after, message]);
    }
  }

  /// [draft]'s agent started in [chat], as the launch answered or the list
  /// brought it first: its chat carries on in its place.
  void _started(NewChat draft, ChatId chat) {
    if (ref.read(chatKeysProvider)[chat] == draft.key) return;
    ref.read(chatKeysProvider.notifier).keep(chat, draft.key);
    final now = state;
    if (now == null || now.key != draft.key) {
      // Left as it started: its chat takes its row once the list holds it.
      ref.read(newChatDraftsProvider.notifier)._startedIn(draft.key, chat);
      return;
    }
    // A name given as it started renames its chat, as its header would.
    if (now.name != draft.name) {
      ref.read(chatActionsProvider).rename(chat, now.name ?? '');
    }
    state = now.copyWith(started: chat, late: false);
    _settle(ref.read(chatsProvider).value);
  }

  /// Starts [draft]'s agent in [folder] with [text], its [images] and its
  /// [chips]. One in a role starts once the roles it can take there are
  /// read ([_rolesRead]), in the role, on the agent and with the picks that
  /// read settles, as one moved out of the project whose role it was starts
  /// in none ([NewChat.withRoles]); one in none starts at once, as nothing
  /// that read settles changes it. On the agent it stands on ([NewChat.on]),
  /// waiting for the registry while it's read ([launchAgentOf]): never on an
  /// agent the server doesn't know, nor on one that isn't on the PC. It goes
  /// under [sendId], made as you sent it, the same when it goes again after a
  /// drop, which the server launches once (S629; A445).
  Future<ChatId> _launch(
    NewChat draft,
    String folder,
    String text,
    List<YourImage> images,
    List<MessageChip> chips, {
    required String sendId,
  }) async {
    if (draft.role != null) await _rolesRead;
    final now = switch (state) {
      final now? when now.key == draft.key => now,
      _ => draft,
    };
    final kind = await launchAgentOf(ref, now.kind);
    final settled = now.on(ref.read(agentsProvider).value);
    return ref
        .read(keptSendsProvider)
        .send(
          ToNewChat(
            kind: kind,
            folder: folder,
            seed: settled.seed,
            role: settled.role,
            // What you picked, and the effort its card shows beside a model
            // named with none (S716): the server takes the rest from the
            // role's file, else the agent's own. A pick by the id its tab
            // showed (L428; A350).
            model: settled.pickedModel,
            effort: settled.effortNamed(listsNow(ref, kind)),
            name: draft.name,
          ),
          words: text,
          from: draft.key,
          images: images,
          chips: chips,
          sendId: sendId,
        );
  }

  /// Opens its chat in its place once the list holds it, and its model
  /// with it, so that its thread opens from it at once. A chat the list
  /// brings as its first message is on its way, before the launch answers,
  /// that wasn't there as you sent it, from its seed, is its own (A425's
  /// answer 3).
  /// The model of [chat] came, as the chats' store tells it
  /// ([ChatModels]): the one this one started takes its place once listed,
  /// its thread read with your message in it, so that the message never
  /// leaves for a frame. The store tells it, as the store follows the chat
  /// open, which follows this one.
  void modelCame(ChatId chat) {
    if (state?.started == chat) _settle(ref.read(chatsProvider).value);
  }

  void _settle(List<Chat>? chats) {
    final draft = state;
    if (draft == null) return;
    final started = draft.started;
    if (started == null) {
      final brought = broughtFor(draft, chats);
      if (brought == null) return;
      // Started from another device: what's sent here goes to its chat.
      if (draft.starting == null) {
        state = draft.copyWith(starting: Future.value(brought));
      } else {
        _startedBy(draft, brought);
      }
      return _started(draft, brought);
    }
    if (!(chats ?? const []).any((c) => c.id == started) ||
        !ref.read(chatModelsProvider).containsKey(started)) {
      return;
    }
    ref.read(openChatIdProvider.notifier).open(started);
  }
}

/// What completes each first message's start ([NewChat.starting]) once its
/// chat is known: the launch's answer, or the list bringing the chat first,
/// as when that answer was lost.
final _launched = Expando<Completer<ChatId>>('launched');

/// [words], a new chat's, as [kind]'s agent gets them, which their bubble
/// shows ([writtenFor]).
String _shownOn(
  Ref ref,
  AgentKind? kind,
  String words,
  List<MessageChip> chips,
) =>
    writtenFor(words, chips, ref.read(agentProvider(kind ?? AgentKind.claude)));

/// A new chat's message on its way, known by [id] and showing [text], as
/// [sent] says it.
YourMessage _goingAs(
  KeptSend sent, {
  required String id,
  required String text,
}) => YourMessage(
  id: id,
  at: sent.at,
  text: text,
  sending: Sending(
    behind: false,
    images: sent.images,
    words: sent.words,
    chips: sent.chips,
  ),
);

/// [draft]'s start known as [chat], for the messages that wait for it.
void _startedBy(NewChat draft, ChatId chat) {
  if (_launched[draft.starting ?? Object()] case final launched?
      when !launched.isCompleted) {
    launched.complete(chat);
  }
}

/// [draft]'s chat among [chats], as the list brought it before its start
/// answered, or with that answer lost: the one carrying the id its start
/// went with (S629; A445); from a server before it, whose chats carry none,
/// one that wasn't listed as its first message went, from its seed (A425's
/// answer 3); null with none.
/// One sent from another device carries the id its draft is kept by (S748).
ChatId? broughtFor(NewChat draft, List<Chat>? chats) {
  final sendId = draft.sendId ?? newChatIdOf(draft.key);
  return (chats ?? const <Chat>[])
      .where(
        (chat) => switch (chat.sendId) {
          final id? => id == sendId,
          null =>
            draft.starting != null &&
                !draft.listed.contains(chat.id) &&
                chat.seed == draft.seed,
        },
      )
      .firstOrNull
      ?.id;
}

/// What the box of the new chat known by a key holds, as its row says it
/// after Draft: (A206): the words you wrote, the markers of its pictures left
/// out, or with none its pictures ([picturesLine]; L682); none while it
/// holds neither.
final draftLineOf = Provider.autoDispose.family<String, Object>((ref, key) {
  final held = ref.watch(
    composerDraftsProvider.select((drafts) => drafts[key] ?? ''),
  );
  final words = withoutImageMarks(held).trim();
  if (words.isNotEmpty) return words;
  final pictures = waitingIn(
    held,
    ref.watch(composerImagesProvider.select((images) => images[key])) ??
        const [],
  ).length;
  return pictures == 0 ? '' : picturesLine(pictures);
});

/// The new chats you left with words or a picture in their boxes, or whose
/// first message was on its way as you left them (shell.md, *A new chat's
/// draft keeps its row*; A206, L682), the one you left last first, and the
/// one of them open again: each keeps a row of its own among the chats, by
/// when you last wrote in it, while its box holds either, until you discard
/// it, open it again and leave it empty, or its chat starts. With them stand
/// the ones your other devices have, open or left there, and what the last
/// start left, as their drafts bring them (S748; [NewChatDrafts.told]).
final newChatDraftsProvider = NotifierProvider<NewChatDrafts, List<NewChat>>(
  NewChatDrafts.new,
);

class NewChatDrafts extends Notifier<List<NewChat>> {
  /// How many rows were given an id, which the next one's follows.
  var _rows = 0;

  @override
  List<NewChat> build() {
    ref.listen(chatsProvider, (_, chats) => _settle(chats.value));
    // One whose project the server hadn't listed yet stands in it now.
    ref.listen(projectsProvider, (_, projects) {
      for (final draft in [...state]) {
        if (draft.project == null && draft.projectId != null) {
          _set(draft.key, draft.kept);
        }
      }
    });
    return const [];
  }

  /// The draft of the new chat known by [key] is [draft], as another device
  /// left it, or the last start here: it stands among the chats while its box
  /// holds words, by when it was last written in, [at], and opens as it was
  /// set. One that holds nothing went, discarded there or sent; open here, it
  /// stays open, its box empty. Never for one that's its chat's
  /// ([startsFrom]).
  void told(Object? key, BoxDraft draft, {DateTime? at}) {
    if (key == null) return;
    final kept = draft.newChat;
    if (kept == null) {
      if (!draft.holds && ref.read(newChatProvider)?.key != key) _drop(key);
      return;
    }
    final wrote = at ?? ref.read(clockProvider).now();
    final had = state.where((each) => each.key == key).firstOrNull;
    final open = ref.read(newChatProvider);
    _keep(
      (had ??
              (open?.key == key ? open : null) ??
              NewChat(
                key: key,
                seed: kept.seed ?? ref.read(seedProvider)(),
                folder: kept.folder ?? noProjectFolder,
                at: wrote,
              ))
          .copyWith(row: had?.row ?? _nextRow(), wrote: wrote),
    );
    _set(key, kept);
  }

  /// The one known by [key] is set to [kept], open or left.
  void _set(Object key, NewChatDraft kept) {
    final project = ref
        .read(projectsProvider)
        .value
        ?.where((project) => project.id == kept.project)
        .firstOrNull;
    state = List.unmodifiable([
      for (final each in state)
        each.key == key ? each.setTo(kept, project) : each,
    ]);
    if (ref.read(newChatProvider)?.key == key) {
      ref.read(newChatProvider.notifier)._told(kept, project);
    }
  }

  /// The new chat [kept] starts by [to], which the last start left on its
  /// way, goes on (A517): its row stands among the chats again, its first
  /// message in it, until its chat takes its place. One the server refuses,
  /// or too old to go, keeps its row, its words back in its box, saying
  /// why; never one whose chat the list brought, as the server took it.
  Future<void> goOn(KeptSend kept, ToNewChat to) async {
    final key = PlaceBox(kept.box ?? DraftPlace.newChat(kept.sendId));
    final launched = Completer<ChatId>();
    final launch = launched.future..ignore();
    _launched[launch] = launched;
    final going = NewChat(
      key: key,
      seed: to.seed,
      project: ref
          .read(projectsProvider)
          .value
          ?.where((project) => project.folder == to.folder)
          .firstOrNull,
      folder: to.folder,
      at: kept.at,
      kind: to.kind,
      kindChosen: true,
      role: to.role,
      roleChosen: to.role != null,
      pickedModel: to.model,
      pickedEffort: to.effort,
      name: to.name,
      starting: launch,
      sendId: kept.sendId,
      listed: {...?ref.read(chatsProvider).value?.map((each) => each.id)},
      going: _goingAs(
        kept,
        id: 'going:${to.seed}',
        text: _shownOn(ref, to.kind, kept.words, kept.chips),
      ),
      row:
          state.where((each) => each.key == key).firstOrNull?.row ?? _nextRow(),
      wrote: kept.at,
    );
    _keep(going);
    final open = ref.read(newChatProvider.notifier).._goesOn(going);
    _settle(ref.read(chatsProvider).value);
    try {
      final chat = await ref
          .read(keptSendsProvider)
          .go(kept, to, from: key, waited: true);
      if (!launched.isCompleted) launched.complete(chat);
      open._started(going, chat);
    } on Refused catch (refused, stack) {
      if (launched.isCompleted) return;
      launched.completeError(refused, stack);
      open._refused(launch);
      ref
          .read(composerDraftsProvider.notifier)
          .restore(key, kept.words, images: kept.images, why: refused.reason);
    }
  }

  /// [kept], which you sent after the first message of the new chat [to]
  /// names, that the last start left waiting, goes on, once that one does
  /// ([goOn]). With no start of its on its way, nor its chat known, its words
  /// are back in its box.
  Future<void> goAfter(KeptSend kept, ToStartingChat to) => _goesAfter(
    PlaceBox(DraftPlace.newChat(to.start)),
    kept,
    to,
    wrote: DraftAsSent.kept(kept),
  );

  /// [kept] goes after the first message of the new chat known by [key], whose
  /// start is on its way, and shows under it until then (A635). This device
  /// keeps it as it does any send that waits ([KeepsSends.until]), and once
  /// its chat is known it's one of that chat's own, sent there in its thread
  /// ([ThreadNotifier.goOn]). It [wrote] its box's draft so: what's written
  /// there since stays, on every device (A612). Refused, the start gives its
  /// words back with its own ([NewChatNotifier._refused]).
  ///
  /// Where the list brought the chat first, the server took its start, whose
  /// answer was lost, as Ruddr closed on it: [kept] goes to that chat.
  Future<void> _goesAfter(
    Object key,
    KeptSend kept,
    ToStartingChat to, {
    required DraftAsSent wrote,
  }) async {
    final starting = switch (ref.read(newChatProvider)) {
      final open? when open.key == key => open.starting,
      _ => _keptAs(key, state)?.starting,
    };
    final keeps = ref.read(keptSendsProvider);
    final chats = ref.read(chatKeysProvider.notifier);
    var chat = starting == null ? chats.chatOf(key) : null;
    if (starting != null) {
      final message = _goingAs(
        kept,
        id: 'going:${kept.sendId}',
        text: to.shown,
      );
      state = List.unmodifiable([
        for (final each in state)
          identical(each.starting, starting)
              ? each.copyWith(after: [...each.after, message])
              : each,
      ]);
      ref.read(newChatProvider.notifier)._follows(starting, message);
      try {
        chat = (await keeps.until(
          kept,
          (_) => starting,
          from: key,
          draft: wrote,
        ))!.made;
      } on Refused {
        // Its start gave its words back; with its chat known, that chat's
        // thread does, too old to go as they are.
        chat = chats.chatOf(key);
        if (chat == null) return;
      }
    }
    if (chat == null) {
      keeps.letGo(kept.sendId);
      ref
          .read(composerDraftsProvider.notifier)
          .restore(key, kept.words, images: kept.images);
      return;
    }
    final its = ToChat(chat, shown: to.shown);
    final going = kept
        .wroteAs(wrote.version, writing: wrote.writing)
        .goingTo(its);
    // Kept as its chat's from here, until it has it.
    keeps.keep(going);
    ref.read(draftSyncProvider).went(key);
    await ref
        .read(threadProvider(chat).notifier)
        .goOn(going, its, waited: false);
  }

  /// The one known by [key], left, started in [chat]: its row stands until
  /// the list holds the chat, which takes its place (A425).
  void _startedIn(Object key, ChatId chat) {
    state = List.unmodifiable([
      for (final each in state)
        each.key == key ? each.copyWith(started: chat, late: false) : each,
    ]);
    _settle(ref.read(chatsProvider).value);
  }

  /// Each left one whose chat [chats] holds goes, its chat's row in its
  /// place; one whose start hasn't answered, as its answer was lost, starts
  /// in the chat [chats] brings for it ([broughtFor]). The one open again
  /// is its new chat's to settle.
  void _settle(List<Chat>? chats) {
    if (state.isEmpty || chats == null) return;
    final open = ref.read(newChatProvider)?.key;
    final listed = {for (final chat in chats) chat.id};
    var changed = false;
    final kept = <NewChat>[];
    for (final draft in state) {
      var now = draft;
      if (now.key != open && now.started == null) {
        if (broughtFor(now, chats) case final chat?) {
          if (now.starting != null) _startedBy(now, chat);
          ref.read(chatKeysProvider.notifier).keep(chat, now.key);
          now = now.copyWith(started: chat, late: false);
          changed = true;
        }
      }
      if (now.key != open && listed.contains(now.started)) {
        changed = true;
        continue;
      }
      kept.add(now);
    }
    if (changed) state = List.unmodifiable(kept);
  }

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
      identical(each.starting, launch)
          ? each.copyWith(
              starting: null,
              going: null,
              after: const [],
              late: false,
            )
          : each,
  ]);

  /// The one whose first message went as [launch] has been on its way
  /// past its wait (A425).
  void _late(Future<ChatId> launch) => state = List.unmodifiable([
    for (final each in state)
      identical(each.starting, launch) ? each.copyWith(late: true) : each,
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
    ref.read(draftSyncProvider).typed(key);
  }
}

/// Whether [draft], open in the window, stands among the chats as its
/// draft's row, where it stood as you opened it again (A206): once you've
/// left it with words or a picture, while its box holds either, [written],
/// and while its first message goes on to start its chat, whose row its row
/// becomes.
/// Emptied, its draft is gone (shell.md, *A new chat's draft keeps its
/// row*), and it's a new chat with nothing in its box, its row on top.
bool draftStands(NewChat draft, {required bool written}) =>
    draft.row != null &&
    (written || draft.starting != null || draft.started != null);

/// Whether the box of the new chat known by [key] holds what its row reads,
/// words or a picture ([draftLineOf]), to watch: it tells only as that
/// changes.
ProviderListenable<bool> draftWrittenOf(Object key) =>
    draftLineOf(key).select((line) => line.isNotEmpty);

/// The rows of the new chats you left with words or a picture in their
/// boxes, as the list places them among the chats (A206): each while its
/// box holds either, and the one open again while it stands there
/// ([draftStands]), where it stands until you leave it, as an opened chat's row does; one left as
/// its first message went, while that message is on its way. The list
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
          // One left as its first message went keeps its row while the
          // message is on its way, its box emptied as it went (A425).
          : draft.going != null || ref.watch(draftWrittenOf(draft.key)))
        draft.chatAs(draft.row!),
  ];
});
