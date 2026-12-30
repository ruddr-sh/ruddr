import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/call_words.dart' show DecisionKind;
import 'package:ruddr_client/standing.dart';

import 'chat.dart';
import 'project.dart';
import 'review.dart' show shortSha;
import 'shortcuts.dart' show MessageChip;

// How a decision is answered, which a call's words read too (A386).
export 'package:ruddr_client/call_words.dart' show DecisionKind;

// Whom it waits on, and so whose turn it is, which the server counts a
// project's decisions by too (S621).
export 'package:ruddr_client/standing.dart' show DecisionTurn, WaitsOn;

/// A decision's id: its row's on the server.
extension type const DecisionId(int value) {}

/// [topic] as a decision's header, a topic's chip and its group say it:
/// with spaces for its `-`, and capitalized, as `Design pages` for
/// `design-pages`.
String topicLabelOf(String topic) {
  final words = topic.replaceAll('-', ' ');
  return words.isEmpty
      ? words
      : '${words[0].toUpperCase()}${words.substring(1)}';
}

/// Where a decision stands (decisions.md): its agent waits for your answer,
/// or goes on meanwhile; or it settled it on your answer, and it is built
/// once one of the commits linked to it is on main; or its agent withdrew
/// it, opened by mistake, before you answered it (`ruddr decision
/// withdraw`, or its page's drop, S83), and it takes no answer from then
/// on.
enum DecisionState { waiting, notBlocking, settled, built, withdrawn }

/// A check's one answer, as its word says it wherever it shows (S86,
/// decisions.md; the owner, 2026-11-12: "Done" makes it seem like I would
/// have to do and inform you that is done): Done for what you do or look
/// at, Approve for a go its agent asks for and acts on once it comes.
enum CheckAnswer {
  done(word: 'Done', given: 'Done', youGave: 'answered Done'),
  approve(word: 'Approve', given: 'Approved', youGave: 'approved');

  const CheckAnswer({
    required this.word,
    required this.given,
    required this.youGave,
  });

  /// What its button says, and what you answered with: `Done`, `Approve`.
  final String word;

  /// Once given, as a pill, a chip or the settled state says it: `Done`,
  /// `Approved`.
  final String given;

  /// What you did, as a band says it after "You": `answered Done`,
  /// `approved`.
  final String youGave;
}

/// An option as a decision's row names it: its letter or number and its
/// title.
@immutable
class TitledOption {
  const TitledOption(this.id, this.title);

  /// Its letter, as `A`, or with several choices its number, as `1`.
  final String id;

  /// Its title, its heading after the letter or number.
  final String title;

  @override
  bool operator ==(Object other) =>
      other is TitledOption && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => '$id · $title';
}

/// A decision as its row on the server points at it (decisions.md, *The
/// decision's format and where it lives*): what it is, where it stands and
/// its latest version, and what a row of the Decisions view shows of it
/// (decisions-app.md, A38's question on S46). Its blocks, captures and
/// thread are its view's.
@immutable
class Decision {
  const Decision({
    required this.id,
    required this.project,
    required this.topic,
    required this.code,
    required this.chat,
    required this.state,
    required this.kind,
    required this.latestVersion,
    this.goesOnWith,
    this.openedAt,
    this.replyUnseen = false,
    this.seenVersion = 0,
    this.question = '',
    this.recommended = const [],
    this.goesOnTitle,
    this.chosen,
    this.commits,
    this.settledAt,
    this.linkedAt,
    this.withdrawnAt,
    this.withdrawnReason,
    this.pageAt,
    this.pageOn,
    this.fromNote,
    this.waitsOn,
    this.answered,
    this.waitsSince,
    this.checkAnswer = CheckAnswer.done,
    this.sentUpTo = 0,
    this.watchedUpTo = 0,
  });

  final DecisionId id;

  /// The project of the chat that opened it; for a chat in no project, a
  /// place of that chat's own, which no project's id is (S355).
  final ProjectId project;

  /// Its topic, as its agent named it: lowercase letters, digits and `-`,
  /// as `design-pages`.
  final String topic;

  /// Its code in its topic, never given twice there: `p8`, or `c1` for a
  /// check.
  final String code;

  /// The chat whose agent opened it, and answers in it.
  final ChatId chat;

  final DecisionState state;

  final DecisionKind kind;

  /// A check's one answer (S86): Done, as for one that names none, or
  /// Approve. A decision's options answer it instead.
  final CheckAnswer checkAnswer;

