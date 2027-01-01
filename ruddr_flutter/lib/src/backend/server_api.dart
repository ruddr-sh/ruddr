import 'dart:async';
import 'dart:io'
    show HandshakeException, HttpException, SocketException, WebSocketException;
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart'
    show Listenable, ValueNotifier, visibleForTesting;
import 'package:ruddr_client/call_connections.dart';
import 'package:ruddr_client/local_server.dart' show answersAsRuddr;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:web_socket_channel/web_socket_channel.dart'
    show WebSocketChannelException;

import '../model/picture.dart';
import 'backend.dart' show OutOfReach, Refused;
import 'phone_ways.dart' show PhoneWays, PinnedHttps;
import 'server_address.dart';
import 'wire.dart' show RefusedByServer, asRefused;

/// The server's endpoints the app calls (SPEC §12.3), as one interface, so
/// that a test can stand in for the server.
abstract interface class ServerApi {
  /// `chats.watchList(agents: true)`: each agent's descriptor, which a
  /// server from before A621 leaves out, then every chat, then each change.
  Stream<wire.ChatListEvent> watchList();

  /// `chat.page(chatId, before)`.
  Future<wire.ChatPage> page(int chatId, {String? before});

  /// `chats.watchModels(view, cards, holds)`: the chats listed, each one's
  /// model, then each change (S154), their fills filling [view] with the
  /// other devices' (A170). A coordinator's state holds its team's units open
  /// or over in the last day alone, `state.earlierUnits` reading the week's
  /// others (S924); a server from before sends them all. With [cards], each decision and page comes as its
  /// card reads it, then what moved of it (S527; chat-open/p2 A). With
  /// [holds], it takes marks and names the chats the app holds, none as it
  /// first opens, for the server to tell only what isn't as held (S643).
  /// [shows] is the chat the app opens on, which a server that starts reads
  /// before the others (S840); one from before it ignores it.
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  });

  /// `chat.model(chatId, cards:)`: one chat's model whole, an archived
  /// one's too (S154), each decision and page as its card reads it, as
  /// [watchModels] takes them with cards; a server from before A455 sends
  /// them whole. It asks for the messages first (S728): of a chat this app's
  /// stream lists, the answer has them alone, and names its key
  /// ([wire.ChatModel.answerKey]), the stream bringing the rest. A server
  /// from before doesn't know the argument, and reads the chat whole.
  Future<wire.ChatModel> model(int chatId);

  /// `chat.history(chatId, before, pieces:)`: the page of a chat's
  /// history above its turn or a page read before, with the decisions and
  /// pages its items hold (S154), by the pieces its thread draws where
  /// [pieces] asks it (S598). A server before S598 doesn't know the
  /// argument, and its page holds 50 of the transcripts' items, as one
  /// asked without it does.
  Future<wire.ChatHistory> history(
    int chatId,
    String before, {
    bool pieces = false,
  });

  /// `chat.fill(chatId, key)`: the history above a chat's turn that fills
  /// the devices' view, for the fill [key] names (A170).
  Future<wire.ChatHistory> fill(int chatId, String key);

  /// `chat.item(chatId, wholeAt)`: an item whole, from where it is (S154).
  Future<wire.ChatItem> item(int chatId, String wholeAt);

  /// `chat.message(chatId, itemId)`: a message whole, by its item's id
  /// (A626).
  Future<wire.ChatItem> message(int chatId, String itemId);

  /// `agents.sendToChat(chatId, text, images:, keepsDraft:, chips:,
  /// sendId:, stopsLoop:)`: whether it waits for the agent.
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  });

  /// `agents.watchShortcuts(chatId)` (S230): what a box in the chat lists
  /// for its agent, the kept answer, then each fresh one.
  Stream<wire.ShortcutsEvent> watchShortcuts(int chatId);

  /// `agents.watchShortcutsFor(kind, folder, role:, projectId:)` (S230):
  /// what a new chat's box lists, as [watchShortcuts] gives a chat's.
  Stream<wire.ShortcutsEvent> watchShortcutsFor(
    wire.AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  });

  /// `files.machineFolder(path)` (S230): what a folder on this machine
  /// holds, its folders first.
  Future<List<wire.FilesEntry>> machineFolder(String path);

  /// The picture [id] that is [at] a place, large enough for [room], or whole
  /// with none, its bytes as they are (S795).
  Future<Picture> readPicture(
    String id,
    PictureOfYours at, {
    PictureRoom? room,
  });

  /// The picture at [address] in the words [at], said on GitHub, as they have it:
  /// no larger than what fits inside [room], or whole with none; and whether it
  /// `lasts`, what's at that address never changing (S1037).
  ///
  /// Trying again may change a refusal that GitHub gave, as one of no way to it
  /// ([Refused.passes]).
  Future<({Picture picture, bool lasts})> readGitHubPicture(
    String address,
    InGitHubWords at, {
    PictureRoom? room,
  });

  /// `agents.cancel(chatId, messageId)`.
  Future<void> cancel(int chatId, String messageId);

  /// `agents.sendAgain(chatId, messageId)` (S766).
  Future<bool> sendAgain(int chatId, String messageId);

  /// `agents.pause(chatId)`.
  Future<void> pause(int chatId);

  /// `agents.resume(chatId)`.
  Future<wire.AgentView> resume(int chatId);

  /// `agents.startFresh(chatId)`.
  Future<wire.AgentView> startFresh(int chatId);

  /// `agents.undoFresh(chatId)`.
  Future<void> undoFresh(int chatId);

  /// `agents.archive(chatId)`.
  Future<void> archive(int chatId);

  /// `agents.reopen(chatId)`.
  Future<void> reopen(int chatId);

  /// `chats.delete(chatId)`.
  Future<void> deleteChat(int chatId);

  /// `agents.watchFound()`.
  Stream<wire.FoundEvent> watchFound();

  /// `agents.bringInFound(request)`.
  Future<wire.BringInStart> bringInFound(wire.LaunchRequest request);

  /// `agents.pauseAll(now, compactFirst)`.
  Future<void> pauseAll({required bool now, required bool compactFirst});

  /// `agents.resumeAll()`.
  Future<List<int>> resumeAll();

  /// `agents.watchPauseAll()` (S699): what Pause all does beside its chats'
  /// rows, now, then again at each change; null, and no more, from a server
  /// before it, which waits for each turn's end.
  Stream<wire.PauseAllTold?> watchPauseAll();

  /// `agents.setResumesAfterRestart(on)` (S700).
  Future<void> setResumesAfterRestart(bool on);

  /// `agents.resumeInterrupted(chatId)`.
  Future<void> resumeInterrupted(int chatId);

  /// `agents.resumeAllInterrupted()`.
  Future<List<int>> resumeAllInterrupted();

  /// `agents.updateAll()`.
  Future<List<int>> updateAll();

  /// `agents.interrupt(agentId)`.
  Future<void> interrupt(String agentId);

  /// `agents.sendFate(sendId)`: what became of the message sent with
  /// [sendId] (S307).
  Future<wire.SendFate> sendFate(String sendId);

  /// `agents.pullQueue(chatId)`: your queued messages that came back, their
  /// words a line apart, with their images, or null when none did.
  Future<wire.PulledMessages?> pullQueue(int chatId);

  /// `agents.pullQueueOf(chatId, threadId)`: those of your messages queued in
  /// the chat's composer that came back, or in the box of its thread
  /// [threadId], the oldest first (S934).
  Future<List<wire.PulledMessage>> pullQueueOf(int chatId, {int? threadId});

  /// `approvals.answer(approvalId, allow)`.
  Future<wire.ApprovalAnswer> answer(String approvalId, {required bool allow});

  /// `agents.sizedTerminal(chatId, view)` (S142, S228).
  Stream<wire.TerminalEvent> terminal(
    int chatId,
    Stream<wire.TerminalView> view,
  );

  /// `terminals.watch(chatId)` (S378): chat [chatId]'s terminals of
  /// yours, its team's.
  Stream<wire.TerminalsEvent> watchTerminals(int chatId);

  /// `terminals.watchProject(projectId)` (S378): project [projectId]'s
  /// terminals of yours, every chat's of it.
  Stream<wire.TerminalsEvent> watchProjectTerminals(int projectId);

  /// `terminals.open(chatId)` (S378).
  Future<wire.ChatTerminal> openTerminal(int chatId);

  /// `terminals.view(address, view)` (S378).
  Stream<wire.TerminalEvent> yourTerminal(
    String address,
    Stream<wire.TerminalView> view,
  );

  /// `terminals.end(address)` (S378).
  Future<void> endTerminal(String address);

  /// `agents.launch(request, sendId:)`.
  Future<wire.AgentView> launch(wire.LaunchRequest request, {String? sendId});

  /// `roles.list(projectId)`.
  Future<List<wire.AgentRole>> roles({int? projectId});

  /// `roles.watch(projectId)` (A569): null, and no more, from a server
  /// before it.
  Stream<wire.RolesEvent?> watchRoles({int? projectId});

  /// `roles.role(name, place, projectId)` (S101).
  Future<wire.RoleTemplate> role(
    String name,
    wire.TemplatePlace place, {
    int? projectId,
  });

  /// `roles.save(template, projectId)` (S101).
  Future<wire.RoleTemplate> saveRole(
    wire.RoleTemplate template, {
    int? projectId,
  });

  /// `roles.move(name, from, to, projectId)` (S101).
  Future<wire.RoleTemplate> moveRole(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  );

  /// `roles.teams(projectId)` (S101).
  Future<List<wire.TeamTemplate>> teams({int? projectId});

  /// `roles.saveTeam(template, projectId)` (S101).
  Future<wire.TeamTemplate> saveTeam(
    wire.TeamTemplate template, {
    int? projectId,
  });

  /// `roles.moveTeam(name, from, to, projectId)` (S101).
  Future<wire.TeamTemplate> moveTeam(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  );

  /// `roles.saveTeamFrom(coordinatorChatId, name, place)` (S101).
  Future<wire.TeamTemplate> saveTeamFrom(
    int coordinatorChatId,
    String name,
    wire.TemplatePlace place,
  );

  /// `agents.startTeam(cwd, template, name:)` (S101, S108).
  Future<wire.AgentView> startTeam(
    String cwd,
    wire.TeamTemplate template, {
    String? name,
  });

  /// `agents.models()` (S85).
  Future<List<wire.AgentModels>> models();

  /// `agents.descriptors()` (S180): each agent the server's registry
  /// lists, in its order.
  Future<List<wire.AgentDescriptor>> descriptors();

  /// `agents.pick(chatId, model, effort)` (S85).
  Future<void> pick(int chatId, String model, String effort);

  /// `agents.pickSubscription(chatId, subscriptionId)` (S221): Main's for
  /// null.
  Future<void> pickSubscription(int chatId, int? subscriptionId);

  /// `agents.pickAgent(chatId, next)` (S650, S656): another agent takes
  /// the chat over with its next message; the chat's own takes it back.
  Future<void> pickAgent(int chatId, wire.NextAgent next);

  /// `agents.pinSubscription(chatId, pinned)` (S221).
  Future<void> pinSubscription(int chatId, bool pinned);

  /// `chats.rename(chatId, name)`.
  Future<void> rename(int chatId, String? name);

  /// `chats.setRole(chatId, role)` (S133).
  Future<void> setRole(int chatId, String? role);

  /// `chats.compact(chatId)`.
  Future<void> compact(int chatId);

  /// `chats.setAutoCompact(chatId, on)`.
  Future<void> setAutoCompact(int chatId, bool on);

  /// `chat.setDraft(chatId, text, typedAgo:, typedOver:, write:)`: the draft
  /// stored, or the one that stands, with its number.
  Future<wire.ChatDraft> setDraft(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  });

  /// `drafts.watch()` (S748): a snapshot of your boxes, then each change.
  Stream<wire.DraftsEvent> watchDrafts();

  /// `drafts.set(place, text, images:, chips:, title:, newChat:, extra:,
  /// typedAgo:, typedOver:, write:)` (S748): the draft stored, or the one
  /// that stands, with its number.
  Future<wire.ChatDraft> setBoxDraft(
    wire.DraftPlace place,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? title,
    wire.NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  });

  /// Puts up the picture that [bytes] are, called [name], what the server
  /// doesn't have of it, as they are (S795): its id. [key] is what they hold
  /// (`pictureKey`), read by the caller; [onSent] hears how far it is, from
  /// where it goes on, as [PictureCalls.putUp] tells it.
  Future<String> putUpPicture(
    String name,
    Uint8List bytes, {
    required String key,
    void Function(int there)? onSent,
  });

  /// `chat.stage(chatId, text, sendId:)` (S118; S714): the draft stored, its
  /// staged messages with it.
  Future<wire.ChatDraft> stage(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    String? sendId,
  });

  /// `chat.bringBack(chatId, stagedId)` (S118).
  Future<wire.ChatDraft> bringBack(int chatId, int stagedId);

  /// `chat.discardStaged(chatId, stagedId)` (S118).
  Future<wire.ChatDraft> discardStaged(int chatId, int stagedId);

  /// `chat.find(chatId, words)`: what was said in it that holds them, as the
  /// server reads it back (S758).
  Stream<wire.ChatFound> findInChat(int chatId, String words);

  /// `chat.watchSubagents(chatId)`: where each of its subagents is, whole each
  /// time that moves (S976).
  Stream<wire.SubagentsNow> watchSubagents(int chatId);

  /// `chat.watchSubagent(chatId, id)`: a subagent's run while it's open: what it
  /// says of itself, its newest page, then what comes in it (S976).
  Stream<wire.SubagentEvent> watchSubagent(int chatId, String id);

  /// `chat.subagentPage(chatId, id, before)`: a page of that run.
  Future<wire.ChatPage> subagentPage(int chatId, String id, {String? before});

  /// `chat.findSubagent(chatId, id, words)`: what was said in that run that holds
  /// them, as [findInChat] tells a chat's.
  Stream<wire.ChatFound> findSubagent(int chatId, String id, String words);

  /// `chat.watchOn(chatId)`: what it's on, on GitHub, whole each time any of it
  /// moves (S1027).
  Stream<wire.ChatOn> watchOn(int chatId);

  /// `chat.unlink(chatId, repository, number)` (S1027).
  Future<void> unlink(int chatId, String repository, int number);

  /// `chat.watchCommand(chatId, id)`: a command its agent left running, with the
  /// end of what it printed, until it ended (S976).
  Stream<wire.CommandPrinted> watchCommand(int chatId, String id);

  /// `chats.findSaid(words)`: every chat where they were said, as the server
  /// finds them (S836).
  Stream<wire.ChatsFound> findInMessages(String words);

  /// `chat.links(chatId)`: its artifacts and links.
  Future<wire.ChatLinks> chatLinks(int chatId);

  /// `chat.removeLink(chatId, url)`.
  Future<void> removeChatLink(int chatId, String url);

  /// `chat.artifactPicture(chatId, url, dark)`.
  Future<ByteData?> artifactPicture(int chatId, String url, bool dark);

  /// `projects.list()`.
  Future<List<wire.ProjectView>> projects();

  /// `projects.watchArtifacts(projectId, cards)`: every artifact its chats
  /// list, each with its chat, the newest first, then each chat's as they
  /// change (S171). With [cards], its pages and their questions come as
  /// their cards read them, then what moved of each (S527).
  Stream<wire.ArtifactsEvent> watchProjectArtifacts(
    int projectId, {
    bool cards = false,
  });

  /// `projects.watchNumbers(projectId)` (S621): the numbers its views show
  /// in the rail, all of them, then all of them again as one moves. A
  /// server from before it has none: its stream says null, and ends.
  Stream<wire.ProjectNumbersEvent?> watchProjectNumbers(int projectId);

  /// `projects.watch()`: every project, then each one made and each colour
  /// picked (S106).
  Stream<wire.ProjectEvent> watchProjects();

  /// `projects.make(folder, name, color, makeFolder)`: New project (S106),
  /// making its folder first with [makeFolder] (L243).
  Future<wire.ProjectView> makeProject(
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  });

  /// `projects.setColor(projectId, color)`.
  Future<wire.ProjectView> setProjectColor(int projectId, String color);

  /// `projects.openPulls(projectId)` (S673).
  Future<List<wire.RepositoryPulls>> openPulls(int projectId);

  /// `projects.pickGitHub(projectId, repository)` (S673).
  Future<wire.ProjectView> pickGitHub(int projectId, String repository);

  /// `projects.rename(projectId, name)` (S129).
  Future<wire.ProjectView> renameProject(int projectId, String name);

  /// `projects.archive(projectId)`, and `projects.reopen(projectId)` (S837).
  Future<void> archiveProject(int projectId);
  Future<void> reopenProject(int projectId);

  /// `projects.deletion(projectId)` (S837): what its delete takes along.
  Future<wire.ProjectDeletion> projectDeletion(int projectId);

  /// `projects.delete(projectId)` (S837).
  Future<void> deleteProject(int projectId);

  /// `projects.folderFits(projectId, folder)` (S837).
  Future<wire.ProjectFit> folderFits(int projectId, String folder);

  /// `projects.pointAt(projectId, folder, yes)` (S837).
  Future<wire.ProjectView> pointProjectAt(
    int projectId,
    String folder, {
    String? yes,
  });

  /// `projects.folders()`: New project's folders.
  Future<List<wire.ProjectFolder>> projectFolders();

  /// `projects.folderHere(typed)`: a folder as its machine names it.
  Future<String> folderHere(String typed);

  /// `projects.complete(typed)`: Another folder…'s completion.
  Future<List<String>> completeFolder(String typed);

  /// `notes.list(projectId)`.
  Future<List<wire.NoteView>> notes(int projectId);

  /// `notes.save(note, images:)`.
  Future<wire.NoteView> saveNote(
    wire.NoteView note, {
    List<wire.ChatImage> images = const [],
    wire.DraftPlace? box,
  });

  /// `notes.setTitle(id, projectId, title, …)` (A608).
  Future<wire.NoteView> setNoteTitle(
    String id,
    int projectId,
    String title, {
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  });

  /// `notes.setWords(id, projectId, words, …)` (A608).
  Future<wire.NoteView> setNoteWords(
    String id,
    int projectId,
    String words, {
    List<wire.NotePlace> places = const [],
    List<wire.MessageChip> chips = const [],
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  });

  /// `notes.addPicture(id, projectId, placement, image, …)` (A608).
  Future<wire.NoteView> addNotePicture(
    String id,
    int projectId,
    String placement,
    wire.ChatImage image, {
    required String after,
    wire.DraftPlace? box,
  });

  /// `notes.takePicture(id, placement)` (A608).
  Future<wire.NoteView> takeNotePicture(String id, String placement);

  /// `notes.move(noteId, projectId)` (S501).
  Future<wire.NoteView> moveNote(String noteId, int projectId);

  /// `notes.delete(id)`.
  Future<void> deleteNote(String id);

  /// `projects.gitHubWords(projectId, words)` (L645).
  Future<String> gitHubWords(int projectId, String words);

  /// `projects.homeFolders()` (L649).
  Future<List<String>> homeFolders();

  /// `notes.postIssue(noteId, title, body, sendId:, holdsPictures:)` (S714,
  /// A618).
  Future<wire.PostedIssue> postIssue(
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool? holdsPictures,
  });

  /// `decisions.watch()`: every decision's row, then each change.
  Stream<wire.DecisionEvent> watchDecisions();

  /// `decisions.get(decisionId, version)`: [version], else its latest, and
  /// its thread, then each new entry and each change to its captures.
  Stream<wire.DecisionViewEvent> watchDecision(int decisionId, {int? version});

  /// `decisions.search(text, projectId:, chatId:)`: the decisions [text]
  /// finds in project [projectId], or in every project without it, or,
  /// given chat [chatId], where its chat's are kept.
  Future<List<wire.DecisionMatch>> searchDecisions(
    String text, {
    int? projectId,
    int? chatId,
  });

  /// `decisions.capture(decisionId, name)`.
  Future<ByteData> capture(int decisionId, String name);

  /// `decisions.note(decisionId, version, pin, text, path:, element:,
  /// address:, pageVersion:, images:, chips:, sendId:)`: its entry.
  Future<wire.DecisionEntry> note(
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `decisions.answer(decisionId, version, options, note, images:,
  /// chips:, withNotes:, sendId:)`: its entry.
  Future<wire.DecisionEntry> answerDecision(
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `decisions.delete(decisionId, note)`.
  Future<void> deleteDecisionNote(int decisionId, String note);

  /// `decisions.edit(decisionId, note, text, images:, chips:, sendId:)`:
  /// its entry.
  Future<wire.DecisionEntry> editDecisionNote(
    int decisionId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `decisions.seen(decisionId, version:, upTo:)`.
  Future<void> seen(int decisionId, {int? version, int? upTo});

  /// `chats.seen(chatId, shows:, upTo:)`.
  Future<void> seenChat(int chatId, {bool? shows, DateTime? upTo});

  /// `pages.watch()`: every page's row, an issue's too (S591), then each
  /// change.
  Stream<wire.PageEvent> watchPages();

  /// `pages.get(pageId, version)`: [version], else its latest, and its
  /// thread, then each new entry and each version published.
  Stream<wire.PageViewEvent> watchPage(int pageId, {int? version});

  /// `pages.file(pageId, version, path)`, its letters the app's own (A633).
  Future<ByteData> pageFile(int pageId, int version, String path);

  /// `pages.filePart(pageId, version, path, first, last)` (L557).
  Future<wire.PageFilePart?> pageFilePart(
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  );

  /// `pages.save(pageId, version, changes)`: the version written, and the
  /// changes that saved and those that didn't.
  Future<wire.MarkdownSaved> savePage(
    int pageId,
    int version,
    List<wire.MarkdownChange> changes,
  );

  /// `pages.kit()`, its letters the app's own (A633).
  Future<String> pagesKit();

  /// `pages.picture(pageId, version, dark)`.
  Future<ByteData?> pagePicture(int pageId, int version, bool dark);

  /// `pages.style(phone)`.
  Future<wire.PagesStyle> pagesStyle(bool phone);

  /// `pages.setStyle(phone, style)`.
  Future<void> setPagesStyle(bool phone, wire.PagesStyle style);

  /// `pages.note(pageId, version, path, element, address, text, images:,
  /// chips:, words:, sendId:)`: its entry.
  Future<wire.PageEntry> notePage(
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  });

  /// `pages.write(pageId, note, text, images:, chips:, sendId:)`: its
  /// entry.
  Future<wire.PageEntry> writePage(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `pages.resolveNote(pageId, note, sendId:)` (S714): its entry.
  Future<wire.PageEntry> resolvePageNote(
    int pageId,
    String note, {
    String? sendId,
  });

  /// `pages.setNotes(pageId, notes)`.
  Future<void> setPageNotes(int pageId, wire.PageNotes notes);

  /// `pages.setNotesLine(pageId, line)`.
  Future<void> setNotesLine(int pageId, String line);

  /// `pages.sendNotes(pageId)`.
  Future<void> sendPageNotes(int pageId);

  /// `pages.delete(pageId, note)`.
  Future<void> deletePageNote(int pageId, String note);

  /// `pages.edit(pageId, note, text, images:, chips:, sendId:)`: its
  /// entry.
  Future<wire.PageEntry> editPageNote(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `pages.seen(pageId, version:, upTo:)`.
  Future<void> seenPage(int pageId, {int? version, int? upTo});

  /// `pages.read(pageId, note, upTo:)`.
  Future<void> readPage(int pageId, String note, {int? upTo});

  /// `reviews.open(chatId)`: its page's row.
  Future<wire.Page> openReview(int chatId);

  /// `reviews.get(pageId, true, readsMoves: true, readsViewMoves: true,
  /// readsSteps: true)`: how far its code came, before its snapshot too
  /// (S875), a snapshot of the review, then each new head and each move of
  /// its state,
  /// told by what moved (S626, S665), or whole by a server before that;
  /// following it isn't your open, which [openedReview] tells (A199).
  Stream<wire.ReviewEvent> watchReview(int pageId);

  /// `reviews.work(projectId)`: a snapshot of the project's work, then
  /// each row as it changes, comes or goes.
  Stream<wire.WorkEvent> watchWork(int projectId);

  /// `pullRequests.watch(projectId)` (S556): a snapshot of the project's
  /// open PRs, then each row as it changes, comes or goes, and `read` once
  /// the server's first reading of GitHub ended.
  Stream<wire.PullRequestEvent> watchPullRequests(int projectId);

  /// `pullRequests.pin(projectId, number, pinned)` (S556).
  Future<void> pinPullRequest(int projectId, int number, bool pinned);

  /// `pullRequests.ignore(projectId, number, ignored)` (S876).
  Future<void> ignorePullRequest(int projectId, int number, bool ignored);

  /// `pullRequests.act(on, act, word:)` (S1006).
  Future<wire.PullRequestStanding> movePull(
    wire.PullRequestPlace on,
    wire.PullRequestAct act, {
    String? word,
  });

  /// `pullRequests.ask(on, people, teams)` (S1006).
  Future<wire.PullRequestStanding> askForReview(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  );

  /// `pullRequests.takeBack(on, people, teams)` (S1006).
  Future<wire.PullRequestStanding> takeAskBack(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  );

  /// `pullRequests.people(on, find)` (S1006).
  Future<List<wire.PullRequestPerson>> pullPeople(
    wire.PullRequestPlace on,
    String find,
  );

  /// `reviews.openPull(projectId, number)` (S567).
  Future<wire.Page> openPull(int projectId, int number);

  /// `reviews.setAsk(pageId, ask)` (S567).
  Future<void> setReviewAsk(int pageId, String ask);

  /// `reviews.giveTo(pageId, chatId, ask, chips: chips, keepAsk: keepAsk,
  /// sendId:)` (S567; S698; S714; S757).
  Future<wire.Page> giveReview(
    int pageId,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.startReviewer(pageId, request, keepAsk: keepAsk, sendId:)`
  /// (S567; S698; S591).
  Future<wire.AgentView> startReviewer(
    int pageId,
    wire.LaunchRequest request, {
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.takeBack(pageId)` (S567).
  Future<wire.Page> takeReviewBack(int pageId);

  /// `routines.watch(projectId)` (S682): the project's routines, or with
  /// none those of the chats in none, whole, then each that changes.
  Stream<wire.RoutinesEvent> watchRoutines(int? projectId);

  /// `routines.watchWith(chatId)` (S745): the routines that go with the
  /// chat as it's deleted, whole, then each that changes. A server from
  /// before it has none: its stream says null, and ends.
  Stream<wire.RoutinesEvent?> watchRoutinesWith(int chatId);

  /// `routines.setActive(id, active)` (S682).
  Future<void> setRoutineActive(int id, bool active);

  /// `routines.delete(id)` (S682).
  Future<void> deleteRoutine(int id);

  /// `routines.undelete(id)` (S682).
  Future<void> undeleteRoutine(int id);

  /// `pullRequests.collaborators(projectId)` (S556): the project's
  /// Collaborators list, whole, then again each time it moves.
  Stream<wire.CollaboratorsEvent> watchCollaborators(int projectId);

  /// `pullRequests.addCollaborator(projectId, login)` (S556).
  Future<void> addCollaborator(int projectId, String login);

  /// `pullRequests.removeCollaborator(projectId, login)` (S556).
  Future<void> removeCollaborator(int projectId, String login);

  /// `issues.watch(projectId, number)` (S569): the issue at a glance, as
  /// the server read it from GitHub, with your reply, then again each time
  /// either moves.
  ///
  /// With its `repository`, as each call of an issue takes it, it's that one's
  /// (S709), as a pull request's Conversation is of its own (A784).
  Stream<wire.IssueGlance> watchIssue(
    int projectId,
    int number, {
    String? repository,
  });

  /// `issues.reply(projectId, number, words, joins:, box:, takes:)` (S569; A620;
  /// A784): what it was kept as, null from a server from before A804.
  Future<String?> replyToIssue(
    int projectId,
    int number,
    String words, {
    required bool joins,
    String? repository,
    wire.DraftPlace? box,
    int? takes,
  });

  /// `issues.discardReply(projectId, number)` (S569): a server from before
  /// [dropIssueReply]'s.
  Future<void> discardIssueReply(
    int projectId,
    int number, {
    String? repository,
  });

  /// `issues.replyFromBox(projectId, number)` (S709): the words left on the
  /// Reply side of the issue's box become your reply, and leave the box.
  Future<void> replyFromBox(int projectId, int number, {String? repository});

  /// `unposted.watch(projectId)` (S709): what you haven't posted on GitHub in
  /// the project, a row for each PR and each issue that holds some, then
  /// each as it changes, comes or goes.
  Stream<wire.UnpostedEvent> watchUnposted(int projectId);

  /// `unposted.drop(key)` (S709): returns what [restoreUnposted] takes.
  Future<String> dropUnposted(String key);

  /// `unposted.dropDraft(pageId, note)` (A670): returns what
  /// [restoreUnposted] takes.
  Future<String> dropDraft(int pageId, String note);

  /// `unposted.dropReply(projectId, number)` (A670): returns what
  /// [restoreUnposted] takes.
  Future<String> dropIssueReply(
    int projectId,
    int number, {
    String? repository,
  });

  /// `unposted.restore(dropped)` (S709).
  Future<void> restoreUnposted(String dropped);

  /// `issues.seen(projectId, number, upTo)` (S591).
  Future<void> seenIssue(int projectId, int number, int upTo);

  /// `issues.postSheet(projectId, number)` (S569).
  Future<wire.IssuePostSheet> issuePostSheet(
    int projectId,
    int number, {
    String? repository,
  });

  /// `issues.post(projectId, number, words)` (S569).
  Future<void> postIssueReply(
    int projectId,
    int number,
    String words, {
    String? repository,
  });

  /// `issues.watchOpen(projectId)` (S579): a snapshot of the server's copy
  /// of the project's open issues, with each tab's look, then each row as
  /// it changes, comes or goes, a look as a device moves one, and a reach
  /// as each read of GitHub ends.
  Stream<wire.IssuesEvent> watchIssues(int projectId);

  /// `issues.lookedAt(projectId, tab, upTo)` (S579).
  Future<void> lookedAtIssues(int projectId, wire.IssueTab tab, DateTime upTo);

  /// `issues.find(projectId, tab, words)` (S579), which a server from before
  /// S1020 has alone.
  Future<List<wire.IssueFound>> findIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  );

  /// `issues.findAll(projectId, tab, words)` (S1020).
  Future<wire.IssuesFound> findAllIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  );

  /// `issues.giveTo(projectId, number, chatId, ask, chips:, sendId:)`
  /// (S579, S591, S757).
  Future<void> giveIssue(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `issues.startCoordinator(projectId, number, request, element:, text:,
  /// words:, images:, chips:, draft:, sendId:)` (S579, S591).
  Future<void> startIssueCoordinator(
    int projectId,
    int number,
    wire.LaunchRequest request, {
    String? element,
    String? text,
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  });

  /// `issues.open(projectId, number)` (S591): the issue's page.
  Future<wire.Page> openIssue(int projectId, int number);

  /// `issues.noteTo(projectId, number, chatId, element, text, words:,
  /// images:, chips:, draft:, sendId:)` (S591): the note's entry.
  Future<wire.PageEntry> noteToIssue(
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  });

  /// `issues.askDraft(projectId, number, note, text, chips:, sendId:)`
  /// (S591, S757): the ask's entry.
  Future<wire.PageEntry> askIssueDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  });

  /// `issues.setDraft(projectId, number, text, note:, repository:, typedAgo:,
  /// typedOver:, write:)` (S591): the draft stored, or the one that stands,
  /// with its number.
  Future<wire.ChatDraft> setIssueDraft(
    int projectId,
    int number,
    String text, {
    required bool note,
    String? repository,
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  });

  /// `issues.takeBack(projectId, number)` (S579).
  Future<void> takeIssueBack(int projectId, int number);

  /// `reviews.mark(pageId, changes, marked)`.
  Future<void> markReview(int pageId, List<String> changes, bool marked);

  /// `reviews.markFile(pageId, path, marked)`.
  Future<void> markReviewFile(int pageId, String path, bool marked);

  /// `reviews.markCommit(pageId, sha, marked)`.
  Future<void> markReviewCommit(int pageId, String sha, bool marked);

  /// `reviews.tests(pageId)` (S518).
  Future<wire.ReviewTests> reviewTests(int pageId);

  /// `reviews.markTests(pageId, path, calls, marked)` (S518).
  Future<void> markReviewTests(
    int pageId,
    String path,
    List<String> calls,
    bool marked,
  );

  /// `reviews.seen(pageId, folder:, heads:)`: of [folder], a unit's scope,
  /// alone when given (S459), at [heads], by each one's key (S830).
  Future<void> seenReview(
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  });

  /// `reviews.reopen(pageId)` (S334).
  Future<void> reopenReview(int pageId);

  /// `reviews.opened(pageId)` (A199).
  Future<void> openedReview(int pageId);

  /// `reviews.seenGitHub(pageId, upTo)` (A763).
  Future<void> seenReviewGitHub(int pageId, DateTime upTo);

  /// `reviews.changes(pageId, path, bare: true)` (S224, S517): its lines
  /// at once, their commits read after ([reviewChangeCommits]).
  Future<wire.ReviewChanges?> reviewChanges(int pageId, String path);

  /// `reviews.changeCommits(pageId, path)` (S517).
  Future<wire.ReviewChangeCommits?> reviewChangeCommits(
    int pageId,
    String path,
  );

  /// `reviews.commitChanges(pageId, commits)` (S224).
  Future<List<wire.ReviewCommitChanges>> reviewCommitChanges(
    int pageId,
    List<String> commits,
  );

  /// `reviews.lines(pageId, path, side, from, to)`.
  Future<wire.ReviewLines> reviewLines(
    int pageId,
    String path,
    wire.ReviewSide side,
    int from,
    int to,
  );

  /// `reviews.code(pageId, path, commit: commit)` (S161, S410).
  Future<wire.ReviewCode?> reviewCode(
    int pageId,
    String path, {
    String? commit,
  });

  /// `reviews.texts(pageId, blobs, commit: commit)` (S172, S410).
  Future<List<wire.ReviewText>> reviewTexts(
    int pageId,
    List<String> blobs, {
    String? commit,
  });

  /// `reviews.linked(pageId, from, at, address)` (S946).
  Future<wire.ReviewLinked?> reviewLinked(
    int pageId,
    String from,
    String at,
    String address,
  );

  /// `reviews.watchCheck(pageId, check)` (S970).
  Stream<wire.ReviewCheckEvent> watchReviewCheck(int pageId, String check);

  /// `reviews.checkLines(pageId, check, from, to)` (S970).
  Future<wire.ReviewCheckLines> reviewCheckLines(
    int pageId,
    String check,
    int from,
    int to,
  );

  /// `reviews.checkFind(pageId, check, words)` (S970).
  Future<wire.ReviewCheckFound> findInReviewCheck(
    int pageId,
    String check,
    String words,
  );

  /// `reviews.checkFiles(pageId, check, paths)` (S970).
  Future<List<String?>> reviewCheckFiles(
    int pageId,
    String check,
    List<String> paths,
  );

  /// `reviews.picture(pageId, from, at, address, has: has)` (S946).
  Future<wire.ReviewPicture?> reviewPicture(
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  });

  /// `reviews.definition(pageId, path, side, line, start)`.
  Future<List<wire.ReviewPlace>> reviewDefinition(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  );

  /// `reviews.usages` and `reviews.implementations(pageId, path, side,
  /// line, start)` (S162).
  Future<List<wire.ReviewPlace>> reviewUsages(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  );
  Future<List<wire.ReviewPlace>> reviewImplementations(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  );

  /// `reviews.hover(pageId, path, side, line, start, commit: commit)`
  /// (S116, S440).
  Future<String?> reviewHover(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? commit,
  });

  /// `reviews.places(pageId, path, side, line, start, ahead)` (S198), read
  /// ahead under [ahead], this device's key.
  Future<List<wire.ReviewSymbolPlace>> reviewPlaces(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? ahead,
  });

  /// `reviews.symbolsNamed(pageId, words, ahead, folder)` (S198), read
  /// ahead under [ahead], this device's key; of [folder], a unit's scope,
  /// alone when given (S459).
  Future<List<wire.ReviewFoundSymbol>> reviewSymbolsNamed(
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  });

  /// `reviews.blame(pageId, path, commit: commit)` (S199, S440).
  Future<wire.ReviewBlame?> reviewBlame(
    int pageId,
    String path, {
    String? commit,
  });

  /// `reviews.commitDiff(pageId, commit, path: path)` (S200).
  Future<wire.ReviewCommitDiff> reviewCommitDiff(
    int pageId,
    String commit, {
    String? path,
  });

  /// `reviews.askSummary(pageId, text, sendId:)` (S258; S714).
  Future<wire.PageEntry> askReviewSummary(
    int pageId,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.noteOnGitHub(pageId, thread, text, draft, images: images,
  /// chips: chips, sendId: sendId)` (S258; S491).
  Future<wire.PageEntry> noteOnGitHub(
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.askDraft(pageId, note, text, chips: chips, sendId: sendId)`
  /// (S258; S491; S757).
  Future<wire.PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.editDraft(pageId, note, text, sendId: sendId, adds: adds)`
  /// (S258; S497; A786).
  Future<wire.PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? adds,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.prepareAgain(pageId)` (L725).
  Future<void> prepareAgain(int pageId);

  /// `reviews.prepare(pageId)` (S961).
  Future<void> prepare(int pageId);

  /// `reviews.discardDraft(pageId, note)` (S258): a server from before
  /// [dropDraft]'s.
  Future<wire.PageEntry> discardDraft(int pageId, String note);

  /// `reviews.makeDraft(pageId, answer)` (S304).
  Future<wire.PageEntry> makeDraft(int pageId, String answer);

  /// `reviews.resolveHere(pageId, thread, sendId:)` (S304; S714).
  Future<wire.PageEntry> resolveHere(int pageId, int thread, {String? sendId});

  /// `reviews.resolveThread(pageId, thread, resolved, onGitHubAlone:)` (S1006;
  /// A787).
  Future<wire.ReviewGitHubThread> resolveOnGitHub(
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  });

  /// `reviews.commentOnGitHub(pageId, thread, text, sendId: sendId, joins:
  /// true)` (S492; S497; A620).
  Future<wire.PageEntry> commentOnGitHub(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.commentOnLines(pageId, path, address, text, sendId: sendId)`
  /// (S516).
  Future<wire.PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.commentOnLinesNow(pageId, path, address, text, sendId:
  /// sendId)` (S516).
  Future<wire.PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `reviews.draftOnLines(pageId, path, address, text, images: images,
  /// chips: chips, sendId: sendId, takes: takes)` (S516; A784).
  Future<wire.PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  });

  /// `reviews.setBox(pageId, box)` (S492).
  Future<void> setReviewBox(int pageId, wire.ReviewBox box);

  /// `reviews.postSheet(pageId)` (S258).
  Future<wire.ReviewPostSheet> reviewPostSheet(int pageId);

  /// `reviews.post(pageId, verdict, summary, stamp)` (S258).
  Future<wire.ReviewPosted> postReview(
    int pageId,
    wire.ReviewVerdict verdict,
    String summary,
    String stamp, {
    wire.DraftPlace? box,
  });

  /// `files.blame(projectId, worktree, path, hash)` (S199).
  Future<wire.ReviewBlame?> filesBlame(
    int projectId,
    String worktree,
    String path,
    String hash,
  );

  /// `files.worktrees(projectId)` (S132).
  Future<List<wire.FilesWorktree>> filesWorktrees(int projectId);

  /// `files.writer(projectId, worktree, path)` (S792).
  Future<int?> filesWriter(int projectId, String worktree, String path);

  /// `files.watchFilesTree(projectId, worktree)` (S148): the worktree's
  /// whole tree, then whole again after each change.
  Stream<wire.FilesTreeEvent> watchFilesTree(int projectId, String worktree);

  /// `files.watchFile(projectId, worktree, path)` (A625): the hash of the
  /// file's text, then again after each write that changed it.
  Stream<wire.FilesFileEvent> watchFile(
    int projectId,
    String worktree,
    String path,
  );

  /// `files.file(projectId, worktree, path)`.
  Future<wire.FilesFile> filesFile(int projectId, String worktree, String path);

  /// `files.code(projectId, worktree, path, hash)` (S198).
  Future<wire.FilesCode?> filesCode(
    int projectId,
    String worktree,
    String path,
    String hash,
  );

  /// `files.places(projectId, worktree, path, line, start)` (S198).
  Future<List<wire.ReviewSymbolPlace>> filesPlaces(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// `files.hover(projectId, worktree, path, line, start)`.
  Future<String?> filesHover(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// `files.definition(projectId, worktree, path, line, start)`.
  Future<List<wire.ReviewPlace>> filesDefinition(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// `files.usages` and `files.implementations(projectId, worktree, path,
  /// line, start)` (S162).
  Future<List<wire.ReviewPlace>> filesUsages(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  );
  Future<List<wire.ReviewPlace>> filesImplementations(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  );

  /// `files.named(chatId, texts)` (S741).
  Future<List<wire.NamedFile>> filesNamed(
    int chatId,
    List<wire.NamedText> texts,
  );

  /// `files.findByName(projectId, worktree, words)`.
  Future<wire.FilesNames> filesFindByName(
    int projectId,
    String worktree,
    String words,
  );

  /// `files.findWords(projectId, worktree, words)`.
  Future<wire.FilesMatches> filesFindWords(
    int projectId,
    String worktree,
    String words,
  );

  /// `files.findByNameInReview(pageId, folder, words)` (S209).
  Future<wire.FilesNames> filesFindByNameInReview(
    int pageId,
    String folder,
    String words,
  );

  /// `files.findWordsInReview(pageId, folder, words)` (S209).
  Future<wire.FilesMatches> filesFindWordsInReview(
    int pageId,
    String folder,
    String words,
  );

  /// `files.note(projectId, worktree, path, first, last, text, topic:,
  /// chatId:, images:, chips:, sendId:, box:, noted:)`.
  Future<wire.ChatThread> filesNote(
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    wire.FilesNoted? noted,
  });

  /// `files.page(projectId, worktree, path)` (S433), its letters the app's
  /// own (A633).
  Future<String> filesPage(int projectId, String worktree, String path);

  /// `files.pageFile(projectId, worktree, path)` (S433).
  Future<ByteData> filesPageFile(int projectId, String worktree, String path);

  /// `files.pageFilePart(projectId, worktree, path, first, last)` (L557).
  Future<wire.PageFilePart> filesPageFilePart(
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  );

  /// `files.linked(projectId, worktree, from, address)` (A731).
  Future<wire.FilesLinked?> filesLinked(
    int projectId,
    String worktree,
    String from,
    String address,
  );

  /// `files.save(projectId, worktree, path, opened, changes)` (S408).
  Future<wire.MarkdownSaved> filesSave(
    int projectId,
    String worktree,
    String path,
    String opened,
    List<wire.MarkdownChange> changes,
  );

  /// `files.notes(projectId, worktree)`: the threads on its files' lines,
  /// then each change of one.
  Stream<wire.ThreadEvent> watchFilesNotes(int projectId, String worktree);

  /// `state.block(chatId, block)`: a block whole, its lines and its thread
  /// (S154).
  Future<wire.StateBlockView> stateBlock(int chatId, String block);

  /// `state.earlierUnits(chatId)`: the units of the last week that the
  /// chat's state left out (S924), asked only of a server that says there are
  /// any.
  Future<List<wire.StateUnit>> earlierUnits(int chatId);

  /// `state.seen(chatId, at, opened:)`.
  Future<void> seenState(int chatId, DateTime at, {required bool opened});

  /// `state.opened(chatId)`.
  Future<void> openedState(int chatId);

  /// `state.read(chatId, block, version)`.
  Future<void> readState(int chatId, String block, int version);

  /// `state.closed(chatId, at)`.
  Future<void> closedState(int chatId, DateTime at);

  /// `state.ask(chatId, block, text, images:, chips:, sendId:)`: its
  /// entry.
  Future<wire.StateEntry> askState(
    int chatId,
    String block,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `threads.page(threadId, before)`.
  Future<wire.ChatPage> threadPage(int threadId, String? before);

  /// `threads.start(chatId, text, topic:, fromItem:, images:, chips:,
  /// words:, sendId:)`.
  Future<wire.ChatThread> startThread(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `threads.write(threadId, text, images:, chips:, sendId:)`.
  Future<wire.ChatThread> writeInThread(
    int threadId,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  });

  /// `threads.resolve(threadId, sendId:)`.
  Future<wire.ChatThread> resolveThread(int threadId, {String? sendId});

  /// `threads.read(threadId, upTo:)`.
  Future<wire.ChatThread> readThread(int threadId, {DateTime? upTo});

  /// `threads.retitle(threadId, title)`.
  Future<wire.ChatThread> retitleThread(int threadId, String title);

  /// `account.watch()` (S418): where the machine stands with its Ruddr
  /// account now, then at each change.
  Stream<wire.RuddrAccount> watchAccount();

  /// `account.signIn(plan, cycle)` (S418): the link for your browser; with
  /// [plan] and [cycle], one that goes on to that plan's checkout (A438).
  Future<String> signIn({
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  });

  /// `account.cancelSignIn()` (S418).
  Future<void> cancelSignIn();

  /// `account.signOut()` (S418).
  Future<void> signOut();

  /// `account.readPlan(atFront)` (S419, S891).
  Future<void> readPlan({required bool atFront});

  /// `account.siteLink(page, plan, cycle)` (S419): a link that opens the
  /// site's [page] once, signed in; the checkout, for [plan] each [cycle]
  /// (A438).
  Future<String> siteLink(
    wire.SiteLinkPage page, {
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  });

  /// `account.price()` (A438): Anywhere's price by the month, as ruddr.sh
  /// sells it; none while the server couldn't read it.
  Future<wire.RuddrPrice?> price();

  /// `star.watch()` (S642): whether the server asks you for a star now,
  /// then at each change; null, then its end, from a server before S642,
  /// which has no such call.
  Stream<wire.StarAsk?> watchStarAsk();

  /// `star.give()` (S642): stars Ruddr, and what came of it.
  Future<wire.StarOutcome> star();

  /// `star.close()` (S642): the ask goes for good.
  Future<void> closeStar();

  /// `machine.watch()`: the whole machine now, then at each change.
  Stream<wire.MachineEvent> watchMachine();

  /// `machine.watchDisk()`: the disk's last reading, then each new one.
  Stream<wire.DiskEvent> watchDisk();

  /// `machine.measureDisk()`.
  Future<void> measureDisk();

  /// `machine.startCore()` (S232).
  Future<void> startCore();

  /// `machine.setAwakePick(pick)` (S892): when this computer is kept awake.
  Future<void> setAwakePick(wire.AwakePick pick);

  /// `machine.awakeHeld(says)` (S892): what the app that holds the computer
  /// awake [says] of it, for as long as it's open. True once it's heard.
  Stream<bool> awakeHeld(Stream<wire.AwakeHeld> says);

  /// `machine.goesToSleep()` and `machine.wokeUp()` (S892).
  Future<void> goesToSleep();
  Future<void> wokeUp();

  /// `machine.add(what)` (S580): adds hc or an agent's own program, by its
  /// name as the machine's `missing` names it, with its maker's installer.
  Future<void> addToMachine(String what);

  /// `machine.signInAgent(agent, way: way)` (S580): starts [agent]'s own
  /// sign-in; the address of its maker's page, or null when it opened that
  /// page itself.
  Future<String?> signInAgent(wire.AgentKind agent, {String? way});

  /// `machine.cancelAgentSignIn()` (S580).
  Future<void> cancelAgentSignIn();

  /// `machine.lookForAgents()` (S864): looks again for the agents' own
  /// programs.
  Future<void> lookForAgents();

  /// `machine.readAgentSignIn(agent)` (S864): asks [agent] again whether its
  /// own login is in.
  Future<void> readAgentSignIn(wire.AgentKind agent);

  /// `machine.rename(name)` (S448): the name a phone calls this machine
  /// now.
  Future<String?> renameMachine(String name);

  /// `machine.restart()` (S309).
  Future<bool> restart();

  /// `machine.startLoop()` (S270).
  Future<void> startLoop();

  /// `machine.readProviders()`.
  Future<void> readProviders();

  /// `machine.resetUsage(agent)` (S180).
  Future<void> resetUsage(wire.AgentKind agent);

  /// `machine.keepSubscription(name, token, plan: plan)` (S779): what the
  /// server kept.
  Future<wire.ProviderSubscription> keepSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  );

  /// `machine.addSubscription(name, token, plan: plan)` (S222), as a server
  /// from before S779 takes one.
  Future<void> addSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  );

  /// `machine.setSubscriptionPlan(id, plan)` (S222).
  Future<void> setSubscriptionPlan(int id, wire.SubscriptionPlan plan);

  /// `machine.signInSubscription(agent, view)` (S351, S411).
  Stream<wire.TerminalEvent> signInSubscription(
    wire.AgentKind agent,
    Stream<wire.TerminalView> view,
  );

  /// `machine.removeSubscription(id)` (S203, S411).
  Future<void> removeSubscription(int id);

  /// `calls.watch(place)`: each call made while the app watches, routed by
  /// where [place] says it is.
  Stream<wire.CallEvent> watchCalls(Stream<wire.AppPlace> place);

  /// `devices.register(platform, fcmToken)`, with the phone's [noteKey],
  /// the public half its pushes are sealed to (SPEC §24).
  Future<void> registerDevice(
    wire.DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  });

  /// `devices.scrolled(stretches, version)` (S965).
  Future<void> tellScrolled(
    List<wire.ScrollStretch> stretches, {
    String? version,
  });

  /// `pairing.claimWithKeys(platform, code, endpointId)` (S269; S477):
  /// this app's token, this once, with [code], or with none as the open
  /// claim, and the server's EndpointId, none from a server that holds
  /// none. A phone names [endpointId], its own (anywhere.md, *How the two
  /// meet*; A331), and its [model] (S574); a desktop names neither. A claim
  /// asked again names the [secret] it was first asked with, by which a
  /// server whose answer was lost gives the app a token again (A537). The open
  /// claim carries [hereKey], the key by which its computer's server knows the
  /// account it runs in (S956); none where none was read.
  Future<wire.PairingToken> claimPairing(
    wire.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
    String? hereKey,
  });

  /// `pairing.claimInstead(platform)` (A537): this desktop's token, in the
  /// place of the app that holds its computer's pairing, with [secret] and
  /// [hereKey] as [claimPairing] names them.
  Future<wire.PairingToken> claimPairingInstead(
    wire.DevicePlatform platform, {
    String? secret,
    String? hereKey,
  });

  /// [claimPairing] at [address], a PC the phone pairs with on the Wi-Fi
  /// (A314), over a client of its own that carries no token: the token of
  /// the PC before it never reaches it.
  Future<wire.PairingToken> claimPairingAt(
    Uri address,
    wire.DevicePlatform platform,
    String code, {
    String? endpointId,
    String? model,
    String? secret,
  });

  /// `pairing.watch(pushTarget, model)` (S269): where this app stands with
  /// the pairing, then each change; a phone names [pushTarget], its FCM
  /// token, and its [model] (S574). A server from before pairing has none:
  /// its stream says null, and ends.
  Stream<wire.PairingState?> watchPairing(String? pushTarget, {String? model});

  /// `pairing.phones()` (S574): the phones paired, for the desktop's app
  /// alone, then each change. A server from before it has none: its stream
  /// says null, and ends.
  Stream<wire.PairedPhonesEvent?> pairedPhones();

  /// `pairing.unpair(phone)` (S574): ends the pairing of one of
  /// [pairedPhones], for the desktop's app alone.
  Future<void> unpairPhone(int phone);

  /// `pairing.leave()` (S574): ends this app's own pairing.
  Future<void> leavePairing();

  /// `pairing.pairPhone()` (S448): a code for Pair a phone's QR, one in
  /// place of each that ends, then the phone that paired, and it ends;
  /// cancelling it ends the code. A server from before it has none: its
  /// stream says null, and ends.
  Stream<wire.PhonePairingEvent?> pairPhone();

  /// The token each call and stream carries from now on (S269), the one
  /// this app was given at pairing; none to carry none.
  set pairedToken(String? token);

  /// The token [loading] gives, as the app reads it from its keychain as
  /// it starts (S269): each call and stream till then waits for it, so
  /// none that speaks as you goes out before its key.
  set pairedTokenLoading(Future<String?> loading);

  /// Whether this app is paired, as its pairing watch says (S446): while
  /// it isn't, each call and stream waits, but the pairing's own, as the
  /// server takes none of them without a paired app's token. Paired until
  /// told otherwise, as for the phone's push handler, which watches
  /// nothing.
  set paired(bool paired);

  /// `changes.list(held: held)`: the server's build and its changes (S90),
  /// none of them while they stand as the app holds them, which it says by
  /// the mark they came with, [held] (A461). A server from before the mark
  /// ignores it.
  Future<wire.ServerChanges> changes({String? held});

  /// `feedback.answer(answer, sendId:)` (S581; S714): an agent's answer you
  /// report, sent on to ruddr.sh with no account.
  Future<wire.AnswerReportOutcome> reportAnswer(
    wire.AnsweredWrong answer, {
    String? sendId,
  });

  /// `ruddr.identify()`, which takes no token: whether the server answered
  /// it as Ruddr's [within] a time ([Reach.asks]; A597).
  Future<bool> answers(Duration within);

  /// Told as the streams' connection opens, the look for the server that a
  /// stream waits for at an end ([Reach.opens]; A597).
  Listenable get opening;

  /// Ends the connection every stream is open on, as one that brings
  /// nothing any more ([Reach.cuts]; A597): each ends as after a drop, and
  /// opens again on another. A call on its way goes on, until the server is
  /// heard again ([endCallsLeft]).
  void cutStreams();

  /// The connections its calls go on may be gone ([Reach.leaves]; A638): each
  /// goes on a new one from now on, those on their way staying on theirs.
  void leaveConnections();

  /// The server is heard again after a gap ([Reach.returns]; A638): each call
  /// still on a connection left behind ends, as [CallCut]. A read asks again by
  /// itself; what else a call made is its caller's to go on with.
  void endCallsLeft();
}

/// Whether [error] is the server's refusal of a call or stream for the
/// token it carries, none or one it doesn't take (S446): Serverpod's own,
/// before the method runs, a bare 401 or 403, as a stream's
/// `authenticationFailed` or `authorizationDeclined` reaches the client.
/// It says the server is there.
bool isTokenRefusal(Object error) =>
    error is wire.ServerpodClientUnauthorized ||
    error is wire.ServerpodClientForbidden;

/// Whether [error], what a call failed with, says that the server wasn't
/// reached, or went before it answered: Serverpod's own for a connection
/// refused, dropped or timed out, the phone's for no way in, or its answer
/// that the PC is out of reach (A570). The streams say so for the whole app
/// ([Reach]).
bool isUnreached(Object error) =>
    error is OutOfReach ||
    error is SocketException ||
    error is wire.ServerpodClientNetworkException;

/// How a call ends that ran out of its time, its server heard meanwhile or not:
/// Serverpod's own for one, which reads as a connection that dropped
/// ([isUnreached]) and has how long it waited in its words alone (A685).
/// Nothing says whether the server took it.
final class NoAnswer extends wire.ServerpodClientNetworkException
    implements TimeoutException {
  const NoAnswer(this.duration) : super(_words);

  /// How long it waited.
  @override
  final Duration duration;

  /// How Serverpod's words for one start.
  static const _words = 'Request timed out.';

  /// [error], what a call given [within] to answer failed with, as this where
  /// it ran out of that time.
  static Object asTold(Object error, Duration within) =>
      error is wire.ServerpodClientNetworkException &&
          error is! NoAnswer &&
          error.message.startsWith(_words)
      ? NoAnswer(within)
      : error;
}

/// How a stream fails to open where the PC says at once that Ruddr's server
/// isn't there (A597): nobody at its address, the connection refused, or
/// closed before anything answered on it as Ruddr's. It alone says so at
/// once ([Reach]): a try that ran out of its time doesn't, nor one the phone
/// itself ended or couldn't make, as while its network is still coming up.
final class ServerGone implements Exception {
  const ServerGone([this.cause]);

  /// What the opening failed with.
  final Object? cause;

  @override
  String toString() => 'ServerGone: $cause';
}

/// Whether [error], what a stream failed to open with at one of the PC's own
/// addresses, is that PC's answer that Ruddr's server isn't there
/// ([ServerGone]).
bool _saysGone(Object error) {
  if (error is! wire.WebSocketConnectException) return false;
  final cause = switch (error.error) {
    WebSocketChannelException(:final inner) => inner,
    final other => other,
  };
  return switch (cause) {
    SocketException(:final osError?) => _nobodyThere.contains(
      osError.errorCode,
    ),
    HttpException() || HandshakeException() || WebSocketException() => true,
    _ => false,
  };
}

/// What the systems call a connection refused, then a host nobody has:
/// Linux and Android, a Mac and an iPhone, and Windows, whose own calls and
/// sockets each have a name for it.
const _nobodyThere = {111, 113, 61, 65, 1225, 1232, 10061, 10065};

/// How a stream ends once the phone's PC answers nearer than where the
/// stream was opened (A435; [LocalServer.moved]): no drop, as the server is
/// there, and the app's reconnect opens it again at once, where it is now.
final class ServerMoved implements Exception {
  const ServerMoved();
}

/// How a stream ends at a message this app can't read (A778), as an event of a
/// later server's that has a class or a field anew: [call]'s stream, by its
/// endpoint and method, and none other on its connection. The server is there. It
/// holds nothing of the message, which may be your own words.
final class UnreadEvent implements Exception {
  const UnreadEvent(this.call);

  final String call;

  @override
  String toString() => 'UnreadEvent: $call';
}

/// Whether [error], what a stream ended with, tells of its connection, which went
/// or never stood, and nothing of the stream itself (A778). One that the server
/// closes with an error, [wire.ConnectionClosedException], failed by itself, its
/// server being there (S446).
bool isLineGone(Object error) =>
    error is ServerGone ||
    error is wire.MethodStreamException &&
        error is! wire.ConnectionClosedException ||
    isUnreached(error);

/// What [_StreamsReader] gives for a message it can't read: an event, or the
/// refusal a stream ends with.
final class _Unread implements wire.SerializableException {
  const _Unread();

  @override
  Map<String, Object?> toJson() => const {};
}

/// Reads what comes on the streams' connection as the app's own protocol does, but
/// for a message that can't be read, which it gives as [_Unread], for its stream
/// alone to end at (A778). Serverpod closes the connection over one it's thrown,
/// and every stream on it.
final class _StreamsReader extends wire.SerializationManager {
  final _protocol = wire.Protocol();

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    try {
      return _protocol.deserializeByClassName(data);
    } on Object {
      return const _Unread();
    }
  }

  // A call's answer and its refusal are read as ever: each fails its call alone.
  @override
  Object? decodeWithType(String data) => _protocol.decodeWithType(data);

  @override
  T deserialize<T>(dynamic data, [Type? t]) =>
      _protocol.deserialize<T>(data, t);

  @override
  String? getClassNameForObject(Object? data) =>
      _protocol.getClassNameForObject(data);

  @override
  String getModuleName() => _protocol.getModuleName();
}

