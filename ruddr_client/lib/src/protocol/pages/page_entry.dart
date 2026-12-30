/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../pages/markdown_change.dart' as _i721k7ri;
import '../pages/page_entry_kind.dart' as _isn2ijo8;
import '../threads/quoted_words.dart' as _ie4r0r7s;

/// One entry of a page's thread, `thread.jsonl` in its folder, in the
/// order the server took them (decisions.md, A page in the app).
@_isc.immutable
abstract class PageEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const PageEntry._({
    this.id,
    required this.kind,
    required this.at,
    this.note,
    this.deletes,
    this.edits,
    this.version,
    this.path,
    this.element,
    this.address,
    this.words,
    this.text,
    this.chips,
    this.images,
    this.answers,
    this.questions,
    this.missing,
    this.upTo,
    this.yours,
    this.fromChatId,
    this.toChatId,
    this.by,
    this.round,
    this.byChatId,
    this.draft,
    this.github,
    this.url,
    this.sent,
    this.yourWord,
    this.changes,
    this.sendId,
    this.movedTo,
    this.goneAt,
  });

  const factory PageEntry({
    String? id,
    required _isn2ijo8.PageEntryKind kind,
    required DateTime at,
    String? note,
    String? deletes,
    String? edits,
    int? version,
    String? path,
    String? element,
    String? address,
    _ie4r0r7s.QuotedWords? words,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    List<String>? answers,
    List<String>? questions,
    List<String>? missing,
    int? upTo,
    bool? yours,
    int? fromChatId,
    int? toChatId,
    String? by,
    int? round,
    int? byChatId,
    bool? draft,
    int? github,
    String? url,
    String? sent,
    bool? yourWord,
    List<_i721k7ri.MarkdownChange>? changes,
    String? sendId,
    int? movedTo,
    DateTime? goneAt,
  }) = _PageEntryImpl;

  factory PageEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return PageEntry(
      id: jsonSerialization['id'] as String?,
      kind: _isn2ijo8.PageEntryKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      note: jsonSerialization['note'] as String?,
      deletes: jsonSerialization['deletes'] as String?,
      edits: jsonSerialization['edits'] as String?,
      version: jsonSerialization['version'] as int?,
      path: jsonSerialization['path'] as String?,
      element: jsonSerialization['element'] as String?,
      address: jsonSerialization['address'] as String?,
      words: jsonSerialization['words'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ie4r0r7s.QuotedWords>(
              jsonSerialization['words'],
            ),
      text: jsonSerialization['text'] as String?,
      chips: jsonSerialization['chips'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      images: jsonSerialization['images'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['images'],
            ),
      answers: jsonSerialization['answers'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['answers'],
            ),
      questions: jsonSerialization['questions'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['questions'],
            ),
      missing: jsonSerialization['missing'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['missing'],
            ),
      upTo: jsonSerialization['upTo'] as int?,
      yours: jsonSerialization['yours'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['yours']),
      fromChatId: jsonSerialization['fromChatId'] as int?,
      toChatId: jsonSerialization['toChatId'] as int?,
      by: jsonSerialization['by'] as String?,
      round: jsonSerialization['round'] as int?,
      byChatId: jsonSerialization['byChatId'] as int?,
      draft: jsonSerialization['draft'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['draft']),
      github: jsonSerialization['github'] as int?,
      url: jsonSerialization['url'] as String?,
      sent: jsonSerialization['sent'] as String?,
      yourWord: jsonSerialization['yourWord'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['yourWord']),
      changes: jsonSerialization['changes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i721k7ri.MarkdownChange>>(
              jsonSerialization['changes'],
            ),
      sendId: jsonSerialization['sendId'] as String?,
      movedTo: jsonSerialization['movedTo'] as int?,
      goneAt: jsonSerialization['goneAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['goneAt']),
    );
  }

  /// A note's, a write's or a reply's id in its page, `n1`, `n2`… in the
  /// order they came; null for a resolve, a version and a read.
  final String? id;

  final _isn2ijo8.PageEntryKind kind;

  /// When the server took it, in UTC.
  final DateTime at;

  /// A write's, a reply's, a resolve's, a read's or a delete's note: the
  /// id of the note whose thread it is in.
  final String? note;

  /// A delete's: the id of the note or write it deletes (S81).
  final String? deletes;

  /// An edit's (S136): the id of the note or write it edits, whose words
  /// and images it replaces with its [text] and [images] while it waits.
  final String? edits;

  /// A note's version: the one you saw when you wrote it. A version's:
  /// its number.
  final int? version;

  /// A note's element, as the app's path finds it on the page. A review's
  /// note's file and lines at its commit (S115), as
  /// `lib/src/sync_streams.dart:58-60`.
  final String? path;

  /// A note's element's text, as the page showed it. A review's note's
  /// lines' text at its commit, as the server read them (S115).
  final String? element;

  /// A note's page address with its state, as `#d-card`; null for none.
  /// A review's note's commit, the one it was written on, and a commit's
  /// (S115).
  final String? address;

  /// A note's words you selected in its element (S409; docs.md, A note on
  /// words), its line to its agent quoting them; null for a note on the
  /// whole element, and for one written before S409.
  final _ie4r0r7s.QuotedWords? words;

  /// Your words in a note or a write, as you wrote them, or a reply's
  /// Markdown. A close's (S291): how its review closed, `merged` or
  /// `closed` (ReviewClose).
  final String? text;

  /// The skills and files you picked in a note's or a write's [text]
  /// (S230; shortcuts.md, What the agent gets), as you picked them, an
  /// edit's replacing its note's: the agent holding the page gets each in
  /// its own form when it's given the note, whichever agent held the page
  /// when you wrote it. Null for none.
  final List<_ilm8ku4h.MessageChip>? chips;

  /// The images your note or write carried (S84), kept with the page's
  /// chat's: their ids, in order, the names `chat.image` serves them by.
  /// Its text holds `[image 1]` where each stood, and its agent got each
  /// one's path after the words. Null for none.
  final List<String>? images;

  /// A version's notes it answers, by id, each resolving its thread.
  final List<String>? answers;

  /// A version's questions: the codes of the page's questions opened
  /// since the version before it, in the order they were opened. A
  /// drop's: the codes of the open questions it withdrew (S83).
  final List<String>? questions;

  /// A version's files the page names that weren't there to keep, as
  /// paths from the repository's root.
  final List<String>? missing;

  /// A resolve's or a version's: the latest of your notes and writes its
  /// agent had been given then. It closes a note only up to that: words
  /// that came after it leave the note open. A read's: the latest reply
  /// in its note's thread it reads, as 5 for n5. A send's: the latest of
  /// your notes and writes it sent (S81).
  final int? upTo;

  /// A resolve's: true for yours, from its card's head in the app (L117),
  /// which closes every word of yours in its thread; null for its agent's
  /// (`ruddr note resolve`). A version's: true for one you saved where you
  /// read it (S408), with its [changes]; null for one its agent published.
  final bool? yours;

  /// A move's (S114): the chat it left, whose line there says to which
  /// chat it went.
  final int? fromChatId;

  /// A move's (S114): the chat it came to, whose line there, on the page's
  /// card, says from which chat it came.
  final int? toChatId;

  /// A finding's (S131): the reviewer who gave it, and the unit's round.
  final String? by;

  final int? round;

  /// Its agent's own note's (S333), or a draft's an agent wrote (S709):
  /// the chat whose agent it was, whose face it keeps wherever the page
  /// goes after; null for a draft of yours.
  final int? byChatId;

  /// Your note's or write's in a review that asks its agent for your
  /// reply on GitHub, Draft comment (S258): true; null for any other.
  final bool? draft;

  /// A review's note in a thread of GitHub's (S258): that thread, by its
  /// first comment's id on GitHub. A posted's: its own comment there, a
  /// reply or one on lines, whatever review it went in; null for your
  /// summary's, which is its review's words, and until a read of GitHub
  /// names it (A724).
  final int? github;

  /// A posted's (S258): the page on GitHub of what it sent. A close's
  /// (S291): its PR's, when its PR's close closed the review; null for
  /// its agent's.
  final String? url;

  /// A posted's (S258): the id of the draft it sent, so a draft written
  /// in its note's thread while it went stays the thread's draft.
  final String? sent;

  /// Whose word a draft is in its note's thread, where its writer doesn't
  /// say it (A717), true for yours: one you made of its agent's reply, Make
  /// it the draft (S304), which is yours while its agent stays its author;
  /// and one your Undo put back (S709), as its thread stood before you
  /// discarded it. Neither is a new word to read. Null for its writer's, as
  /// any other entry is.
  final bool? yourWord;

  /// A version's that you saved where you read it, the version you edited
  /// taking your changes (S408; docs.md, Read, Edit, Markdown): each change
  /// that saved, with the lines it took the place of and where its lines
  /// start in the file as saved, which the page outlines; null for one its
  /// agent published.
  final List<_i721k7ri.MarkdownChange>? changes;

  /// Your note or write's, or your resolve's (S714), sent with the app's id
  /// for it (S491): that id, so the app knows the entry its send took. A
  /// send of an id taken before writes nothing and is answered with it, as
  /// a chat's send is (S301). Null for any other entry.
  final String? sendId;

  /// A note's on an issue's words (S591): where they start now in their
  /// post or comment, found again after an edit on GitHub; null where
  /// they stand as written, or are gone.
  final int? movedTo;

  /// A note's on an issue's words that are gone from GitHub (S591), or
  /// whose comment is: when they were found so, in UTC. Its thread stays,
  /// and says so. A posted's, the same, for a comment of yours deleted on
  /// GitHub (A724). Null while they're there.
  final DateTime? goneAt;

  /// Returns a shallow copy of this [PageEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PageEntry copyWith({
    String? id,
    _isn2ijo8.PageEntryKind? kind,
    DateTime? at,
    String? note,
    String? deletes,
    String? edits,
    int? version,
    String? path,
    String? element,
    String? address,
    _ie4r0r7s.QuotedWords? words = const _UndefinedPageEntry$words(),
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<String>? answers = const _isc.$UndefinedList<String>(),
    List<String>? questions = const _isc.$UndefinedList<String>(),
    List<String>? missing = const _isc.$UndefinedList<String>(),
    int? upTo,
    bool? yours,
    int? fromChatId,
    int? toChatId,
    String? by,
    int? round,
    int? byChatId,
    bool? draft,
    int? github,
    String? url,
    String? sent,
    bool? yourWord,
    List<_i721k7ri.MarkdownChange>? changes =
        const _isc.$UndefinedList<_i721k7ri.MarkdownChange>(),
    String? sendId,
    int? movedTo,
    DateTime? goneAt = const _isc.$UndefinedDateTime(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is PageEntry &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.at,
                  at,
                ) ||
                other.at == at) &&
            (identical(
                  other.note,
                  note,
                ) ||
                other.note == note) &&
            (identical(
                  other.deletes,
                  deletes,
                ) ||
                other.deletes == deletes) &&
            (identical(
                  other.edits,
                  edits,
                ) ||
                other.edits == edits) &&
            (identical(
                  other.version,
                  version,
                ) ||
                other.version == version) &&
            (identical(
                  other.path,
                  path,
                ) ||
                other.path == path) &&
            (identical(
                  other.element,
                  element,
                ) ||
                other.element == element) &&
            (identical(
                  other.address,
                  address,
                ) ||
                other.address == address) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.text,
                  text,
                ) ||
                other.text == text) &&
            const _iss.DeepCollectionEquality().equals(
              other.chips,
              chips,
            ) &&
            const _iss.DeepCollectionEquality().equals(
              other.images,
              images,
            ) &&
            const _iss.DeepCollectionEquality().equals(
              other.answers,
              answers,
            ) &&
            const _iss.DeepCollectionEquality().equals(
              other.questions,
              questions,
            ) &&
            const _iss.DeepCollectionEquality().equals(
              other.missing,
              missing,
            ) &&
            (identical(
                  other.upTo,
                  upTo,
                ) ||
                other.upTo == upTo) &&
            (identical(
                  other.yours,
                  yours,
                ) ||
                other.yours == yours) &&
            (identical(
                  other.fromChatId,
                  fromChatId,
                ) ||
                other.fromChatId == fromChatId) &&
            (identical(
                  other.toChatId,
                  toChatId,
                ) ||
                other.toChatId == toChatId) &&
            (identical(
                  other.by,
                  by,
                ) ||
                other.by == by) &&
            (identical(
                  other.round,
                  round,
                ) ||
                other.round == round) &&
            (identical(
                  other.byChatId,
                  byChatId,
                ) ||
                other.byChatId == byChatId) &&
            (identical(
                  other.draft,
                  draft,
                ) ||
                other.draft == draft) &&
            (identical(
                  other.github,
                  github,
                ) ||
                other.github == github) &&
            (identical(
                  other.url,
                  url,
                ) ||
                other.url == url) &&
            (identical(
                  other.sent,
                  sent,
                ) ||
                other.sent == sent) &&
            (identical(
                  other.yourWord,
                  yourWord,
                ) ||
                other.yourWord == yourWord) &&
            const _iss.DeepCollectionEquality().equals(
              other.changes,
              changes,
            ) &&
            (identical(
                  other.sendId,
                  sendId,
                ) ||
                other.sendId == sendId) &&
            (identical(
                  other.movedTo,
                  movedTo,
                ) ||
                other.movedTo == movedTo) &&
            (identical(
                  other.goneAt,
                  goneAt,
                ) ||
                other.goneAt == goneAt);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      id,
      kind,
      at,
      note,
      deletes,
      edits,
      version,
      path,
      element,
      address,
      words,
      text,
      const _iss.DeepCollectionEquality().hash(chips),
      const _iss.DeepCollectionEquality().hash(images),
      const _iss.DeepCollectionEquality().hash(answers),
      const _iss.DeepCollectionEquality().hash(questions),
      const _iss.DeepCollectionEquality().hash(missing),
      upTo,
      yours,
      fromChatId,
      toChatId,
      by,
      round,
      byChatId,
      draft,
      github,
      url,
      sent,
      yourWord,
      const _iss.DeepCollectionEquality().hash(changes),
      sendId,
      movedTo,
      goneAt,
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PageEntry',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (note != null) 'note': note,
      if (deletes != null) 'deletes': deletes,
      if (edits != null) 'edits': edits,
      if (version != null) 'version': version,
      if (path != null) 'path': path,
      if (element != null) 'element': element,
      if (address != null) 'address': address,
      if (words != null) 'words': words?.toJson(),
      if (text != null) 'text': text,
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (images != null) 'images': images?.toJson(),
      if (answers != null) 'answers': answers?.toJson(),
      if (questions != null) 'questions': questions?.toJson(),
      if (missing != null) 'missing': missing?.toJson(),
      if (upTo != null) 'upTo': upTo,
      if (yours != null) 'yours': yours,
      if (fromChatId != null) 'fromChatId': fromChatId,
      if (toChatId != null) 'toChatId': toChatId,
      if (by != null) 'by': by,
      if (round != null) 'round': round,
      if (byChatId != null) 'byChatId': byChatId,
      if (draft != null) 'draft': draft,
      if (github != null) 'github': github,
      if (url != null) 'url': url,
      if (sent != null) 'sent': sent,
      if (yourWord != null) 'yourWord': yourWord,
      if (changes != null)
        'changes': changes?.toJson(valueToJson: (v) => v.toJson()),
      if (sendId != null) 'sendId': sendId,
      if (movedTo != null) 'movedTo': movedTo,
      if (goneAt != null) 'goneAt': goneAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PageEntry',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (note != null) 'note': note,
      if (deletes != null) 'deletes': deletes,
      if (edits != null) 'edits': edits,
      if (version != null) 'version': version,
      if (path != null) 'path': path,
      if (element != null) 'element': element,
      if (address != null) 'address': address,
      if (words != null) 'words': words?.toJsonForProtocol(),
      if (text != null) 'text': text,
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (images != null) 'images': images?.toJson(),
      if (answers != null) 'answers': answers?.toJson(),
      if (questions != null) 'questions': questions?.toJson(),
      if (missing != null) 'missing': missing?.toJson(),
      if (upTo != null) 'upTo': upTo,
      if (yours != null) 'yours': yours,
      if (fromChatId != null) 'fromChatId': fromChatId,
      if (toChatId != null) 'toChatId': toChatId,
      if (by != null) 'by': by,
      if (round != null) 'round': round,
      if (byChatId != null) 'byChatId': byChatId,
      if (draft != null) 'draft': draft,
      if (github != null) 'github': github,
      if (url != null) 'url': url,
      if (sent != null) 'sent': sent,
      if (yourWord != null) 'yourWord': yourWord,
      if (changes != null)
        'changes': changes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (sendId != null) 'sendId': sendId,
      if (movedTo != null) 'movedTo': movedTo,
      if (goneAt != null) 'goneAt': goneAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedPageEntry$words extends _isc.UndefinedSentinel
    implements _ie4r0r7s.QuotedWords {
  const _UndefinedPageEntry$words();
}