  /// Its latest version's number: 1 as opened, one more each patch.
  final int latestVersion;

  /// Not blocking: the option its agent goes on with meanwhile; null for a
  /// check, for a decision its agent waits for, and once settled.
  final String? goesOnWith;

  /// When its agent opened it; null for one opened before the server kept
  /// it.
  final DateTime? openedAt;

  /// Whether its agent replied in its thread since the window last showed
  /// it to you: every reply marks it, until the window says it was seen.
  final bool replyUnseen;

  /// The newest of its versions the window has shown you, on any device: 0
  /// for none. It never moves back; what a patch after it changed is marked
  /// as changed (decisions-app.md, A37's answer 1).
  final int seenVersion;

  /// Its question, its latest version's `#` line.
  final String question;

  /// The options its agent recommends, in its order: with several choices,
  /// more than one can be.
  final List<TitledOption> recommended;

  /// Not blocking: the title of the option its agent goes on with,
  /// [goesOnWith].
  final String? goesOnTitle;

  /// Settled or built: the options the settle chose, in its order; none for
  /// a check's Done, or for several choices answered with none. Null where
  /// the server doesn't say, as one before S46.
  final List<TitledOption>? chosen;

  /// How many commits are linked to it; null where the server doesn't say,
  /// as one before S46.
  final int? commits;

  /// When its agent settled it; null while it isn't settled.
  final DateTime? settledAt;

  /// When its agent last linked commits to it; null while none are.
  final DateTime? linkedAt;

  /// When its agent withdrew it; null while it isn't withdrawn.
  final DateTime? withdrawnAt;

  /// Why its agent withdrew it, Markdown, as `ruddr decision withdraw` had
  /// it piped in; null for one its page's drop withdrew, which gives none,
  /// and while it isn't withdrawn.
  final String? withdrawnReason;

  /// A page's question (decisions.md, *Questions as decisions on the
  /// page*): the page's address with the state it decides, as `#d-card`;
  /// null for a decision on no page.
  final String? pageAt;

  /// A page's question: the element it decides, by its selector, as
  /// `#dvKestrel`; null for a decision on no page.
  final String? pageOn;

  /// A page's question: the note of yours that started its thread, as
  /// `n3`; null for one no note started.
  final String? fromNote;

  /// Whom it waits on while it is open (S76); null once settled, and where
  /// the server doesn't say, as one before S76, which then waits on you.
  final WaitsOn? waitsOn;

  /// While it waits on its agent with your answer, or your answer waits
  /// with its page's notes (S136): the options you picked, in your order;
  /// none for a check's Done, or for several answered with none. Null while
  /// it waits on you, on its agent for a note alone, and once settled. With
  /// its agent, its options take no other pick until it replies (the
  /// owner's note n3 on design page 2).
  final List<TitledOption>? answered;

  /// When it last came to wait on you (S82): as its agent opened it, or as
  /// its agent's reply put it back on you; null while it waits on its agent,
  /// once settled, and where the server doesn't say. Its chat's dot in the
  /// list lasts from then until you next see the chat (round 2, rlist 4).
  final DateTime? waitsSince;

  /// A page's question's: the number of the latest of your notes and
  /// answers on it that may go to its agent, as its page's Send notes, a
  /// turn of its page's notes or your answer left it, as 3 for `n3` (S81);
  /// 0 for none.
  final int sentUpTo;

  /// The number of the latest of your notes and answers its agent was
  /// given, as 3 for `n3`; 0 for none.
  final int watchedUpTo;

  /// Whether your note numbered [number] on it, a page's question, waits to
  /// be sent while its page's notes go together (S81's `_questionWaits`):
  /// it came after the last Send notes or answer, and its agent wasn't
  /// given it.
  bool unsent(int number) => waitsToBeSent(
    number,
    together: true,
    sentUpTo: sentUpTo,
    watchedUpTo: watchedUpTo,
  );

  /// Whether its agent was given your note or answer numbered [number] on
  /// it, as the server marks it once a watch returns it or hc takes it
  /// typed in.
  bool given(int number) => number <= watchedUpTo;

  /// Whether it is a page's question, pinned to the page of its project and
  /// topic: by the state or the element it decides, or by the note of the
  /// page's it started from alone (A67).
  bool get onPage => pageAt != null || pageOn != null || fromNote != null;

  /// Whether it is open: its agent waits for it, or goes on meanwhile.
  bool get open =>
      state == DecisionState.waiting || state == DecisionState.notBlocking;