/// The calls that ask again by themselves where their connection was cut
/// (A638), by their endpoint and method: those that change nothing, and those
/// that open the one page a thing has, which the server gives however often
/// it's asked. No other goes twice but by its caller.
@visibleForTesting
const callsAskedAgain = {
  'account.price',
  'agents.descriptors',
  'agents.models',
  'agents.sendFate',
  'changes.list',
  'chat.artifactPicture',
  'chat.fill',
  'chat.history',
  'chat.image',
  'chat.item',
  'chat.links',
  'chat.message',
  'chat.model',
  'chat.page',
  'decisions.capture',
  'decisions.search',
  'drafts.image',
  'files.blame',
  'files.code',
  'files.definition',
  'files.file',
  'files.findByName',
  'files.findByNameInReview',
  'files.findWords',
  'files.findWordsInReview',
  'files.hover',
  'files.implementations',
  'files.linked',
  'files.machineFolder',
  'files.named',
  'files.page',
  'files.pageFile',
  'files.pageFilePart',
  'files.places',
  'files.usages',
  'files.worktrees',
  'files.writer',
  'issues.find',
  'issues.findAll',
  'issues.open',
  'issues.postSheet',
  'notes.image',
  'notes.list',
  'pages.file',
  'pages.filePart',
  'pages.image',
  'pages.kit',
  'pages.picture',
  'pages.style',
  'pictures.begin',
  'projects.deletion',
  'projects.folderFits',
  'projects.folderHere',
  'projects.folders',
  'projects.gitHubWords',
  'projects.homeFolders',
  'projects.list',
  'projects.openPulls',
  'reviews.blame',
  'reviews.changeCommits',
  'reviews.changes',
  'reviews.code',
  'reviews.commitChanges',
  'reviews.commitDiff',
  'reviews.definition',
  'reviews.hover',
  'reviews.implementations',
  'reviews.lines',
  'reviews.open',
  'reviews.openPull',
  'reviews.places',
  'reviews.postSheet',
  'reviews.symbolsNamed',
  'reviews.tests',
  'reviews.texts',
  'reviews.linked',
  'reviews.picture',
  'reviews.usages',
  'roles.list',
  'roles.role',
  'roles.teams',
  'state.block',
  'threads.page',
};

