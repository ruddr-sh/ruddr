import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart'
    show Listenable, ValueListenable, immutable, listEquals, setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/page_files.dart' show ByteRange, PagePart;

import '../model/star.dart';
import '../model/account.dart';
import '../model/agents.dart';
import '../model/awake.dart';
import '../model/background_opened.dart';
import '../model/box_draft.dart';
import '../model/call.dart';
import '../model/change.dart';
import '../model/check_log.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/feedback.dart';
import '../model/files.dart';
import '../model/found.dart';
import '../model/issues.dart';
import '../model/chat_find.dart';
import '../model/chat_model.dart';
import '../model/chat_on.dart';
import '../model/links.dart';
import '../model/live_terminal.dart';
import '../model/routine.dart';
import '../model/machine.dart';
import '../model/named_file.dart';
import '../model/markdown_edits.dart';
import '../model/page.dart';
import '../model/pairing.dart';
import '../model/pause_all.dart';
import '../model/phone_pairing.dart';
import '../model/picture.dart';
import '../model/project.dart';
import '../model/project_kept.dart';
import '../model/project_numbers.dart';
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/quoted_words.dart';
import '../model/review.dart';
import '../model/review_arrival.dart';
import '../model/review_tests.dart';
import '../model/role.dart';
import '../model/scroll_stretch.dart';
import '../model/shortcuts.dart';
import '../model/state.dart';
import '../model/thread.dart';
import '../model/unposted.dart';
import '../model/work.dart';

import 'acts.dart';
import 'clock.dart';
import 'device_pictures.dart';
import 'reach.dart';

/// Your first note on an issue no chat holds yet (S591's `noteTo`; A429):
/// what it's on, by its path, the server's element, `post`, `comment-<id>`
/// or `issue`; your words; the words of the issue's it quotes, where they
/// start in its Markdown; the images and chips it carries; and whether it
/// [drafts], as Draft reply asks your reply on GitHub from it.
typedef IssueFirstNote = ({
  String path,
  String words,
  QuotedWords? quoted,
  List<YourImage> images,
  List<MessageChip> chips,
  bool drafts,
});

/// What the server tells of a check as it's watched
/// ([Backend.watchReviewCheck]): the [check] whole, and the last [lines] of the
/// step it ended at, once, as its log comes.
typedef CheckTold = ({CheckRead check, CheckLogLines? lines});

/// What the window reads from the server (SPEC §12.3), behind one interface.
abstract interface class Backend {
  /// How many texts [filesNamed] takes at once, and how many words of each.
  static const filesNamedTexts = 40;
  static const filesNamedWords = 200;

  /// Every chat: the list now, then the list again after each change, one
  /// by one; a [ChatListing] says when the server listed them all again.
  Stream<List<Chat>> watchChats();