  /// Whose turn it is, by whom it waits on and whether it holds your
  /// answer; none once it isn't open ([decisionTurnOf]).
  DecisionTurn? get turn =>
      decisionTurnOf(open: open, waitsOn: waitsOn, answered: answered != null);

  /// Whether it is open and waits on you: as it opened, or since its agent
  /// replied (design page 2's round 2); not while your answer waits with
  /// its page's notes, since what waits then is your Send ([answerWaits]).
  bool get onYou => turn == DecisionTurn.you;

  /// Whether your answer to it, a page's question, waits with its page's
  /// notes for Send notes (S136; decisions.md, *An answer waits with
  /// them*): open, it waits on no one, with your answer. Its options stay
  /// yours meanwhile: another answer replaces it, and Delete takes it back.
  bool get answerWaits => turn == DecisionTurn.send;

  /// The options your answer that waits for Send notes holds, by id
  /// ([answerWaits]): what its options show picked, on the desktop and the
  /// phone, until you pick again (L218). Null while none waits.
  List<String>? get waitingPicks =>
      answerWaits ? [for (final option in answered!) option.id] : null;

  /// Whether it is open and waits on its agent, with your answer or your
  /// note, until it replies.
  bool get onAgent => turn == DecisionTurn.agent;

  /// Whether its agent waits for it and it waits on you: what Needs you
  /// holds (design page 2's round 2: it leaves as you answer).
  bool get needsYou => state == DecisionState.waiting && onYou;

  /// Since when it has waited on you this time, as what waits on you is
  /// ordered and dated everywhere (shell.md, *Needs you is what blocks*;
  /// A626): since its agent last put it on you ([waitsSince]), else, where
  /// the server doesn't say, since it opened. Null where neither is known.
  DateTime? get onYouSince => waitsSince ?? openedAt;

  /// Whether its options are locked: it waits on its agent with your
  /// answer, and takes no other until its agent replies (the owner's note
  /// n3 on design page 2). Notes still go.
  bool get locked => onAgent && answered != null;

  /// When it came to stand where it does, as the Decisions view orders and
  /// stamps it (decisions-app.md, A38's answer 6): when it last got commits
  /// once built, when it settled once settled, when it was withdrawn once
  /// withdrawn, and while it is open, since when it waits on you
  /// ([onYouSince]), or when it opened while it waits on its agent; each the
  /// one before it where it isn't known.
  DateTime? get standsSince => switch (state) {
    DecisionState.built => linkedAt ?? settledAt ?? openedAt,
    DecisionState.settled => settledAt ?? openedAt,
    DecisionState.withdrawn => withdrawnAt ?? openedAt,
    DecisionState.waiting ||
    DecisionState.notBlocking => onYou ? onYouSince : openedAt,
  };

  /// Its id as its project knows it, and the CLI writes it: `shell/p8`.
  String get path => '$topic/$code';

  /// Its code as its header shows it: `P8`.
  String get codeLabel => code.toUpperCase();

  /// Its topic as its header shows it, [topicLabelOf] it: `Design pages`.
  String get topicLabel => topicLabelOf(topic);

  /// Its name where its topic isn't said beside it, as a line in its chat:
  /// `Shell P8`, since a chat with two topics can have two P8s.
  String get name => '$topicLabel $codeLabel';

  Decision copyWith({
    DecisionState? state,
    int? latestVersion,
    String? goesOnWith,
    bool? replyUnseen,
    int? seenVersion,
    String? question,
    List<TitledOption>? recommended,
    String? goesOnTitle,
    List<TitledOption>? chosen,
    int? commits,
    DateTime? openedAt,
    DateTime? settledAt,
    DateTime? linkedAt,
    DateTime? withdrawnAt,
    String? withdrawnReason,
    ValueGetter<WaitsOn?>? waitsOn,
    ValueGetter<List<TitledOption>?>? answered,
    ValueGetter<DateTime?>? waitsSince,
    int? sentUpTo,
    int? watchedUpTo,
  }) => Decision(
    id: id,
    project: project,
    topic: topic,
    code: code,
    chat: chat,
    state: state ?? this.state,
    kind: kind,
    latestVersion: latestVersion ?? this.latestVersion,
    goesOnWith: goesOnWith ?? this.goesOnWith,
    openedAt: openedAt ?? this.openedAt,
    replyUnseen: replyUnseen ?? this.replyUnseen,
    seenVersion: seenVersion ?? this.seenVersion,
    question: question ?? this.question,
    recommended: recommended ?? this.recommended,
    goesOnTitle: goesOnTitle ?? this.goesOnTitle,
    chosen: chosen ?? this.chosen,
    commits: commits ?? this.commits,
    settledAt: settledAt ?? this.settledAt,
    linkedAt: linkedAt ?? this.linkedAt,
    withdrawnAt: withdrawnAt ?? this.withdrawnAt,
    withdrawnReason: withdrawnReason ?? this.withdrawnReason,
    pageAt: pageAt,
    pageOn: pageOn,
    fromNote: fromNote,
    waitsOn: waitsOn == null ? this.waitsOn : waitsOn(),
    answered: answered == null ? this.answered : answered(),
    waitsSince: waitsSince == null ? this.waitsSince : waitsSince(),
    checkAnswer: checkAnswer,
    sentUpTo: sentUpTo ?? this.sentUpTo,
    watchedUpTo: watchedUpTo ?? this.watchedUpTo,
  );