/// A client of the server as the app makes each one, which knows what goes
/// through it, each call and each stream, so that it can close once the
/// last of it has ended ([closeOnceDone]); whose streams' connection
/// can stand before any of them opens ([opensStreams]); and which knows a
/// server that lacks a call or a stream, as [ServerLacks] (A642), and one that
/// refuses it, as [RefusedByServer] (A684). A stream of it that brings what this
/// app can't read ends alone, as [UnreadEvent] (A778). Its calls go on the app's
/// own [CallConnections], every client's alike, and those that change nothing ask
/// again there ([callsAskedAgain]).
final class _CountingClient extends wire.Client {
  _CountingClient(
    super.host,
    this._lacked,
    this._connections, {
    super.streamingConnectionTimeout,
    super.connectionTimeout,
  }) : super(httpClientOverride: _connections.shared);

  final CallConnections _connections;

  @override
  wire.SerializationManager get serializationManager => _reads;
  final _reads = _StreamsReader();

  /// The client the calls go through now, which one that asks again goes
  /// through, wherever the server is by then ([ClientApi.client]); null for
  /// itself.
  wire.Client Function()? now;

  /// What its server said it lacks, each asked once: asked for again, it's
  /// answered so from here. Its [ClientApi] empties it as the streams'
  /// connection opens anew ([opens]), as each new version of the server comes
  /// by a restart, which ends that connection.
  final Set<String> _lacked;