  /// The chats in the list as the server keeps them for the window (S154;
  /// A131): the chats listed now, each one's model whole, then each change
  /// in the order it happens, and again from the list after a dropped
  /// connection. A chat's views draw from its model, and opening it reads
  /// nothing. [view], this device's largest view of a chat, is what each
  /// model's history above its turn fills (A170).
  ///
  /// [holds] is asked, each time the stream opens, for the marks of the
  /// chats the window holds, each as it was last told ([ChatMarked]), none
  /// as it first opens: the server compares each, and tells what stands as
  /// held in place of telling it again ([ChatModelHeld]; A460). With none
  /// given, no chat is marked, and each comes whole.
  ///
  /// A phone's first one tells the chats it kept before the server's (A619),
  /// as of no server yet ([ChatsListed.asKept]), the one you have open ahead
  /// of the others, which [opens] says, however you opened it.
  ///
  /// While [rests] is true, as with nobody seeing the window, it hears
  /// nothing from the server: it says that it dropped as [rests] turns, and
  /// opens again as after a drop once it turns back (A653).
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  });

  /// [chat]'s model as it stands (S154, `chat.model`), in the stream's
  /// shapes: read only as an archived chat opens, which the models' stream
  /// doesn't list, or one behind others on it (A455). An archived one's is
  /// whole, and nothing of it comes after. One the stream lists comes with
  /// its messages, every other part on its way there
  /// ([ChatModel.follows]), until the stream's own copy, which says by the
  /// [ChatModel.answerKey] that it holds them all (S728); from a server
  /// before that, it's whole, with no key. One the server doesn't have is
  /// refused.
  Future<ChatModel> model(ChatId chat);

  /// The page of [chat]'s history that ends where [before] says, above its
  /// turn ([ThreadPage.before]) or above a page read before, with the
  /// decisions and pages its items hold, as they stand (S154): read as you
  /// scroll up to it. By [pieces], what the thread draws (S598): a page as
  /// tall as the fill above its turn, its messages, cards and lines whole,
  /// each run as its last four lines with a rest before them
  /// ([RunRest]); else, and from a server before S598, or where its map
  /// isn't cut yet, 50 items. The thread takes either.
  Future<ChatHistory> history(
    ChatId chat,
    String before, {
    bool pieces = false,
  });

  /// The history above [chat]'s turn that fills the first view of the
  /// devices' chat panel (A170, `chat.fill`), as its model would hold it,
  /// with the decisions and pages its items hold, for the fill [key] names
  /// ([ChatModel.fillKey]): read as a chat whose model leaves it out opens,
  /// as a member's. It names the key it filled for, the server's as it
  /// answers ([ChatHistory.fillKey]): one that isn't [key] comes at once,
  /// with no items.
  Future<ChatHistory> fill(ChatId chat, String key);

  /// The whole of an item of [chat]'s that its model or a page of its
  /// history holds cut, from where it is, [ThreadItem.wholeAt] (S154): its
  /// words, summary or result past their 1,024 characters. Read as it opens. One whose line no longer holds it,
  /// as once Claude deleted its history, is refused.
  Future<ThreadItem> item(ChatId chat, String wholeAt);

  /// [chat]'s message [id] whole, by its item's id, however far back it was
  /// said (`chat.message`, A626): what a reply you began is on, where the
  /// pages this window holds don't have it. One the chat doesn't have is
  /// [Refused]; a server from before it has no such call, and fails.
  Future<ThreadItem> message(ChatId chat, String id);

  /// A page of [chat]'s thread: its newest, or the one that ends where
  /// [before] says.
  Future<ThreadPage> page(ChatId chat, {String? before});

  /// Sends [text] to [chat]'s agent, straight in even while it works: it
  /// takes it at its next step (shell.md, *Send as in the TUI*). Its
  /// [images] go with it: the server keeps each in the chat's folder, and
  /// the agent gets their paths after the words (S72). One the server
  /// refuses, over 20 MB or not an image by its bytes, refuses it all. It
  /// clears the chat's draft, unless it [keepsDraft], as a note sent from
  /// Notes does (L153, L156). Its [chips], the skills, commands and files
  /// you picked in it, reach the agent in its own form (S230); one that
  /// starts with a command its terminal keeps is [Refused]. With its
  /// [sendId], the app's id for it, it's typed once, through a restart
  /// (S301): a send of an id sent before types nothing, and answers as the
  /// first did. One that [stopsLoop], a loop's Stop from its strip, which
  /// no command takes, asks its agent in words, and draws as that stop,
  /// never as your message (S531; goals.md, *Stop for Claude's loop asks
  /// the agent*): its send's record says so, which only a send with its
  /// [sendId] keeps, so a stop goes with one.
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  });

  /// What became of [chat]'s send [sendId], as the server, caught up with
  /// the chat, says (S307): typed, as the item it became; saved, not typed
  /// yet; refused, and why; or no record of it, which a caught-up server
  /// says only of one it never got.
  Future<SendFate> sendFate(ChatId chat, String sendId);

  /// The picture [id], one you sent, that is [at] a place, as
  /// [YourMessage.images] and a note's name it: large enough to cover
  /// [room], or whole with none. At once where this device holds it, and
  /// read from the server only where it doesn't have it (A585).
  ///
  /// One in words on GitHub ([InGitHubWords]) is named by its address, as they have it,
  /// and fits inside [room] (A813). It throws a [Refused] for one that can't come,
  /// which [Refused.passes] where trying again may change it.
  FutureOr<Picture> readPicture(String id, PictureAt at, {PictureRoom? room});

  /// The pictures this device has, yours and the small ones the server draws
  /// ([DevicePictures.drawn]).
  DevicePictures get pictures;

  /// Presses [chat]'s agent's stop key, which ends its turn: what you queued
  /// goes in as its next one (SPEC §9.4).
  Future<void> interrupt(ChatId chat);

  /// Pulls [chat]'s queued messages back, as Up does in Claude's own box
  /// (shell.md, *Up takes the queue back*), and answers with their words,
  /// the oldest first, a line apart, and the images they carried, which
  /// [image] reads (S72), or null when none came back: the thread's change
  /// names them [ThreadChange.pulled]. One the server refuses, as for a
  /// Codex agent, or while a dialog is open, is [Refused].
  Future<PulledMessages?> pullQueue(ChatId chat);

  /// Pulls back what you queued in [chat]'s composer, or in the box of its
  /// thread [thread], and leaves the rest of its agent's queue as it was
  /// (S934): each message that came back, the oldest first, and none when the
  /// agent took them all first. Refused as [pullQueue] is, and a server from
  /// before it lacks it, which it says as its error (`ServerLacks`).
  Future<List<PulledMessage>> pullQueueOf(ChatId chat, {ChatThreadId? thread});

  /// Answers [approval], an Allow? of [chat]'s agent: Allow or Deny. The
  /// first answer counts, from any device; the Allow? leaves the chat once the
  /// agent took it or it expired (SPEC §10). Answers what it had come to
  /// before this answer, which then counts for nothing; null where this one
  /// counts.
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  });

  /// [chat]'s agent's live terminal, watched, for the screen view (S142,
  /// S228; terminal.md): its size, then its output from hc's history and
  /// the screen it shows now on, a new size before the output drawn at it,
  /// and its end when its program ends, the last.
  ///
  /// [view] tells the view's size first, as it opens, which the watch waits
  /// for, and again as it changes: the terminal takes the narrowest open
  /// view's size ([TerminalViewSized]). It tells how many bytes of the
  /// output have been drawn, in all, as they are ([TerminalDrawn]): past a
  /// mebibyte sent and not drawn, the server sends no more until they are,
  /// and then paints the screen afresh. And it tells what you type, as a
  /// terminal sends it ([TerminalTyped]). A drop of the server's connection
  /// is watched again, as the other streams are, a [TerminalDropped]
  /// telling it, the view's last size told first again, after which the
  /// count starts again from 0. Its end ends it; a refusal, as for a chat
  /// with no live agent, ends it as [Refused]; cancelling it lets hc's
  /// viewer go.
  Stream<TerminalEvent> terminal(ChatId chat, Stream<TerminalViewEvent> view);

  /// Chat [chat]'s terminals of yours, its team's (S378; terminal.md, *A
  /// chat's own terminals*): a member's chat lists its coordinator's. The
  /// list now, each chat's oldest first, then the list again each time it
  /// changes, and again from the server's after a drop of its connection.
  /// One the server refuses ends it as [Refused].
  Stream<List<ChatTerminal>> watchChatTerminals(ChatId chat);

  /// Where chat [chat]'s subagents are now, by their ids among what it runs in
  /// the background ([Chat.background]; A765), and how the newest that ended did
  /// ([SubagentsNow]): now, then all of them again as one starts, moves on, at
  /// most once a second, or ends, and again from the server's after a drop of its
  /// connection. They're read only while this is watched, as by a view of the
  /// chat or the list it opens. From a server that reads none, nothing is told.
  Stream<SubagentsNow> watchSubagents(ChatId chat);

  /// What chat [chat] is on, on GitHub (S1027; review.md, *What a chat is on*):
  /// now, then all of it again each time any of it moves, and again from the
  /// server's after a drop of its connection. It's read only while this is
  /// watched, for the chat in front alone. A chat on nothing, and any from a
  /// server before it, is told [ChatOn.nothing].
  Stream<ChatOn> watchOn(ChatId chat);

  /// Takes the pull request or the issue [number] of [repository], one you
  /// linked ([ChatPull.linked], [ChatIssue.linked]), off what chat [chat] is on,
  /// on every device, until you link it there again (S1027).
  Future<void> unlink(ChatId chat, String repository, int number);

  /// The run of chat [chat]'s subagent [id] while it's open, as a chat's thread
  /// (A766): what it says of itself ([SubagentRunTold]) and its newest page
  /// ([SubagentRunPage]), then each as it moves, and both again after a dropped
  /// connection. It opens once it ended too, for as long as its agent's program
  /// keeps it: one that it let go, and one whose record can't be read, say so
  /// ([SubagentRun.unreadable]), with what it was asked alone for a page, or none.
  Stream<SubagentRunChange> watchSubagentRun(ChatId chat, String id);

  /// The page of that run that ends where [before] says, as [threadPage] reads a
  /// chat's thread's.
  Future<ThreadPage> subagentRunPage(ChatId chat, String id, String before);

  /// The command [id] that chat [chat]'s agent left running, with the end of
  /// what it printed (A766): now, then again as that moves, and again after a
  /// dropped connection. It opens once it ended too, as a subagent's run does.
  Stream<CommandRun> watchCommandRun(ChatId chat, String id);

  /// Project [project]'s terminals of yours, every chat's of it, each
  /// listed under its team's chat (S378; terminal.md, *A chat's own
  /// terminals*, p8 A): the list now, then again each time it changes, and
  /// again from the server's after a drop of its connection. A chat with
  /// none has none listed. One the server refuses ends it as [Refused].
  Stream<List<ChatTerminal>> watchProjectTerminals(ProjectId project);

  /// Project [project]'s routines, every chat's of it, on and off (S682;
  /// routines.md): the list now, then again each time one is set, changes,
  /// runs or goes, and again from the server's after a drop of its
  /// connection. With no [project], those of the chats in none. An archived
  /// chat's aren't listed, as they're stopped until it's reopened. One the
  /// server refuses ends it as [Refused].
  Stream<List<Routine>> watchRoutines(ProjectId? project);

  /// The routines that go with chat [chat] as it's deleted (S745;
  /// routines.md, *When its chat goes*): its own and, a coordinator's, its
  /// members', on and off, an archived chat's among them, though they
  /// stopped with it. The list now, then again each time it changes, and
  /// again from the server's after a drop of its connection; null, once,
  /// from a server from before it, which can't say. One the server refuses
  /// ends it as [Refused].
  Stream<List<Routine>?> watchRoutinesWith(ChatId chat);

  /// The switch of the routine [routine]: turned on, [active], it runs from
  /// its next time on; off, it doesn't, and keeps its times. One the server
  /// refuses is [Refused].
  Future<void> setRoutineActive(RoutineId routine, {required bool active});

  /// Deletes the routine [routine], which runs no more. One the server
  /// refuses is [Refused].
  Future<void> deleteRoutine(RoutineId routine);

  /// Undo of [deleteRoutine]: the routine [routine] comes back as it was,
  /// running from its next time on. One the server refuses is [Refused].
  Future<void> undeleteRoutine(RoutineId routine);

  /// Starts a terminal of yours from chat [chat]: your login shell, its
  /// team's, in the team's chat's folder, and answers with it as hc started
  /// it. One the server refuses, as with hc away, is [Refused].
  Future<ChatTerminal> startChatTerminal(ChatId chat);

  /// The terminal of yours at [address], watched and typed into as
  /// [terminal] watches an agent's, [view] telling the same: sized to the
  /// narrowest open view, and never narrow, as no reader watches it. One
  /// whose shell ended gives its last screen, then its end. Opening and
  /// closing it marks it seen, for every device.
  Stream<TerminalEvent> chatTerminal(
    String address,
    Stream<TerminalViewEvent> view,
  );

  /// A tab's ×: stops the terminal of yours at [address] and removes it, or
  /// removes it once its shell ended. One the server refuses is [Refused].
  Future<void> endChatTerminal(String address);

  /// Starts [kind]'s agent in [folder] with [task] as its first message, and
  /// [images] with it as [send] sends them, in a new chat whose avatar is
  /// drawn from [seed], in [role], a role's name, or in none when it's null,
  /// and returns that chat. A role the server hasn't got fails it. It runs
  /// on [model] and at [effort], what you picked, by their names in its
  /// agent's lists, and on what its role's file names for either you didn't
  /// pick, else on its agent's own (picker.md, *A new chat*; S85). Its chat
  /// is named [name], yours, which its agent's titles never replace, as
  /// after [rename]; with none, its agent titles it (L178). The [chips] you
  /// picked in [task] reach its agent in its own form, as [send]'s do.
  /// With its [sendId], the app's id for it, it launches once, and the
  /// chat's row carries the id (S629; A445).
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  });

  /// What a box in [chat] lists for its agent (S230; shortcuts.md): its
  /// skills and commands as the agent lists them in the chat's folder and
  /// role, and those its terminal keeps; the kept answer at once, then a
  /// fresh one as the agent is asked again, as at a new session. An agent
  /// that lists nothing gives empty lists.
  Stream<ChatShortcuts> watchShortcuts(ChatId chat);

  /// What a new chat's box lists for [kind]'s agent in [folder], in [role],
  /// [project]'s own when it has one, as [watchShortcuts] gives a chat's.
  Stream<ChatShortcuts> watchShortcutsFor(
    AgentKind kind,
    String folder, {
    String? role,
    ProjectId? project,
  });

  /// What folder [path] on this machine holds, for `#` with a path from
  /// `~/` or `/` (S230): its folders, then its files, each path as [path]
  /// writes the folder. One that is no folder there is [Refused].
  Future<List<FilesEntry>> machineFolder(String path);

  /// The roles a new chat can start in, as the server reads its roles/
  /// folder now, by name (SPEC §19): yours, and with [project] that
  /// project's own too, each of yours it replaces marked so (S101).
  Future<List<Role>> roles({ProjectId? project});

  /// Tells when to read [roles], [teams] and [roleFile] again (A569): as it
  /// starts, then each time the file of a role or a team template of yours,
  /// or with [project] of its own, was written, came or went, by your apps
  /// or by anyone. It ends, having told nothing, with a server before it.
  Stream<void> watchRoles({ProjectId? project});

  /// Role [name] of [place], its body whole, as Roles and teams edits it;
  /// [project] names the project for its own (S101).
  Future<RoleFile> roleFile(
    String name,
    TemplatePlace place, {
    ProjectId? project,
  });

  /// Writes [file] where its role's place says, a new role or one changed,
  /// and returns it as its file holds it now (S101). Over the file as it was
  /// read alone: one that changed since is refused as [FileChanged], and
  /// nothing is written (A569).
  Future<RoleFile> saveRole(RoleFile file, {ProjectId? project});

  /// Moves [project]'s role [name] from [from] to [to], its file with it,
  /// and returns it as it stands there (S101).
  Future<RoleFile> moveRole(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  });

  /// Every team template, by name, as [roles] lists the roles (S101).
  Future<List<TeamTemplate>> teams({ProjectId? project});

  /// Writes [team] where its place says, and returns it as its file holds
  /// it now (S101); one whose file changed since is refused as [saveRole]
  /// refuses a role.
  Future<TeamTemplate> saveTeam(TeamTemplate team, {ProjectId? project});

  /// Moves [project]'s team template [name] from [from] to [to], as
  /// [moveRole] moves a role (S101).
  Future<TeamTemplate> moveTeam(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  });

  /// Save as a template (agents.md, *A chat's menu*; S101): writes
  /// [coordinator]'s team as template [name] in [place], its project's own
  /// or yours: its coordinator's role and what it runs on, then each member
  /// that hasn't ended, with a role, by its name, its role and what it runs
  /// on. Returns it as its file holds it now.
  Future<TeamTemplate> saveTeamFrom(
    ChatId coordinator,
    String name,
    TemplatePlace place,
  );

  /// New team (agents.md, *Templates*; S101): starts [team] in [folder],
  /// its coordinator, then each member, idle, each in its role, and
  /// returns the coordinator's chat.
  Future<ChatId> startTeam(String folder, TeamTemplate team);

  /// Each agent's models and efforts, as the server's settings list them,
  /// with any model a role names (picker.md, *The lists*; S85's
  /// agents.models): none from a server without them.
  Future<List<AgentModels>> agentModels();

  /// Each agent Ruddr runs, as the server's registry describes it, in its
  /// order (S180's agents.descriptors; A147): its name, its program, its
  /// mark and what it can do, as they come with the chat list (A621), or as
  /// they're read once as the app starts, the first to answer; and once again
  /// after the server is back from a drop ([Reach.heardAgain]), as from its
  /// update's restart, read only from a server whose list has none. The chat
  /// list waits for it, as each chat's stop reads what its agent can do. As
  /// the server describes them anew meanwhile, they're those ([agentsMoved]).
  Future<Agents> agents();

  /// Told as the server describes its agents anew (S534), or changes what
  /// an agent starts on (S743). Read [agents] and [agentModels] again.
  Listenable get agentsMoved;

  /// Has [chat]'s agent run on [runsOn] (S85's agents.pick, your voice
  /// alone): an idle agent at once, a working one at its turn's end, a
  /// paused one at its resume, its chat's row carrying the pick until then;
  /// its line then says it in its chat (picker.md, *When a pick applies*).
  Future<void> pick(ChatId chat, RunsOn runsOn);

  /// Has [next] take [chat] over with its next message (S650's
  /// agents.pickAgent, your voice alone; A458; other-agents.md, *A chat
  /// moves to another agent*): the pick waits and starts nothing, on every
  /// device, its row carrying it ([Chat.nextAgent]); the next message moves
  /// the chat, its line parting what each agent wrote. The chat's own agent
  /// picked takes one waiting back. A server before S650, whose registry
  /// says no agent takes a chat over ([AgentCan.takesOver]), is never
  /// asked.
  Future<void> pickAgent(ChatId chat, NextAgent next);

  /// Has [chat]'s agent move to [subscription] at its next rest (S221's
  /// agents.pickSubscription, your voice alone; subscriptions.md, *Pin a
  /// subscription*), on its session, model and effort as they ran: one a
  /// usage limit holds moves at once, a paused one at its resume. Its row
  /// carries the pick until it runs there, and its line says it. The one it
  /// runs on takes a waiting pick away. One with no week left is [Refused],
  /// with when it resets.
  Future<void> pickSubscription(ChatId chat, Subscription subscription);

  /// Pins [chat] to the subscription its agent runs on, or, not [pinned],
  /// unpins it (S221's agents.pinSubscription, your voice alone): the pin
  /// holds it there through every limit, each waiting for its reset, and no
  /// rule moves it; an unpin lets the rules decide again. Its row carries
  /// the pin, and its line says it.
  Future<void> pinSubscription(ChatId chat, {required bool pinned});

  /// Names [chat] [name], yours, on every device: its row shows it over its
  /// agent's titles. Null clears it, and its agent's latest title shows
  /// again (shell.md, *Names are yours to change*).
  Future<void> rename(ChatId chat, String? name);

  /// Gives [chat] [role] after it's made, a role's name or null for none
  /// (S133's chats.setRole; A119's Role…): its agent takes it as it
  /// relaunches at its next idle moment, on its own session, model and
  /// effort, a paused one as it resumes, and its row's role names it from
  /// then. Its own role again calls off one waiting. One the server
  /// refuses, as for a chat whose agent ended, is [Refused], in the
  /// server's words.
  Future<void> setRole(ChatId chat, String? role);

  /// Compacts [chat]'s agent's context (SPEC §22): `/compact` goes in once
  /// its turn has ended and nothing waits, at once when that is so already,
  /// and its line gives you as the cause.
  Future<void> compact(ChatId chat);

  /// Turns the idle rule on or off for [chat] alone (SPEC §22): whether its
  /// agent compacts once idle 50 minutes with a context over 150k.
  Future<void> setAutoCompact(ChatId chat, {required bool on});

  /// Pauses [chat]'s agent (SPEC §21): once its turn ends, compacted when
  /// its context is over 150k, its terminal ends and its session stays. A
  /// coordinator's members pause first.
  Future<void> pause(ChatId chat);

  /// Resumes [chat]'s paused agent with its session, in its folder (SPEC
  /// §21). A coordinator comes back alone: a member resumes when something
  /// writes to it. A stop after an error, an exit or no status comes back
  /// on its session too (unbuilt/p1 (4)), its stop's card going as it runs.
  Future<void> resume(ChatId chat);

  /// Start fresh (S101; agents.md, *Start fresh*): [chat]'s agent starts a
  /// new session in the same chat, its name, face, place, role, model and
  /// effort kept, from its role's instructions alone; its line comes into
  /// the chat once the new agent is in. A member's coordinator is told.
  /// One whose agent's own work runs on, its background shells, starts
  /// fresh at its next rest once they end (L445; compaction.md, *At
  /// rest*): returns whether it waits so.
  Future<bool> startFresh(ChatId chat);

  /// Undo of [chat]'s latest Start fresh: its earlier session resumes, and
  /// the fresh one's messages and its line leave the chat.
  Future<void> undoFresh(ChatId chat);

  /// Archive (S101; agents.md, *Archived chats*): [chat] goes to the list's
  /// foot, its agent paused, a coordinator's members with it.
  Future<void> archive(ChatId chat);

  /// Reopen: [chat] leaves the list's foot, a coordinator's members with
  /// it, each resuming its session.
  Future<void> reopen(ChatId chat);

  /// Delete (S101; agents.md, *Delete*): Ruddr forgets [chat], a
  /// coordinator's members with it: its messages, name and face. Its pages
  /// and decisions stay with the project, and its session is never
  /// deleted.
  Future<void> deleteChat(ChatId chat);

  /// Bring in's list (S100; agents.md, *A first start shows your running
  /// agents*): every session of yours no chat holds, by repository, each
  /// with where it runs, how it stands, its title and its face. Followed
  /// while it's read (S174): at once as the server last read it, then all
  /// of it again each time a newer read finds it otherwise, or a session
  /// coming in leaves it, and once more as the read the watch started
  /// ended, [FoundList.read]; before the server's first read ends, it waits
  /// for it.
  Stream<FoundList> watchFound();

  /// Brings [agent] in (S100; agents.md, *No form*), named [name] when you
  /// gave it one; else its chat follows its agent's title, or takes its
  /// first message when it has none (S197). With its face; with
  /// [coordinator], as that chat's member, named in its team after its
  /// name, its title or its first message. Answered once its chat stands, with how its
  /// session is coming, which its chat's row then tells until it's in
  /// ([Chat.comingIn]).
  Future<BringInStart> bringIn(
    FoundAgent agent, {
    String? name,
    ChatId? coordinator,
  });

  /// Pause all, the handbrake (S95; shell.md, *A handbrake, not a button*):
  /// every running agent pauses at once, each as [pause] pauses one, its
  /// chat's row held by it ([Chat.inPauseAll]) and saying its steps; with
  /// [now], each running turn is interrupted, and a Pause all that waits
  /// joins in. Answered once the pauses are under way. The app asks it of
  /// none while an agent is blocked on you; one blocked since pauses once you
  /// answer it, but on a server from before S156, where nothing pauses and it's
  /// [PauseBlocked]. With [compactFirst], each agent whose context is large
  /// compacts once its step is done, before it stops (S708), on a server that
  /// says it can ([PauseAllTold.compactFirst]).
  Future<void> pauseAll({bool now = false, bool compactFirst = false});

  /// Resume all, and Pause all's Cancel (S95): ends the Pause all, calling
  /// off each pause short of its mark, and resumes every agent it stopped,
  /// coordinators before their members; answers those chats as their
  /// resumes go on.
  Future<List<ChatId>> resumeAll();

  /// What the server tells of Pause all beside the rows it holds (S699,
  /// S700), now, then again at each change: when its last agent stops at the
  /// latest, whom it brings back, and whether they resume after a restart;
  /// null from a server before it, which waits for each turn's end.
  Stream<PauseAllTold?> watchPauseAll();

  /// Whether the agents a Pause all holds resume by themselves once the
  /// machine has restarted (S700): the server keeps it for every app and
  /// each later pause, and tells it by [watchPauseAll].
  Future<void> setResumesAfterRestart(bool on);

  /// Resume (S146; agents.md, *Auto resume*): tries [chat]'s interrupted
  /// agent now, "Continue where you stopped.", one past its 6 hours too,
  /// whose hours count again from now. Answered once its row says when.
  Future<void> resumeInterrupted(ChatId chat);

  /// Resume all now (S146; agents.md, *One place for all of them*): tries
  /// every interrupted agent now, those of one cause a minute apart.
  /// Answers their chats, in the order they're tried.
  Future<List<ChatId>> resumeAllInterrupted();

  /// Update all now (S147; agents.md, *Onto a new Claude Code or Codex*):
  /// every agent on an older Claude Code or Codex than the one installed
  /// moves onto it, those at rest now a minute apart, the others at their
  /// rest. Answers the chats at rest that move, in the order they go.
  Future<List<ChatId>> updateAll();

  /// Takes back [message], a message of [chat]'s the server keeps until an
  /// agent is up (SPEC §21), before it goes in, or one that never went in
  /// ([YourMessage.notSent]; S766), as Edit does: once, one that isn't there
  /// any more refused as [NoMessage]. One that goes again as you ask is
  /// [Refused], and stays as it is.
  Future<void> cancel(ChatId chat, String message);

  /// Sends [message], a message of [chat]'s or of a thread of it that never
  /// went in ([YourMessage.notSent]; S766), again, as the server kept it, its
  /// images and your picks with it, so from any device: it goes as your
  /// message does, starting an agent that ended. Refused, it stands Not sent
  /// with the new reason.
  Future<void> sendAgain(ChatId chat, String message);

  /// Writes [text] as what you're writing in [chat], for every device, with
  /// its [images] in their places, its [chips] and what the app keeps beside
  /// them, [extra] (S748; [BoxDraft]), empty for nothing: with none, as from
  /// an app before it, what stood there stays. None of text or pictures
  /// clears it. [typed] says when it was, where this device held it for a
  /// while, and which of this device's writes it is. Answers with the draft the
  /// server stored, with its number, or the one that stands, typed after it on
  /// another device, or written after it on this one. Each device watching the
  /// chat's thread gets it too (SPEC §6).
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  });

  /// What you're writing in every box but a chat's own and an issue's
  /// (S748's drafts.watch; chat.md, *Your draft follows you*): each box that
  /// holds something, whole, then each as it changes, on any device; whole
  /// again after a drop. As every watch, it tells that the server lacks it
  /// as its error, [ServerLacks], and what it holds once that server's
  /// update has it (A642).
  Stream<DraftsTold> watchDrafts();

  /// Keeps [draft] as what the box at [place] holds, for every device
  /// (S748): the last write wins, or the words typed last ([setDraft]'s
  /// [typed]). One that holds nothing clears it. Answers with the draft
  /// stored, or the one that stands, with its number, one count for every
  /// box's.
  Future<ChatDraft> setBoxDraft(
    DraftPlace place,
    BoxDraft draft, {
    DraftTyped? typed,
  });

  /// Puts up [image], one you put in a box, for its draft and what you send
  /// from it to name (S748), and answers with its id. Asked for again while
  /// it's on its way, as by the message it goes in, it goes once (A585).
  /// One the server never takes is [Refused], with why; one it couldn't
  /// take now, as [Refused.passes] says, may go again. Null from a server
  /// that takes them only in what they go with, as one from before S748.
  Future<String?> putUpImage(YourImage image);

  /// Puts up those of [images] the server doesn't have, before what they go
  /// in does (A585), and answers once it has them all; at once with one that
  /// takes them only in what they go with. Throws as [send] does: one it
  /// never takes is [Refused], in its words.
  Future<void> putUpImages(List<YourImage> images);

  /// What was said in [chat] that holds [words], as you typed them (S758's
  /// chat.find; [FindWords]): the newest first, as the server reads its
  /// transcripts back. It ends as nobody listens, and as a device asks for
  /// other words.
  Stream<ChatFound> findInChat(ChatId chat, String words);

  /// What the run of [chat]'s subagent [id] says of [words], told as
  /// [findInChat] tells it of the chat (A766).
  Stream<ChatFound> findInSubagentRun(ChatId chat, String id, String words);

  /// The chats where [words], as you typed them, were said, archived ones
  /// too, a thread's messages as its line's in its chat (S836;
  /// [FindWords]): each with its newest that says them, told as the server
  /// finds it. It ends as nobody listens, and as a device asks for other
  /// words.
  Stream<MessagesFound> findInMessages(String words);

  /// Stages [text], the words of [chat]'s box, with what else it holds, as
  /// [setDraft] takes it, on top of its staged messages, and clears its
  /// draft, as a send does (S118; chat.md, *Stage a message, send another,
  /// bring it back*): the staged message's id is the number of the draft it
  /// answers with, its staged messages with it. Each device watching the
  /// chat's thread gets that draft too. With [sendId], the app's id for it,
  /// it's staged once (S714): a call again with it answers as the first did,
  /// and stages nothing more.
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  });

  /// Brings [chat]'s staged message [staged] back as its draft, the
  /// draft's words, when it holds any, staged in its place in the same
  /// change (S118), and answers as [stage] does. Throws for a message the
  /// chat no longer stages, brought back or discarded on any device.
  Future<ChatDraft> bringBack(ChatId chat, int staged);

  /// Discards [chat]'s staged message [staged], its draft left as it is
  /// (S118), and answers as [stage] does; throws as [bringBack] does.
  Future<ChatDraft> discardStaged(ChatId chat, int staged);

  /// What [chat]'s Pages lists after its open pages (S103's chat.links;
  /// live.md, *The chat's Pages*): its artifacts, then every link that went
  /// by in it, each once, the newest first; none you removed, until it goes
  /// by again.
  Future<ChatLinks> links(ChatId chat);

  /// Removes the link to [url], as [links] gave it, from [chat]'s Pages on
  /// every device, until it goes by in the chat again (S103's
  /// chat.removeLink).
  Future<void> removeLink(ChatId chat, String url);

  /// [chat]'s artifact at [url] pictured in the [dark] theme or the light
  /// (S113's chat.artifactPicture): the file it was last published from,
  /// its top at 1,280 by 800, as a page's version is pictured, taken as
  /// it's first asked for, which can take some seconds; null once its file
  /// has gone, and for one the server can't picture.
  Future<Uint8List?> artifactPicture(
    ChatId chat,
    Uri url, {
    required bool dark,
  });

  /// What the server keeps of [project] (S171, S173's
  /// projects.watchArtifacts), for its Pages and the fold of its others
  /// under a chat's Pages: every artifact its chats list, each naming its
  /// chat, the newest first (S113), and every page of its chats that its
  /// agent hasn't dropped, an archived chat's too, with the questions asked
  /// on them, each as a chat's model holds it. At once, then again as a
  /// chat's artifacts change, as its record tells one or it joins the
  /// project or leaves it, and as a page or a question moves.
  Stream<ProjectKept> watchProjectKept(ProjectId project);

  /// [project]'s numbers, as its views show them in the rail and on Home
  /// (S621's projects.watchNumbers): how many of its pages, its decisions
  /// and its work's rows wait on you, and whether one of its terminals
  /// printed. At once, then again as one moves, with none of the lists they
  /// count. Null, and no more, from a server from before them.
  Stream<ProjectNumbers?> watchProjectNumbers(ProjectId project);

  /// Every project, in the order they were made (SPEC §19): the list now,
  /// then the list again each time it changes, as when a chat starts in a
  /// folder no project holds, a note comes or goes, New project makes one
  /// or a colour is picked, here or on another device (S106).
  Stream<List<Project>> watchProjects();

  /// New project (agents.md, *A project of your own*; S106): the project of
  /// [folder], absolute or under `~`, before any agent runs there, named
  /// [name], its folder's when blank, in [colour]'s five shades. A folder a
  /// project holds already, or a worktree or a clone of its repository,
  /// answers that project as it is. The projects tell it as they change.
  /// A path with no folder there is [NoFolder], unless [makeFolder], as you
  /// confirmed it (L243): then the server makes it, with any folders it's
  /// in that aren't there either, and one it can't make is [Refused], in
  /// its words.
  Future<Project> makeProject(
    String folder, {
    required String name,
    required Color colour,
    bool makeFolder = false,
  });

  /// Gives [project] [colour], every avatar of its agents drawn in its five
  /// shades on every device, and answers it as it is now. The projects tell
  /// it as they change.
  Future<Project> setProjectColour(ProjectId project, Color colour);

  /// Renames [project] [name], its folder too, in the same parent: its
  /// agents pause while it moves and resume there as they ran (S129;
  /// agents.md, *Rename*). It answers the project as it is once the rename
  /// ended; the projects tell its [Project.renaming] meanwhile, and its new
  /// name and folder as it ends. A name the server refuses, such as one
  /// taken, or a rename that couldn't be done, is [Refused], in the
  /// server's words, nothing changed unless they say so.
  Future<Project> renameProject(ProjectId project, String name);

  /// Archives [project] (S837; agents.md, *A project you're done with*):
  /// each of its chats as its own Archive does, but those archived already,
  /// its questions out of Needs you, its routines at rest. A refusal is
  /// [Refused], in the server's words, as each of these calls' is.
  Future<void> archiveProject(ProjectId project);

  /// Reopens archived [project], with the chats its Archive put away
  /// ([Project.putAway]) and none archived before.
  Future<void> reopenProject(ProjectId project);

  /// What goes with [project] as it's deleted, counted.
  Future<ProjectDeletion> projectDeletion(ProjectId project);

  /// Has Ruddr forget [project]: its chats as each one's own Delete does,
  /// its decisions, pages and notes, its name and its colour. No file of
  /// yours is touched.
  Future<void> deleteProject(ProjectId project);

  /// How [folder] suits [project], whose own is gone ([FolderFit]).
  Future<FolderFit> folderFits(ProjectId project, String folder);

  /// Points [project], whose folder is gone, at [folder]: its chats, its
  /// pages and its decisions go on from there, by the last steps of a
  /// rename. [yes] is your answer to what the folder [FolderFit.asks], what it
  /// [FolderFit.holds]: refused where it holds something else by now. It
  /// answers the project as it is then.
  Future<Project> pointProjectAt(
    ProjectId project,
    String folder, {
    String? yes,
  });

  /// New project's folders: the repositories on this machine with no
  /// project yet, as Bring in finds them, each by its name and its folder.
  Future<List<ProjectFolder>> projectFolders();

  /// [typed], a folder you typed or pasted, as the server's machine names
  /// it: one as Windows names it, `C:\Users\you\shop`, as WSL reaches it,
  /// `/mnt/c/Users/you/shop`; any other, and one it can't turn, as typed
  /// (L697).
  Future<String> folderHere(String typed);

  /// Another folder…'s completion: the folders under [typed], absolute or
  /// under `~`, each written as typed, by name, a few dozen at most, hidden
  /// ones only once their dot is typed.
  Future<List<String>> completeFolder(String typed);

  /// [project]'s notes, the last updated first: yours, and the flags its
  /// chats left ([Note.by]; flags.md), each standing as long as it stands
  /// in its chat's state.
  Future<List<Note>> notes(ProjectId project);

  /// [words] as GitHub gets them in a post for [project] (L645): each file
  /// picked in them with `#`, which its whole path writes out, as code by
  /// its path from its project's top, another project's after that
  /// project's name, and one in no project by its own name alone; each chat
  /// mentioned in them by its name alone, with no @ and no number; anything
  /// else as it is. Every post names them so itself: this says what it will
  /// say.
  Future<String> gitHubWords(ProjectId project, String words);

  /// Your home folder on the server's computer, in each way its paths are
  /// written there (L649): `/home/you`, and under WSL Windows'
  /// `C:\Users\you` and `/mnt/c/Users/you` too. A server from before it
  /// doesn't say.
  Future<List<String>> homeFolders();

  /// Post as an issue (flags.md; github.md, *What Post sends*): a new issue
  /// of [title] and [body] in [note]'s project's repository on GitHub, as
  /// you. The note goes, a flag from its chat's state too. Returns the
  /// issue. One GitHub or the server refuses, as for a project with no
  /// repository there, is [Refused], in their words, nothing changed. With
  /// [sendId], it's posted once, as [stage] stages once (S714): a call again
  /// answers with the issue the first made. A note with pictures stays, the
  /// issue's page after its words, and so does one that [holdsPictures] the
  /// server doesn't have, as on their way ([PostedIssue.noteStays]; A618).
  Future<PostedIssue> postIssue(
    String note, {
    required String title,
    required String body,
    String? sendId,
    bool holdsPictures = false,
  });

  /// Writes [title] as the note [id]'s, and nothing else of it (A608). A note
  /// the server doesn't have yet starts with it in [project], which it reads for
  /// that alone. A server from before A608 has no such change of a note, nor the
  /// three after it: it's said so ([ServerLacks]), and takes the note whole
  /// ([saveNote]). It empties the [box] it was written in, if in one, as a message
  /// does its own. What this device held a while says when you [typed] it, over
  /// the note's revision then ([Note.rev]): a title typed after it on another
  /// device stays (A589). Returns the note as it stands. One deleted since is
  /// [NoteGone].
  Future<Note> setNoteTitle(
    String id,
    ProjectId project,
    String title, {
    DraftPlace? box,
    DraftTyped? typed,
  });

  /// Writes [words] as the note [id]'s, as [setNoteTitle] writes its title:
  /// their text, with none of its pictures' tokens in it, the chips picked
  /// there, and where this device shows each picture in it, by which of the
  /// note's it is ([YourImage.placement]). A picture they don't name stands
  /// where it did while the words before it are the same, else after them all,
  /// and one the note no longer has stays out of it (A608).
  Future<Note> setNoteWords(
    String id,
    ProjectId project,
    BoxDraft words, {
    DraftPlace? box,
    DraftTyped? typed,
  });

  /// Puts [image] in the note [id] as its picture [placement], an id this app
  /// gives it, [after] the words that stood before it here, or after them all
  /// once they changed: it touches no word (A608). It goes up first. One that's
  /// there already changes nothing, so one sent again is there once. The rest is
  /// as [setNoteTitle] says. One the server never takes is [Refused], which
  /// trying again doesn't change.
  Future<Note> addNotePicture(
    String id,
    ProjectId project,
    String placement,
    YourImage image, {
    required String after,
    DraftPlace? box,
  });

  /// Takes the picture [placement] out of the note [id] (A608); nothing for one
  /// that isn't there. Returns the note as it stands. One deleted since is
  /// [NoteGone].
  Future<Note> takeNotePicture(String id, String placement);

  /// Saves [note] whole, new or over the one with its id, as a server from
  /// before A608 takes a change of it alone: the last save wins. It empties the
  /// [box] it was written in, if in one. Returns it as saved, its new pictures
  /// kept. One deleted since is [NoteGone].
  Future<Note> saveNote(Note note, {DraftPlace? box});

  /// Deletes the note [id]; its id is never used again.
  Future<void> deleteNote(String id);

  /// Moves the note [id] to [project] (S501), in one call: its id, title,
  /// text, images, author and time kept, it leaves its project's notes and
  /// counts in [project]'s, on every device. Returns it as moved. A move to
  /// the project it's in already answers with it, so one sent again moves
  /// it once. The server's refusal, of a note deleted or a project gone, is
  /// [Refused], in its words.
  Future<Note> moveNote(String id, ProjectId project);

  /// Every decision, in the order their agents opened them (decisions.md),
  /// each row with what the Decisions view shows of it: the list now, then
  /// the list again after each change, such as a new version, a wait or a
  /// settle.
  Stream<List<Decision>> watchDecisions();

  /// Decision [id] as its panel shows it: [version], or its latest when
  /// none is given, as it is now, with its captures' names and its thread,
  /// then the view again after each new entry of the thread and each change
  /// to the captures. A later version comes on a later watch.
  Stream<DecisionView> watchDecision(DecisionId id, {int? version});

  /// The decisions [text] finds, its case aside, in [project], or in every
  /// project when it is null (the decisions page's find state;
  /// decisions-app.md, A38's question on S46), or, given [chat], where its
  /// chat's are kept, as its Decisions find: its project's, or a chat in
  /// no project's own (S355): those a code names in every topic, as `p8`;
  /// otherwise those that hold it in their question, their options' titles
  /// and words, their context, your notes and answers, or their agents'
  /// replies, each with where it matched first and that line.
  Future<List<DecisionMatch>> findDecisions(
    String text, {
    required ProjectId? project,
    ChatId? chat,
  });

  /// The bytes of decision [id]'s capture [name], a PNG, one of the names
  /// its view gives.
  Future<Uint8List> capture(DecisionId id, String name);

  /// Your note on decision [id], written on [version], the one you saw, and
  /// pinned to [pin]: `q` for its question, an option's id, or a capture's
  /// name (decisions.md, *One thread, each note pinned*). A note on a page's
  /// question from its page keeps the element you clicked in the question's
  /// (S64): the one at [path], whose text was [element], at [address], the
  /// page's state, on [pageVersion], the page's version you saw; a [path]
  /// goes with its [pageVersion]. Its [images], each where its token stands
  /// in [text], are kept with the decision's chat's (S84), and its agent is
  /// given each one's path after it. Its [chips], the skills and files you
  /// picked, each where it stands in [text], reach the agent in its own form
  /// (S757). Returns its entry, which the
  /// decision's view gains too, as its chat gains a line for it. With
  /// [sendId], the app's id for it, the server takes it once (S491): sent
  /// again with that id, it writes nothing more and answers the entry it
  /// made. One the server refuses, as on a pin that version hasn't, is
  /// [Refused].
  Future<DecisionEntry> noteDecision(
    DecisionId id, {
    required int version,
    required String pin,
    required String text,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Your answer to decision [id]: [options] of [version], the one you saw,
  /// as its kind takes them (one of one choice; any of several, none
  /// included; none for a check's Done), with [note] or none, and its
  /// [images] and [chips], each where it stands in [note], taken as a
  /// note's are (S84, S192, S757). Returns its entry; another before its agent
  /// settles stands in its place. [withNotes],
  /// as the window answers a question of a page whose notes go together,
  /// keeps it with them until Send notes, your answer that waited before it
  /// replaced (S136); without, it goes at once. With [sendId], it's taken
  /// once, as [noteDecision] is. One the server refuses, as for a decision
  /// settled meanwhile, is [Refused].
  Future<DecisionEntry> answerDecision(
    DecisionId id, {
    required int version,
    required List<String> options,
    String? note,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool withNotes = false,
    String? sendId,
    DraftPlace? box,
  });

  /// Deletes your [note], as `n3`, on decision [id], a page's question,
  /// while it waits to be sent with its page's notes (S81's
  /// decisions.delete), or your answer while it waits with them (S136): it
  /// never reaches its agent, and the decision's view loses it; an answer
  /// taken back leaves the decision waiting on you again. One the server
  /// refuses, as one already sent, is [Refused].
  Future<void> deleteDecisionNote(DecisionId id, String note);

  /// Edits your [note], as `n3`, on decision [id], a page's question, while
  /// it waits to be sent with its page's notes (S136's decisions.edit):
  /// [text], [images] and [chips] in place of its own, which its agent gets
  /// once it's sent; the images it had go. The decision's view shows the note
  /// as edited. With [sendId], it's taken once, as [noteDecision] is (S497):
  /// sent again with that id, it changes nothing more and answers the edit it
  /// made. Returns the edit's entry, which the decision's thread gains too. One
  /// the server refuses, as one sent meanwhile, is [Refused].
  Future<DecisionEntry> editDecisionNote(
    DecisionId id,
    String note,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Clears decision [id]'s mark for a reply you haven't seen, as the window
  /// does once it shows you the decision, and with [version], the version it
  /// shows, keeps the newest you've seen on its row, never moved back. With
  /// [upTo], the number of the latest entry of its thread it had drawn, a
  /// reply that comes since keeps the mark (S830).
  Future<void> seeDecision(DecisionId id, {int? version, int? upTo});

  /// Tells the server you see chat [id] (S82's chats.seen): the window does
  /// as it shows the chat and as it stops showing it, so that its row's
  /// seenAt, on every device, is when you last saw it, and news after it
  /// marks the chat in the list (round 2 of design page 2, rlist 4 and 5).
  /// [shows] says which (S520): a chat that shows goes first among what
  /// the server reads as it starts, and is told again each time the
  /// models' stream opens again, as after the server's restart. With none,
  /// you saw news that came while it shows (A512), which changes nothing of
  /// that. [upTo] is when the latest news of it the window had drawn came,
  /// by its rows ([Chat.forYouAt]): what comes since is news still (S830).
  /// None from a server whose rows don't say.
  Future<void> seeChat(ChatId id, {bool? shows, DateTime? upTo});

  /// Every page agents put on their chats (pages.md, *S52's rule* 1 and 7),
  /// in the order they were opened: the list now, then the list again after
  /// each change, such as a new version, a reply, or Seen.
  Stream<List<AgentPage>> watchAgentPages();

  /// Every issue's page opened in Ruddr (S591; [openIssue]), as
  /// [watchAgentPages] tells the others, which never hold one: the chat its
  /// notes go to, how they go, and which its agent was given.
  Stream<List<AgentPage>> watchIssuePages();

  /// Reads the pages from the server again, for one you opened that neither
  /// list has, as a phone's that slept since (A751): done once
  /// [watchAgentPages] and [watchIssuePages], which one watch tells, told them
  /// as they are now. It waits while the server can't be reached, and fails as
  /// the watch does.
  Future<void> readPagesAgain();

  /// Page [id]'s latest version as its panel shows it, with the page's
  /// thread and its notes with a reply you haven't read, then the view
  /// again after each new entry of the thread, which a reply marks and a
  /// read clears. A later version comes on a later watch.
  Stream<AgentPageView> watchAgentPage(PageId id);

  /// The bytes of the file at [path] in [version] of page [id], as the
  /// version keeps it: the page's file or one it names. One the version
  /// hasn't is [Refused].
  Future<Uint8List> agentPageFile(PageId id, int version, String path);

  /// The part [range] asks of the file [agentPageFile] gives (L557), at
  /// most `mostOfPart` bytes of it: null for one that comes whole alone, as
  /// a Markdown page's drawn page, or any from a server before L557.
  Future<PagePart?> agentPageFilePart(
    PageId id,
    int version,
    String path,
    ByteRange range,
  );

  /// The kit pages link live (S208; pages.md, The kit): the stylesheet the
  /// server serves at `kitAddress`, which the page view answers that
  /// address with, wherever it shows a page.
  Future<String> pageKit();

  /// [version] of page [id] pictured in the [dark] theme or the light, its
  /// top at 1,280 by 800 (S93's pages.picture): taken as the version was
  /// published, or as it's first asked for, for a version from before, which
  /// can take some seconds; null for one the server can't picture.
  Future<Uint8List?> agentPagePicture(
    PageId id,
    int version, {
    required bool dark,
  });

  /// The style your lists of pages take on the [phone] or the desktop
  /// (S93's pages.style): the one you left them in, a list until you choose
  /// another.
  Future<PagesStyle> pagesStyle({required bool phone});

  /// Keeps [style] as the one your lists of pages take on the [phone] or
  /// the desktop, through a restart (S93's pages.setStyle).
  Future<void> keepPagesStyle(PagesStyle style, {required bool phone});

  /// Saves your [changes] to page [id]'s Markdown file, made on its version
  /// [version], as Save does where you read it (S408's pages.save): its
  /// file written once as the page's next version, a change whose lines its
  /// agent changed since left out (docs.md, *Build notes*), and its chat's
  /// agent told. Returns the version written, null for none, and the
  /// changes that saved and those that didn't, by their lines. One the
  /// server refuses is [Refused].
  Future<MarkdownSaved> saveMarkdownPage(
    PageId id, {
    required int version,
    required List<MarkdownEdit> changes,
  });

  /// Your note [words] on page [id]'s element at [path], whose text was
  /// [text], written on [version] at [address], the page's state (pages.md,
  /// *S52's rule* 4), with the [images] it carries, each where its token
  /// stands in [words], kept with the page's chat's (S84), and the skills
  /// and files you picked in them, its [chips], which its agent gets in its
  /// own form (S230). On the [quoted] words you selected in the element
  /// (S409; docs.md, *A note on words*), its agent's line quotes them.
  /// Returns its entry, which the page's thread gains too, as its chat
  /// gains a line for it; the server types it in to the page's agent once,
  /// each image's path after it. With [sendId], the app's id for it, the
  /// server takes it once (S491): sent again with that id, it writes
  /// nothing more and answers the entry it made. One on a whole issue empties
  /// that issue's box, but where it names no [box], as one that waited for the
  /// server doesn't: you may have written there since. One the server refuses
  /// is [Refused].
  Future<PageEntry> noteOnPage(
    PageId id, {
    required int version,
    required String path,
    required String text,
    required String address,
    required String words,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  });

  /// Your [words] in page [id]'s note [note], as `n3`, with the [images]
  /// and the [chips] they carry, and its [sendId], as [noteOnPage] takes
  /// them, which open it again once resolved. Returns its entry. One the
  /// server refuses is [Refused].
  Future<PageEntry> writeInPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Resolves page [id]'s note [note], as `n3`, as you, from its card's
  /// head (L117; S71: only the app speaks for you): the resolve its agent's
  /// `ruddr note resolve` makes, [PageEntry.byYou], closing every word of
  /// yours in it until you write in it again. Returns its entry, which the
  /// page's thread gains too. One the server refuses, as one resolved
  /// already, is [Refused].
  Future<PageEntry> resolvePageNote(PageId id, String note, {String? sendId});

  /// Sets how your notes on page [id] and its questions reach its agent, as
  /// its bar's switch does (S81's pages.setNotes): together keeps each until
  /// [sendPageNotes]; at once sends what waits. Every device's page row
  /// takes it.
  Future<void> setPageNotes(PageId id, PageNotes notes);

  /// Keeps [line] as what goes after your notes on page [id], a review's or an
  /// issue's, as they go to an agent with an ask (A675's pages.setNotesLine):
  /// empty, none goes. Every device's page row takes it
  /// ([AgentPage.notesLine]), which says whether the server takes one.
  Future<void> setNotesLine(PageId id, String line);

  /// Send notes (S81's pages.sendNotes): what waits of your notes and
  /// writes on page [id] and your notes on its questions reaches its agent,
  /// in one turn, each its chat's line at that time.
  Future<void> sendPageNotes(PageId id);

  /// Deletes your [note], a note or a write as `n3`, on page [id] while it
  /// waits to be sent (S81's pages.delete): a note's writes go with it, and
  /// neither reaches its agent; the page's thread loses them. One the
  /// server refuses, as one already sent, is [Refused].
  Future<void> deletePageNote(PageId id, String note);

  /// Edits your [note], a note or a write as `n3`, on page [id] while it
  /// waits to be sent (S136's pages.edit): [words], [images] and [chips]
  /// in place of its own, which its agent gets once it's sent; the images
  /// it had go. The page's thread shows it as edited. With [sendId], it's
  /// taken once, as [noteOnPage] is (S497): sent again with that id, it
  /// changes nothing more and answers the edit it made. Returns the edit's
  /// entry, which the page's thread gains too. One the server refuses, as
  /// one sent meanwhile, is [Refused].
  Future<PageEntry> editPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Clears page [id]'s mark for a reply you haven't seen, and with
  /// [version], Seen's, keeps it as the newest you've seen, never moved
  /// back. With [upTo], the number of the latest entry of its threads the
  /// window had drawn, what its agent says since keeps the mark (S830).
  Future<void> seeAgentPage(PageId id, {int? version, int? upTo});

  /// Reads the replies in page [id]'s note [note], as `n3`, as the window
  /// does once its card shows whole: its mark for a reply you haven't read
  /// goes on every device, as the page's thread gains your read, up to
  /// [upTo], the number of the latest reply it had drawn (S830). The
  /// page's own mark stays for [seeAgentPage].
  Future<void> readPageNote(PageId id, String note, {int? upTo});

  /// Review, in [chat]'s ⋮ (S115's reviews.open): opens the review of its
  /// branch against its repository's default branch on it, or brings back
  /// the one open. Returns its page, which the pages' list gains too. One
  /// the server refuses, as a branch with no commit beyond its base, is
  /// [Refused], in the server's words.
  Future<PageId> openReview(ChatId chat);

  /// Review [page] as its page draws it (S115's reviews.get): its list
  /// first, its files with their changes' ids and counts, and its commits,
  /// with where it stands (S224; review.md, *Code first*); then again after
  /// each new head and each move of its marks, notes or Seen, as each
  /// file's lines and code come, once it's shown ([showReviewFile]), and as
  /// each commit's lens comes, once it's asked ([showReviewCommits]).
  Stream<Review> watchReview(PageId page);

  /// How review [page] comes, while [watchReview] reads it (S875): how far
  /// its code is, and, before its files, what GitHub says of a PR, each as it
  /// comes. What it told last comes first; one read again after it failed
  /// keeps what came before.
  Stream<ReviewArrival> watchReviewArrival(PageId page);

  /// Whether the server tells how a review comes ([watchReviewArrival]), as
  /// one before S875 doesn't; null until a review it sent says so.
  bool? get tellsReviewSteps;

  /// Review [page]'s file at [path] is shown: its changes' lines and their
  /// commits (S224), its texts (S172) and its code (S161), which the server
  /// reads only for files shown, are each asked once for its ends, and
  /// come in [watchReview]'s stream; nothing for what's held, or asked
  /// already. Its lines come bare, never waiting for its blame, and their
  /// commits after them, beside them ([Review.withCommitsOf]; S517); a
  /// blame that fails leaves its lines as they are, and says nothing. A folded file's code only as it's shown [opened], the lines
  /// its fold read showing, never for its closed divider (S202); its lines
  /// are its fold's to read ([reviewChanges]). Lines whose reading failed
  /// are asked again only [again], as their line's button asks.
  void showReviewFile(
    PageId page,
    String path, {
    bool opened = false,
    bool again = false,
  });

  /// Review [page]'s [commits], by their keys, are asked for (S224): as
  /// their rows show, a History card opens, the lens over one or Since your
  /// review shows. Each lens not in yet is asked once for its folder's ends
  /// (`reviews.commitChanges`), together, and comes in [watchReview]'s
  /// stream, its row counted in its state; one whose reading failed, only
  /// once the review's next snapshot comes, or [again], as its failed line's
  /// Again asks.
  void showReviewCommits(
    PageId page,
    Iterable<String> commits, {
    bool again = false,
  });

  /// Project [project]'s work, as its Code lists it (S130's reviews.work):
  /// a row for each chat's work, each team's and each PR's review a chat
  /// holds, in no order, the server's held ones first, then again as each
  /// changes, comes or goes, and once its reading ended, read (S159).
  Stream<WorkRows> watchWork(ProjectId project);

  /// Project [project]'s open pull requests, as its PRs view lists them in
  /// their lanes (github.md, *PR lanes and a project's PRs*): each with
  /// what its row draws, in no order, read as the view opens, then again
  /// as one changes, comes, goes, is pinned or is ignored, and once its
  /// reading ended, read.
  Stream<PullRequests> watchPullRequests(ProjectId project);

  /// Project [project]'s two repositories as the door in its PRs' head
  /// opens them (S673; github.md, *Which repository a project reads*): its
  /// [Project.gitHubFork]'s source, then its fork, each with how many pull
  /// requests it has open, read from GitHub now. A count GitHub can't give
  /// now is null. None for a project with no fork.
  Future<List<RepositoryPulls>> openPulls(ProjectId project);

  /// Reads [repository], `owner/name`, one of project [project]'s
  /// [Project.gitHubFork]'s two, from now on (S673): kept with the project
  /// on every device until you pick again or its folder loses that remote.
  /// It answers the project as it is now, the projects tell it as they
  /// change, and its pull requests' watch reads them again, from a
  /// snapshot with none until its reading ends. One that isn't one of the
  /// two is [Refused].
  Future<Project> pickGitHub(ProjectId project, String repository);

  /// Pins project [project]'s pull request [number] after those pinned,
  /// or, with [pinned] false, unpins it, for every device.
  Future<void> pinPullRequest(
    ProjectId project,
    int number, {
    required bool pinned,
  });

  /// Puts project [project]'s pull request [number] aside, its pin taken
  /// away, or, with [ignored] false, brings it back, for every device
  /// (S876; github.md, *Ignore puts aside a PR you don't follow*). Asked
  /// again, it changes nothing. A server that lacks it tells no row's
  /// [PullRequest.ignored].
  Future<void> ignorePullRequest(
    ProjectId project,
    int number, {
    required bool ignored,
  });

  // ---- What you do to a pull request on GitHub, by your click alone and as
  // you (A787; S1006; review.md, *A pull request's own actions stand where each
  // shows*). Each is offered only where [PullStanding.may] holds it, and its
  // review and its row tell what came of it. One GitHub refuses is [Refused] in
  // GitHub's words, nothing of it done.

  /// Does [act] to the pull request [on] says on GitHub: any but
  /// [PullAct.ask]. A close's [word] goes first, as your comment, and where
  /// GitHub doesn't take that, nothing is closed; asked again with the same
  /// word, it goes once. One that stands so already is done.
  Future<void> movePull(PullPlace on, PullAct act, {String? word});

  /// Asks [people], by their logins, and [teams], by their slugs, for their
  /// review of the pull request [on] says, whoever reviewed it already asked
  /// again.
  Future<void> askForReview(
    PullPlace on, {
    List<String> people = const [],
    List<String> teams = const [],
  });

  /// Takes back the ask for a review from [name], a login or, with [team], a
  /// team's slug.
  Future<void> takeAskBack(PullPlace on, String name, {required bool team});

  /// Whose review of the pull request [on] says you can ask for: whom GitHub
  /// suggests with [find] blank, else who its words find, its author never
  /// among them.
  Future<List<PullPerson>> pullPeople(PullPlace on, String find);

  /// Opens project [project]'s review of its pull request [number], from
  /// its row (github-prs/p3 A; S567): the one it has, as it stands, or one
  /// no chat holds, yours alone, which starts nothing. One closed opens
  /// again.
  Future<AgentPage> openPull(ProjectId project, int number);

  /// Keeps [ask] as review [page]'s ask, Ask an agent's box's words, and
  /// tells every device following it ([ReviewState.ask]).
  Future<void> setReviewAsk(PageId page, String ask);

  /// Ask an agent, given to chat [chat] (S567): one message as yours, [ask]
  /// as the box has it, kept as [setReviewAsk] keeps it, then the PR, your
  /// notes no agent was given yet, and when they go with it, the line that
  /// says what to do with them. The review becomes that chat's page, its
  /// notes and marks kept, and later notes go to it. One another chat holds
  /// is [Refused]. The [chips] you picked in [ask] reach the agent in its
  /// own form (S757).
  ///
  /// With [keepAsk] false, the review keeps the ask it had (S698), as [ask] is
  /// about one of its checks; an older server keeps [ask] all the same. With
  /// [check], that one's id, the message says where its log is on the PC (S970);
  /// an older server says nothing of it. With [sendId], it's given once (S714),
  /// as [stage] stages once.
  Future<AgentPage> giveReview(
    PageId page,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  });

  /// Start in Ask an agent's sheet (S567): a new chat in the review's
  /// project, named after its PR, its agent started on [kind] in [role],
  /// on [model] and [effort] as [launch] takes them, the message
  /// [giveReview] sends, made from [ask] and its [chips], its first, its avatar
  /// drawn from [seed]. The review goes to it, keeping its own ask or not, and
  /// [check]'s log named or not, as [giveReview] says. With [sendId], it starts
  /// once (S591). Returns the
  /// new chat.
  Future<ChatId> startReviewer(
    PageId page, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  });

  /// Undo of [giveReview] or [startReviewer] (S567): review [page] is
  /// yours again, no chat holding it, its notes and marks kept, the message
  /// sent staying sent; a reviewer [startReviewer] started for it is
  /// stopped and its chat removed.
  Future<AgentPage> takeReviewBack(PageId page);

  // ---- A project's open issues, as its Issues view lists them (A400;
  // S579; github.md, *Issues*, *The list*): read from the server's copy of
  // its repository's issues, each tab's look yours on every device, and
  // Start, which gives an issue to a chat as Ask an agent gives a review.

  /// Project [project]'s open issues: every row the server's copy holds,
  /// in no order, with your last look at each tab, read as the view opens,
  /// then again as one changes, comes or goes, a look moves, or a read of
  /// GitHub ends, [ProjectIssues.reached] saying whether it reached GitHub.
  /// They name the repository they're of ([ProjectIssues.repository]), as
  /// the project's moves apart from them.
  /// A project with no repository on GitHub is an error on the stream.
  Stream<ProjectIssues> watchIssues(ProjectId project);

  /// You left [tab] of project [project]'s Issues view, having been shown
  /// what came up to [upTo], the latest [ProjectIssue.othersAt] among its
  /// rows: its look moves there, never back, for every device.
  Future<void> lookedAtIssues(ProjectId project, IssueTab tab, DateTime upTo);

  /// Find in [tab] of project [project]'s Issues view: the issues that hold
  /// each of [words], whatever their case, in their number, title, author,
  /// labels, post or comments, in who answered them or has them assigned, or in
  /// the PRs that close them and the chats on them, each with where, the latest
  /// first; and which hold them out of [tab] (S1020). A server before that
  /// looks for the words as one, in the first six alone, and in [tab] alone.
  Future<IssuesFound> findIssues(ProjectId project, IssueTab tab, String words);

  /// Start, given to chat [chat]: one message as yours, [ask] as the box
  /// has it, its [chips] in the agent's own form (S757), then the issue's
  /// number, its address and its text, and the
  /// issue linked to the chat. Nothing is written on GitHub. One another
  /// chat holds is [Refused]. With [sendId], the app's id for it, it's
  /// given once (S591): sent again with that id, it answers as the first
  /// did and sends nothing more.
  Future<void> giveIssue(
    ProjectId project,
    int number,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Start on a new chat: one in the project, named after the
  /// issue, its agent started on [kind] in [role], on [model] and [effort]
  /// as [launch] takes them, the message [giveIssue] sends, made from
  /// [ask] and its [chips], its first, its avatar drawn from [seed]; the
  /// issue is linked to
  /// it. With your first [note] on the issue (S591; A429), its message is
  /// the issue's ask with the note in it, and the note is the issue's
  /// page's, kept with the chat and the link in one step; Undo
  /// ([takeIssueBack]) takes back all three.
  Future<void> startIssueCoordinator(
    ProjectId project,
    int number, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    IssueFirstNote? note,
    String? sendId,
    DraftPlace? box,
  });

  /// Undo of [giveIssue] or [startIssueCoordinator]: the issue is linked to
  /// no chat, the message sent staying sent; a coordinator
  /// [startIssueCoordinator] started for it is stopped and its chat
  /// removed.
  Future<void> takeIssueBack(ProjectId project, int number);

  /// Project [project]'s Collaborators list (the GitHub page's
  /// Collaborators; design page 98's sheet): each login on it and where it
  /// stands, those you added in the order you added them, as the list
  /// opens, then again as one comes or goes.
  Stream<List<Collaborator>> watchCollaborators(ProjectId project);

  /// Adds [login] to project [project]'s list, under Added by you, which
  /// moves its pull requests to Collaborators, for every device.
  Future<void> addCollaborator(ProjectId project, String login);

  /// Takes [login], a member from GitHub or one you added, off project
  /// [project]'s list, which sends its pull requests to Community, for
  /// every device: Community is everyone the list doesn't hold (page 98's
  /// n10).
  Future<void> removeCollaborator(ProjectId project, String login);

  // ---- An issue a PR closes, at a glance (A397; github-prs/p4 A; github.md,
  // *Pull requests, Collaborators*): its read, and your reply, kept as a
  // draft until Post sends it, as every write to GitHub waits for Post.

  /// Project [project]'s issue [number], one of its pull requests closes,
  /// as its glance shows it: its head, its opening post and its comments,
  /// and your reply waiting for Post; read as it opens, then again as it
  /// changes, as the PRs' lanes are (github.md, *Reads and refresh*).
  ///
  /// A pull request's Conversation is read, answered and posted on by the same
  /// calls, by its number (A784), as GitHub numbers it with its repository's
  /// issues. With its [repository], as each of them takes it, it's that one's,
  /// whichever the project reads now.
  Stream<IssueGlance> watchIssue(
    ProjectId project,
    int number, {
    String? repository,
  });

  /// Keeps [words] as your reply to project [project]'s issue [number], its
  /// one draft, for every device: in place of one that stands, as your edit of
  /// it, or with [joins] under it, a blank line between, as another comment
  /// (A620), which a server from before that puts in its place too. Nothing
  /// reaches GitHub until Post. Blank words are [Refused]. Taken, it empties the
  /// [box] they were written in of the draft it took, for every device (A784):
  /// the issue's own, or the one the reply is edited in where it waits.
  ///
  /// It answers what [words] were kept as, as GitHub gets them ([gitHubWords]),
  /// without what they joined, which [postIssueReply] is asked by (A804); null
  /// from a server from before that.
  Future<String?> replyToIssue(
    ProjectId project,
    int number,
    String words, {
    bool joins = false,
    String? repository,
    DraftPlace? box,
  });

  /// Post's sheet for your reply to project [project]'s issue [number],
  /// read again as it opens (github.md, *Post shows what leaves*): who it's
  /// sent as, to which repository, whom GitHub notifies, and its words.
  Future<IssuePostSheet> issuePostSheet(
    ProjectId project,
    int number, {
    String? repository,
  });

  /// Post, on your click on Post reply: your reply to project [project]'s
  /// issue [number] goes to GitHub as your comment on it, once, while it
  /// reads [words], those you clicked it on; the issue's glance then reads it
  /// among its comments, and no draft stands. One GitHub refuses, or one whose
  /// words moved since you read them, stays your draft, and the call
  /// is [Refused] in GitHub's words or the server's.
  Future<void> postIssueReply(
    ProjectId project,
    int number, {
    required String words,
    String? repository,
  });

  /// Your place in project [project]'s issue [number], on all your devices
  /// (S591; github.md, *An issue, opened*): [upTo], a post's or comment's
  /// GitHub id, as the latest you've seen. It moves only on, by the
  /// comment's place in the issue, the post first: one before the place
  /// leaves it where it is. Each watch of the issue is told it.
  Future<void> seenIssue(ProjectId project, int number, int upTo);

  /// Opens project [project]'s issue [number] in Ruddr (S591; github.md,
  /// *An issue, opened*): its page, as it stands, else a new one, held by
  /// no chat, which starts nothing, as [openPull] opens a PR's review. Its
  /// notes, on its post's and comments' words or on the whole issue, are
  /// that page's, through the page calls, and go to its agent at once; no
  /// list of pages holds it. A project with no repository on GitHub, or
  /// an issue its copy doesn't hold, is [Refused].
  Future<AgentPage> openIssue(ProjectId project, int number);

  /// Your first note on project [project]'s issue [number], while no chat
  /// holds its page (S591; github.md, *An issue, opened*: "your first note
  /// asks who answers"), and the chat [chat] it joins with it, as
  /// [giveIssue] gives the issue: on the words [quoted] of what [path]
  /// names, `post` or `comment-<id>`, else on the whole issue, `issue`. It
  /// takes [words], [images], [chips] and [sendId] as [noteOnPage] does,
  /// and returns its entry. Once a chat holds the page, it's [Refused]:
  /// the note goes by [noteOnPage] then.
  Future<PageEntry> noteToIssue(
    ProjectId project,
    int number,
    ChatId chat, {
    required String path,
    required String words,
    QuotedWords? quoted,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool drafts = false,
    String? sendId,
    DraftPlace? box,
  });

  /// Draft reply in note [note]'s thread on project [project]'s issue
  /// [number] (S591; n34), or, with no [note], from the box, in a new note
  /// on the whole issue: your [words], which may be blank in a thread, with
  /// the [chips] you picked in them (S757), ask
  /// its chat for your reply on GitHub, or, with one waiting, to write it
  /// again; there's never a second. Returns its entry; [sendId] is taken
  /// once, as [noteOnPage]'s is.
  Future<PageEntry> askIssueDraft(
    ProjectId project,
    int number,
    String? note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Writes [text] as project [project]'s issue [number]'s box's draft
  /// (S591; github.md, *An issue, opened*: "What you wrote and didn't post
  /// waits in the box, on all your devices"), one text for its Note and
  /// its Comment, and answers with the draft the server kept, numbered as
  /// a chat's is ([setDraft]); the issue's watch tells it to every device.
  /// Empty [text] clears it. [typed] is as [setDraft] takes it.
  /// [note] says the side it's written on, the box's Note's, sent with
  /// each write and as the side alone changes: words meant for your agent
  /// never come up on another device ready to post on GitHub. [extra] is what
  /// the box keeps beside them, as [setDraft] takes it: that they're your edit
  /// of the reply that waits. With its [repository], it's that one's issue,
  /// whichever the project reads now.
  Future<ChatDraft> setIssueDraft(
    ProjectId project,
    int number,
    String text, {
    bool note = false,
    String? repository,
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  });

  // ---- What you haven't posted on GitHub (A398; S709; github.md, *Drafts
  // has a list*; design page 122): one row for each pull request and each
  // issue of a project that holds something waiting for Post.

  /// What waits for Post in project [project], of whichever repository it
  /// was written for, in no order: a review's drafts and a reply kept here,
  /// and a review begun on GitHub, as the PRs' lanes know it; then again as
  /// one is written, posted, dropped or brought back, on any device.
  Stream<List<Unposted>> watchUnposted(ProjectId project);

  /// Delete: takes away all that's kept here under [key], a row's of
  /// [watchUnposted], a review begun on GitHub staying as it is. Returns
  /// what [restoreUnposted] brings back.
  Future<String> dropUnposted(String key);

  /// Delete, on your draft in note [note]'s thread of PR review [page]
  /// (A670's `unposted.dropDraft`): it alone goes, and never reaches GitHub,
  /// which the page's thread tells. Returns what [restoreUnposted] brings
  /// back; null from an older server, which takes it for good.
  Future<String?> dropDraft(PageId page, String note);

  /// Delete, on your reply to project [project]'s issue [number] (A670's
  /// `unposted.dropReply`): it alone goes, its box as it is. Returns as
  /// [dropDraft] does.
  Future<String?> dropIssueReply(
    ProjectId project,
    int number, {
    String? repository,
  });

  /// Undo of [dropUnposted], [dropDraft] or [dropIssueReply], which returned
  /// [dropped]: each thing it took is back as it stood, once, however often
  /// it's asked, but where something newer was written since.
  Future<void> restoreUnposted(String dropped);

  /// Keeps what project [project]'s issue [number]'s box holds as your
  /// reply, in place of one that stands, and empties the box, as Enter there
  /// does (S709), for Post's sheet to send it from Unposted.
  Future<void> keepIssueBox(
    ProjectId project,
    int number, {
    String? repository,
  });

  /// Marks [changes] of review [page] reviewed, or with [marked] false
  /// takes their marks back, for every device.
  Future<void> markReview(PageId page, List<String> changes, bool marked);

  /// Marks each change of review [page]'s file at [path], as [markReview].
  Future<void> markReviewFile(PageId page, String path, bool marked);

  /// Marks each change of review [page] that commit [sha] wrote lines in,
  /// as [markReview].
  Future<void> markReviewCommit(PageId page, String sha, bool marked);

  /// Review [page]'s tests as sentences (S518's `reviews.tests`;
  /// review.md, *Tests as sentences*): each test file a language's reader
  /// reads, its calls compared at both ends. None for a review whose files
  /// no reader reads, which shows no Tests.
  Future<ReviewTests> reviewTests(PageId page);

  /// Marks the calls [calls] of review [page]'s test file at [path]
  /// reviewed, by their keys, each with every call it holds, or with
  /// [marked] false takes their marks back (S518's `reviews.markTests`):
  /// each call's parts of the review's changes, as [markReview].
  Future<void> markReviewTests(
    PageId page,
    String path,
    List<String> calls,
    bool marked,
  );

  /// Seen: review [page]'s head is the one you last looked at, so the
  /// commits since your review start after it. Given [folder], a unit's
  /// key in a team's review, as its scope (S459; review.md, *A unit scopes
  /// the review*): that unit's folder's head alone, at its own time, the
  /// others' where and when you last looked.
  /// [heads] is the head the window had drawn of each of its folders and
  /// units, by its key: what comes since is new still (S830).
  Future<void> seeReview(
    PageId page, {
    String? folder,
    Map<String, String>? heads,
  });

  /// Reopen: closed review [page] open again, as its agent's `ruddr review
  /// open` brings it back (S334; review/p7 A: "Reopen brings its code back,
  /// read live"): its coming back in its thread, then its code read again.
  Future<void> reopenReview(PageId page);

  /// You opened review [page] (A199's `reviews.opened`), as its pane shows
  /// to you: its agent's ask, if any, waits on you no longer, on its page
  /// ([AgentPage.waitsOnYou]) and in Code's Work, and its code is read
  /// again where its folders moved since, as by your own edit (S736).
  /// Following it ([watchReview]) isn't, so a chat's preview, or its card
  /// reading it ahead, leaves the ask waiting.
  Future<void> openedReview(PageId page);

  /// You had GitHub's comments on PR review [page]'s lines in front of you, up
  /// to the one that came at [upTo], the newest drawn (A763's
  /// `reviews.seenGitHub`): one that came since is new to you still, on every
  /// device ([ReviewState.gitHubSeenAt]). It moves on only.
  Future<void> seenReviewGitHub(PageId page, DateTime upTo);

  /// The changes of review [page]'s file at [path], with their lines
  /// (S224's `reviews.changes`), as a folded file's fold opens
  /// ([ReviewFile.folded]), and as [showReviewFile] reads any other's: the
  /// review carries none of them. Bare (S517): none of their commits, but
  /// a folded file's one change's, which `git log` gave with the list;
  /// their lines' come with [reviewChangeCommits]. Null when its folder
  /// moved as it was read, its new head coming.
  Future<ReviewChangesRead?> reviewChanges(PageId page, String path);

  /// The commits that wrote the changes of review [page]'s file at [path]
  /// (S517's `reviews.changeCommits`), each change's and each of its
  /// lines', read once its lines came bare ([reviewChanges]), as a folded
  /// file's fold opens, and as [showReviewFile] reads any other's. Null
  /// when its folder moved as they were read, its new head coming.
  Future<ReviewCommitsRead?> reviewChangeCommits(PageId page, String path);

  /// The lines [from] to [to] of review [page]'s file at [path], at its
  /// [side] (S117's reviews.lines), as a fold between two changes opens:
  /// none past the file's end.
  Future<ReviewLinesRead> reviewLines(
    PageId page,
    String path,
    CodeSide side,
    int from,
    int to,
  );

  /// Where the name at [start] of line [line] of review [page]'s file at
  /// [path], at its [side], is defined, as its language's server says
  /// (S116's reviews.definition): none for a file of no language.
  Future<List<ReviewDefinition>> reviewDefinition(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  );

  /// Where what's declared at [start] of line [line] of review [page]'s
  /// file at [path], at its [side], is used, its declaration left out, or,
  /// for [CodeUses.implementations], where the class or the method there is
  /// implemented, as its language's server says (S162's reviews.usages and
  /// reviews.implementations): none for a file of no language, or a
  /// generated one.
  Future<List<CodeUse>> reviewUses(
    CodeUses uses,
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  );

  /// What the language's server of review [page]'s file at [path] says of
  /// the name at [start] of its line [line], at its [side], as Markdown
  /// (S116's reviews.hover); null for nothing. With [commit], by its key
  /// or its sha, the file as that commit changed it, its [side] its first
  /// parent or itself, as History opens it (S440).
  Future<String?> reviewHover(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start, {
    String? commit,
  });

  /// The places of the symbol at [start] of line [line] of review [page]'s
  /// file at [path], at its [side], in that file, each read or written, as
  /// its language's server marks them (S198's reviews.places): the
  /// cursor's boxes, read ahead as the cursor moves, so that a newer one
  /// gives up the one before it. None for a file of no language, or a
  /// generated one.
  Future<List<CodePlace>> reviewPlaces(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  );

  /// Go to's symbols (S198's reviews.symbolsNamed; A155): those of review
  /// [page]'s repositories whose names match [words], the closest first,
  /// as the language servers running for its folders find them, read
  /// ahead as you type, so that a newer one gives up the one before it.
  /// None for no words, or no server running that can answer. Given
  /// [folder], a unit's key in a team's review, as its scope (S459): that
  /// unit's folder's symbols alone, the cap counting its own.
  Future<List<CodeFound>> reviewSymbolsNamed(
    PageId page,
    String words, {
    String? folder,
  });

  /// The blame of review [page]'s file at [path] at its folder's head
  /// (S199's reviews.blame): each line's commit, who wrote it, when and its
  /// subject, a line the team landed naming its units; null when its
  /// folder moved as it was read, to ask again at its new head. No lines
  /// for a file git can't blame there. With [commit], by its key or its
  /// sha, the blame at that commit, as History opens its file (S440).
  Future<CodeBlame?> reviewBlame(PageId page, String path, {String? commit});

  /// The texts named [blobs] of commit [commit] of review [page], by its
  /// key or its sha, at its first parent and at itself, as its files in
  /// History name them ([ReviewCommitDiff.files]; S410's reviews.texts),
  /// by their blobs: those git holds, any other left out. With no [commit],
  /// those the review's own files name at their ends, as Find looks in one that
  /// hasn't been shown.
  Future<Map<String, String>> reviewCommitTexts(
    PageId page,
    String? commit,
    List<String> blobs,
  );

  /// The file a link to [address] leads to, as the page of the Markdown file at
  /// [from] of review [page] has it [at] a commit (S946's reviews.linked): the
  /// end of the review it's drawn at, what isn't committed among them
  /// ([Review.endsOf]), or a commit's own, or its parent, in History. Where the
  /// review names it, and the heading the link names; null for one the repository
  /// doesn't have there, a folder's among them, and one two files fit.
  Future<ReviewLinked?> reviewLinked(
    PageId page,
    String from,
    String at,
    String address,
  );

  /// What check [check] of review [page] does (S970's reviews.watchCheck), by
  /// its row's id: its steps, and how its log and its PR's base stand, whole,
  /// first and each time they move. As the log of one that failed or was
  /// cancelled comes, the last lines of the step it ended at come with it. A
  /// server from before it says that it lacks it ([ServerLacks]).
  Stream<CheckTold> watchReviewCheck(PageId page, String check);

  /// Lines [from] to [to] of that check's log, those there are of them, a
  /// thousand at most from the first (S970's reviews.checkLines).
  Future<CheckLogLines> reviewCheckLines(
    PageId page,
    String check,
    int from,
    int to,
  );

  /// The lines of that check's log that hold [words], as a Find's (`FindWords`;
  /// S970's reviews.checkFind), the first five thousand of them.
  Future<CheckFound> findInReviewCheck(PageId page, String check, String words);

  /// The files that [paths], as that check's log names them, lead to, in their
  /// order: each its path in the repository at the check's commit, null for none
  /// there, and where two would do (S970's reviews.checkFiles).
  Future<List<String?>> reviewCheckFiles(
    PageId page,
    String check,
    List<String> paths,
  );

  /// The picture at [address], as [reviewLinked] takes it (S946's
  /// reviews.picture); without its bytes where its blob is [has], which the
  /// caller holds. Null for one that isn't there.
  Future<ReviewPicture?> reviewPicture(
    PageId page,
    String from,
    String at,
    String address, {
    String? has,
  });

  /// The code of review [page]'s file at [path] as commit [commit], by its
  /// key or its sha, changed it, at its first parent and at itself, as
  /// History opens it under its row (S410's reviews.code): every line's
  /// tokens at each end, and the symbols it declares there. Null for a
  /// binary or generated file, one of no language, or one its server
  /// can't read now.
  Future<ReviewFileCode?> reviewCommitCode(
    PageId page,
    String commit,
    String path,
  );

  /// What commit [commit] of review [page], by its key or its sha, alone
  /// changed, from its first parent (S200; review.md, *Round 4*, Commits):
  /// Only its changes, and its files' diffs as History opens them; with
  /// [path], that file alone, its lines read even when folded.
  Future<ReviewCommitDiff> reviewCommitDiff(
    PageId page,
    String commit, {
    String? path,
  });

  // ---- A PR's review's own parts (S258; review.md, *One review for every
  // source*): what the review's stream carries of its Conversation, and
  // Post review. Nothing reaches GitHub but through [postReview], on your
  // click. A call the server refuses is [Refused], in its words.

  /// Draft comment on your review of PR review [page] (S258's
  /// `reviews.askSummary`): your [words], which may be none, asking its
  /// agent for your review's summary, which waits as a draft until Post
  /// review. With [sendId], it's asked once (S714), as [noteOnPage] is taken
  /// once. Returns its entry, which the page's thread gains too.
  Future<PageEntry> askReviewSummary(
    PageId page,
    String words, {
    String? sendId,
    DraftPlace? box,
  });

  /// Your [words] in GitHub's thread [thread] of PR review [page], by its
  /// first comment's id, with the [images] and the [chips] they carry, as
  /// [writeInPageNote] takes them (S258's `reviews.noteOnGitHub`): your
  /// first there begins your note in it, quoting its comments for its
  /// agent; with [draft], it's Draft comment, asking the agent for your
  /// reply, which [words] may leave blank. With [sendId], it's taken once,
  /// as [noteOnPage] is. Returns its entry, which the page's thread gains
  /// too. One the server refuses is [Refused].
  Future<PageEntry> noteOnGitHub(
    PageId page,
    int thread,
    String words, {
    required bool draft,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Draft comment in note [note]'s thread of PR review [page] (S258's
  /// `reviews.askDraft`): your [words], which may be none, with the [chips]
  /// you picked in them (S757), asking its agent
  /// for your words on GitHub, on your note's lines or in GitHub's thread
  /// your note is in. With [sendId], it's taken once, as [noteOnPage] is.
  /// Returns its entry, which the page's thread gains too.
  Future<PageEntry> askDraft(
    PageId page,
    String note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Your edit of the draft in note [note]'s thread of PR review [page]
  /// (S258's `reviews.editDraft`): [words] in its place, a draft marked
  /// yours, which Post review sends as it does the agent's. Your comment on the
  /// note's lines goes so too: it [adds] your new words alone, which join the draft
  /// that stands as they're taken, as [commentOnGitHub]'s do, and [words] are both
  /// as you see them, all that a server from before A786 reads. With [sendId],
  /// it's taken once, as [noteOnPage] is (S497): sent again with that id, it
  /// changes nothing more and answers the draft it made. Returns its entry,
  /// which the page's thread gains too.
  Future<PageEntry> editDraft(
    PageId page,
    String note,
    String words, {
    String? adds,
    String? sendId,
    DraftPlace? box,
  });

  /// Make it the draft, on the agent's answer [answer], by its id, in PR
  /// review [page] (S304's `reviews.makeDraft`): its words become the draft
  /// of the thread it's in, the agent still its author. Returns its entry,
  /// which the page's thread gains too.
  Future<PageEntry> makeItTheDraft(PageId page, String answer);

  /// Try again, on the packages of review [page] that couldn't be prepared
  /// (L725's `reviews.prepareAgain`), those alone, or on their folder, where
  /// that couldn't be made (S933). How it goes comes as the rest did
  /// ([watchReviewArrival]).
  Future<void> preparePackagesAgain(PageId page);

  /// Turn on, on review [page] whose code waits for your word
  /// ([ReviewComing.waitsFor]; S961's `reviews.prepare`): its packages are
  /// prepared, and its code read as any other's, its pull request's later
  /// commits too. How it goes comes as the rest did ([watchReviewArrival]).
  Future<void> preparePackages(PageId page);

  /// Resolve on GitHub's thread [thread] of PR review [page], by its first
  /// comment's id (S304's `reviews.resolveHere`): it resolves here your
  /// note in it, begun with no
  /// words when there's none yet, waking no agent, and leaves GitHub's
  /// thread as it is. Returns the resolve, which the page's thread gains
  /// too, after the note it begins.
  Future<PageEntry> resolveHere(PageId page, int thread, {String? sendId});

  /// ✓ on GitHub's thread [thread] of PR review [page], by its first comment's
  /// id, on GitHub, as you and with no comment (S1006's
  /// `reviews.resolveThread`), or, with [resolved] false, its opening again
  /// there: your talk in it here is resolved, or opens again, with it, unless
  /// [onGitHubAlone], as for one you had resolved here alone before. Only of
  /// one GitHub lets you ([ReviewGitHubThread.canMove]). One that stands so
  /// already is done. The review tells what came of it.
  Future<void> resolveOnGitHub(
    PageId page,
    int thread, {
    required bool resolved,
    bool onGitHubAlone = false,
  });

  /// Comment, from the box of GitHub's thread [thread] of PR review
  /// [page], by its first comment's id (S492's `reviews.commentOnGitHub`;
  /// gh-reply/p1 A): [words] as your reply on GitHub, into your review, the
  /// thread's one draft, marked yours, under one that stands, a blank line
  /// between (A620); your edit of that goes by [editDraft]. Your
  /// note in it is begun with no words when there's none yet; its agent is
  /// told nothing. With [sendId], it's taken once, as [editDraft] is
  /// (S497): sent again with that id, it changes nothing more, a draft
  /// written since included, and answers the draft it made. Returns the
  /// draft, which the page's thread gains too. Blank words are [Refused].
  Future<PageEntry> commentOnGitHub(
    PageId page,
    int thread,
    String words, {
    String? sendId,
    DraftPlace? box,
  });

  /// Start a review, or Add review comment once one waits, from a new
  /// card on lines of PR review [page] (S516's `reviews.commentOnLines`;
  /// review.md, *A note's card*): [words] as your comment on GitHub on
  /// [path], a file's lines as [noteOnPage] takes them, at the commit
  /// [address] names, drafted into your review, which Post review sends.
  /// It stands as the lines' thread, Pending, and its agent is told
  /// nothing. With [sendId], it's taken once, as [commentOnGitHub] is.
  /// Returns the draft's entry, which the page's thread gains too.
  Future<PageEntry> commentOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  });

  /// Add single comment, from a new card on lines of PR review [page]
  /// (S516's `reviews.commentOnLinesNow`): [words] as your comment on
  /// GitHub on [path]'s lines at [address], as [commentOnLines] takes
  /// them, posted now, alone, as one review comment. One GitHub refused
  /// stays your draft, and the call is [Refused] in GitHub's words. With
  /// [sendId], it's taken once: sent again, it posts nothing. Returns its
  /// draft's entry, which the page's thread gains too.
  Future<PageEntry> commentOnLinesNow(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  });

  /// Draft comment, from a new card on lines of PR review [page] (S516's
  /// `reviews.draftOnLines`): your note on [path]'s lines at [address], as
  /// [commentOnLines] takes them, with the [images] and the [chips] it
  /// carries, asking its agent for your comment on GitHub there, which
  /// [words] may leave blank. With [sendId], it's taken once, as
  /// [noteOnPage] is. Returns its entry, which the page's thread gains too.
  /// On the review itself, `review` for [path], it's Draft reply from the box
  /// at its Conversation's foot (A784): its agent drafts your comment there.
  Future<PageEntry> draftOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Keeps [box] as PR review [page]'s choice for its GitHub threads' boxes
  /// (S492's `reviews.setBox`): every device following it is told its
  /// state.
  Future<void> setReviewBox(PageId page, ReviewBox box);

  /// Post's sheet of PR review [page] (S258's `reviews.postSheet`), read
  /// again from GitHub as it opens: what Post sends, in order, as whom.
  Future<ReviewPostSheet> reviewPostSheet(PageId page);

  /// Post review of PR review [page] (S258's `reviews.post`), on your click
  /// on its sheet, with your [verdict] and [summary], its sheet read at
  /// [stamp]: nothing goes once what the server reads again moved since.
  /// Returns what it sent.
  Future<ReviewPosted> postReview(
    PageId page, {
    required ReviewVerdict verdict,
    required String summary,
    required String stamp,
    DraftPlace? box,
  });

  // ---- Files (S132; A118; review.md, *Round 3*, Files): a project's
  // repository read as it stands, any worktree of it, each by its full path,
  // a file by its path from the worktree's top. A call the server refuses,
  // as for a worktree that went, is [Refused].

  /// Project [project]'s repository's worktrees, its main one first.
  Future<List<FilesWorktree>> filesWorktrees(ProjectId project);

  /// Everything [worktree] holds, whole (S148's files.watchTree): each of
  /// its folders and files by its path from its top, in no order, as the
  /// server keeps them, then all of them again after each change, as a
  /// file comes or goes. A kind of change the server adds later changes
  /// nothing.
  Stream<List<FilesEntry>> watchFilesTree(ProjectId project, String worktree);

  /// Which text the file at [path] of [worktree] holds, by its hash
  /// ([FilesFile.hash]), for as long as it's listened to (A625's
  /// files.watchFile): first as it stands, then after each write that changed
  /// it, whatever wrote it. It ends at once from a server that can't tell.
  Stream<String?> watchFile(ProjectId project, String worktree, String path);

  /// The chat a note on the file at [path] of [worktree] goes to unless you
  /// name another (S792's files.writer): the one that last wrote it, none
  /// for none. Null from a server that can't tell yet.
  Future<({ChatId? chat})?> filesWriter(
    ProjectId project,
    String worktree,
    String path,
  );

  /// The file at [path] of [worktree] as it stands, with its text's hash,
  /// and no tokens: [filesCode] gives them.
  Future<FilesFile> filesFile(ProjectId project, String worktree, String path);

  /// What the words of each of chat [chat]'s [texts] name, by those words,
  /// in the texts' order (A529; S741's files.named): the files the server
  /// holds of the chat's project, or of another of yours; words that name
  /// none are left out. At most [filesNamedTexts] texts, of
  /// [filesNamedWords] words each. Null from a server that can't tell yet.
  Future<List<Map<String, NamedFile>>?> filesNamed(
    ChatId chat,
    List<TextNaming> texts,
  );

  /// The code of the file at [path] of [worktree] whose text has [hash], as
  /// its language's server reads it (S198's files.code), once it has: its
  /// tokens, by their lines' numbers, the symbols it declares, as a tree,
  /// and the parts its server lacks; none for a file of no language, or for
  /// a hash that's no longer its text's.
  Future<FilesCodeRead> filesCode(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  );

  /// The places of the symbol at [start] of line [line] of the file at
  /// [path] of [worktree] in that file, each read or written, as its
  /// language's server marks them (S198's files.places): the cursor's
  /// boxes.
  Future<List<CodePlace>> filesPlaces(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// The blame of the file at [path] of [worktree] whose text has [hash],
  /// as its text stands (S199's files.blame), its lines not committed yet
  /// as such; null for a hash that's no longer its text's. No lines for a
  /// file outside git.
  Future<CodeBlame?> filesBlame(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  );

  /// What the language's server says of the name at [start] of line [line]
  /// of the file at [path] of [worktree], as Markdown; null for nothing.
  Future<String?> filesHover(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// Where the name at [start] of line [line] of the file at [path] of
  /// [worktree] is defined, as its language's server says: F12. A place in
  /// the worktree is named from its top, one outside it by its full path.
  Future<List<ReviewDefinition>> filesDefinition(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// Where what's declared at [start] of line [line] of the file at [path]
  /// of [worktree] is used, its declaration left out, or, for
  /// [CodeUses.implementations], where the class or the method there is
  /// implemented, as its language's server says (S162's files.usages and
  /// files.implementations).
  Future<List<CodeUse>> filesUses(
    CodeUses uses,
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// Find: the files of [worktree] whose names hold [words], then the lines
  /// of its files that hold them.
  Future<FilesFound> filesFind(
    ProjectId project,
    String worktree,
    String words,
  );

  /// Find in review [page]'s code (S209), as [filesFind] finds in a
  /// worktree, in its folder whose key is [folder] ([ReviewFolder.key]) at
  /// its head, a chat's, a team's or a PR's alike, the review's one
  /// folder's key empty: its files whose names hold [words]; and
  /// [reviewFindLines], the lines of its files that hold them.
  Future<FilesNamesFound> reviewFindNames(
    PageId page,
    String folder,
    String words,
  );
  Future<FilesLinesFound> reviewFindLines(
    PageId page,
    String folder,
    String words,
  );

  /// Your note [text] on lines [first] to [last] of the file at [path] of
  /// [worktree]: a thread of chat [chat], else of the chat whose agent last
  /// wrote there, titled [topic], else by your first words. Its [chips]
  /// reach the agent in its own form (S230). With its [sendId], it starts
  /// its thread once (S629). With what you [noted], those lines as you read
  /// them, it's on them wherever they stand as it comes (A617).
  Future<ChatThread> filesNote(
    ProjectId project,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    ChatId? chat,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
    FilesNoted? noted,
  });

  /// The Markdown file at [path] of [worktree] as it stands, drawn as its
  /// page (S433's files.page; docs.md, *A Markdown file in Files*): its
  /// HTML, as a page's version draws it. One the server refuses, as a file
  /// that isn't Markdown, is [Refused].
  Future<String> filesPage(ProjectId project, String worktree, String path);

  /// The file at [path] of [worktree] a drawn Markdown file loads by a
  /// relative address, as an image beside it (S433's files.pageFile): its
  /// bytes, typed by its path, as a page's loads are. One out of the
  /// worktree, or not there, is [Refused].
  Future<Uint8List> filesPageFile(
    ProjectId project,
    String worktree,
    String path,
  );

  /// The part [range] asks of the file [filesPageFile] gives, as
  /// [agentPageFilePart] gives a page's.
  Future<PagePart?> filesPageFilePart(
    ProjectId project,
    String worktree,
    String path,
    ByteRange range,
  );

  /// Where a link to [address], written in the Markdown file at [from] of
  /// [worktree], leads as the worktree stands now (files.linked; A731), read as
  /// [reviewLinked] reads one in a review; null for nowhere.
  Future<FilesLinked?> filesLinked(
    ProjectId project,
    String worktree,
    String from,
    String address,
  );

  /// Saves your [changes] to the Markdown file at [path] of [worktree],
  /// made on [opened], its text as you opened it (S408's files.save;
  /// docs.md, *A Markdown file in Files*): written in that folder, a change
  /// whose lines its agent changed since left out (docs.md, *Build notes*),
  /// and the chat working there told. Returns no version, a file having
  /// none, and the changes that saved and those that didn't, by their
  /// lines. One the server refuses is [Refused].
  Future<MarkdownSaved> filesSave(
    ProjectId project,
    String worktree,
    String path, {
    required String opened,
    required List<MarkdownEdit> changes,
  });

  /// The threads on lines of [worktree]'s files, each chat's, in the order
  /// they were started, then again at each change of one, a new one too.
  Stream<List<ChatThread>> watchFilesNotes(ProjectId project, String worktree);

  /// [chat]'s state's block [id] whole: its lines, the newest first, and
  /// its thread, which its model leaves out, as its item opens (S154).
  Future<StateBlock> stateBlock(ChatId chat, String id);

  /// The units of the last week that [chat]'s state left out
  /// ([StateView.earlier]; S924), each with its steps, in the order they were
  /// added.
  Future<List<StateUnit>> earlierUnits(ChatId chat);

  /// Marks chat [chat]'s state (quiet.md, *The state*) seen up to [at], when
  /// the newest version the window showed you was written, as its model gave
  /// it ([watchModels]); the server never moves the mark back. [opened] as the state opens, or the chat's
  /// first shows in it, which the server counts as a time you opened it
  /// (S87); not for a newer version shown while it stays open.
  Future<void> seeState(ChatId chat, DateTime at, {required bool opened});

  /// Chat [chat]'s state opened, as its panel opens (S102; state.md,
  /// *Reading what's new*): a time you opened it, which reads nothing.
  Future<void> openState(ChatId chat);

  /// Reads chat [chat]'s item [block] up to [version], the version the
  /// window showed you, by ✓ on its row, a rest on it or a click on it, on
  /// every device (S102); its model then tells it with nothing new.
  Future<void> readState(ChatId chat, String block, int version);

  /// Chat [chat]'s state panel closed at [at], on this device (S367;
  /// state.md, *Today and Next*: the dashed line marks it): kept for every
  /// device, never moved back, and its model tells it.
  Future<void> closeState(ChatId chat, DateTime at);

  /// Your question [text] on chat [chat]'s block [block], typed into its
  /// agent (quiet.md, *Questions on a block*). Its [images], each where its
  /// token stands in [text], are kept with the chat's (S192), and its
  /// agent is given each one's path after it. Its [chips] go as a note's
  /// do (S757). Returns its entry, which the
  /// block's thread gains too. With [sendId], it's taken once, as a note
  /// is (S497): sent again with that id, it writes nothing more, types
  /// nothing, and answers the entry it made. One the server refuses, as on
  /// a block dropped meanwhile, is [Refused].
  Future<StateEntry> askState(
    ChatId chat,
    String block,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// A page of [thread]'s messages, as [page] reads a chat's: its newest,
  /// or the one that ends where [before] says. The message it started
  /// from comes first, then yours, the turns they started and its agent's
  /// replies.
  Future<ThreadPage> threadPage(ChatThreadId thread, {String? before});

  /// Starts a thread in [chat] with your [text] and its [images], sent to
  /// its agent tagged with it: from the chat's item [fromItem], by its id,
  /// else from nothing; titled [topic], else by your first words. Its
  /// [chips] reach the agent in its own form (S230). On the [quoted] words
  /// you selected in [fromItem] (S409; docs.md, *A note on words*), the
  /// thread keeps them and its agent is told them. Returns the thread. One
  /// the server refuses is [Refused]. With its [sendId], the app's id for
  /// it, it starts once, and the thread carries the id (S629; A445).
  Future<ChatThread> startThread(
    ChatId chat,
    String text, {
    String? topic,
    String? fromItem,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  });

  /// Your [text] and its [images] in [thread], sent to its agent tagged
  /// with it, its [chips] in the agent's own form; a resolved thread opens
  /// again. Returns the thread. One the server refuses is [Refused]. With
  /// its [sendId], it's typed once, as [send]'s is.
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  });

  /// Resolves [thread] as you, as its agent's `ruddr thread resolve`
  /// does. Returns the thread. With its [sendId], the app's id for it,
  /// it's taken once, and the thread carries the id (S629; A445).
  Future<ChatThread> resolveThread(ChatThreadId thread, {String? sendId});

  /// Your read of [thread], once the window showed it whole: its agent's
  /// messages up to its latest are no longer ones you haven't read, on
  /// every device. Returns the thread.
  /// With [upTo], its [ChatThread.agentAt] as it was drawn, a message that
  /// comes since is unread still (S830).
  Future<ChatThread> readThread(ChatThreadId thread, {DateTime? upTo});

  /// Your [title] for [thread], or none for its first message's first
  /// words again (L165): its watchers are told, and its number stays.
  /// Returns the thread. One the server refuses is [Refused].
  Future<ChatThread> retitleThread(ChatThreadId thread, String? title);

  /// The machine and each vendor's remaining (SPEC §23), as the server read
  /// them last, then again at each change: Windows' CPU, RAM and C:, WSL's
  /// use, who holds the memory and the CPU, the machine's head, and each
  /// vendor's windows.
  Stream<Machine> watchMachine();

  /// Where this machine stands with its Ruddr account (S418; payments.md,
  /// *Signing in and the plan*), now, then again at each change: signed
  /// out, signing in through your browser, with its link and when that
  /// ends, or signed in, with the plan its account holds, its email and
  /// the plan's end, and that plan as the R shows it, once read.
  Stream<Account> watchAccount();

  /// Starts signing the machine in (S418): the link for your browser to
  /// open, ruddr.sh's sign-in page. The server collects the sign-in once
  /// your browser finished it, as [watchAccount] then tells; a sign-in
  /// under way gives its own link again. With [checkout], as the R's Start
  /// asks (A438), the site goes on from your account to Anywhere's
  /// checkout each [checkout], which the server then looks for. One the
  /// server refuses, as Ruddr's cloud out of reach, is [Refused], in its
  /// words.
  Future<String> signIn({PlanCycle? checkout});

  /// Cancels the sign-in under way (S418): signed out, nothing kept.
  Future<void> cancelSignIn();

  /// Signs the machine out (S418): the server forgets its credential and
  /// what its account holds, even when Ruddr's cloud can't be reached, and
  /// [watchAccount] reads it signed out.
  Future<void> signOut();

  /// Reads your account again, as the R opens (S419): [watchAccount] tells
  /// its plan once read, and the server goes by it from then on (S891). While
  /// a sign-in is under way, or a checkout waited for, the server asks
  /// ruddr.sh of it at once. Nothing happens while the machine is signed out,
  /// and a read that failed leaves all as it was.
  ///
  /// [atFront], as Ruddr comes to the front, the server asks for what's waited
  /// for (S784), and, while no plan is held, for one, once a minute at most.
  Future<void> readPlan({bool atFront = false});

  /// A link that opens your plan's page on Ruddr's site once, signed in as
  /// your account (S419's `siteLink`), for Manage your plan and Update
  /// card. One the server refuses, as Ruddr's cloud out of reach, is
  /// [Refused], in its words.
  Future<String> planPageLink();

  /// A link that opens Anywhere's checkout each [cycle] on Ruddr's site
  /// once, signed in as your account (A438; S419's `siteLink`), for the R's
  /// Start and Renew: the server then looks for the plan it buys, until
  /// your account holds one. One the server refuses, as Ruddr's cloud out
  /// of reach, is [Refused], in its words.
  Future<String> checkoutLink(PlanCycle cycle);

  /// Anywhere's price by the month, as ruddr.sh sells it (A438), for the
  /// R's offer: read as the R opens, which the server keeps for a while;
  /// none while it couldn't be read.
  Future<AnywherePrice?> anywherePrice();

  /// Whether Ruddr asks you for a star on GitHub (stars.md; S642), now,
  /// then again at each change; null where the server asks nothing, as one
  /// before S642 does, and the demo.
  Stream<StarAsk?> watchStarAsk();

  /// Stars Ruddr on GitHub as the login [watchStarAsk] names, by your
  /// click alone (S642): what came of it. Starred once, the server never
  /// asks again.
  Future<StarOutcome> star();

  /// The ask goes for good (S642), by its card's ✕ or once its button
  /// opened Ruddr's page on GitHub: the server keeps it, so that a
  /// reinstalled app doesn't ask again.
  Future<void> closeStar();

  /// The app's reach of its server, as every stream it reads tells it
  /// (loading.md, *Out of reach*).
  Reach get reach;

  /// Where the disk goes, by project (S144): the last reading, first, the
  /// server measuring at once when there's none or it's over ten minutes
  /// old, then each new reading; and with each, whether a measure runs
  /// (S363), from its start until its reading comes.
  Stream<DiskWatch> watchDisk();

  /// Measures the disk now, as ↻ asks: the measure and its reading come on
  /// [watchDisk]. One asked while a measure runs starts nothing more.
  Future<void> measureDisk();

  /// Starts hc's core when none answers (S232; startup.md), as the foot's
  /// "start it" asks: returns once one answers, as [watchMachine]'s
  /// `coreAnswers` then tells. One the server couldn't start is [Refused],
  /// in its words.
  Future<void> startCore();

  /// Picks when Ruddr holds its computer awake (S892; machine.md, *Awake while
  /// your agents work*), from any of your devices: [watchMachine]'s `awake`
  /// tells the new pick, where a server tells any. One it can't keep is
  /// [Refused], in its words.
  Future<void> setAwakePick(AwakePick pick);

  /// Tells the server what the app that holds its computer awake [says] of
  /// it, Windows' own, for as long as it's listened to: the newest at once, and
  /// at each opening again after a drop. It brings nothing. Its end lets go,
  /// for the server too. Never asked of a server that tells no `awake`.
  Stream<void> awakeHeld(Stream<AwakeHeld> says);

  /// Tells the server that its computer goes to sleep now: done once the word
  /// is on its way to your phones.
  Future<void> goesToSleep();

  /// Tells the server that its computer is awake again, or didn't sleep after
  /// all.
  Future<void> wokeUp();

  /// Adds [what], a tool its gap names, hc or an agent's command, to this
  /// machine with its maker's own installer (A401; startup.md, *The first
  /// minutes*), or tries again after a failure: returns as the install
  /// starts, and [watchMachine]'s `adding` tells the rest, its gap leaving
  /// once it's in. One the server refuses is [Refused], in its words.
  Future<void> addToMachine(String what);

  /// Starts [agent]'s own sign-in (A401), with the kind of account you
  /// chose, [way], one of the machine's `signInWays` for an agent that
  /// takes more than one: the address of its maker's page, for your browser
  /// to open, as [signIn] gives ruddr.sh's, or none when the agent opened
  /// that page itself, as Codex does on a Mac; its login reads in once
  /// you're in, as [watchMachine]'s `signedOut` then tells. One the server
  /// refuses is [Refused], in its words.
  Future<String?> signInAgent(AgentKind agent, {String? way});

  /// Stops the agent's sign-in under way (A401).
  Future<void> cancelAgentSignIn();

  /// Has the server look again for the agents' own programs (S864), one you
  /// installed or removed yourself among them: what it finds comes in
  /// [watchMachine]'s `missing` and in [agents]. It looks for a few files, so
  /// it's asked as New chat opens, and every few seconds while the first
  /// minutes stand on an agent.
  Future<void> lookForAgents();

  /// Has the server ask [agent] again whether its own login is in (S864), as
  /// Try again does where it couldn't: [watchMachine]'s `signedOut` and
  /// `signInUnread` then say.
  Future<void> readAgentSignIn(AgentKind agent);

  /// Asks this machine's server to restart from the build the Mac app
  /// carries (S309), as an app whose server runs another asks once as it
  /// starts: the server the app carries stops as a planned stop does, and
  /// its LaunchAgent starts it again from the app's binary. Returns whether
  /// it restarts: one the app doesn't carry keeps running. One the server
  /// refuses is [Refused], in its words.
  Future<bool> restartServer();

  /// Starts the PowerShell loop that reads Windows' figures again once it
  /// stopped (S270; platform.md, *Windows with WSL*), as ↻ Start again
  /// asks: [watchMachine]'s `windowsStopped` goes at once, and Windows'
  /// figures come with its lines. A loop that runs is left as it is.
  Future<void> startLoop();

  /// Reads each vendor's account now, as Providers opens (S145): what it
  /// reads comes on [watchMachine].
  Future<void> readProviders();

  /// Reset now (S145, S180; machine.md, *Providers*): [agent], one that
  /// can ([AgentCan.resets]), uses one of its account's resets and its
  /// windows start over, the account then read again, as [watchMachine]
  /// tells. One the server refuses, as with no reset left, is [Refused].
  Future<void> resetUsage(AgentKind agent);

  /// Adds a Claude subscription (S203; subscriptions.md, *Providers*), by
  /// its [name], its [token] from `claude setup-token` and its [plan]
  /// (S222), which a token can't say: the server has Claude check the token,
  /// and the new subscription comes on [watchMachine]. Gives what it kept,
  /// within the time a call waits (S779): unconfirmed
  /// ([Subscription.unconfirmedSince]) where Claude hadn't answered by then,
  /// the server asking on; null from a server before S779, which kept it.
  /// A token Claude refuses is [Refused], with why.
  Future<Subscription?> addSubscription({
    required String name,
    required String token,
    required SubscriptionPlan plan,
  });

  /// Sets Claude's subscription [id]'s plan to [plan] (S222), as its row
  /// changes it: [watchMachine] tells the new one. One the server refuses,
  /// as a subscription removed meanwhile, is [Refused].
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan);

  /// Signs a new subscription of [agent]'s in (S351, S411; subscriptions.md,
  /// *Grok's subscriptions*), one whose subscriptions are login files, as
  /// Grok's: its login runs in a terminal of the server's, which [view]
  /// sizes and types into as a chat's does ([terminal]), and this streams
  /// it once, never opened again after a drop, which ends it. It ends done
  /// once the server kept the subscription, named by its account, which
  /// comes on [watchMachine]; and [Refused], in the server's words, when
  /// nothing was kept, as a sign-in that didn't finish or of an account
  /// kept already. Cancelling it ends the sign-in, and nothing is kept.
  Stream<TerminalEvent> signInSubscription(
    AgentKind agent,
    Stream<TerminalViewEvent> view,
  );

  /// Removes subscription [id] (S203, S411), any agent's but Main: a login
  /// file's signed out first, then forgotten; a token just goes. Its chats
  /// start on Main from their next launch, and [watchMachine] tells it
  /// gone. One its agent refused ([ProviderReading.refused]) is gone
  /// already, and its row goes. One the server refuses, as one removed
  /// already, is [Refused].
  Future<void> removeSubscription(int id);

  /// Each call made while the app watches (SPEC §24; calls.md), from
  /// [places], where the app is: it sends one at once, at each change and
  /// every 60 s, and the server routes each call by every app's. There's no
  /// snapshot: a call made before it watched never comes. Among them, which
  /// of the calls its places ask about have gone ([CallsGone]; A643), from a
  /// server that said it tells them ([GonesTold]).
  Stream<CallNews> watchCalls(Stream<AppPlace> places);

  /// Registers the phone's FCM [token] as a push target, on the platform
  /// the app runs on, with the public half of the note key its pushes are
  /// sealed to (SPEC §24); registering it again keeps one.
  Future<void> registerDevice(String token);

  /// Tells the server what the frames of your last scrolls on this device
  /// took, [stretches], and the [version] it runs, null for a build of your
  /// own (A746). It keeps them a week, for us to see which view is slow, and
  /// nothing in the app waits for it. One that lacks the call fails, and is
  /// told nothing more until the app connects again.
  Future<void> tellScrolled(List<ScrollStretch> stretches, {String? version});

  /// Where this app stands with its server's pairing (S269; platform.md,
  /// *Answering as you*): what you send in your voice is taken only with
  /// the token it was given at pairing.
  ValueListenable<AppPairing> get pairing;

  /// The token this app was given at pairing, which its calls and streams
  /// carry (S269), and which the server's proxy for the phone's localhost
  /// links asks its web views for (S375); none while it holds none.
  String? get pairedToken;

  /// Pairs this app with [code], the one its server pushed to the phone
  /// (S269). A code the server refuses is [Refused].
  Future<void> pairWith(String code);

  /// Pairs this desktop's app in the place of the one that holds its
  /// computer's pairing ([AppPairing.heldHere]; A537), as your click on Pair
  /// this app asks: that one's pairing ends, and your phones stay paired.
  /// Done once [pairing] says that it's paired, an answer lost on its way
  /// asked for again by itself, or that another still holds it. What the
  /// server refuses is [Refused].
  Future<void> pairThisApp();

  /// Pairs the phone with the PC [qr] names, on the Wi-Fi (phone.md, *On
  /// your own Wi-Fi*; A309): with its code, at the first of its ways in
  /// that answers, over an https that takes its key alone; then it keeps
  /// its ways in, its key and its name with the token it got, and goes
  /// there from then on, and the server's EndpointId its claim's answer
  /// named (anywhere.md, *How the two meet*; A331). What keeps it from
  /// pairing is a [PairingFailure]. A QR that names no EndpointId, as Type
  /// it's, keeps the answer's.
  Future<void> pairOnWiFi(PairingQr qr);

  /// The PC the phone pairs with on the Wi-Fi, as it keeps it (A315): its
  /// ways in, its key and the name it calls it; none on the desktop, or on
  /// a phone that keeps none.
  ValueListenable<PairedPc?> get pairedPc;

  /// The lists it tells as the phone kept them, which the server hasn't told
  /// since Ruddr started (A619; chat.md, *The phone keeps your chats as you
  /// last saw them*). None on a computer.
  ValueListenable<Set<KeptList>> get asKept;

  /// The machine's last reading the phone kept, which stands on Home's foot
  /// until the server's first one; none on a computer. [watchMachine] never
  /// tells it, as it says that the server answers.
  Machine? get machineKept;

  /// Each open decision's view the phone kept as you had opened it, for it
  /// to open on until the server tells it.
  Map<DecisionId, DecisionView> get decisionsKept;

  /// Whether one of the phone's ways in to [pairedPc] answered as Ruddr's
  /// at its last look (phone.md, *On your own Wi-Fi*; A315): false once a
  /// look found none, as when the PC moved; true on the desktop, and while
  /// the phone has no network to look on (L673).
  ValueListenable<bool> get pcAnswers;

  /// The key the server at [host] offers on [port], the SHA-256 of its
  /// certificate in hex, whatever it is, for you to match with your PC's,
  /// as Type it reads it (A315); none when nothing answers there.
  Future<String?> keyAt(String host, int port);

  /// Whether this app paired since you were last told it did, which the
  /// phone says once (S269).
  Future<bool> pairedUntold();

  /// Notes that you were told this app paired.
  Future<void> pairedTold();

  /// Pairs a phone on your Wi-Fi while Pair a phone shows (phone.md, *On
  /// your own Wi-Fi*; A308, S448): a code with what its QR carries of the
  /// server and when it ends, a fresh one as each ends, then the phone that
  /// paired with one, after which it ends. Its cancel ends the code. A
  /// server that can't pair one refuses, as [Refused], in its words.
  Stream<PhonePairing> pairPhone();

  /// The phones paired with this PC, for Pair a phone's panel on the desktop
  /// (S574), then again as one pairs, is unpaired, comes or goes: none from a
  /// server from before it.
  Stream<List<PairedPhone>> pairedPhones();

  /// Unpairs [phone], one of [pairedPhones] by its id, from the desktop
  /// (S574; unpair/p1 B): it can't reach this PC until it pairs again.
  Future<void> unpairPhone(int phone);

  /// Unpairs this phone from its PC (S574; unpair/p1 B), which then stands
  /// unpaired ([pairing]), the PC still named by [pairedPc]. A PC out of
  /// reach is [OutOfReach], and one whose server can't yet is [Refused]:
  /// the phone stays paired.
  Future<void> leave();

  /// Renames this machine as a phone calls it, at its pairing and after
  /// (S448): its own name at first.
  Future<void> renameMachine(String name);

  /// The server's build and its changes, as its install baked them (S90,
  /// `changes.list`). Throws for a server older than them, which can't say.
  Future<ServerChanges> serverChanges();

  /// Hands [report] to your own server, which adds Ruddr's version and
  /// sends it to ruddr.sh with no account (S581, `feedback.answer`;
  /// feedback.md, *How it travels*), and says what came of it. One the
  /// server refuses, as one too long, is [Refused], in its words; one that
  /// can't reach the server throws. With [sendId], it goes on once (S714): a
  /// call again answers what came of the first.
  Future<AnswerReported> reportAnswer(AnswerReport report, {String? sendId});
}

/// A call the server refused, and why, in its own words, which the window
/// shows where you made it.
class Refused implements Exception {
  const Refused(this.reason, {this.passes = false});

  final String reason;

  /// Whether trying again may change it, as for a server that can't reach
  /// hc now; one that can't, as a chat that's gone, offers no Try again
  /// where it's shown (loading.md).
  final bool passes;

  @override
  String toString() => 'Refused: $reason';
}

/// What only a review's prepared packages give, asked while they wait for your
/// word ([ReviewComing.waitsFor]; S961): a name's definition, or its uses.
final class PackagesNotPrepared extends Refused {
  const PackagesNotPrepared(super.reason);
}

/// Pause all refused as an agent it would pause is blocked on you, as a server
/// from before S156 does ([Backend.pauseAll]): what blocks it shows, for you to
/// answer first. For any other reason, it's a [Refused] as every call's.
final class PauseBlocked extends Refused {
  const PauseBlocked(super.reason);
}

/// A refusal that names the server's machine: [on] says it by the name the
/// window gives that machine, and [reason], with none, says your PC.
abstract class RefusedOnPc extends Refused {
  const RefusedOnPc(super.reason);

  /// What it says on [pc], as "Studio-PC" or "this Mac".
  String on(String pc);
}

/// A call that Ruddr's server is too old for: [toDo] is what it does once
/// Ruddr is updated there.
class ServerTooOld extends RefusedOnPc {
  const ServerTooOld(this.toDo) : super('Update Ruddr on your PC to $toDo');

  final String toDo;

  @override
  String on(String pc) => 'Update Ruddr on $pc to $toDo';
}

/// A server whose Wi-Fi listener didn't start, its port taken or its
/// certificate missing, so that no phone pairs there until it starts again.
class NoWiFiPairing extends RefusedOnPc {
  const NoWiFiPairing() : super('Your PC $_says');

  static const _says =
      "can't pair a phone over your Wi-Fi now. Restart it, then try again.";

  @override
  String on(String pc) => '${pc[0].toUpperCase()}${pc.substring(1)} $_says';
}

/// The server's word that a note was deleted, on this device or another, or
/// went to GitHub as an [issue]: nothing more of it is kept there (A608).
class NoteGone extends Refused {
  const NoteGone(super.reason, {this.issue = false});

  /// Not for one posted before the server kept that (A635).
  final bool issue;
}

/// A role's or a team template's file that changed since it was read (A569):
/// what you wrote over it wasn't written ([Backend.saveRole]).
class FileChanged extends Refused {
  const FileChanged(super.reason);
}

/// The server's answer that a thread's start of yours (S629), or a message
/// or a reply (A515), under its id, may not have gone: hc out of reach as
/// the server gave it your words, so they may be in its agent's terminal,
/// or nowhere. A send again of its id tells which: the server answers it as
/// one that went where they may be in, and with this again where they went
/// nowhere, which is then [refused] ([sendInTurn]).
class Unconfirmed implements Exception {
  const Unconfirmed(this.refused);

  /// The refusal it is where nothing went, in the server's words.
  final Refused refused;

  @override
  String toString() => 'Unconfirmed: ${refused.reason}';
}

/// New project's folder that isn't there (L243), in the server's words:
/// the sheet offers to make it, which [Backend.makeProject]'s `makeFolder`
/// does once you confirm.
class NoFolder extends Refused {
  const NoFolder(super.reason);
}

/// A message to take back that the server doesn't keep any more, in its words:
/// another device took it back first, or it went ([Backend.cancel]).
class NoMessage extends Refused {
  const NoMessage(super.reason);
}

/// Why the phone isn't paired with the PC it pairs with on the Wi-Fi
/// ([Backend.pairOnWiFi]; A309), by its kind: Pair with your PC has words of
/// its own for each, never the server's (A571).
sealed class PairingFailure implements Exception {
  const PairingFailure(this.pc);

  /// The PC it tried, its ways in in the order it tried them.
  final PairedPc pc;

  /// What it says of the PC in a log.
  String get _why;

  @override
  String toString() => '$_why: ${pc.addresses.join(', ')}';
}

/// None of the PC's ways in answers: nothing was claimed or kept.
final class NoWayIn extends PairingFailure {
  const NoWayIn(super.pc);

  @override
  String get _why => 'No way in answers';
}

/// The PC's way in answered with another key than the one the phone pairs
/// with (A315): nothing was claimed or kept.
final class KeyChanged extends PairingFailure {
  const KeyChanged(super.pc);

  @override
  String get _why => 'Another key answers';
}

/// The PC's claim's answer names another EndpointId than its QR's
/// (anywhere.md, *How the two meet*; A331): the server that answered isn't
/// the one whose QR was scanned. Nothing was kept.
final class NotFromThisPc extends PairingFailure {
  const NotFromThisPc(super.pc);

  @override
  String get _why => 'Another EndpointId answers';
}

/// The PC's server takes no such code: it's wrong, used already or past its
/// time.
final class CodeRefused extends PairingFailure {
  const CodeRefused(super.pc);

  @override
  String get _why => 'The code pairs nothing';
}

/// The PC's server takes no code from this phone for a minute, the right one
/// neither: too many came wrong (S448).
final class HeldOff extends PairingFailure {
  const HeldOff(super.pc);

  @override
  String get _why => 'Too many wrong codes';
}

/// The PC answered, but its claim came to no end the phone knows: the
/// connection broke off, or the server failed.
final class ClaimBroke extends PairingFailure {
  const ClaimBroke(super.pc);

  @override
  String get _why => 'The claim broke off';
}

/// The phone's keychain couldn't keep the pairing, or give the phone's own
/// key for it.
final class PairingNotKept extends PairingFailure {
  const PairingNotKept(super.pc);

  @override
  String get _why => 'The pairing was not kept';
}

/// The phone's PC out of reach as the phone asked it something it must
/// answer, as to unpair it ([Backend.leave]; S574).
class OutOfReach implements Exception {
  const OutOfReach();

  @override
  String toString() => "The PC can't be reached";
}

/// A list a phone keeps as the server last told it ([Backend.asKept]).
enum KeptList { chats, projects, decisions, pages, machine }

/// The backend the app runs on, which `main` sets.
final backendProvider = Provider<Backend>(
  (ref) => throw UnimplementedError('The app sets its backend at startup.'),
);

/// Whether the root's readers of its backend run: every listed chat's model
/// kept current, and the calls watched with the app's places and routed
/// (app.dart). Not in the root of a phone that holds no token, whose
/// backend reaches nothing outside the phone (A382's map, §4, row 7;
/// A387).
final rootReadsProvider = Provider<bool>((ref) => true);

/// Whether the server told a [KeptList] since Ruddr started: false while the
/// phone shows it as it kept it ([Backend.asKept]; A619). What takes a list's
/// word as the server's, as that a chat is gone or that nothing waits on you,
/// waits for it.
final serverToldProvider = Provider.family<bool, KeptList>(
  (ref, kept) => !ref.watch(_asKeptProvider).contains(kept),
);

final _asKeptProvider = NotifierProvider<_AsKept, Set<KeptList>>(_AsKept.new);

class _AsKept extends Notifier<Set<KeptList>> {
  @override
  Set<KeptList> build() {
    final kept = ref.watch(backendProvider).asKept;
    void heard() => state = kept.value;
    kept.addListener(heard);
    ref.onDispose(() => kept.removeListener(heard));
    return kept.value;
  }
}

/// Each agent Ruddr runs, as the server's registry describes it
/// ([Backend.agents]): none described until it is read, and while the
/// server can't be reached, read again as Riverpod retries it. Read again
/// as the server is back after a drop ([Reach.heardAgain]), as from its
/// update's restart, whose registry may describe its agents anew, as one
/// with S383 describes Grok's subscriptions; the last read stands until
/// then (startup.md, *A server restart is invisible unless it fails*). So as
/// the server describes them anew ([Backend.agentsMoved]; S534).
final agentsProvider = FutureProvider<Agents>((ref) {
  final backend = ref.watch(backendProvider);
  final heardAgain = backend.reach.heardAgain;
  final moved = Listenable.merge([heardAgain, backend.agentsMoved]);
  moved.addListener(ref.invalidateSelf);
  ref.onDispose(() => moved.removeListener(ref.invalidateSelf));
  return backend.agents();
});

/// The agent to start on for [chosen] (A147's ruling; [agentOn]), once the
/// registry has come, whatever was chosen, as every start waits for it:
/// [chosen] while it's on the PC, else the first that is (A652). A registry
/// that describes none is [Refused].
Future<AgentKind> launchAgentOf(Ref ref, AgentKind? chosen) async =>
    agentOn(chosen, await ref.read(agentsProvider.future)) ??
    (throw const Refused('The server describes no agent.'));

/// [kind]'s descriptor as the registry describes it ([agentsProvider]), or
/// what stands for one it doesn't, as before it is read.
final agentProvider = Provider.family<AgentDescriptor, AgentKind>(
  (ref, kind) => (ref.watch(agentsProvider).value ?? Agents.none).of(kind),
);

/// Every chat as [Backend.watchChats] lists them, and whether the server
/// listed them all again, as it does once it is reached again after a
/// dropped connection, rather than telling one change.
final class ChatListing extends UnmodifiableListView<Chat> {
  ChatListing(super.source, {required this.resync});

  /// Whether the server listed every chat again.
  final bool resync;
}

/// Every chat of the last list a reader took, by its id, for one that keeps
/// what it made of each: a list brings again, as the same one, each chat whose
/// row didn't change (A131), so that a new row costs it that chat alone,
/// however many there are (A661).
class ChatsKept {
  List<Chat> _last = const [];
  final _byId = <ChatId, Chat>{};

  Chat? operator [](ChatId id) => _byId[id];

  /// Takes [chats] in, and says which came, changed or went since the last it
  /// took.
  Set<ChatId> take(List<Chat> chats) {
    final last = _last;
    if (identical(chats, last)) return {};
    _last = chats;
    final changed = <ChatId>{};
    var stands = chats.length == last.length;
    for (var at = 0; at < chats.length; at++) {
      final chat = chats[at];
      if (at < last.length && identical(chat, last[at])) continue;
      if (at < last.length && chat.id != last[at].id) stands = false;
      if (identical(_byId[chat.id], chat)) continue;
      _byId[chat.id] = chat;
      changed.add(chat.id);
    }
    if (stands) return changed;
    final now = {for (final chat in chats) chat.id};
    final gone = _byId.keys.where((id) => !now.contains(id)).toList();
    gone.forEach(_byId.remove);
    return changed..addAll(gone);
  }
}

/// The chats your acts change on their way, by their ids (A426): a name, a
/// pause or a resume, a pick, a role, a subscription, a pin, the idle
/// rule, Archive, Reopen, Delete, Start fresh, and an Allow? answered.
const chatActs = ActsOn<Chat>('chats');

/// Every chat, as your acts on their way make them ([chatActs]), so that
/// every place that shows a chat shows what you did in the frame you do
/// it. Until the first list arrives, and while the backend fails, there
/// are none to show. While a colour is tried on a project
/// ([triedPaletteProvider]), that project's chats are drawn in it. One
/// whose agent has been starting a while says so ([_withStarts]). A
/// listing the backend brings says, as the backend's does, whether the
/// server listed every chat again; one the try, an act or a start alone
/// brings says it didn't.
final chatsProvider = StreamProvider<List<Chat>>(
  (ref) => _whileTried(
    ref,
    _withStarts(
      ref,
      listedWithActs(
        ref,
        chatActs,
        ref.watch(backendProvider).watchChats(),
        (chat) => chat.id,
        keeps: (made, held, {required heard}) => ChatListing(
          made,
          resync: heard && held is ChatListing && held.resync,
        ),
        relists: (held) => held is ChatListing && held.resync,
      ),
    ),
    (chats, tried, {required again}) {
      if (tried == null && !again) return chats;
      return ChatListing([
        for (final chat in chats)
          if (tried != null && chat.projectId == tried.project)
            chat.copyWith(palette: tried.palette)
          else
            chat,
      ], resync: !again && chats is ChatListing && chats.resync);
    },
  ),
);

/// [listed], each chat whose agent has been starting for
/// [Chat.startShownAfter] saying so ([Chat.startShows]; A487), told again as
/// each start comes to last that long: one clock for its line, its row, its
/// avatar and every count, so that a quick start shows in none of them. What
/// draws a chat that starts builds again only as it changes, never as you
/// see it ([Chat.withStartShown]).
Stream<List<Chat>> _withStarts(Ref ref, Stream<List<Chat>> listed) {
  final time = ref.watch(clockProvider);
  // At once, so that each list comes when the backend's does.
  final shown = StreamController<List<Chat>>(sync: true);
  Timer? next;
  void show(List<Chat> chats, {required bool again}) {
    next?.cancel();
    final now = time.now();
    DateTime? soonest;
    Chat drawn(Chat chat) {
      final at = chat.startingSince?.add(Chat.startShownAfter);
      if (at == null) return chat;
      if (!at.isAfter(now)) return chat.withStartShown();
      if (soonest?.isAfter(at) ?? true) soonest = at;
      return chat;
    }

    final list = [for (final chat in chats) drawn(chat)];
    if (soonest case final at?) {
      next = Timer(at.difference(now), () => show(chats, again: true));
    }
    shown.add(
      again || !listEquals(list, chats)
          ? ChatListing(
              list,
              resync: !again && chats is ChatListing && chats.resync,
            )
          : chats,
    );
  }

  final told = listed.listen(
    (chats) => show(chats, again: false),
    onError: shown.addError,
  );
  ref.onDispose(() {
    next?.cancel();
    told.cancel();
    shown.close();
  });
  return shown.stream;
}

/// Every chat as a view draws them ([DrawnChats]), for a view to watch: it
/// builds once what it draws changes, never as the server tells you saw a
/// chat ([Chat.withSeen]), as going between Chats and Projects, or to a new
/// chat, does (A181; A280).
final drawnChats = chatsProvider.select(
  (chats) => DrawnChats(chats.value ?? const <Chat>[]),
);

/// Chat [id] as a view draws it, as [drawnChats] has every chat: none, or it
/// alone.
ProviderListenable<DrawnChats> drawnChatOf(ChatId? id) => chatsProvider.select(
  (chats) =>
      DrawnChats([...?chats.value?.where((each) => each.id == id).take(1)]),
);

/// The projects, each by its id, as your acts on them make them
/// ([projectsProvider]): one you archive, reopen or delete shows so from the
/// frame of the press, as a chat's does (A426).
const projectActs = ActsOn<Project>('projects');

/// Every project, in the order they were made, those you archived too
/// ([Project.archived]; [ProjectsPutAway]). Until the first list
/// arrives there are none to show. While a colour is tried on one
/// ([triedPaletteProvider]), it is drawn in it.
final projectsProvider = StreamProvider<List<Project>>(
  (ref) => _whileTried(
    ref,
    listedWithActs(
      ref,
      projectActs,
      ref.watch(backendProvider).watchProjects(),
      (project) => project.id,
    ),
    (projects, tried, {required again}) => tried == null
        ? projects
        : [
            for (final project in projects)
              if (project.id == tried.project)
                project.withPalette(tried.palette)
              else
                project,
          ],
  ),
);

/// The projects you archived, by their ids: their chats leave Chats, and
/// what waits on you in them leaves Needs you, until you reopen them
/// (agents.md, *A project you're done with*).
final archivedProjectsProvider = Provider<Set<ProjectId>>(
  (ref) => ref.watch(_archivedIds).ids,
);

final _archivedIds = projectsProvider.select(
  (projects) => _Ids({
    for (final project in projects.value ?? const <Project>[])
      if (project.archived) project.id,
  }),
);

/// Some projects' ids, the same while they're the same ones.
@immutable
class _Ids {
  const _Ids(this.ids);

  final Set<ProjectId> ids;

  @override
  bool operator ==(Object other) => other is _Ids && setEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAllUnordered(ids);
}

/// The repository project [ProjectId] reads on GitHub, as `owner/name`;
/// null for none, or before the projects are read. What an app holds of it
/// by a number alone, as an issue's, is another repository's once it moves
/// (S673).
final projectGitHubProvider = Provider.autoDispose.family<String?, ProjectId>(
  (ref, id) => ref.watch(
    projectsProvider.select(
      (projects) =>
          projects.value?.where((each) => each.id == id).firstOrNull?.gitHub,
    ),
  ),
);

/// [listed] as the backend tells it, each list as [draw] draws it with the
/// colour tried then, and drawn [again] each time the try changes. The
/// stream's own events tell what changed, as the backend's do: a provider
/// that only derived its list from the backend's would tell its listeners
/// while Riverpod rebuilds, and one of them that opens a chat then, as New
/// chat's does, would rebuild what it reads twice in that frame.
Stream<List<T>> _whileTried<T>(
  Ref ref,
  Stream<List<T>> listed,
  List<T> Function(List<T> listed, TriedPalette? tried, {required bool again})
  draw,
) {
  // At once, so that each list comes when the backend's does.
  final shown = StreamController<List<T>>(sync: true);
  List<T>? last;
  ref.listen(triedPaletteProvider, (_, tried) {
    if (last case final list?) shown.add(draw(list, tried, again: true));
  });
  // Open after the backend's ends, for a try to draw its last list.
  final told = listed.listen((list) {
    last = list;
    shown.add(draw(list, ref.read(triedPaletteProvider), again: false));
  }, onError: shown.addError);
  ref.onDispose(() {
    told.cancel();
    shown.close();
  });
  return shown.stream;
}

/// A colour tried on a project: the project, the palette it is drawn in,
/// and what tries it, as one opening of the project's colour; null for
/// anything.
typedef TriedPalette = ({
  ProjectId project,
  ProjectPalette palette,
  Object? by,
});

/// The colour tried on a project's avatars (agents.md, *A project of your
/// own*): resting on a swatch in its Overview's colour, or one picked there
/// before you leave it, draws every avatar of its agents in it, in the rail
/// and in its chats, on this device alone, until the try ends. One at a
/// time.
final triedPaletteProvider = NotifierProvider<TriedPalettes, TriedPalette?>(
  TriedPalettes.new,
);

class TriedPalettes extends Notifier<TriedPalette?> {
  @override
  TriedPalette? build() => null;

  /// Draws [project]'s avatars in [palette] until the try ends, as [by]
  /// tries it.
  void tryOn(ProjectId project, ProjectPalette palette, {Object? by}) =>
      state = (project: project, palette: palette, by: by);

  /// Ends the try on [project], if it's the one tried, and [by]'s when it
  /// names who ends it: its avatars are drawn as the projects have it
  /// again. A try made since by another, as the project's colour opened
  /// again, stays. Once the app is gone, as a dot that went with its
  /// colour open ends its try after the frame, or a colour kept after the
  /// server answers, there is none to end.
  void end(ProjectId project, {Object? by}) {
    if (!ref.mounted) return;
    final tried = state;
    if (tried == null || tried.project != project) return;
    if (by != null && !identical(tried.by, by)) return;
    state = null;
  }
}

/// The chats' threads your acts change on their way, by their ids (A425):
/// one you start, write in or resolve.
const chatThreadActs = ActsOn<ChatThread>('chat threads');

/// The pages' views your acts change on their way, by their pages' ids
/// (A425): a note of yours you resolve, or GitHub's thread you resolve
/// here; one that waits you delete, and an answer you make the draft
/// (A519).
const pageViewActs = ActsOn<AgentPageView>('page views');

/// The decisions your acts change on their way, by their ids (A425): an
/// answer, which folds its card and passes its panel on in the frame you
/// give it.
const decisionActs = ActsOn<Decision>('decisions');

/// The decisions your acts change on their way in the chats' models, which
/// a chat's cards read, by their ids (A425): the same answer as
/// [decisionActs]', which stands there until the chat's model tells it too.
const chatDecisionActs = ActsOn<Decision>('chat decisions');

/// A decision's view and whose it is, by which your acts know it.
typedef DecisionViewOf = ({DecisionId id, DecisionView view});

/// The decisions' views your acts change on their way, by their ids
/// (A519): a note of yours that waits, which you delete, or edit, that edit
/// left on its way by a restart of the app (A517).
const decisionViewActs = ActsOn<DecisionViewOf>('decision views');

/// The decisions' views your acts change on their way in the chats' models,
/// which a page's card counts its waiting notes from, by their ids: the same
/// delete as [decisionViewActs]' (A519).
const chatDecisionViewActs = ActsOn<DecisionViewOf>('chat decision views');

/// The pages' rows your acts change on their way in the pages' list, by
/// their ids (A519): their notes sent, or turned to At once or back.
const pageActs = ActsOn<AgentPage>('pages');

/// The issues' pages' rows your acts change on their way, by their ids
/// (A519): the same as [pageActs]', in the list of their own the server
/// tells them in, or as this window opened one the server hasn't listed.
const issuePageActs = ActsOn<AgentPage>('issue pages');

/// The pages your acts change on their way as the chats' models hold them,
/// which their cards, their panes and their lists read, by their ids
/// (A519): the same as [pageActs]', and a waiting note's delete, which
/// their cards count.
const chatPageActs = ActsOn<ChatPageState>('chat pages');

/// The terminals of yours your acts wait for, by their addresses (A519): one
/// you start, which stands under a name of the window's own until the server
/// answers with its address.
const chatTerminalActs = ActsOn<ChatTerminal>('chat terminals');

/// The reviews your acts change on their way, by their pages' ids (A519):
/// what you mark reviewed, or take back; how its PR stands on GitHub, and
/// whether GitHub's threads in it are resolved there (A787).
const reviewActs = ActsOn<Review>('reviews');

/// The pull requests of a project's repository your acts change on their way,
/// by their numbers (A663): one you ignore, or bring back. Each repository a
/// project reads has its own, as a number is its repository's, and as the
/// server lists one's alone when it lists them all again; and an Ignore goes
/// again after a drop, the list coming before the server takes it.
final pullActsProvider =
    Provider.family<ActsOn<PullRequest>, (ProjectId, String?)>(
      (_, of) => ActsOn('pull requests of ${of.$2}', goesAgain: true),
    );

/// Every decision, in the order their agents opened them, as your acts on
/// their way make them ([decisionActs]). Until the first list arrives there
/// are none to show.
final decisionsProvider = StreamProvider<List<Decision>>(
  (ref) => listedWithActs(
    ref,
    decisionActs,
    ref.watch(backendProvider).watchDecisions(),
    (decision) => decision.id,
  ),
);

/// Each agent's models and efforts ([Backend.agentModels]), as the server
/// last gave them. Open cards refresh as the server tells [Backend.agentsMoved],
/// including when a pick elsewhere changes an agent's default (S743).
/// A server heard again after a drop may have missed telling that change.
/// Read again when it returns, when a new chat or its agent's card opens,
/// and after a read fails.
final agentModelsProvider = FutureProvider<List<AgentModels>>((ref) {
  final backend = ref.watch(backendProvider);
  final moved = Listenable.merge([
    backend.reach.heardAgain,
    backend.agentsMoved,
  ]);
  moved.addListener(ref.invalidateSelf);
  ref.onDispose(() => moved.removeListener(ref.invalidateSelf));
  return backend.agentModels();
});

/// Every page agents put on their chats, in the order they were opened, as
/// your acts on their way make them ([pageActs]). Until the first list
/// arrives there are none to show.
final agentPagesProvider = StreamProvider<List<AgentPage>>(
  (ref) => listedWithActs(
    ref,
    pageActs,
    ref.watch(backendProvider).watchAgentPages(),
    (page) => page.id,
  ),
);

/// Every issue's page opened in Ruddr, which no list of pages holds (S591;
/// github.md, *An issue, opened*), as your acts on their way make them
/// ([issuePageActs]).
final issuePagesProvider = StreamProvider<List<AgentPage>>(
  (ref) => listedWithActs(
    ref,
    issuePageActs,
    ref.watch(backendProvider).watchIssuePages(),
    (page) => page.id,
  ),
  // The place of a page it would name says why, with Try again (A751).
  retry: (_, _) => null,
);