  @override
  bool operator ==(Object other) =>
      other is Decision &&
      other.id == id &&
      other.project == project &&
      other.topic == topic &&
      other.code == code &&
      other.chat == chat &&
      other.state == state &&
      other.kind == kind &&
      other.latestVersion == latestVersion &&
      other.goesOnWith == goesOnWith &&
      other.openedAt == openedAt &&
      other.replyUnseen == replyUnseen &&
      other.seenVersion == seenVersion &&
      other.question == question &&
      listEquals(other.recommended, recommended) &&
      other.goesOnTitle == goesOnTitle &&
      listEquals(other.chosen, chosen) &&
      other.commits == commits &&
      other.settledAt == settledAt &&
      other.linkedAt == linkedAt &&
      other.withdrawnAt == withdrawnAt &&
      other.withdrawnReason == withdrawnReason &&
      other.pageAt == pageAt &&
      other.pageOn == pageOn &&
      other.fromNote == fromNote &&
      other.waitsOn == waitsOn &&
      listEquals(other.answered, answered) &&
      other.waitsSince == waitsSince &&
      other.checkAnswer == checkAnswer &&
      other.sentUpTo == sentUpTo &&
      other.watchedUpTo == watchedUpTo;

  @override
  int get hashCode => Object.hash(
    id,
    project,
    topic,
    code,
    chat,
    state,
    kind,
    latestVersion,
    goesOnWith,
    openedAt,
    replyUnseen,
    seenVersion,
    question,
    Object.hashAll(recommended),
    goesOnTitle,
    chosen == null ? null : Object.hashAll(chosen!),
    commits,
    settledAt,
    linkedAt,
    Object.hash(
      pageAt,
      pageOn,
      fromNote,
      waitsOn,
      answered == null ? null : Object.hashAll(answered!),
      waitsSince,
      checkAnswer,
      sentUpTo,
      watchedUpTo,
      withdrawnAt,
      withdrawnReason,
    ),
  );

  @override
  String toString() => 'Decision(${id.value}, $topic/$code, ${state.name})';
}

/// Why [decision]'s agent withdrew it, as its row says, else as [view]'s
/// withdraw does: null for one its page's drop withdrew, which gives no
/// reason, and for one not withdrawn.
String? withdrawnReasonOf(Decision decision, [DecisionView? view]) {
  if (decision.state != DecisionState.withdrawn) return null;
  final reason = (decision.withdrawnReason ?? view?.withdraw?.text)?.trim();
  return reason == null || reason.isEmpty ? null : reason;
}

/// Whether any of [decisions] that [chats]' agents opened waits for your
/// answer: its agent waits for it, and it waits on you, not on its agent
/// with your answer.
bool waitsIn(Set<ChatId> chats, List<Decision>? decisions) =>
    decisions?.any(
      (decision) => decision.needsYou && chats.contains(decision.chat),
    ) ??
    false;

/// Where Find found a decision (the decisions page's find state, How it
/// behaves 2): by its code, or in its question, its context, one of its
/// options, one of your notes or answers, or one of its agent's replies.
enum MatchedIn { code, question, context, option, note, answer, reply }

/// A decision Find found (decisions-app.md, A38's question on S46): where
/// it matched first, and the line it matched on.
@immutable
class DecisionMatch {
  const DecisionMatch({
    required this.decision,
    required this.where,
    this.option,
    this.line,
  });

  final DecisionId decision;