class _PageEntryImpl extends PageEntry {
  const _PageEntryImpl({
    String? id,
    required _isn2ijo8.PageEntryKind kind,
    required DateTime at,
    String? note,
    String? deletes,
    String? edits,
    int? version,
    String? path,
    String? element,
    String? address,
    _ie4r0r7s.QuotedWords? words,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    List<String>? answers,
    List<String>? questions,
    List<String>? missing,
    int? upTo,
    bool? yours,
    int? fromChatId,
    int? toChatId,
    String? by,
    int? round,
    int? byChatId,
    bool? draft,
    int? github,
    String? url,
    String? sent,
    bool? yourWord,
    List<_i721k7ri.MarkdownChange>? changes,
    String? sendId,
    int? movedTo,
    DateTime? goneAt,
  }) : super._(
         id: id,
         kind: kind,
         at: at,
         note: note,
         deletes: deletes,
         edits: edits,
         version: version,
         path: path,
         element: element,
         address: address,
         words: words,
         text: text,
         chips: chips,
         images: images,
         answers: answers,
         questions: questions,
         missing: missing,
         upTo: upTo,
         yours: yours,
         fromChatId: fromChatId,
         toChatId: toChatId,
         by: by,
         round: round,
         byChatId: byChatId,
         draft: draft,
         github: github,
         url: url,
         sent: sent,
         yourWord: yourWord,
         changes: changes,
         sendId: sendId,
         movedTo: movedTo,
         goneAt: goneAt,
       );

