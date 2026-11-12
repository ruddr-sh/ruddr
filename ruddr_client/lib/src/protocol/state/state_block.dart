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
import '../state/state_item_kind.dart' as _id0ql02t;
import '../state/state_member.dart' as _iy3lt2t0;

/// An item of a chat's state, its pointer row (design page 8, What the
/// agent writes; quiet.md, The state; SPEC §6): a block of `ruddr state
/// set`, or an item of `ruddr state item`, `next`, `fact` or `flag`. The
/// item is its folder in the server's data directory, which holds its
/// versions; this row points at it, and follows it, never ahead of it.
/// A done feature's or fix's row goes, then its folder, as you clear Done;
/// a fact or a flag out of the panel stays, its history kept.
abstract class StateBlock
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateBlock._({
    this.id,
    required this.chatId,
    required this.block,
    this.title,
    required this.members,
    required this.latestVersion,
    required this.changedAt,
    this.droppedAt,
    required this.folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    this.steps,
    this.step,
    bool? upNext,
    this.waits,
    int? readVersion,
  }) : typedUpTo = typedUpTo ?? 0,
       kind = kind ?? _id0ql02t.StateItemKind.fix,
       upNext = upNext ?? false,
       readVersion = readVersion ?? 0;

  factory StateBlock({
    int? id,
    required int chatId,
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required int latestVersion,
    required DateTime changedAt,
    DateTime? droppedAt,
    required String folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps,
    String? step,
    bool? upNext,
    String? waits,
    int? readVersion,
  }) = _StateBlockImpl;

  factory StateBlock.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateBlock(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      block: jsonSerialization['block'] as String,
      title: jsonSerialization['title'] as String?,
      members: _iiuo4gst.Protocol().deserialize<List<_iy3lt2t0.StateMember>>(
        jsonSerialization['members'],
      ),
      latestVersion: jsonSerialization['latestVersion'] as int,
      changedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['changedAt'],
      ),
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
      folder: jsonSerialization['folder'] as String,
      typedUpTo: jsonSerialization['typedUpTo'] as int?,
      kind: jsonSerialization['kind'] == null
          ? null
          : _id0ql02t.StateItemKind.fromJson(
              (jsonSerialization['kind'] as String),
            ),
      steps: jsonSerialization['steps'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['steps'],
            ),
      step: jsonSerialization['step'] as String?,
      upNext: jsonSerialization['upNext'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['upNext']),
      waits: jsonSerialization['waits'] as String?,
      readVersion: jsonSerialization['readVersion'] as int?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The chat whose agent writes it.
  int chatId;

  /// Its id in its chat: `now`, the headline, or lowercase letters, digits
  /// and -, as `s24`.
  String block;

  /// Its title, set on its first write and by a later one's --title; null
  /// for `now`. A fact's label.
  String? title;

  /// The members on it, as its latest version names them: none for `now`.
  List<_iy3lt2t0.StateMember> members;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as first
  /// written, one more each write.
  int latestVersion;

  /// When its latest version was written, in UTC.
  DateTime changedAt;

  /// When it was dropped, in UTC: its drop is its latest version. For a
  /// feature or a fix, when it was done; for a fact or a flag, when it
  /// went out of the panel. Null while it's open.
  DateTime? droppedAt;

  /// Its folder, from the data directory: `state/<project>/<chat>/<block>`.
  String folder;

  /// The number of the latest of your questions on it typed into its
  /// chat's agent, as 3 for q3; 0 for none. Never moved back: each is
  /// typed in once, a restart's included.
  int typedUpTo;

  /// What it is, as its latest version has it: a block of `ruddr state
  /// set` is a fix. `now` is the headline whatever this holds.
  _id0ql02t.StateItemKind kind;

  /// A feature's steps, in order; null for the rest.
  List<String>? steps;

  /// The step a feature is at, one of [steps], or a fix's stage; null for
  /// a block of `ruddr state set` that never named one, and for the rest.
  String? step;

  /// Whether it's up next (`ruddr state next`), not started yet.
  bool upNext;

  /// The decision it waits on (`--waits`), as `sync/p3`, shown while that
  /// decision waits; null for none.
  String? waits;

  /// The newest of its versions you read (`state.read`: ✓ on its row, a
  /// rest or a click on it), for every device; 0 for none. Never moved
  /// back. The chat's mark ([StateSeen], Mark all read) reads every
  /// version up to it as well.
  int readVersion;

  /// Returns a shallow copy of this [StateBlock]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateBlock copyWith({
    int? id,
    int? chatId,
    String? block,
    String? title,
    List<_iy3lt2t0.StateMember>? members,
    int? latestVersion,
    DateTime? changedAt,
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
    String? folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps = const _isc.$UndefinedList<String>(),
    String? step,
    bool? upNext,
    String? waits,
    int? readVersion,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateBlock',
      if (id != null) 'id': id,
      'chatId': chatId,
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJson()),
      'latestVersion': latestVersion,
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'folder': folder,
      'typedUpTo': typedUpTo,
      'kind': kind.toJson(),
      if (steps != null) 'steps': steps?.toJson(),
      if (step != null) 'step': step,
      'upNext': upNext,
      if (waits != null) 'waits': waits,
      'readVersion': readVersion,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateBlock',
      if (id != null) 'id': id,
      'chatId': chatId,
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'latestVersion': latestVersion,
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'folder': folder,
      'typedUpTo': typedUpTo,
      'kind': kind.toJson(),
      if (steps != null) 'steps': steps?.toJson(),
      if (step != null) 'step': step,
      'upNext': upNext,
      if (waits != null) 'waits': waits,
      'readVersion': readVersion,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateBlockImpl extends StateBlock {
  _StateBlockImpl({
    int? id,
    required int chatId,
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required int latestVersion,
    required DateTime changedAt,
    DateTime? droppedAt,
    required String folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps,
    String? step,
    bool? upNext,
    String? waits,
    int? readVersion,
  }) : super._(
         id: id,
         chatId: chatId,
         block: block,
         title: title,
         members: members,
         latestVersion: latestVersion,
         changedAt: changedAt,
         droppedAt: droppedAt,
         folder: folder,
         typedUpTo: typedUpTo,
         kind: kind,
         steps: steps,
         step: step,
         upNext: upNext,
         waits: waits,
         readVersion: readVersion,
       );

  /// Returns a shallow copy of this [StateBlock]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateBlock copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? block,
    Object? title = _Undefined,
    List<_iy3lt2t0.StateMember>? members,
    int? latestVersion,
    DateTime? changedAt,
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
    String? folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps = const _isc.$UndefinedList<String>(),
    Object? step = _Undefined,
    bool? upNext,
    Object? waits = _Undefined,
    int? readVersion,
  }) {
    return StateBlock(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      block: block ?? this.block,
      title: title is String? ? title : this.title,
      members: members ?? this.members.map((e0) => e0.copyWith()).toList(),
      latestVersion: latestVersion ?? this.latestVersion,
      changedAt: changedAt ?? this.changedAt,
      droppedAt: droppedAt is _isc.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
      folder: folder ?? this.folder,
      typedUpTo: typedUpTo ?? this.typedUpTo,
      kind: kind ?? this.kind,
      steps: steps is _isc.UndefinedSentinel
          ? this.steps?.map((e0) => e0).toList()
          : steps,
      step: step is String? ? step : this.step,
      upNext: upNext ?? this.upNext,
      waits: waits is String? ? waits : this.waits,
      readVersion: readVersion ?? this.readVersion,
    );
  }
}