  /// Where it matched first; none where a server newer than the app found
  /// it somewhere the app doesn't know.
  final MatchedIn? where;

  /// The option it matched in, by its id, where it matched in an option.
  final String? option;

  /// The line it matched on, as written; none for its code.
  final String? line;

  @override
  bool operator ==(Object other) =>
      other is DecisionMatch &&
      other.decision == decision &&
      other.where == where &&
      other.option == option &&
      other.line == line;

  @override
  int get hashCode => Object.hash(decision, where, option, line);
}

/// One block of a decision's version (decisions.md, *Blocks*): its question,
/// `q`, its context, `ctx`, or one of its options, by its letter or number.
@immutable
class DecisionBlock {
  const DecisionBlock({
    required this.id,
    this.title,
    this.text = '',
    this.recommended = false,
    this.address,
  });

  /// `q`, `ctx`, or an option's letter (`A`) or number (`1`).
  final String id;

  /// An option's title; null for `q` and `ctx`.
  final String? title;

  /// The question, for `q`; the Markdown of the context, or of an option,
  /// otherwise. Empty when there's none.
  final String text;

  /// Whether an option is the one its agent recommends: a tag, never a
  /// choice made for you.
  final bool recommended;

  /// The state of its page an option is drawn in, as `#a-optb` (S181;
  /// decisions.md, *A page is published with its decision*), which a pick
  /// of it takes the page to; null for `q` and `ctx`, for an option with
  /// nothing to draw, and from a server before S181.
  final String? address;

  @override
  bool operator ==(Object other) =>
      other is DecisionBlock &&
      other.id == id &&
      other.title == title &&
      other.text == text &&
      other.recommended == recommended &&
      other.address == address;

  @override
  int get hashCode => Object.hash(id, title, text, recommended, address);
}

/// What an entry of a decision's thread is (decisions.md, *One thread, each
/// note pinned*).
enum DecisionEntryKind {
  /// Your note, pinned to the question, an option or a capture.
  note,

  /// Your answer: the options you picked, with a note or none.
  answer,

  /// Its agent's reply to one of your notes or answers.
  reply,

  /// Its agent's patch of a block, which made a version.
  patch,

  /// Its agent's settle, on your answer.
  settle,

  /// Commits its agent linked to it.
  link,

  /// Your delete of a note of yours on a page's question while it waited to
  /// be sent (S81), or of your answer while it waited with them (S136): it
  /// never reaches its agent. A view's thread keeps neither it nor what it
  /// deletes ([DecisionView.gained]).
  delete,

  /// On a page's question, the Send notes, the turn to at once or the
  /// answer that sent your notes that waited (S81). A view's thread doesn't
  /// keep it: the decision's row says how far your notes were sent.
  send,

  /// Its agent's withdraw (S83), with its reason as its text: `ruddr
  /// decision withdraw`, or its page's drop, which gives none.
  withdraw,

  /// Your edit of a note of yours on a page's question while it waits to be
  /// sent (S136): its words in place of the note's, which its agent gets
  /// as edited. A view's thread keeps the note as edited, not the edit
  /// ([DecisionView.gained]).
  edit,
}

/// One entry of a decision's thread, in the order the server took it.
@immutable
class DecisionEntry {
  const DecisionEntry({
    this.id,
    required this.kind,
    required this.at,
    this.pin,
    this.path,
    this.element,
    this.address,
    this.pageVersion,
    this.version,
    this.text,
    this.images = const [],
    this.chips = const [],
    this.options = const [],
    this.block,
    this.commits = const [],
    this.deletes,
    this.edits,
    this.sendId,
    this.editsTaken = const [],
  });

  /// A note's, an answer's or a reply's id, as `n2`.
  final String? id;

  final DecisionEntryKind kind;

  /// When the server took it.
  final DateTime at;

  /// A note's pin: `q`, an option's id, or a capture's name.
  final String? pin;

  /// A note on a page's question from its page (S64): the element you
  /// clicked in the question's, by its path as the app's script writes it;
  /// null for a note with none, as one from the Decisions view.
  final String? path;

  /// That element's text as the page showed it.
  final String? element;

  /// The page's address as you clicked it, with its state, as `#d-card`.
  final String? address;

  /// The version of the page you clicked it on.
  final int? pageVersion;

  /// The version a note or an answer saw, or the one a patch made.
  final int? version;

  /// A note's text, an answer's note or a reply's Markdown.
  final String? text;

