import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'project.dart';

/// A decision's id: its row's on the server.
extension type const DecisionId(int value) {}

/// Where a decision stands (decisions.md): its agent waits for your answer,
/// or goes on meanwhile; or it settled it on your answer, and it is built
/// once one of the commits linked to it is on main.
enum DecisionState { waiting, notBlocking, settled, built }

/// How a decision is answered: with one of its options, lettered A, B…,
/// with any of them, numbered 1, 2…, or, for a check, with Done, since it
/// has no options (quiet.md, *A check is a decision whose one answer is
/// Done*).
enum DecisionKind { one, several, check }

/// A decision as its row on the server points at it (decisions.md, *The
/// decision's format and where it lives*): what it is, where it stands and
/// its latest version. Its blocks, captures and thread are its view's.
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
  });

  final DecisionId id;

  /// The project of the chat that opened it.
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

  /// Whether it is open: its agent waits for it, or goes on meanwhile.
  bool get open =>
      state == DecisionState.waiting || state == DecisionState.notBlocking;

  /// Its code as its header shows it: `P8`.
  String get codeLabel => code.toUpperCase();

  /// Its topic as its header shows it: with spaces for its `-`, and
  /// capitalized, as `Design pages`.
  String get topicLabel {
    final words = topic.replaceAll('-', ' ');
    return words.isEmpty
        ? words
        : '${words[0].toUpperCase()}${words.substring(1)}';
  }

  Decision copyWith({
    DecisionState? state,
    int? latestVersion,
    String? goesOnWith,
    bool? replyUnseen,
    int? seenVersion,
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
    openedAt: openedAt,
    replyUnseen: replyUnseen ?? this.replyUnseen,
    seenVersion: seenVersion ?? this.seenVersion,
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
      other.seenVersion == seenVersion;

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
  );

  @override
  String toString() => 'Decision(${id.value}, $topic/$code, ${state.name})';
}

/// Whether any of [decisions] that [chats]' agents opened waits for your
/// answer.
bool waitsIn(Set<ChatId> chats, List<Decision>? decisions) =>
    decisions?.any(
      (decision) =>
          decision.state == DecisionState.waiting &&
          chats.contains(decision.chat),
    ) ??
    false;

/// One block of a decision's version (decisions.md, *Blocks*): its question,
/// `q`, its context, `ctx`, or one of its options, by its letter or number.
@immutable
class DecisionBlock {
  const DecisionBlock({
    required this.id,
    this.title,
    this.text = '',
    this.recommended = false,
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

  @override
  bool operator ==(Object other) =>
      other is DecisionBlock &&
      other.id == id &&
      other.title == title &&
      other.text == text &&
      other.recommended == recommended;

  @override
  int get hashCode => Object.hash(id, title, text, recommended);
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
}

/// One entry of a decision's thread, in the order the server took it.
@immutable
class DecisionEntry {
  const DecisionEntry({
    this.id,
    required this.kind,
    required this.at,
    this.pin,
    this.version,
    this.text,
    this.options = const [],
    this.block,
    this.commits = const [],
  });

  /// A note's, an answer's or a reply's id, as `n2`.
  final String? id;

  final DecisionEntryKind kind;

  /// When the server took it.
  final DateTime at;

  /// A note's pin: `q`, an option's id, or a capture's name.
  final String? pin;

  /// The version a note or an answer saw, or the one a patch made.
  final int? version;

  /// A note's text, an answer's note or a reply's Markdown.
  final String? text;

  /// An answer's options, or the settle's.
  final List<String> options;

  /// A patch's block.
  final String? block;

  /// A link's commits.
  final List<String> commits;

  /// Whether it is talk, as a thread counts it: your note or answer, or its
  /// agent's reply.
  bool get talk => switch (kind) {
    DecisionEntryKind.note ||
    DecisionEntryKind.answer ||
    DecisionEntryKind.reply => true,
    DecisionEntryKind.patch ||
    DecisionEntryKind.settle ||
    DecisionEntryKind.link => false,
  };

  @override
  bool operator ==(Object other) =>
      other is DecisionEntry &&
      other.id == id &&
      other.kind == kind &&
      other.at == at &&
      other.pin == pin &&
      other.version == version &&
      other.text == text &&
      listEquals(other.options, options) &&
      other.block == block &&
      listEquals(other.commits, commits);

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    at,
    pin,
    version,
    text,
    Object.hashAll(options),
    block,
    Object.hashAll(commits),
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
  String get short => sha.length > 7 ? sha.substring(0, 7) : sha;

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
/// references' lines, the decision's captures' names, its thread and the
/// commits linked to it, as `decisions.get` gives them.
@immutable
class DecisionView {
  const DecisionView({
    required this.version,
    required this.blocks,
    this.code = const [],
    this.captures = const [],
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

  /// The decision's thread, in order.
  final List<DecisionEntry> thread;

  /// The commits linked to the decision, each once, in the order they were
  /// linked.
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

  /// How much of its thread is talk, your notes and answers and its agent's
  /// replies, as the thread's heading counts it.
  int get talk => thread.where((entry) => entry.talk).length;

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

  DecisionView copyWith({
    List<String>? captures,
    List<DecisionEntry>? thread,
    List<DecisionCommit>? commits,
    int? capturesRead,
  }) => DecisionView(
    version: version,
    blocks: blocks,
    code: code,
    captures: captures ?? this.captures,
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
      listEquals(other.thread, thread) &&
      listEquals(other.commits, commits) &&
      other.capturesRead == capturesRead;

  @override
  int get hashCode => Object.hash(
    version,
    Object.hashAll(blocks),
    Object.hashAll(code),
    Object.hashAll(captures),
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