  /// [error], what [call] failed with, as the app takes it, what the server
  /// lacks kept. Every call and every stream fails by here, so that the
  /// server's refusal of any of them is the app's own ([RefusedByServer]), and
  /// one that got no answer in time says so ([NoAnswer]).
  Object _told(Object error, String call) {
    if (error is _Unread) return UnreadEvent(call);
    final told = ServerLacks.asTold(error, call);
    if (told is ServerLacks) _lacked.add(call);
    return asRefused(NoAnswer.asTold(told, connectionTimeout));
  }

  /// Told as one of the app's streams opens on it with no other there, which
  /// opens its connection.
  void Function()? opens;

  /// While its calls wait for this app to be paired, the client they go
  /// through once it is ([ClientApi._oncePaired]); null once they needn't.
  Future<wire.Client>? Function()? waits;
  var _streaming = 0;

  /// How many calls and streams go through it now.
  var _going = 0;
  var _closes = false;

  /// Closes it once nothing goes through it: at once when nothing does. A
  /// call ends within Serverpod's own time for one.
  void closeOnceDone() {
    _closes = true;
    _closeIfDone();
  }

  void _closeIfDone() {
    if (_closes && _going == 0) close();
  }

  void _ended() {
    _going--;
    _closeIfDone();
  }

  /// Opens its streams' connection: whether the server answered a stream on
  /// it. Serverpod opens one with a stream alone, so the machine's watch
  /// does, which tells its reading at once, and holds it until another
  /// stream has heard there ([heard]). A refusal of its token is an answer
  /// too, as an app that isn't paired gets, and so is one that this app can't
  /// read (A778). One that answers nothing within a stream's connect
  /// ([streamingConnectionTimeout]) opens none.
  Future<bool> opensStreams() async {
    final answered = Completer<bool>();
    void answer(bool opens) {
      if (!answered.isCompleted) answered.complete(opens);
    }

    // Of anything, as a reading this app can't read is an answer too.
    final Stream<Object?> watch = super
        .callStreamingServerEndpoint<Stream<Object?>, Object?>(
          'machine',
          'watch',
          {},
          {},
        );
    final holds = watch.listen(
      (_) => answer(true),
      onError: (Object error) =>
          answer(isTokenRefusal(error) || error is _Unread),
      onDone: () => answer(false),
    );
    unawaited(heard.then((_) => holds.cancel()));
    return answered.future.timeout(
      streamingConnectionTimeout,
      onTimeout: () => false,
    );
  }

  /// Done once a stream the app opened through it has heard its server, or
  /// it closes.
  Future<void> get heard => _heard.future;
  final _heard = Completer<void>();

  void _hears() {
    if (!_heard.isCompleted) _heard.complete();
  }

  @override
  void close() {
    _hears();
    super.close();
  }

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    if (waits?.call() case final paired?) {
      final client = await paired;
      return client.callServerEndpoint<T>(
        endpoint,
        method,
        args,
        authenticated: authenticated,
      );
    }
    if (!callsAskedAgain.contains('$endpoint.$method')) {
      return _asks<T>(endpoint, method, args, authenticated: authenticated);
    }
    return _connections.reads(() {
      // Each time, where the server is by then.
      final by = switch (now?.call()) {
        final _CountingClient now => now,
        _ => this,
      };
      return by._asks<T>(endpoint, method, args, authenticated: authenticated);
    });
  }

  /// Asks the server once.
  Future<T> _asks<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    required bool authenticated,
  }) async {
    final call = '$endpoint.$method';
    if (_lacked.contains(call)) throw ServerLacks(call);
    _going++;
    try {
      return await CallConnections.whileAwaited(
        () => super.callServerEndpoint<T>(
          endpoint,
          method,
          args,
          authenticated: authenticated,
        ),
      );
    } catch (error, stack) {
      Error.throwWithStackTrace(_told(error, call), stack);
    } finally {
      _ended();
    }
  }

  @override
  dynamic callStreamingServerEndpoint<T, G>(
    String endpoint,
    String method,
    Map<String, dynamic> args,
    Map<String, Stream> streams, {
    bool authenticated = true,
  }) {
    final call = '$endpoint.$method';
    // With no other stream there, this one opens the connection anew, to a
    // server that may be another.
    if (_streaming > 0 && _lacked.contains(call) && T == Stream<G>) {
      return Stream<G>.error(ServerLacks(call));
    }
    if (T == Stream<G>) {
      // Of anything, so that it takes one that couldn't be read ([_Unread]).
      final Stream<Object?> stream = super
          .callStreamingServerEndpoint<Stream<Object?>, Object?>(
            endpoint,
            method,
            args,
            streams,
            authenticated: authenticated,
          );
      return _counted<G>(stream, call);
    }
    final Object? opened = super.callStreamingServerEndpoint<T, G>(
      endpoint,
      method,
      args,
      streams,
      authenticated: authenticated,
    );
    switch (opened) {
      case final Future<G> answer:
        _going++;
        return answer
            .onError<Object>(
              (error, stack) =>
                  Error.throwWithStackTrace(_told(error, call), stack),
            )
            .whenComplete(_ended);
      default:
        return opened;
    }
  }

  /// [stream], [call]'s, counted from its listen until it ends, as at the first it
  /// brings that this app can't read ([UnreadEvent]), or its listener leaves it.
  Stream<G> _counted<G>(Stream<Object?> stream, String call) =>
      Stream.multi((listener) {
        if (_streaming++ == 0) opens?.call();
        _going++;
        var going = true;
        void ends() {
          if (!going) return;
          going = false;
          _streaming--;
          _ended();
        }

        late final StreamSubscription<Object?> subscription;
        subscription = stream.listen(
          (event) {
            _hears();
            if (event is G) return listener.add(event);
            unawaited(subscription.cancel());
            ends();
            listener
              ..addError(UnreadEvent(call))
              ..close();
          },
          onError: (Object error, StackTrace stack) =>
              listener.addError(_told(error, call), stack),
          onDone: () {
            ends();
            listener.close();
          },
        );
        listener
          ..onPause = subscription.pause
          ..onResume = subscription.resume
          ..onCancel = () => subscription.cancel().whenComplete(ends);
      });
}