  /// The images your note or your answer's note carried, kept with the
  /// decision's chat's (S84): their ids, in order, the names the chat's
  /// images are served by. [text] holds `[image 1]` where each stood.
  final List<String> images;

  /// The skills and files you picked in your note or your answer's note,
  /// where each stands in [text] (S757).
  final List<MessageChip> chips;

  /// An answer's options, or the settle's.
  final List<String> options;

  /// A patch's block.
  final String? block;

  /// A link's commits.
  final List<String> commits;

  /// A delete's: the note or the answer it deletes, as `n3`. An answer's
  /// that replaced your answer that waited with its page's notes (S136):
  /// that answer's, gone with it.
  final String? deletes;

  /// An edit's: the note it edits, as `n3` (S136).
  final String? edits;

  /// Your note's or answer's send id, the app's id for it, which the server
  /// takes once (S491): it takes the place of the one on its way with that
  /// id (A338); none for one sent without, or anything else.
  final String? sendId;

  /// The send ids of your edits it took (S497; A347), in the order they
  /// came, its text and images the last's: where an edit on its way sees it
  /// taken, as the edit itself isn't kept (S136). None for one never
  /// edited, or edited without an id.
  final List<String> editsTaken;

  /// Whether what you sent with [sendId] made it: it, or an edit it took.
  bool madeBy(String sendId) =>
      this.sendId == sendId || editsTaken.contains(sendId);

  /// It with [text], [images] and [chips] in place of its own, as an edit
  /// leaves a note (S136), with [editSendId], the edit's send id, among those
  /// it took ([editsTaken]).
  DecisionEntry edited(
    String? text,
    List<String> images,
    List<MessageChip> chips, [
    String? editSendId,
  ]) => DecisionEntry(
    id: id,
    kind: kind,
    at: at,
    pin: pin,
    path: path,
    element: element,
    address: address,
    pageVersion: pageVersion,
    version: version,
    text: text,
    images: images,
    chips: chips,
    options: options,
    block: block,
    commits: commits,
    deletes: deletes,
    edits: edits,
    sendId: sendId,
    editsTaken: List.unmodifiable([...editsTaken, ?editSendId]),
  );

  /// Whether it is talk, as a thread counts it: your note or answer, or its
  /// agent's reply.
  bool get talk => switch (kind) {
    DecisionEntryKind.note ||
    DecisionEntryKind.answer ||
    DecisionEntryKind.reply => true,
    DecisionEntryKind.patch ||
    DecisionEntryKind.settle ||
    DecisionEntryKind.link ||
    DecisionEntryKind.delete ||
    DecisionEntryKind.send ||
    DecisionEntryKind.withdraw ||
    DecisionEntryKind.edit => false,
  };

  @override
  bool operator ==(Object other) =>
      other is DecisionEntry &&
      other.id == id &&
      other.kind == kind &&
      other.at == at &&
      other.pin == pin &&
      other.path == path &&
      other.element == element &&
      other.address == address &&
      other.pageVersion == pageVersion &&
      other.version == version &&
      other.text == text &&
      listEquals(other.images, images) &&
      listEquals(other.chips, chips) &&
      listEquals(other.options, options) &&
      other.block == block &&
      listEquals(other.commits, commits) &&
      other.deletes == deletes &&
      other.edits == edits &&
      other.sendId == sendId &&
      listEquals(other.editsTaken, editsTaken);

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    at,
    pin,
    path,
    element,
    address,
    pageVersion,
    version,
    text,
    Object.hashAll(images),
    Object.hashAll(chips),
    Object.hashAll(options),
    block,
    Object.hashAll(commits),
    deletes,
    edits,
    sendId,
    Object.hashAll(editsTaken),
  );
}

/// A commit linked to a decision (decisions.md, *The agent settles*), as
/// its project's repository has it.
@immutable
class DecisionCommit {
  const DecisionCommit(this.sha, {this.subject, this.at});

  /// As its agent linked it: 7 to 40 hex digits.
  final String sha;

  /// Its message's first line; null when the repository doesn't hold it.
  final String? subject;

  /// When its author wrote it; null when the repository doesn't hold it.
  final DateTime? at;

  /// Its first 7 hex digits, as git shortens it.
  String get short => shortSha(sha);

  @override
  bool operator ==(Object other) =>
      other is DecisionCommit &&
      other.sha == sha &&
      other.subject == subject &&
      other.at == at;

  @override
  int get hashCode => Object.hash(sha, subject, at);
}

