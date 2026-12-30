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
import '../decisions/check_answer.dart' as _i0ul7enu;
import '../decisions/decision_entry_kind.dart' as _ifkv3swy;
import '../threads/quoted_words.dart' as _ie4r0r7s;

/// One entry of a decision's thread, `thread.jsonl` in its folder
/// (decisions.md, One thread, each note pinned), in the order the server
/// took them.
@_isc.immutable
abstract class DecisionEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const DecisionEntry._({
    this.id,
    required this.kind,
    required this.at,
    this.pin,
    this.path,
    this.element,
    this.address,
    this.pageVersion,
    this.words,
    this.version,
    this.text,
    this.chips,
    this.images,
    this.options,
    this.checkAnswer,
    this.block,
    this.replyTo,
    this.deletes,
    this.edits,
    this.calls,
    this.commits,
    this.sendId,
  });

  const factory DecisionEntry({
    String? id,
    required _ifkv3swy.DecisionEntryKind kind,
    required DateTime at,
    String? pin,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    _ie4r0r7s.QuotedWords? words,
    int? version,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    List<String>? options,
    _i0ul7enu.CheckAnswer? checkAnswer,
    String? block,
    String? replyTo,
    String? deletes,
    String? edits,
    bool? calls,
    List<String>? commits,
    String? sendId,
  }) = _DecisionEntryImpl;

  factory DecisionEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionEntry(
      id: jsonSerialization['id'] as String?,
      kind: _ifkv3swy.DecisionEntryKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      pin: jsonSerialization['pin'] as String?,
      path: jsonSerialization['path'] as String?,
      element: jsonSerialization['element'] as String?,
      address: jsonSerialization['address'] as String?,
      pageVersion: jsonSerialization['pageVersion'] as int?,
      words: jsonSerialization['words'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ie4r0r7s.QuotedWords>(
              jsonSerialization['words'],
            ),
      version: jsonSerialization['version'] as int?,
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
      options: jsonSerialization['options'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['options'],
            ),
      checkAnswer: jsonSerialization['checkAnswer'] == null
          ? null
          : _i0ul7enu.CheckAnswer.fromJson(
              (jsonSerialization['checkAnswer'] as String),
            ),
      block: jsonSerialization['block'] as String?,
      replyTo: jsonSerialization['replyTo'] as String?,
      deletes: jsonSerialization['deletes'] as String?,
      edits: jsonSerialization['edits'] as String?,
      calls: jsonSerialization['calls'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['calls']),
      commits: jsonSerialization['commits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['commits'],
            ),
      sendId: jsonSerialization['sendId'] as String?,
    );
  }

  /// A note's, an answer's or a reply's id in its decision, `n1`, `n2`…
  /// in the order they came; null for a patch, the settle and a link.
  final String? id;

  final _ifkv3swy.DecisionEntryKind kind;

  /// When the server took it, in UTC.
  final DateTime at;

  /// A note's pin: `q` for the question, an option's id, or a capture's
  /// file name.
  final String? pin;

  /// A note on a page's question from the page (S64): the element you
  /// clicked, as the app's path finds it on the page; null for a note with
  /// none, as one from the Decisions view.
  final String? path;

  /// That element's text, as the page showed it.
  final String? element;

  /// That page's address with its state, as `#d-card`; null for none.
  final String? address;

  /// That page's version you saw when you clicked it.
  final int? pageVersion;

  /// The words you selected in that element (S409; docs.md, A note on
  /// words), its line to its agent quoting them, as a page's note's does;
  /// null for a note on the whole element, and for one written before
  /// S409.
  final _ie4r0r7s.QuotedWords? words;

  /// A note's or an answer's version: the one you saw when you wrote it,
  /// so a patch that lands first never changes what it meant. A patch's:
  /// the version it made.
  final int? version;

  /// A note's text, an answer's note, a reply's Markdown, or a withdraw's
  /// reason (S83); null for an answer with no note, and for a withdraw by
  /// its page's drop.
  final String? text;

  /// The skills and files you picked in your note or your answer's note
  /// (S757), as they fall in its [text], as a page's note's; an edit's
  /// replacing its note's: the agent your words reach gets each in its own
  /// form as it's given them, whichever that is by then. Null for none.
  final List<_ilm8ku4h.MessageChip>? chips;

  /// The images your note or your answer's note carried (S84), kept with
  /// the decision's chat's: their ids, in order, the names `chat.image`
  /// serves them by. Its text holds `[image 1]` where each stood, and its
  /// agent got each one's path after the words. Null for none.
  final List<String>? images;

  /// An answer's options, or the settle's: none for a check's Done, or a
  /// several-choice answered with none.
  final List<String>? options;

  /// A check's answer's word (S86), Done or Approve, as its check names
  /// it; null for a decision's, and for one taken before S86, which reads
  /// Done.
  final _i0ul7enu.CheckAnswer? checkAnswer;

  /// A patch's block: `q`, `ctx` or an option's id.
  final String? block;

  /// A reply's note or answer, by its id.
  final String? replyTo;

  /// A delete's: the id of the note or the answer it deletes (S81,
  /// S136). An answer's that replaced yours that waited (S136): that
  /// answer's id, gone with it in the one entry.
  final String? deletes;

  /// An edit's (S136): the id of the note it edits, whose words and
  /// images it replaces with its [text], [chips] and [images] while it
  /// waits.
  final String? edits;

  /// Whether a reply calls you: its decision waited for your answer.
  final bool? calls;

  /// A link's commits.
  final List<String>? commits;

  /// Your note or answer's, sent with the app's id for it (S491): that id, so
  /// the app knows the entry its send took. A send of an id taken before
  /// writes nothing and is answered with it, as a chat's send is (S301).
  /// Null for any other entry.
  final String? sendId;

  /// Returns a shallow copy of this [DecisionEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionEntry copyWith({
    String? id,
    _ifkv3swy.DecisionEntryKind? kind,
    DateTime? at,
    String? pin,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    _ie4r0r7s.QuotedWords? words = const _UndefinedDecisionEntry$words(),
    int? version,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<String>? options = const _isc.$UndefinedList<String>(),
    _i0ul7enu.CheckAnswer? checkAnswer,
    String? block,
    String? replyTo,
    String? deletes,
    String? edits,
    bool? calls,
    List<String>? commits = const _isc.$UndefinedList<String>(),
    String? sendId,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is DecisionEntry &&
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
                  other.pin,
                  pin,
                ) ||
                other.pin == pin) &&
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
                  other.pageVersion,
                  pageVersion,
                ) ||
                other.pageVersion == pageVersion) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.version,
                  version,
                ) ||
                other.version == version) &&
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
              other.options,
              options,
            ) &&
            (identical(
                  other.checkAnswer,
                  checkAnswer,
                ) ||
                other.checkAnswer == checkAnswer) &&
            (identical(
                  other.block,
                  block,
                ) ||
                other.block == block) &&
            (identical(
                  other.replyTo,
                  replyTo,
                ) ||
                other.replyTo == replyTo) &&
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
                  other.calls,
                  calls,
                ) ||
                other.calls == calls) &&
            const _iss.DeepCollectionEquality().equals(
              other.commits,
              commits,
            ) &&
            (identical(
                  other.sendId,
                  sendId,
                ) ||
                other.sendId == sendId);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      id,
      kind,
      at,
      pin,
      path,
      element,
      address,
      pageVersion,
      words,
      version,
      text,
      const _iss.DeepCollectionEquality().hash(chips),
      const _iss.DeepCollectionEquality().hash(images),
      const _iss.DeepCollectionEquality().hash(options),
      checkAnswer,
      block,
      replyTo,
      deletes,
      edits,
      calls,
      const _iss.DeepCollectionEquality().hash(commits),
      sendId,
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionEntry',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (pin != null) 'pin': pin,
      if (path != null) 'path': path,
      if (element != null) 'element': element,
      if (address != null) 'address': address,
      if (pageVersion != null) 'pageVersion': pageVersion,
      if (words != null) 'words': words?.toJson(),
      if (version != null) 'version': version,
      if (text != null) 'text': text,
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (images != null) 'images': images?.toJson(),
      if (options != null) 'options': options?.toJson(),
      if (checkAnswer != null) 'checkAnswer': checkAnswer?.toJson(),
      if (block != null) 'block': block,
      if (replyTo != null) 'replyTo': replyTo,
      if (deletes != null) 'deletes': deletes,
      if (edits != null) 'edits': edits,
      if (calls != null) 'calls': calls,
      if (commits != null) 'commits': commits?.toJson(),
      if (sendId != null) 'sendId': sendId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionEntry',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (pin != null) 'pin': pin,
      if (path != null) 'path': path,
      if (element != null) 'element': element,
      if (address != null) 'address': address,
      if (pageVersion != null) 'pageVersion': pageVersion,
      if (words != null) 'words': words?.toJsonForProtocol(),
      if (version != null) 'version': version,
      if (text != null) 'text': text,
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (images != null) 'images': images?.toJson(),
      if (options != null) 'options': options?.toJson(),
      if (checkAnswer != null) 'checkAnswer': checkAnswer?.toJson(),
      if (block != null) 'block': block,
      if (replyTo != null) 'replyTo': replyTo,
      if (deletes != null) 'deletes': deletes,
      if (edits != null) 'edits': edits,
      if (calls != null) 'calls': calls,
      if (commits != null) 'commits': commits?.toJson(),
      if (sendId != null) 'sendId': sendId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDecisionEntry$words extends _isc.UndefinedSentinel
    implements _ie4r0r7s.QuotedWords {
  const _UndefinedDecisionEntry$words();
}