/// [PairedKey]'s token, held while [held] (S446): each call that asks for
/// it then waits until it's let go, and takes the token then. A stream
/// waits for it outside ([ClientApi._paired]), since Serverpod asks for a
/// stream's key before a cancel can reach it.
final class _HeldKey implements wire.ClientAuthKeyProvider {
  _HeldKey(this._key);

  final PairedKey _key;
  Completer<void>? _holding;

  bool get held => _holding != null;

  set held(bool held) {
    if (held) {
      _holding ??= Completer<void>();
    } else {
      _holding?.complete();
      _holding = null;
    }
  }

  /// Completes once it's let go: at once while it isn't held.
  Future<void> get let async {
    for (var holding = _holding; holding != null; holding = _holding) {
      await holding.future;
    }
  }

  @override
  Future<String?> get authHeaderValue async {
    await let;
    return _key.authHeaderValue;
  }
}

/// The server's endpoints through its generated client.
class ClientApi implements ServerApi {
  /// Its calls through [client], and its streams and the pairing's own
  /// calls through [streams] (S446): through [client] too when none is
  /// given, as a test's recording client takes them all, its key then held
  /// for them alike.
  ClientApi(wire.Client client, {wire.Client? streams})
    : this._(client, null, streams, {}, CallConnections());

  /// The client of the server at [uri], such as `http://localhost:8740/`. Each
  /// call gets [answersWithin] for its answer, Serverpod's own 20 s unless
  /// given.
  ClientApi.at(Uri uri, {@visibleForTesting Duration? answersWithin})
    : this._at('$uri', null, {}, answersWithin: answersWithin);

  /// The client of Ruddr's server on this machine (A121), where [local]
  /// last found it. Each of its streams that ends or fails, as when the
  /// server it went to is gone, has [local] look for it again, and the
  /// calls and streams after the look go where it found it.
  ClientApi.local(LocalServer local) : this._at('${local.address}', local, {});

  ClientApi._at(
    String host,
    LocalServer? local,
    Set<String> lacked, {
    Duration? answersWithin,
  }) : this._on(
         host,
         local,
         lacked,
         CallConnections(),
         answersWithin: answersWithin,
       );

  ClientApi._on(
    String host,
    LocalServer? local,
    Set<String> lacked,
    CallConnections connections, {
    Duration? answersWithin,
  }) : this._(
         _made(host, lacked, connections, answersWithin: answersWithin),
         local,
         _made(host, lacked, connections),
         lacked,
         connections,
       );

  ClientApi._(
    wire.Client client,
    this._local,
    wire.Client? streams,
    this._lacked,
    this._connections,
  ) : _client = client,
      _streams = streams ?? client {
    if (_streams case final _CountingClient streams) streams.opens = _opens;
    if (client is _CountingClient) _callsBy(client);
    client.authKeyProvider = _held;
    if (!identical(_streams, client)) _streams.authKeyProvider = _key;
    // Heard before any of its streams hears it, each opened after this.
    _local
      ?..moved.addListener(_moves)
      ..opensAt = _opensAt;
  }

  /// How long a stream's connect waits for its server's answer, the
  /// WebSocket's upgrade and then the stream's opening, before it gives up
  /// and the app's reconnect takes over (L487): as Serverpod waited before
  /// 4.2 made it 20 s, which a phone waking on a network that isn't up yet
  /// would wait out before it tried again.
  static const streamConnectTimeout = Duration(seconds: 5);

  /// How long a stream's connect waits through Anywhere
  /// ([PhoneWays.anywhere]): the time a relayed link's connect takes,
  /// with room for its losses. Its TLS, its upgrade and the stream's
  /// opening take a round trip or more each across the relay: up to 2.9 s
  /// at a 600 ms round trip with 3% loss (S528), and each loss more waits
  /// out another retransmission. Shorter, a slow link would reconnect
  /// again and again; the Wi-Fi's and the tailnet's keep
  /// [streamConnectTimeout].
  static const anywhereStreamConnectTimeout = Duration(seconds: 10);

  /// The generated client of the server at [host], as the app makes each
  /// one: its streams' connect gives up after [streamConnectTimeout], or
  /// [anywhereStreamConnectTimeout] through Anywhere. The clients of one
  /// server hold together what it [lacked], and the [connections] their calls
  /// go on.
  static _CountingClient _made(
    String host,
    Set<String> lacked,
    CallConnections connections, {
    Duration? answersWithin,
  }) => _CountingClient(
    host,
    lacked,
    connections,
    connectionTimeout: answersWithin,
    streamingConnectionTimeout: PhoneWays.throughAnywhere(Uri.parse(host))
        ? anywhereStreamConnectTimeout
        : streamConnectTimeout,
  );

  final LocalServer? _local;

  /// The calls and the streams the server said it lacks, each by its
  /// endpoint and its method, since the streams' connection last opened
  /// ([_opens]).
  final Set<String> _lacked;

  /// The connections every call goes on, a picture's too, whichever client
  /// makes it (A638).
  final CallConnections _connections;
  wire.Client _client;
  wire.Client _streams;

  /// The streams' client at an address its server was just found nearer,
  /// while its connection opens there, until the clients move
  /// ([_opensAt]).
  _CountingClient? _opening;

  /// The token every client it makes carries (S269).
  final _key = PairedKey();

  /// [_key], held while this app isn't [paired] (S446): what every call
  /// but the pairing's own carries.
  late final _held = _HeldKey(_key);

  @override
  set pairedToken(String? token) => _key.token = token;

  @override
  set pairedTokenLoading(Future<String?> loading) => _key.loading = loading;

  @override
  set paired(bool paired) => _held.held = !paired;

  /// While this app isn't [paired], the client a call asked now goes through
  /// once it is: where its server is by then, not where it was thought to be
  /// as it was asked, which the look for it may have moved since (A614).
  /// Null while it's paired.
  Future<wire.Client>? _oncePaired() =>
      _held.held ? _held.let.then((_) => client) : null;

  /// The client its calls go through: for this machine's server, the one
  /// where it was last found, the one before closed once it moved.
  wire.Client get client {
    _follow();
    return _client;
  }

  /// The client every stream and the pairing's own calls go through
  /// (S446): its key is never held, as the pairing is what lets the others
  /// go, and Serverpod asks for a stream's key before a cancel can reach
  /// it. A stream of yours waits for the pairing before it opens
  /// ([_paired]). For this machine's server, beside [client], where it
  /// goes.
  wire.Client get streams {
    _follow();
    return _streams;
  }

  /// For this machine's server, moves the clients where [_local] last found
  /// it, closing the ones before, as nothing answers there, or another PC
  /// does, any more: each call on its way there ends ([CallCut]).
  void _follow() {
    final local = _local;
    if (local == null || _client.host == '${local.address}') return;
    for (final before in _goTo(local.address)) {
      before.close();
    }
    _connections.cutsAll();
  }

  /// [client] makes the calls from now on: each waits for the pairing, and one
  /// that asks again goes where the server is by then.
  _CountingClient _callsBy(_CountingClient client) => client
    ..waits = _oncePaired
    ..now = () => this.client;

  /// Opens the streams' connection at [address], where the phone's PC was
  /// just found nearer, before anything moves there (A435;
  /// [LocalServer.opensAt]): whether it stands, for the streams that move
  /// to open on.
  Future<bool> _opensAt(Uri address) async {
    _opening?.close();
    final opening = _opening = _streamsAt(address);
    final opens = await opening.opensStreams();
    if (!opens && identical(_opening, opening)) {
      _opening = null;
      opening.close();
    }
    return opens;
  }

  /// The phone's PC was found nearer (A435; [LocalServer.moved]): the
  /// clients go there, and those before, which still reach it, close as the
  /// last of what goes through them ends. A call on its way that goes again by
  /// itself, as a message you just sent, goes there at once, and any other, as
  /// what you post on GitHub, is answered where it went (A638). The streams that
  /// move stand there until [_letGo], counted anew from each move.
  void _moves() {
    _lettingGo?.cancel();
    _lettingGo = Timer(streamConnectTimeout, _letGo);
    _connections.moves();
    for (final before in _goTo(_local!.address)) {
      before is _CountingClient ? before.closeOnceDone() : before.close();
    }
  }

  /// Makes the clients anew at [address], the streams' the one that opened
  /// there already when one did, and gives the ones before.
  List<wire.Client> _goTo(Uri address) {
    final before = [_client, _streams];
    final opened = _opening;
    _opening = null;
    _client = _callsBy(_made('$address', _lacked, _connections))
      ..authKeyProvider = _held;
    if (opened != null && opened.host == '$address') {
      _streams = opened;
    } else {
      opened?.close();
      _streams = _streamsAt(address);
    }
    return before;
  }

  _CountingClient _streamsAt(Uri address) =>
      _made('$address', _lacked, _connections)
        ..authKeyProvider = _key
        ..opens = _opens;

  @override
  Listenable get opening => _opensNow;
  final _opensNow = ValueNotifier(0);
  void _opens() {
    _lacked.clear();
    _opensNow.value++;
  }

  /// The streams that moved and still stand where they were, and the ways
  /// they came by with them, until [_letGo].
  final _leaving = <StreamSubscription<void>>[];
  Timer? _lettingGo;

  /// Lets go of all that moved, wherever it was: as long after the last
  /// move as a stream's opening may take ([streamConnectTimeout]), so that
  /// each has opened again by then, or failed, in whatever order.
  void _letGo() {
    _lettingGo?.cancel();
    for (final stream in _leaving) {
      unawaited(stream.cancel());
    }
    _leaving.clear();
  }

  /// On a connection of its own, as those that stand may be the ones that
  /// went.
  @override
  Future<bool> answers(Duration within) => answersAsRuddr(
    _local?.address ?? Uri.parse(_streams.host),
    within: within,
  );

  /// The next streams open through a client of their own, as Serverpod's
  /// waits for the end of a connection it closes, 5 s where nothing
  /// answers, before it opens another.
  @override
  void cutStreams() {
    final before = _streams;
    if (before is _CountingClient && !identical(before, _client)) {
      _streams = _streamsAt(Uri.parse(before.host));
      before.closeOnceDone();
    }
    unawaited(before.closeStreamingMethodConnections());
  }

  @override
  void leaveConnections() => _connections.leaves();

  @override
  void endCallsLeft() => _connections.endsLeft();

  /// Closes its clients, the streams' with them.
  void close() {
    _letGo();
    if (_local case final local?) {
      local.moved.removeListener(_moves);
      if (local.opensAt == _opensAt) local.opensAt = null;
    }
    _opening?.close();
    _pictures.close();
    _connections.close();
    _client.close();
    if (!identical(_streams, _client)) _streams.close();
  }

  /// Whether its streams go through Anywhere, where a connection that ends
  /// says nothing of the PC.
  bool get _throughAnywhere =>
      PhoneWays.throughAnywhere(Uri.parse(_streams.host));

  /// The stream [open] opens, with this machine's server looked for again
  /// once it ends or fails, as when the server it was opened on is gone
  /// (A121), its end coming once the look has; and before it opens while
  /// the server isn't [LocalServer.trusted], after a stream was lost and
  /// none has read from it since, so that a stream opened again after its
  /// wait goes where the server is by then, not where it was lost (SPEC
  /// §12.4). The server's own refusal ([RefusedByServer]) says the
  /// server is there, and starts no look; so does its refusal of the token
  /// ([isTokenRefusal]), and the end after it (S446); and so does a stream
  /// it closes with an error, as a pairing reset closes yours: Serverpod's
  /// [wire.ConnectionClosedException] comes from a server that's there,
  /// and a server gone ends a stream with [wire.WebSocketClosedException]
  /// (S446); and so does its answer that it has no such stream
  /// ([ServerLacks]), and an event of it this app can't read ([UnreadEvent]). As it
  /// is for a server the build names. Each stream of yours waits for the pairing
  /// first ([_paired]); the [pairing]'s own doesn't. It ends as the server is found nearer ([_untilMoved]), which is there
  /// too, unless it [stays] where it was opened until its own end. Where the
  /// PC says that its server isn't there, it fails as [ServerGone]: for one
  /// that's looked for, only once the look has found it nowhere else, as one
  /// way that refuses says nothing of the others.
  Stream<T> _watched<T>(
    Stream<T> Function() open, {
    bool pairing = false,
    bool stays = false,
  }) {
    Stream<T> begun() => (pairing ? open() : _paired(open)).handleError(
      (Object error, StackTrace stack) => Error.throwWithStackTrace(
        !_throughAnywhere && _saysGone(error) ? ServerGone(error) : error,
        stack,
      ),
    );
    Stream<T> opened() => stays ? begun() : _untilMoved(begun);
    final local = _local;
    if (local == null) return opened();
    return Stream.multi((listener) {
      StreamSubscription<T>? subscription;
      var cancelled = false;
      // The server ended it itself: it's there.
      var answered = false;
      // Refused where it was, until the look has ended.
      (ServerGone, StackTrace, Uri)? refused;

      void start() {
        if (cancelled) return;
        final at = local.address;
        final Stream<T> stream;
        try {
          stream = opened();
        } catch (error, stack) {
          listener
            ..addError(error, stack)
            ..close();
          return;
        }
        subscription = stream.listen(
          (event) {
            local.heard();
            listener.add(event);
          },
          onError: (Object error, StackTrace stack) {
            if (isTokenRefusal(error) ||
                error is wire.ConnectionClosedException ||
                error is ServerMoved ||
                error is ServerLacks ||
                error is UnreadEvent) {
              answered = true;
            } else if (error is! Refused) {
              local
                ..lost()
                ..lookAgain().ignore();
            }
            if (error is ServerGone) refused = (error, stack, at);
            listener.addError(
              error is ServerGone ? error.cause ?? error : error,
              stack,
            );
          },
          onDone: () async {
            if (!answered) {
              local.lost();
              await local.lookAgain();
            }
            if (refused case (
              final gone,
              final stack,
              final at,
            ) when local.address == at) {
              listener.addError(gone, stack);
            }
            unawaited(listener.close());
          },
        );
        if (listener.isPaused) subscription!.pause();
      }

      listener
        ..onPause = (() => subscription?.pause())
        ..onResume = (() => subscription?.resume())
        ..onCancel = () {
          cancelled = true;
          return subscription?.cancel();
        };
      if (local.trusted) {
        start();
      } else {
        local.lookAgain().then((_) => start());
      }
    });
  }

  /// The stream [open] opens, until the server is found nearer than where
  /// it was opened (A435; [LocalServer.moved]): it ends with [ServerMoved]
  /// then, and stands where it was with the others that moved until
  /// [_letGo] lets them go.
  Stream<T> _untilMoved<T>(Stream<T> Function() open) {
    final local = _local;
    if (local == null) return open();
    return Stream.multi((listener) {
      final Stream<T> stream;
      try {
        stream = open();
      } catch (error, stack) {
        listener
          ..addError(error, stack)
          ..close();
        return;
      }
      late final StreamSubscription<T> subscription;
      var left = false;
      void moved() {
        local.moved.removeListener(moved);
        left = true;
        subscription
          ..onData(null)
          ..onError((Object _) {})
          ..onDone(null);
        _leaving.add(subscription);
        listener
          ..addError(const ServerMoved())
          ..close();
      }

      subscription = stream.listen(
        listener.add,
        onError: listener.addError,
        onDone: () {
          local.moved.removeListener(moved);
          listener.close();
        },
      );
      local.moved.addListener(moved);
      listener
        ..onPause = subscription.pause
        ..onResume = subscription.resume
        ..onCancel = () {
          if (left) return null;
          local.moved.removeListener(moved);
          return subscription.cancel();
        };
    });
  }

  /// The stream [open] opens once this app is [paired] (S446): opened
  /// while it isn't, it waits, and a cancel then opens nothing. Serverpod
  /// would ask for the stream's key before its cancel can reach it, so a
  /// held key would let a cancelled stream open once paired.
  Stream<T> _paired<T>(Stream<T> Function() open) => Stream.multi((listener) {
    StreamSubscription<T>? subscription;
    var cancelled = false;
    listener
      ..onPause = (() => subscription?.pause())
      ..onResume = (() => subscription?.resume())
      ..onCancel = () {
        cancelled = true;
        return subscription?.cancel();
      };
    _held.let.then((_) {
      if (cancelled) return;
      final Stream<T> stream;
      try {
        stream = open();
      } catch (error, stack) {
        listener
          ..addError(error, stack)
          ..close();
        return;
      }
      subscription = stream.listen(
        listener.add,
        onError: listener.addError,
        onDone: listener.close,
      );
      if (listener.isPaused) subscription!.pause();
    });
  });

  /// The stream [open] opens, one of yours whose end starts no look for the
  /// server: once this app is [paired], until the server is found nearer.
  Stream<T> _yours<T>(Stream<T> Function() open) =>
      _untilMoved(() => _paired(open));