/// A code reference's lines (decisions.md, *Embeds*), as its file had them
/// when its block was written.
@immutable
class DecisionCode {
  const DecisionCode({
    required this.block,
    required this.reference,
    required this.firstLine,
    required this.lines,
  });

  /// Its block: `ctx` or an option's id.
  final String block;

  /// As written between its brackets, as `PROTOTYPES.md:113-116`.
  final String reference;

  /// Its first line's number, from 1.
  final int firstLine;

  /// Its lines, each without its line break.
  final List<String> lines;

  @override
  bool operator ==(Object other) =>
      other is DecisionCode &&
      other.block == block &&
      other.reference == reference &&
      other.firstLine == firstLine &&
      listEquals(other.lines, lines);

  @override
  int get hashCode =>
      Object.hash(block, reference, firstLine, Object.hashAll(lines));
}

/// A decision as its panel shows it: a version's blocks and its code
/// references' lines, the decision's captures' names and sizes, its thread
/// and the commits linked to it, as `decisions.get` gives them.
@immutable
class DecisionView {
  const DecisionView({
    required this.version,
    required this.blocks,
    this.code = const [],
    this.captures = const [],
    this.captureSizes = const {},
    this.thread = const [],
    this.commits = const [],
    this.capturesRead = 0,
  });

  /// The version's number.
  final int version;

  /// Its blocks in order: `q`, `ctx`, then the options.
  final List<DecisionBlock> blocks;

  /// The lines of its code references the server read, in its blocks'
  /// order. One it couldn't read, or one of a version written before it
  /// kept them, has none.
  final List<DecisionCode> code;

  /// The decision's captures' names, as
  /// `<option>.<state>.<width>.<theme>.png`, in name order.
  final List<String> captures;

  /// How large each capture is, in pixels, by its name, so that it has its
  /// place before its picture comes; one whose size isn't known isn't among
  /// them, nor is any from a server before A654.
  final Map<String, Size> captureSizes;

  /// The decision's thread, in order.
  final List<DecisionEntry> thread;

  /// The commits linked to the decision, each once, the newest last, by
  /// their places in the history of their repository's main (L611); before
  /// them those not on it, in the order they were linked.
  final List<DecisionCommit> commits;

  /// How many times its captures were read again since its view opened: a
  /// change to them can replace a capture under its own name, so each one
  /// reads them all again.
  final int capturesRead;

  /// Which reading of the decision's captures this view draws: its
  /// version's, the [capturesRead]th time. A capture keeps its name from
  /// version to version as its bytes change, and each version's view opens
  /// with none read again, so each version reads them anew.
  (int, int) get capturesReading => (version, capturesRead);

  /// The question.
  String get question => _block('q')?.text ?? '';

  /// The Markdown of its context, before the options.
  String get context => _block('ctx')?.text ?? '';

  /// The options, in the agent's order.
  List<DecisionBlock> get options => [
    for (final block in blocks)
      if (block.id != 'q' && block.id != 'ctx') block,
  ];

  /// The settle, once its agent settled it.
  DecisionEntry? get settle => thread
      .where((entry) => entry.kind == DecisionEntryKind.settle)
      .lastOrNull;

  /// The withdraw, once its agent withdrew it (S83).
  DecisionEntry? get withdraw => thread
      .where((entry) => entry.kind == DecisionEntryKind.withdraw)
      .lastOrNull;

  /// How much of its thread is talk, your notes and answers and its agent's
  /// replies, as the thread's heading counts it.
  int get talk => thread.where((entry) => entry.talk).length;

  /// The ids of the replies after your last words in it, which alone can
  /// be new to you, as in a page's note's thread and a chat's: all of them
  /// while one is unseen, which is all [Decision.replyUnseen] says.
  List<String> get repliesSinceYours => [
    for (final entry in thread.skip(
      1 +
          thread.lastIndexWhere(
            (entry) =>
                entry.kind == DecisionEntryKind.note ||
                entry.kind == DecisionEntryKind.answer,
          ),
    ))
      if (entry.kind == DecisionEntryKind.reply) ?entry.id,
  ];

  /// How many of your notes are pinned to [option] or to one of its
  /// captures, as the option counts them (decisions.md, *One thread, each
  /// note pinned*).
  int notesOn(DecisionBlock option) => thread
      .where(
        (entry) =>
            entry.kind == DecisionEntryKind.note &&
            switch (entry.pin) {
              final pin? =>
                pin == option.id ||
                    Capture.of(pin)?.option == option.id.toLowerCase(),
              null => false,
            },
      )
      .length;