class _DecisionEntryImpl extends DecisionEntry {
  const _DecisionEntryImpl({
    String? id,
    required _ifkv3swy.DecisionEntryKind kind,
    required DateTime at,
    String? pin,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    _ie4r0r7s.QuotedWords? words,
    int? version,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    List<String>? options,
    _i0ul7enu.CheckAnswer? checkAnswer,
    String? block,
    String? replyTo,
    String? deletes,
    String? edits,
    bool? calls,
    List<String>? commits,
    String? sendId,
  }) : super._(
         id: id,
         kind: kind,
         at: at,
         pin: pin,
         path: path,
         element: element,
         address: address,
         pageVersion: pageVersion,
         words: words,
         version: version,
         text: text,
         chips: chips,
         images: images,
         options: options,
         checkAnswer: checkAnswer,
         block: block,
         replyTo: replyTo,
         deletes: deletes,
         edits: edits,
         calls: calls,
         commits: commits,
         sendId: sendId,
       );

  /// Returns a shallow copy of this [DecisionEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionEntry copyWith({
    Object? id = _Undefined,
    _ifkv3swy.DecisionEntryKind? kind,
    DateTime? at,
    Object? pin = _Undefined,
    Object? path = _Undefined,
    Object? element = _Undefined,
    Object? address = _Undefined,
    Object? pageVersion = _Undefined,
    _ie4r0r7s.QuotedWords? words = const _UndefinedDecisionEntry$words(),
    Object? version = _Undefined,
    Object? text = _Undefined,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<String>? options = const _isc.$UndefinedList<String>(),
    Object? checkAnswer = _Undefined,
    Object? block = _Undefined,
    Object? replyTo = _Undefined,
    Object? deletes = _Undefined,
    Object? edits = _Undefined,
    Object? calls = _Undefined,
    List<String>? commits = const _isc.$UndefinedList<String>(),
    Object? sendId = _Undefined,
  }) {
    return DecisionEntry(
      id: id is String? ? id : this.id,
      kind: kind ?? this.kind,
      at: at ?? this.at,
      pin: pin is String? ? pin : this.pin,
      path: path is String? ? path : this.path,
      element: element is String? ? element : this.element,
      address: address is String? ? address : this.address,
      pageVersion: pageVersion is int? ? pageVersion : this.pageVersion,
      words: words is _isc.UndefinedSentinel ? this.words?.copyWith() : words,
      version: version is int? ? version : this.version,
      text: text is String? ? text : this.text,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      options: options is _isc.UndefinedSentinel
          ? this.options?.map((e0) => e0).toList()
          : options,
      checkAnswer: checkAnswer is _i0ul7enu.CheckAnswer?
          ? checkAnswer
          : this.checkAnswer,
      block: block is String? ? block : this.block,
      replyTo: replyTo is String? ? replyTo : this.replyTo,
      deletes: deletes is String? ? deletes : this.deletes,
      edits: edits is String? ? edits : this.edits,
      calls: calls is bool? ? calls : this.calls,
      commits: commits is _isc.UndefinedSentinel
          ? this.commits?.map((e0) => e0).toList()
          : commits,
      sendId: sendId is String? ? sendId : this.sendId,
    );
  }
}