  @override
  Stream<wire.ChatListEvent> watchList() =>
      _watched(() => streams.chats.watchList(agents: true));

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) =>
      client.chat.page(chatId, before: before);

  @override
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  }) => _watched(
    // A review no chat holds too (S567): a chat's model tells one it gave
    // back, as it tells one another chat takes.
    () => streams.chats.watchModels(
      view,
      cards: cards,
      holdsNone: true,
      holds: holds,
      recentUnits: true,
      shows: shows,
    ),
  );

  @override
  Future<wire.ChatModel> model(int chatId) => client.chat.model(
    chatId,
    cards: true,
    holdsNone: true,
    messagesFirst: true,
    recentUnits: true,
  );

  @override
  Future<wire.ChatHistory> history(
    int chatId,
    String before, {
    bool pieces = false,
  }) => client.chat.history(chatId, before, pieces: pieces, holdsNone: true);

  @override
  Future<wire.ChatHistory> fill(int chatId, String key) =>
      client.chat.fill(chatId, key, holdsNone: true);

  @override
  Future<wire.ChatItem> item(int chatId, String wholeAt) =>
      client.chat.item(chatId, wholeAt);

  @override
  Future<wire.ChatItem> message(int chatId, String itemId) =>
      client.chat.message(chatId, itemId);

  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  }) => client.agents.sendToChat(
    chatId,
    text,
    // A message without images goes as one did before them, and one that
    // clears the draft too.
    images: images.isEmpty ? null : images,
    keepsDraft: keepsDraft ? true : null,
    chips: chips,
    sendId: sendId,
    // A loop's Stop alone says so (S531): any other goes as before it.
    stopsLoop: stopsLoop ? true : null,
  );

  @override
  Stream<wire.ShortcutsEvent> watchShortcuts(int chatId) =>
      _yours(() => streams.agents.watchShortcuts(chatId));

  @override
  Stream<wire.ShortcutsEvent> watchShortcutsFor(
    wire.AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) => _yours(
    () => streams.agents.watchShortcutsFor(
      kind,
      folder,
      role: role,
      projectId: projectId,
    ),
  );

  @override
  Future<List<wire.FilesEntry>> machineFolder(String path) =>
      client.files.machineFolder(path);

  @override
  Future<void> cancel(int chatId, String messageId) =>
      client.agents.cancel(chatId, messageId);

  @override
  Future<bool> sendAgain(int chatId, String messageId) =>
      client.agents.sendAgain(chatId, messageId);

  @override
  Future<void> pause(int chatId) => client.agents.pause(chatId);

  @override
  Future<wire.AgentView> resume(int chatId) => client.agents.resume(chatId);

  @override
  Future<wire.AgentView> startFresh(int chatId) =>
      client.agents.startFresh(chatId);

  @override
  Future<void> undoFresh(int chatId) => client.agents.undoFresh(chatId);

  @override
  Future<void> archive(int chatId) => client.agents.archive(chatId);

  @override
  Future<void> reopen(int chatId) => client.agents.reopen(chatId);

  @override
  Future<void> deleteChat(int chatId) => client.chats.delete(chatId);

  @override
  Stream<wire.FoundEvent> watchFound() =>
      _watched(() => streams.agents.watchFound());

  @override
  Future<wire.BringInStart> bringInFound(wire.LaunchRequest request) =>
      client.agents.bringInFound(request);

  @override
  Future<void> pauseAll({required bool now, required bool compactFirst}) =>
      client.agents.pauseAll(now: now, compactFirst: compactFirst);

  @override
  Future<List<int>> resumeAll() => client.agents.resumeAll();

  @override
  Stream<wire.PauseAllTold?> watchPauseAll() => _watched<wire.PauseAllTold>(
    () => streams.agents.watchPauseAll(),
  ).transform(_orNone());

  @override
  Future<void> setResumesAfterRestart(bool on) =>
      client.agents.setResumesAfterRestart(on);

  @override
  Future<void> resumeInterrupted(int chatId) =>
      client.agents.resumeInterrupted(chatId);

  @override
  Future<List<int>> resumeAllInterrupted() =>
      client.agents.resumeAllInterrupted();

  @override
  Future<List<int>> updateAll() => client.agents.updateAll();

  @override
  Future<void> interrupt(String agentId) => client.agents.interrupt(agentId);

  @override
  Future<wire.SendFate> sendFate(String sendId) =>
      client.agents.sendFate(sendId);

  @override
  Future<wire.PulledMessages?> pullQueue(int chatId) =>
      client.agents.pullQueue(chatId);

  @override
  Future<List<wire.PulledMessage>> pullQueueOf(int chatId, {int? threadId}) =>
      client.agents.pullQueueOf(chatId, threadId: threadId);

  @override
  Future<wire.ApprovalAnswer> answer(
    String approvalId, {
    required bool allow,
  }) => client.approvals.answer(approvalId, allow);

  @override
  Stream<wire.TerminalEvent> terminal(
    int chatId,
    Stream<wire.TerminalView> view,
  ) => _watched(() => streams.agents.sizedTerminal(chatId, view));

  @override
  Stream<wire.TerminalsEvent> watchTerminals(int chatId) =>
      _watched(() => streams.terminals.watch(chatId));

  @override
  Stream<wire.TerminalsEvent> watchProjectTerminals(int projectId) =>
      _watched(() => streams.terminals.watchProject(projectId));

  @override
  Future<wire.ChatTerminal> openTerminal(int chatId) =>
      client.terminals.open(chatId);

  @override
  Stream<wire.TerminalEvent> yourTerminal(
    String address,
    Stream<wire.TerminalView> view,
  ) => _watched(() => streams.terminals.view(address, view));

  @override
  Future<void> endTerminal(String address) => client.terminals.end(address);

  @override
  Future<wire.AgentView> launch(wire.LaunchRequest request, {String? sendId}) =>
      client.agents.launch(request, sendId: sendId);

  @override
  Future<List<wire.AgentRole>> roles({int? projectId}) =>
      client.roles.list(projectId: projectId);

  @override
  Stream<wire.RolesEvent?> watchRoles({int? projectId}) =>
      _watched<wire.RolesEvent>(
        () => streams.roles.watch(projectId: projectId),
      ).transform(_orNone());

  @override
  Future<wire.RoleTemplate> role(
    String name,
    wire.TemplatePlace place, {
    int? projectId,
  }) => client.roles.role(name, place, projectId: projectId);

  @override
  Future<wire.RoleTemplate> saveRole(
    wire.RoleTemplate template, {
    int? projectId,
  }) => client.roles.save(template, projectId: projectId);

  @override
  Future<wire.RoleTemplate> moveRole(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  ) => client.roles.move(name, from, to, projectId);

  @override
  Future<List<wire.TeamTemplate>> teams({int? projectId}) =>
      client.roles.teams(projectId: projectId);

  @override
  Future<wire.TeamTemplate> saveTeam(
    wire.TeamTemplate template, {
    int? projectId,
  }) => client.roles.saveTeam(template, projectId: projectId);

  @override
  Future<wire.TeamTemplate> moveTeam(
    String name,
    wire.TemplatePlace from,
    wire.TemplatePlace to,
    int projectId,
  ) => client.roles.moveTeam(name, from, to, projectId);

  @override
  Future<wire.TeamTemplate> saveTeamFrom(
    int coordinatorChatId,
    String name,
    wire.TemplatePlace place,
  ) => client.roles.saveTeamFrom(coordinatorChatId, name, place);

  @override
  Future<wire.AgentView> startTeam(
    String cwd,
    wire.TeamTemplate template, {
    String? name,
  }) => client.agents.startTeam(cwd, template, name: name);

  @override
  Future<List<wire.AgentModels>> models() => client.agents.models();

  @override
  Future<List<wire.AgentDescriptor>> descriptors() =>
      client.agents.descriptors();

  @override
  Future<void> pick(int chatId, String model, String effort) =>
      client.agents.pick(chatId, model, effort);

  @override
  Future<void> pickSubscription(int chatId, int? subscriptionId) =>
      client.agents.pickSubscription(chatId, subscriptionId);

  @override
  Future<void> pickAgent(int chatId, wire.NextAgent next) =>
      client.agents.pickAgent(chatId, next);

  @override
  Future<void> pinSubscription(int chatId, bool pinned) =>
      client.agents.pinSubscription(chatId, pinned);

  @override
  Future<void> rename(int chatId, String? name) =>
      client.chats.rename(chatId, name);

  @override
  Future<void> setRole(int chatId, String? role) =>
      client.chats.setRole(chatId, role);

  @override
  Future<void> compact(int chatId) => client.chats.compact(chatId);

  @override
  Future<void> setAutoCompact(int chatId, bool on) =>
      client.chats.setAutoCompact(chatId, on);

  @override
  Future<wire.ChatDraft> setDraft(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) => client.chat.setDraft(
    chatId,
    text,
    images: images,
    chips: chips,
    extra: extra,
    typedAgo: typedAgo,
    typedOver: typedOver,
    write: write,
  );

  @override
  Stream<wire.DraftsEvent> watchDrafts() =>
      _watched(() => streams.drafts.watch());

  @override
  Future<wire.ChatDraft> setBoxDraft(
    wire.DraftPlace place,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? title,
    wire.NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) => client.drafts.set(
    place,
    text,
    images: images,
    chips: chips,
    title: title,
    newChat: newChat,
    extra: extra,
    typedAgo: typedAgo,
    typedOver: typedOver,
    write: write,
  );

  /// The calls that carry a picture's bytes, wherever [client] is by then.
  late final _pictures = PictureCalls(
    () => client,
    connect: () => _connections,
    refuses: (error) => error is Refused,
  );

  /// What [call], one of [_pictures], gives: its bytes go by a way of their
  /// own, past the client's, so its refusal is made the app's here.
  static Future<T> _ofBytes<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on wire.AgentException catch (error, stack) {
      Error.throwWithStackTrace(asRefused(error), stack);
    }
  }

  @override
  Future<String> putUpPicture(
    String name,
    Uint8List bytes, {
    required String key,
    void Function(int there)? onSent,
  }) => _ofBytes(() => _pictures.putUp(name, bytes, key: key, onSent: onSent));

  @override
  Future<Picture> readPicture(
    String id,
    PictureOfYours at, {
    PictureRoom? room,
  }) async {
    final read = await _ofBytes(
      () => _connections.reads(
        () => _pictures.read(
          id,
          place: switch (at) {
            InChat(:final chat) => PicturePlace.chat(chat.value),
            OnPage(:final page) => PicturePlace.page(page.value),
            InNote(:final note) => PicturePlace.note(note),
            InBoxes() => const PicturePlace.boxes(),
          },
          width: room?.width,
          height: room?.height,
        ),
      ),
    );
    return (bytes: read.bytes, whole: _sizeOf(read.whole));
  }

  static Size? _sizeOf(({int width, int height})? whole) => switch (whole) {
    (:final width, :final height) => Size(width.toDouble(), height.toDouble()),
    null => null,
  };

  @override
  Future<({Picture picture, bool lasts})> readGitHubPicture(
    String address,
    InGitHubWords at, {
    PictureRoom? room,
  }) async {
    try {
      final read = await _ofBytes(
        () => _connections.reads(
          () => _pictures.readGitHub(
            at.words,
            address,
            width: room?.width,
            height: room?.height,
          ),
        ),
      );
      return (
        picture: (bytes: read.bytes, whole: _sizeOf(read.whole)),
        lasts: read.lasts,
      );
    } on RefusedByServer catch (refused, stack) {
      if (refused.kind != wire.AgentErrorKind.failed) rethrow;
      Error.throwWithStackTrace(Refused(refused.reason, passes: true), stack);
    }
  }

  @override
  Future<wire.ChatDraft> stage(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    String? sendId,
  }) => client.chat.stage(
    chatId,
    text,
    images: images,
    chips: chips,
    extra: extra,
    sendId: sendId,
  );

  @override
  Future<wire.ChatDraft> bringBack(int chatId, int stagedId) =>
      client.chat.bringBack(chatId, stagedId);

  @override
  Future<wire.ChatDraft> discardStaged(int chatId, int stagedId) =>
      client.chat.discardStaged(chatId, stagedId);

  @override
  Stream<wire.ChatFound> findInChat(int chatId, String words) =>
      client.chat.find(chatId, words);

  @override
  Stream<wire.SubagentsNow> watchSubagents(int chatId) =>
      _watched(() => streams.chat.watchSubagents(chatId));

  @override
  Stream<wire.SubagentEvent> watchSubagent(int chatId, String id) =>
      _watched(() => streams.chat.watchSubagent(chatId, id));

  @override
  Stream<wire.ChatOn> watchOn(int chatId) =>
      _watched(() => streams.chat.watchOn(chatId));

  @override
  Future<void> unlink(int chatId, String repository, int number) =>
      client.chat.unlink(chatId, repository, number);

  @override
  Future<wire.ChatPage> subagentPage(int chatId, String id, {String? before}) =>
      client.chat.subagentPage(chatId, id, before: before);

  @override
  Stream<wire.ChatFound> findSubagent(int chatId, String id, String words) =>
      client.chat.findSubagent(chatId, id, words);

  @override
  Stream<wire.CommandPrinted> watchCommand(int chatId, String id) =>
      _watched(() => streams.chat.watchCommand(chatId, id));

  @override
  Stream<wire.ChatsFound> findInMessages(String words) =>
      client.chats.findSaid(words);

  @override
  Future<wire.ChatLinks> chatLinks(int chatId) => client.chat.links(chatId);

  @override
  Future<void> removeChatLink(int chatId, String url) =>
      client.chat.removeLink(chatId, url);

  @override
  Future<ByteData?> artifactPicture(int chatId, String url, bool dark) =>
      client.chat.artifactPicture(chatId, url, dark);

  @override
  Future<List<wire.ProjectView>> projects() => client.projects.list();

  @override
  Stream<wire.ArtifactsEvent> watchProjectArtifacts(
    int projectId, {
    bool cards = false,
  }) =>
      _watched(() => streams.projects.watchArtifacts(projectId, cards: cards));

  @override
  Stream<wire.ProjectNumbersEvent?> watchProjectNumbers(int projectId) =>
      _watched<wire.ProjectNumbersEvent>(
        () => streams.projects.watchNumbers(projectId),
      ).transform(_orNone());

  @override
  Stream<wire.ProjectEvent> watchProjects() =>
      _watched(() => streams.projects.watch());

  @override
  Future<wire.ProjectView> makeProject(
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  }) =>
      client.projects.make(folder, name, color: color, makeFolder: makeFolder);

  @override
  Future<wire.ProjectView> setProjectColor(int projectId, String color) =>
      client.projects.setColor(projectId, color);

  @override
  Future<List<wire.RepositoryPulls>> openPulls(int projectId) =>
      client.projects.openPulls(projectId);

  @override
  Future<wire.ProjectView> pickGitHub(int projectId, String repository) =>
      client.projects.pickGitHub(projectId, repository);

  @override
  Future<wire.ProjectView> renameProject(int projectId, String name) =>
      client.projects.rename(projectId, name);

  @override
  Future<void> archiveProject(int projectId) =>
      client.projects.archive(projectId);

  @override
  Future<void> reopenProject(int projectId) =>
      client.projects.reopen(projectId);

  @override
  Future<wire.ProjectDeletion> projectDeletion(int projectId) =>
      client.projects.deletion(projectId);

  @override
  Future<void> deleteProject(int projectId) =>
      client.projects.delete(projectId);

  @override
  Future<wire.ProjectFit> folderFits(int projectId, String folder) =>
      client.projects.folderFits(projectId, folder);

  @override
  Future<wire.ProjectView> pointProjectAt(
    int projectId,
    String folder, {
    String? yes,
  }) => client.projects.pointAt(projectId, folder, yes: yes);

  @override
  Future<List<wire.ProjectFolder>> projectFolders() =>
      client.projects.folders();

  @override
  Future<String> folderHere(String typed) => client.projects.folderHere(typed);

  @override
  Future<List<String>> completeFolder(String typed) =>
      client.projects.complete(typed);

  @override
  Future<List<wire.NoteView>> notes(int projectId) =>
      client.notes.list(projectId);

  @override
  Future<wire.NoteView> saveNote(
    wire.NoteView note, {
    List<wire.ChatImage> images = const [],
    wire.DraftPlace? box,
  }) =>
      // A note without new images goes as one did before them.
      client.notes.save(note, images: images.isEmpty ? null : images, box: box);

  @override
  Future<wire.NoteView> setNoteTitle(
    String id,
    int projectId,
    String title, {
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) => client.notes.setTitle(
    id,
    projectId,
    title,
    box: box,
    typedAgo: typedAgo,
    typedOver: typedOver,
    write: write,
  );

  @override
  Future<wire.NoteView> setNoteWords(
    String id,
    int projectId,
    String words, {
    List<wire.NotePlace> places = const [],
    List<wire.MessageChip> chips = const [],
    wire.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) => client.notes.setWords(
    id,
    projectId,
    words,
    places: places,
    chips: chips,
    box: box,
    typedAgo: typedAgo,
    typedOver: typedOver,
    write: write,
  );

  @override
  Future<wire.NoteView> addNotePicture(
    String id,
    int projectId,
    String placement,
    wire.ChatImage image, {
    required String after,
    wire.DraftPlace? box,
  }) => client.notes.addPicture(
    id,
    projectId,
    placement,
    image,
    after: after,
    box: box,
  );

  @override
  Future<wire.NoteView> takeNotePicture(String id, String placement) =>
      client.notes.takePicture(id, placement);

  @override
  Future<void> deleteNote(String id) => client.notes.delete(id);

  @override
  Future<wire.NoteView> moveNote(String noteId, int projectId) =>
      client.notes.move(noteId, projectId);

  @override
  Future<String> gitHubWords(int projectId, String words) =>
      client.projects.gitHubWords(projectId, words);

  @override
  Future<List<String>> homeFolders() => client.projects.homeFolders();

  @override
  Future<wire.PostedIssue> postIssue(
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool? holdsPictures,
  }) => client.notes.postIssue(
    noteId,
    title,
    body,
    sendId: sendId,
    holdsPictures: holdsPictures,
  );

  @override
  Stream<wire.DecisionEvent> watchDecisions() =>
      _watched(() => streams.decisions.watch());

  @override
  Stream<wire.DecisionViewEvent> watchDecision(
    int decisionId, {
    int? version,
  }) => _watched(() => streams.decisions.get(decisionId, version));

  @override
  Future<List<wire.DecisionMatch>> searchDecisions(
    String text, {
    int? projectId,
    int? chatId,
  }) => client.decisions.search(text, projectId: projectId, chatId: chatId);

  @override
  Future<ByteData> capture(int decisionId, String name) =>
      client.decisions.capture(decisionId, name);

  @override
  Future<wire.DecisionEntry> note(
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.decisions.note(
    decisionId,
    version,
    pin,
    text,
    path: path,
    element: element,
    address: address,
    pageVersion: pageVersion,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.DecisionEntry> answerDecision(
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.decisions.answer(
    decisionId,
    version,
    options,
    note,
    images: images,
    chips: chips,
    withNotes: withNotes,
    sendId: sendId,
    box: box,
  );

  @override
  Future<void> deleteDecisionNote(int decisionId, String note) =>
      client.decisions.delete(decisionId, note);

  @override
  Future<wire.DecisionEntry> editDecisionNote(
    int decisionId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.decisions.edit(
    decisionId,
    note,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<void> seen(int decisionId, {int? version, int? upTo}) =>
      client.decisions.seen(decisionId, version: version, upTo: upTo);

  @override
  Future<void> seenChat(int chatId, {bool? shows, DateTime? upTo}) =>
      client.chats.seen(chatId, shows: shows, upTo: upTo);

  @override
  Stream<wire.PageEvent> watchPages() =>
      // A review no chat holds too (S567), as one given back on another
      // device is told, and the issues' pages (S591).
      _watched(() => streams.pages.watch(holdsNone: true, issues: true));

  @override
  Stream<wire.PageViewEvent> watchPage(int pageId, {int? version}) =>
      _watched(() => streams.pages.get(pageId, version));

  @override
  Future<ByteData> pageFile(int pageId, int version, String path) =>
      client.pages.file(pageId, version, path, hasLetters: true);

  @override
  Future<wire.PageFilePart?> pageFilePart(
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  ) => client.pages.filePart(pageId, version, path, first, last);

  @override
  Future<wire.MarkdownSaved> savePage(
    int pageId,
    int version,
    List<wire.MarkdownChange> changes,
  ) => client.pages.save(pageId, version, changes);

  @override
  Future<String> pagesKit() => client.pages.kit(hasLetters: true);

  @override
  Future<ByteData?> pagePicture(int pageId, int version, bool dark) =>
      client.pages.picture(pageId, version, dark);

  @override
  Future<wire.PagesStyle> pagesStyle(bool phone) => client.pages.style(phone);

  @override
  Future<void> setPagesStyle(bool phone, wire.PagesStyle style) =>
      client.pages.setStyle(phone, style);

  @override
  Future<wire.PageEntry> notePage(
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => client.pages.note(
    pageId,
    version,
    path,
    element,
    address,
    text,
    images: images,
    chips: chips,
    words: words,
    sendId: sendId,
    box: box,
    keepsDraft: keepsDraft,
    takes: takes,
  );

  @override
  Future<wire.PageEntry> writePage(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.pages.write(
    pageId,
    note,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.PageEntry> resolvePageNote(
    int pageId,
    String note, {
    String? sendId,
  }) => client.pages.resolveNote(pageId, note, sendId: sendId);

  @override
  Future<void> setPageNotes(int pageId, wire.PageNotes notes) =>
      client.pages.setNotes(pageId, notes);

  @override
  Future<void> setNotesLine(int pageId, String line) =>
      client.pages.setNotesLine(pageId, line);

  @override
  Future<void> sendPageNotes(int pageId) => client.pages.sendNotes(pageId);

  @override
  Future<void> deletePageNote(int pageId, String note) =>
      client.pages.delete(pageId, note);

  @override
  Future<wire.PageEntry> editPageNote(
    int pageId,
    String note,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.pages.edit(
    pageId,
    note,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<void> seenPage(int pageId, {int? version, int? upTo}) =>
      client.pages.seen(pageId, version: version, upTo: upTo);

  @override
  Future<void> readPage(int pageId, String note, {int? upTo}) =>
      client.pages.read(pageId, note, upTo: upTo);

  @override
  Future<wire.Page> openReview(int chatId) => client.reviews.open(chatId);

  @override
  Stream<wire.ReviewEvent> watchReview(int pageId) => _watched(
    () => streams.reviews.get(
      pageId,
      true,
      readsMoves: true,
      readsViewMoves: true,
      readsSteps: true,
    ),
  );

  @override
  Stream<wire.WorkEvent> watchWork(int projectId) =>
      _watched(() => streams.reviews.work(projectId));

  @override
  Stream<wire.PullRequestEvent> watchPullRequests(int projectId) =>
      _watched(() => streams.pullRequests.watch(projectId));

  @override
  Future<void> pinPullRequest(int projectId, int number, bool pinned) =>
      client.pullRequests.pin(projectId, number, pinned);

  @override
  Future<void> ignorePullRequest(int projectId, int number, bool ignored) =>
      client.pullRequests.ignore(projectId, number, ignored);

  @override
  Future<wire.PullRequestStanding> movePull(
    wire.PullRequestPlace on,
    wire.PullRequestAct act, {
    String? word,
  }) => client.pullRequests.act(on, act, word: word);

  @override
  Future<wire.PullRequestStanding> askForReview(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => client.pullRequests.ask(on, people, teams);

  @override
  Future<wire.PullRequestStanding> takeAskBack(
    wire.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => client.pullRequests.takeBack(on, people, teams);

  @override
  Future<List<wire.PullRequestPerson>> pullPeople(
    wire.PullRequestPlace on,
    String find,
  ) => client.pullRequests.people(on, find);

  @override
  Future<wire.Page> openPull(int projectId, int number) =>
      client.reviews.openPull(projectId, number);

  @override
  Future<void> setReviewAsk(int pageId, String ask) =>
      client.reviews.setAsk(pageId, ask);

  @override
  Future<wire.Page> giveReview(
    int pageId,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.giveTo(
    pageId,
    chatId,
    ask,
    chips: chips,
    keepAsk: keepAsk,
    check: check,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.AgentView> startReviewer(
    int pageId,
    wire.LaunchRequest request, {
    required bool keepAsk,
    String? check,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.startReviewer(
    pageId,
    request,
    keepAsk: keepAsk,
    check: check,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.Page> takeReviewBack(int pageId) =>
      client.reviews.takeBack(pageId);

  @override
  Stream<wire.RoutinesEvent> watchRoutines(int? projectId) =>
      _watched(() => streams.routines.watch(projectId));

  @override
  Stream<wire.RoutinesEvent?> watchRoutinesWith(int chatId) =>
      _watched<wire.RoutinesEvent>(
        () => streams.routines.watchWith(chatId),
      ).transform(_orNone());

  @override
  Future<void> setRoutineActive(int id, bool active) =>
      client.routines.setActive(id, active);

  @override
  Future<void> deleteRoutine(int id) => client.routines.delete(id);

  @override
  Future<void> undeleteRoutine(int id) => client.routines.undelete(id);

  @override
  Stream<wire.CollaboratorsEvent> watchCollaborators(int projectId) =>
      _watched(() => streams.pullRequests.collaborators(projectId));

  @override
  Future<void> addCollaborator(int projectId, String login) =>
      client.pullRequests.addCollaborator(projectId, login);

  @override
  Future<void> removeCollaborator(int projectId, String login) =>
      client.pullRequests.removeCollaborator(projectId, login);

  @override
  Stream<wire.IssueGlance> watchIssue(
    int projectId,
    int number, {
    String? repository,
  }) => _watched(
    () => streams.issues.watch(projectId, number, repository: repository),
  );

  @override
  Future<String?> replyToIssue(
    int projectId,
    int number,
    String words, {
    required bool joins,
    String? repository,
    wire.DraftPlace? box,
    int? takes,
  }) => client.issues.reply(
    projectId,
    number,
    words,
    joins: joins,
    repository: repository,
    box: box,
    takes: takes,
  );

  @override
  Future<void> discardIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) => client.issues.discardReply(projectId, number, repository: repository);

  @override
  Future<void> replyFromBox(int projectId, int number, {String? repository}) =>
      client.issues.replyFromBox(projectId, number, repository: repository);

  @override
  Stream<wire.UnpostedEvent> watchUnposted(int projectId) =>
      _watched(() => streams.unposted.watch(projectId));

  @override
  Future<String> dropUnposted(String key) => client.unposted.drop(key);

  @override
  Future<String> dropDraft(int pageId, String note) =>
      client.unposted.dropDraft(pageId, note);

  @override
  Future<String> dropIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) => client.unposted.dropReply(projectId, number, repository: repository);

  @override
  Future<void> restoreUnposted(String dropped) =>
      client.unposted.restore(dropped);

  @override
  Future<void> seenIssue(int projectId, int number, int upTo) =>
      client.issues.seen(projectId, number, upTo);

  @override
  Future<wire.IssuePostSheet> issuePostSheet(
    int projectId,
    int number, {
    String? repository,
  }) => client.issues.postSheet(projectId, number, repository: repository);

  @override
  Future<void> postIssueReply(
    int projectId,
    int number,
    String words, {
    String? repository,
  }) => client.issues.post(projectId, number, words, repository: repository);

  @override
  Stream<wire.IssuesEvent> watchIssues(int projectId) =>
      _watched(() => streams.issues.watchOpen(projectId));

  @override
  Future<void> lookedAtIssues(
    int projectId,
    wire.IssueTab tab,
    DateTime upTo,
  ) => client.issues.lookedAt(projectId, tab, upTo);

  @override
  Future<List<wire.IssueFound>> findIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  ) => client.issues.find(projectId, tab, words);

  @override
  Future<wire.IssuesFound> findAllIssues(
    int projectId,
    wire.IssueTab tab,
    String words,
  ) => client.issues.findAll(projectId, tab, words);

  @override
  Future<void> giveIssue(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.issues.giveTo(
    projectId,
    number,
    chatId,
    ask,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<void> startIssueCoordinator(
    int projectId,
    int number,
    wire.LaunchRequest request, {
    String? element,
    String? text,
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) => client.issues.startCoordinator(
    projectId,
    number,
    request,
    element: element,
    text: text,
    words: words,
    images: images,
    chips: chips,
    draft: draft,
    sendId: sendId,
    box: box,
    takes: takes,
  );

  @override
  Future<wire.Page> openIssue(int projectId, int number) =>
      client.issues.open(projectId, number);

  @override
  Future<wire.PageEntry> noteToIssue(
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    wire.QuotedWords? words,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    bool? draft,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) => client.issues.noteTo(
    projectId,
    number,
    chatId,
    element,
    text,
    words: words,
    images: images,
    chips: chips,
    draft: draft,
    sendId: sendId,
    box: box,
    takes: takes,
  );

  @override
  Future<wire.PageEntry> askIssueDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => client.issues.askDraft(
    projectId,
    number,
    note,
    text,
    chips: chips,
    sendId: sendId,
    box: box,
    keepsDraft: keepsDraft,
    takes: takes,
  );

  @override
  Future<wire.ChatDraft> setIssueDraft(
    int projectId,
    int number,
    String text, {
    required bool note,
    String? repository,
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    wire.DraftWrite? write,
  }) => client.issues.setDraft(
    projectId,
    number,
    text,
    note: note,
    repository: repository,
    images: images,
    chips: chips,
    extra: extra,
    typedAgo: typedAgo,
    typedOver: typedOver,
    write: write,
  );

  @override
  Future<void> takeIssueBack(int projectId, int number) =>
      client.issues.takeBack(projectId, number);

  @override
  Future<void> markReview(int pageId, List<String> changes, bool marked) =>
      client.reviews.mark(pageId, changes, marked);

  @override
  Future<void> markReviewFile(int pageId, String path, bool marked) =>
      client.reviews.markFile(pageId, path, marked);

  @override
  Future<void> markReviewCommit(int pageId, String sha, bool marked) =>
      client.reviews.markCommit(pageId, sha, marked);

  @override
  Future<wire.ReviewTests> reviewTests(int pageId) =>
      client.reviews.tests(pageId);

  @override
  Future<void> markReviewTests(
    int pageId,
    String path,
    List<String> calls,
    bool marked,
  ) => client.reviews.markTests(pageId, path, calls, marked);

  @override
  Future<void> seenReview(
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) => client.reviews.seen(pageId, folder: folder, heads: heads);

  @override
  Future<void> reopenReview(int pageId) async {
    await client.reviews.reopen(pageId);
  }

  @override
  Future<void> openedReview(int pageId) => client.reviews.opened(pageId);

  @override
  Future<void> seenReviewGitHub(int pageId, DateTime upTo) =>
      client.reviews.seenGitHub(pageId, upTo);

  @override
  Future<wire.ReviewChanges?> reviewChanges(int pageId, String path) =>
      client.reviews.changes(pageId, path, bare: true);

  @override
  Future<wire.ReviewChangeCommits?> reviewChangeCommits(
    int pageId,
    String path,
  ) => client.reviews.changeCommits(pageId, path);

  @override
  Future<List<wire.ReviewCommitChanges>> reviewCommitChanges(
    int pageId,
    List<String> commits,
  ) => client.reviews.commitChanges(pageId, commits);

  @override
  Future<wire.ReviewLines> reviewLines(
    int pageId,
    String path,
    wire.ReviewSide side,
    int from,
    int to,
  ) => client.reviews.lines(pageId, path, side, from, to);

  /// Asked, and its answer decoded, on a thread of its own, through the
  /// generated client's own call there ([_codeOffThread]): Serverpod's
  /// client 4.1.1 decodes every answer on the caller's thread, in
  /// `_callServerEndpoint` › `parseData`, with no hook to move it, and
  /// every line's tokens at both ends of a long file (S410), 787 KB for one,
  /// would stall the window's frame there (review.md, *Round 5*'s
  /// *Loading*).
  @override
  Future<wire.ReviewCode?> reviewCode(
    int pageId,
    String path, {
    String? commit,
  }) => _connections.reads(() async {
    final key = await _held.authHeaderValue;
    final host = client.host;
    return _connections.apart(
      () => _codeOffThread(host, key, pageId, path, commit),
    );
  });

  @override
  Future<List<wire.ReviewText>> reviewTexts(
    int pageId,
    List<String> blobs, {
    String? commit,
  }) => client.reviews.texts(pageId, blobs, commit: commit);

  @override
  Future<wire.ReviewLinked?> reviewLinked(
    int pageId,
    String from,
    String at,
    String address,
  ) => client.reviews.linked(pageId, from, at, address);

  @override
  Stream<wire.ReviewCheckEvent> watchReviewCheck(int pageId, String check) =>
      _watched(() => streams.reviews.watchCheck(pageId, check));

  @override
  Future<wire.ReviewCheckLines> reviewCheckLines(
    int pageId,
    String check,
    int from,
    int to,
  ) => client.reviews.checkLines(pageId, check, from, to);

  @override
  Future<wire.ReviewCheckFound> findInReviewCheck(
    int pageId,
    String check,
    String words,
  ) => client.reviews.checkFind(pageId, check, words);

  @override
  Future<List<String?>> reviewCheckFiles(
    int pageId,
    String check,
    List<String> paths,
  ) => client.reviews.checkFiles(pageId, check, paths);

  @override
  Future<wire.ReviewPicture?> reviewPicture(
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) => client.reviews.picture(pageId, from, at, address, has: has);

  @override
  Future<List<wire.ReviewPlace>> reviewDefinition(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) => client.reviews.definition(pageId, path, side, line, start);

  @override
  Future<String?> reviewHover(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? commit,
  }) => client.reviews.hover(pageId, path, side, line, start, commit: commit);

  @override
  Future<List<wire.ReviewSymbolPlace>> reviewPlaces(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) => client.reviews.places(pageId, path, side, line, start, ahead: ahead);

  @override
  Future<List<wire.ReviewFoundSymbol>> reviewSymbolsNamed(
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) =>
      client.reviews.symbolsNamed(pageId, words, ahead: ahead, folder: folder);

  @override
  Future<wire.ReviewBlame?> reviewBlame(
    int pageId,
    String path, {
    String? commit,
  }) => client.reviews.blame(pageId, path, commit: commit);

  @override
  Future<wire.ReviewCommitDiff> reviewCommitDiff(
    int pageId,
    String commit, {
    String? path,
  }) => client.reviews.commitDiff(pageId, commit, path: path);

  @override
  Future<wire.PageEntry> askReviewSummary(
    int pageId,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.askSummary(pageId, text, sendId: sendId, box: box);

  @override
  Future<wire.PageEntry> noteOnGitHub(
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.noteOnGitHub(
    pageId,
    thread,
    text,
    draft,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.askDraft(
    pageId,
    note,
    text,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? adds,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.editDraft(
    pageId,
    note,
    text,
    sendId: sendId,
    box: box,
    adds: adds,
  );

  @override
  Future<void> prepareAgain(int pageId) => client.reviews.prepareAgain(pageId);

  @override
  Future<void> prepare(int pageId) => client.reviews.prepare(pageId);

  @override
  Future<wire.PageEntry> discardDraft(int pageId, String note) =>
      client.reviews.discardDraft(pageId, note);

  @override
  Future<wire.PageEntry> makeDraft(int pageId, String answer) =>
      client.reviews.makeDraft(pageId, answer);

  @override
  Future<wire.PageEntry> resolveHere(
    int pageId,
    int thread, {
    String? sendId,
  }) => client.reviews.resolveHere(pageId, thread, sendId: sendId);

  @override
  Future<wire.ReviewGitHubThread> resolveOnGitHub(
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  }) => client.reviews.resolveThread(
    pageId,
    thread,
    resolved,
    onGitHubAlone: onGitHubAlone,
  );

  @override
  Future<wire.PageEntry> commentOnGitHub(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.commentOnGitHub(
    pageId,
    thread,
    text,
    sendId: sendId,
    box: box,
    joins: true,
  );

  @override
  Future<wire.PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.commentOnLines(
    pageId,
    path,
    address,
    text,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    wire.DraftPlace? box,
  }) => client.reviews.commentOnLinesNow(
    pageId,
    path,
    address,
    text,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    int? takes,
  }) => client.reviews.draftOnLines(
    pageId,
    path,
    address,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
    takes: takes,
  );

  @override
  Future<void> setReviewBox(int pageId, wire.ReviewBox box) =>
      client.reviews.setBox(pageId, box);

  @override
  Future<wire.ReviewPostSheet> reviewPostSheet(int pageId) =>
      client.reviews.postSheet(pageId);

  @override
  Future<wire.ReviewPosted> postReview(
    int pageId,
    wire.ReviewVerdict verdict,
    String summary,
    String stamp, {
    wire.DraftPlace? box,
  }) => client.reviews.post(pageId, verdict, summary, stamp, box: box);

  @override
  Future<wire.ReviewBlame?> filesBlame(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => client.files.blame(projectId, worktree, path, hash);

  @override
  Future<List<wire.ReviewPlace>> reviewUsages(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) => client.reviews.usages(pageId, path, side, line, start);

  @override
  Future<List<wire.ReviewPlace>> reviewImplementations(
    int pageId,
    String path,
    wire.ReviewSide side,
    int line,
    int start,
  ) => client.reviews.implementations(pageId, path, side, line, start);

  @override
  Future<List<wire.FilesWorktree>> filesWorktrees(int projectId) =>
      client.files.worktrees(projectId);

  @override
  Future<int?> filesWriter(int projectId, String worktree, String path) =>
      client.files.writer(projectId, worktree, path);

  @override
  Future<wire.FilesFile> filesFile(
    int projectId,
    String worktree,
    String path,
  ) => client.files.file(projectId, worktree, path);

  @override
  Stream<wire.FilesTreeEvent> watchFilesTree(int projectId, String worktree) =>
      _yours(() => streams.files.watchFilesTree(projectId, worktree));

  @override
  Stream<wire.FilesFileEvent> watchFile(
    int projectId,
    String worktree,
    String path,
  ) => _yours(() => streams.files.watchFile(projectId, worktree, path));

  @override
  Future<wire.FilesCode?> filesCode(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => client.files.code(projectId, worktree, path, hash);

  @override
  Future<List<wire.ReviewSymbolPlace>> filesPlaces(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => client.files.places(projectId, worktree, path, line, start);

  @override
  Future<String?> filesHover(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => client.files.hover(projectId, worktree, path, line, start);

  @override
  Future<List<wire.ReviewPlace>> filesDefinition(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => client.files.definition(projectId, worktree, path, line, start);

  @override
  Future<List<wire.ReviewPlace>> filesUsages(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => client.files.usages(projectId, worktree, path, line, start);

  @override
  Future<List<wire.ReviewPlace>> filesImplementations(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => client.files.implementations(projectId, worktree, path, line, start);

  @override
  Future<List<wire.NamedFile>> filesNamed(
    int chatId,
    List<wire.NamedText> texts,
  ) => client.files.named(chatId, texts);

  @override
  Future<wire.FilesNames> filesFindByName(
    int projectId,
    String worktree,
    String words,
  ) => client.files.findByName(projectId, worktree, words);

  @override
  Future<wire.FilesMatches> filesFindWords(
    int projectId,
    String worktree,
    String words,
  ) => client.files.findWords(projectId, worktree, words);

  @override
  Future<wire.FilesNames> filesFindByNameInReview(
    int pageId,
    String folder,
    String words,
  ) => client.files.findByNameInReview(pageId, folder, words);

  @override
  Future<wire.FilesMatches> filesFindWordsInReview(
    int pageId,
    String folder,
    String words,
  ) => client.files.findWordsInReview(pageId, folder, words);

  @override
  Future<wire.ChatThread> filesNote(
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
    wire.FilesNoted? noted,
  }) => client.files.note(
    projectId,
    worktree,
    path,
    first,
    last,
    text,
    topic: topic,
    chatId: chatId,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
    noted: noted,
  );

  @override
  Future<String> filesPage(int projectId, String worktree, String path) =>
      client.files.page(projectId, worktree, path, hasLetters: true);

  @override
  Future<ByteData> filesPageFile(int projectId, String worktree, String path) =>
      client.files.pageFile(projectId, worktree, path);

  @override
  Future<wire.PageFilePart> filesPageFilePart(
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  ) => client.files.pageFilePart(projectId, worktree, path, first, last);

  @override
  Future<wire.FilesLinked?> filesLinked(
    int projectId,
    String worktree,
    String from,
    String address,
  ) => client.files.linked(projectId, worktree, from, address);

  @override
  Future<wire.MarkdownSaved> filesSave(
    int projectId,
    String worktree,
    String path,
    String opened,
    List<wire.MarkdownChange> changes,
  ) => client.files.save(projectId, worktree, path, opened, changes);

  @override
  Stream<wire.ThreadEvent> watchFilesNotes(int projectId, String worktree) =>
      _yours(() => streams.files.notes(projectId, worktree));

  @override
  Future<wire.StateBlockView> stateBlock(int chatId, String block) =>
      client.state.block(chatId, block);

  @override
  Future<List<wire.StateUnit>> earlierUnits(int chatId) =>
      client.state.earlierUnits(chatId);

  @override
  Future<void> seenState(int chatId, DateTime at, {required bool opened}) =>
      client.state.seen(chatId, at, opened: opened);

  @override
  Future<void> openedState(int chatId) => client.state.opened(chatId);

  @override
  Future<void> readState(int chatId, String block, int version) =>
      client.state.read(chatId, block, version);

  @override
  Future<void> closedState(int chatId, DateTime at) =>
      client.state.closed(chatId, at);

  @override
  Future<wire.StateEntry> askState(
    int chatId,
    String block,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.state.ask(
    chatId,
    block,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.ChatPage> threadPage(int threadId, String? before) =>
      client.threads.page(threadId, before);

  @override
  Future<wire.ChatThread> startThread(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    wire.QuotedWords? words,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.threads.start(
    chatId,
    text,
    topic: topic,
    fromItem: fromItem,
    images: images,
    chips: chips,
    words: words,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.ChatThread> writeInThread(
    int threadId,
    String text, {
    List<wire.ChatImage>? images,
    List<wire.MessageChip>? chips,
    String? sendId,
    wire.DraftPlace? box,
  }) => client.threads.write(
    threadId,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    box: box,
  );

  @override
  Future<wire.ChatThread> resolveThread(int threadId, {String? sendId}) =>
      client.threads.resolve(threadId, sendId: sendId);

  @override
  Future<wire.ChatThread> readThread(int threadId, {DateTime? upTo}) =>
      client.threads.read(threadId, upTo: upTo);

  @override
  Future<wire.ChatThread> retitleThread(int threadId, String title) =>
      client.threads.retitle(threadId, title);

  @override
  Stream<wire.RuddrAccount> watchAccount() =>
      _watched(() => streams.account.watch());

  @override
  Future<String> signIn({
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  }) => client.account.signIn(plan: plan, cycle: cycle);

  @override
  Future<void> cancelSignIn() => client.account.cancelSignIn();

  @override
  Future<void> signOut() => client.account.signOut();

  @override
  Future<void> readPlan({required bool atFront}) =>
      client.account.readPlan(atFront: atFront);

  @override
  Future<String> siteLink(
    wire.SiteLinkPage page, {
    wire.MachinePlanName? plan,
    wire.MachinePlanCycle? cycle,
  }) => client.account.siteLink(page, plan: plan, cycle: cycle);

  @override
  Future<wire.RuddrPrice?> price() => client.account.price();

  @override
  Stream<wire.StarAsk?> watchStarAsk() =>
      _watched<wire.StarAsk>(() => streams.star.watch()).transform(_orNone());

  @override
  Future<wire.StarOutcome> star() => client.star.give();

  @override
  Future<void> closeStar() => client.star.close();

  @override
  Stream<wire.MachineEvent> watchMachine() =>
      _watched(() => streams.machine.watch());

  @override
  Stream<wire.DiskEvent> watchDisk() =>
      _watched(() => streams.machine.watchDisk());

  @override
  Future<void> measureDisk() => client.machine.measureDisk();

  @override
  Future<void> startCore() => client.machine.startCore();

  @override
  Future<void> setAwakePick(wire.AwakePick pick) =>
      client.machine.setAwakePick(pick);

  @override
  Stream<bool> awakeHeld(Stream<wire.AwakeHeld> says) =>
      _watched(() => streams.machine.awakeHeld(says));

  @override
  Future<void> goesToSleep() => client.machine.goesToSleep();

  @override
  Future<void> wokeUp() => client.machine.wokeUp();

  @override
  Future<void> addToMachine(String what) => client.machine.add(what);

  @override
  Future<String?> signInAgent(wire.AgentKind agent, {String? way}) =>
      client.machine.signInAgent(agent, way: way);

  @override
  Future<void> cancelAgentSignIn() => client.machine.cancelAgentSignIn();

  @override
  Future<void> lookForAgents() => client.machine.lookForAgents();

  @override
  Future<void> readAgentSignIn(wire.AgentKind agent) =>
      client.machine.readAgentSignIn(agent);

  @override
  Future<String?> renameMachine(String name) => client.machine.rename(name);

  @override
  Future<bool> restart() => client.machine.restart();

  @override
  Future<void> startLoop() => client.machine.startLoop();

  @override
  Future<void> readProviders() => client.machine.readProviders();

  @override
  Future<void> resetUsage(wire.AgentKind agent) =>
      client.machine.resetUsage(agent);

  @override
  Future<wire.ProviderSubscription> keepSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  ) => client.machine.keepSubscription(name, token, plan: plan);

  @override
  Future<void> addSubscription(
    String name,
    String token,
    wire.SubscriptionPlan plan,
  ) => client.machine.addSubscription(name, token, plan: plan);

  @override
  Future<void> setSubscriptionPlan(int id, wire.SubscriptionPlan plan) =>
      client.machine.setSubscriptionPlan(id, plan);

  @override
  Stream<wire.TerminalEvent> signInSubscription(
    wire.AgentKind agent,
    Stream<wire.TerminalView> view,
  ) => _watched(
    () => streams.machine.signInSubscription(agent, view),
    // Its end ends the sign-in, which opens once.
    stays: true,
  );

  @override
  Future<void> removeSubscription(int id) =>
      client.machine.removeSubscription(id);

  @override
  Stream<wire.CallEvent> watchCalls(Stream<wire.AppPlace> place) =>
      _watched(() => streams.calls.watch(place));

  @override
  Future<void> registerDevice(
    wire.DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  }) => client.devices.register(platform, fcmToken, noteKey: noteKey);

  @override
  Future<void> tellScrolled(
    List<wire.ScrollStretch> stretches, {
    String? version,
  }) => client.devices.scrolled(stretches, version: version);

  @override
  Future<wire.PairingToken> claimPairing(
    wire.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
    String? hereKey,
  }) => _withHereKey(
    hereKey,
    (client) => client.pairing.claimWithKeys(
      platform,
      code,
      endpointId: endpointId,
      model: model,
      secret: secret,
    ),
  );

  @override
  Future<wire.PairingToken> claimPairingInstead(
    wire.DevicePlatform platform, {
    String? secret,
    String? hereKey,
  }) => _withHereKey(
    hereKey,
    (client) => client.pairing.claimInstead(platform, secret: secret),
  );

  /// [claim] through a client of its own that carries [key] as its token
  /// (S956), where the streams go; through theirs with none.
  Future<wire.PairingToken> _withHereKey(
    String? key,
    Future<wire.PairingToken> Function(wire.Client client) claim,
  ) => key == null
      ? claim(streams)
      : _bare(streams.host, key: key, claim: claim);

  @override
  Future<wire.PairingToken> claimPairingAt(
    Uri address,
    wire.DevicePlatform platform,
    String code, {
    String? endpointId,
    String? model,
    String? secret,
  }) => _bare(
    '$address',
    claim: (client) => client.pairing.claimWithKeys(
      platform,
      code,
      endpointId: endpointId,
      model: model,
      secret: secret,
    ),
  );

  /// [claim] through a client of the server at [host] made for it alone, which
  /// carries [key], or no token.
  static Future<wire.PairingToken> _bare(
    String host, {
    String? key,
    required Future<wire.PairingToken> Function(wire.Client client) claim,
  }) async {
    final connections = CallConnections();
    final bare = _made(host, {}, connections);
    if (key != null) bare.authKeyProvider = PairedKey(key);
    try {
      return await claim(bare);
    } finally {
      bare.close();
      connections.close();
    }
  }

  @override
  Stream<wire.PairingState?> watchPairing(
    String? pushTarget, {
    String? model,
  }) => _watched<wire.PairingState>(
    () => streams.pairing.watch(pushTarget, model: model, byKey: true),
    pairing: true,
  ).transform(_orNone());

  @override
  Stream<wire.PairedPhonesEvent?> pairedPhones() =>
      _watched<wire.PairedPhonesEvent>(
        () => streams.pairing.phones(),
      ).transform(_orNone());

  @override
  Future<void> unpairPhone(int phone) => client.pairing.unpair(phone);

  @override
  Future<void> leavePairing() => client.pairing.leave();

  @override
  Stream<wire.PhonePairingEvent?> pairPhone() =>
      _watched<wire.PhonePairingEvent>(
        () => streams.pairing.pairPhone(),
      ).transform(_orNone());

  /// From the client's events to the app's, where none is an older server's,
  /// one with no such call: its stream says none, and ends.
  static StreamTransformer<T, T?> _orNone<T extends Object>() =>
      StreamTransformer.fromHandlers(
        handleData: (event, sink) => sink.add(event),
        handleError: (error, stack, sink) {
          if (error is ServerLacks) {
            sink
              ..add(null)
              ..close();
          } else {
            sink.addError(error, stack);
          }
        },
      );

  @override
  Future<wire.ServerChanges> changes({String? held}) =>
      client.changes.list(held: held);

  @override
  Future<wire.AnswerReportOutcome> reportAnswer(
    wire.AnsweredWrong answer, {
    String? sendId,
  }) => client.feedback.answer(answer, sendId: sendId);
}

/// Review [pageId]'s file at [path]'s code, as [commit] changed it with
/// one, asked of the server at [host] through a client of the generated
/// kind on a thread of its own, with [key] as its `Authorization`, as
/// [ClientApi]'s client asks it there: its answer decoded there, its
/// failures raised as the client raises them, over the https this
/// thread's calls take, the paired PC's key alone on the phone
/// ([PinnedHttps.run]).
Future<wire.ReviewCode?> _codeOffThread(
  String host,
  String? key,
  int pageId,
  String path,
  String? commit,
) => PinnedHttps.run(() async {
  final connections = CallConnections();
  final client = ClientApi._made(host, {}, connections)
    ..authKeyProvider = _HeaderKey(key);
  try {
    return await client.reviews.code(pageId, path, commit: commit);
  } finally {
    client.close();
    connections.close();
  }
}, debugName: 'reviews.code');

/// The `Authorization` a client on another thread carries: the one
/// [PairedKey] gave on the window's, a key not crossing threads.
final class _HeaderKey implements wire.ClientAuthKeyProvider {
  const _HeaderKey(this.value);

  final String? value;

  @override
  Future<String?> get authHeaderValue async => value;
}