  /// The lines the server read of [block]'s code references.
  List<DecisionCode> codeIn(String block) => [
    for (final lines in code)
      if (lines.block == block) lines,
  ];

  DecisionBlock? _block(String id) =>
      blocks.where((block) => block.id == id).firstOrNull;

  /// It with [entry], the next of its thread, as the server streams it. Your
  /// delete takes the note or the answer it deletes out of the thread, and
  /// is kept no more than a send is (S81, S136); so does an answer that
  /// replaced yours that waited, coming after it. Your edit puts its words
  /// and images in its note's place, and isn't kept either (S136).
  DecisionView gained(DecisionEntry entry) => switch (entry) {
    DecisionEntry(kind: DecisionEntryKind.delete, :final deletes) => copyWith(
      thread: List.unmodifiable(_without(deletes)),
    ),
    DecisionEntry(kind: DecisionEntryKind.edit, :final edits) => copyWith(
      thread: List.unmodifiable([
        for (final each in thread)
          each.id == edits && each.kind == DecisionEntryKind.note
              ? each.edited(entry.text, entry.images, entry.chips, entry.sendId)
              : each,
      ]),
    ),
    DecisionEntry(kind: DecisionEntryKind.send) => this,
    DecisionEntry(kind: DecisionEntryKind.answer, :final deletes?) => copyWith(
      thread: List.unmodifiable([..._without(deletes), entry]),
    ),
    _ => copyWith(thread: List.unmodifiable([...thread, entry])),
  };

  /// Its thread without your note or answer [id].
  List<DecisionEntry> _without(String? id) => [
    for (final each in thread)
      if (each.id != id ||
          (each.kind != DecisionEntryKind.note &&
              each.kind != DecisionEntryKind.answer))
        each,
  ];

  /// It with each of [entries] after its thread, in their order, as
  /// [gained] takes each.
  DecisionView gainedAll(Iterable<DecisionEntry> entries) =>
      entries.fold(this, (view, entry) => view.gained(entry));

  DecisionView copyWith({
    List<String>? captures,
    Map<String, Size>? captureSizes,
    List<DecisionEntry>? thread,
    List<DecisionCommit>? commits,
    int? capturesRead,
  }) => DecisionView(
    version: version,
    blocks: blocks,
    code: code,
    captures: captures ?? this.captures,
    captureSizes: captureSizes ?? this.captureSizes,
    thread: thread ?? this.thread,
    commits: commits ?? this.commits,
    capturesRead: capturesRead ?? this.capturesRead,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionView &&
      other.version == version &&
      listEquals(other.blocks, blocks) &&
      listEquals(other.code, code) &&
      listEquals(other.captures, captures) &&
      mapEquals(other.captureSizes, captureSizes) &&
      listEquals(other.thread, thread) &&
      listEquals(other.commits, commits) &&
      other.capturesRead == capturesRead;

  @override
  int get hashCode => Object.hash(
    version,
    Object.hashAll(blocks),
    Object.hashAll(code),
    Object.hashAll(captures),
    Object.hashAllUnordered(captureSizes.values),
    Object.hashAll(thread),
    Object.hashAll(commits),
    capturesRead,
  );
}

/// A capture of an option, as its name says what it shows (decisions.md,
/// *Captures*): `<option>.<state>.<width>.<theme>.png`.
@immutable
class Capture {
  const Capture({
    required this.name,
    required this.option,
    required this.state,
    required this.width,
    required this.theme,
  });

  /// The capture [name] names, or null for a name that isn't a capture's.
  static Capture? of(String name) {
    final match = _name.firstMatch(name);
    if (match == null) return null;
    return Capture(
      name: name,
      option: match.group(1)!.toLowerCase(),
      state: match.group(2)!,
      width: int.parse(match.group(3)!),
      theme: match.group(4)!,
    );
  }

  static final _name = RegExp(
    r'^([A-Za-z]|[1-9][0-9]*)\.([^./]+)\.([1-9][0-9]*)\.([^./]+)\.png$',
  );

  /// Its file's name.
  final String name;

  /// The option it shows, in lower case: `a`, or `1`.
  final String option;

  /// The state it shows, as `phone` or `empty`.
  final String state;

  /// The width it was taken at.
  final int width;

  /// Its theme, as `light` or `dark`.
  final String theme;

  @override
  bool operator ==(Object other) => other is Capture && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