  /// Returns a shallow copy of this [PageEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PageEntry copyWith({
    Object? id = _Undefined,
    _isn2ijo8.PageEntryKind? kind,
    DateTime? at,
    Object? note = _Undefined,
    Object? deletes = _Undefined,
    Object? edits = _Undefined,
    Object? version = _Undefined,
    Object? path = _Undefined,
    Object? element = _Undefined,
    Object? address = _Undefined,
    _ie4r0r7s.QuotedWords? words = const _UndefinedPageEntry$words(),
    Object? text = _Undefined,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<String>? answers = const _isc.$UndefinedList<String>(),
    List<String>? questions = const _isc.$UndefinedList<String>(),
    List<String>? missing = const _isc.$UndefinedList<String>(),
    Object? upTo = _Undefined,
    Object? yours = _Undefined,
    Object? fromChatId = _Undefined,
    Object? toChatId = _Undefined,
    Object? by = _Undefined,
    Object? round = _Undefined,
    Object? byChatId = _Undefined,
    Object? draft = _Undefined,
    Object? github = _Undefined,
    Object? url = _Undefined,
    Object? sent = _Undefined,
    Object? yourWord = _Undefined,
    List<_i721k7ri.MarkdownChange>? changes =
        const _isc.$UndefinedList<_i721k7ri.MarkdownChange>(),
    Object? sendId = _Undefined,
    Object? movedTo = _Undefined,
    DateTime? goneAt = const _isc.$UndefinedDateTime(),
  }) {
    return PageEntry(
      id: id is String? ? id : this.id,
      kind: kind ?? this.kind,
      at: at ?? this.at,
      note: note is String? ? note : this.note,
      deletes: deletes is String? ? deletes : this.deletes,
      edits: edits is String? ? edits : this.edits,
      version: version is int? ? version : this.version,
      path: path is String? ? path : this.path,
      element: element is String? ? element : this.element,
      address: address is String? ? address : this.address,
      words: words is _isc.UndefinedSentinel ? this.words?.copyWith() : words,
      text: text is String? ? text : this.text,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      answers: answers is _isc.UndefinedSentinel
          ? this.answers?.map((e0) => e0).toList()
          : answers,
      questions: questions is _isc.UndefinedSentinel
          ? this.questions?.map((e0) => e0).toList()
          : questions,
      missing: missing is _isc.UndefinedSentinel
          ? this.missing?.map((e0) => e0).toList()
          : missing,
      upTo: upTo is int? ? upTo : this.upTo,
      yours: yours is bool? ? yours : this.yours,
      fromChatId: fromChatId is int? ? fromChatId : this.fromChatId,
      toChatId: toChatId is int? ? toChatId : this.toChatId,
      by: by is String? ? by : this.by,
      round: round is int? ? round : this.round,
      byChatId: byChatId is int? ? byChatId : this.byChatId,
      draft: draft is bool? ? draft : this.draft,
      github: github is int? ? github : this.github,
      url: url is String? ? url : this.url,
      sent: sent is String? ? sent : this.sent,
      yourWord: yourWord is bool? ? yourWord : this.yourWord,
      changes: changes is _isc.UndefinedSentinel
          ? this.changes?.map((e0) => e0.copyWith()).toList()
          : changes,
      sendId: sendId is String? ? sendId : this.sendId,
      movedTo: movedTo is int? ? movedTo : this.movedTo,
      goneAt: goneAt is _isc.UndefinedSentinel ? this.goneAt : goneAt,
    );
  }
}
