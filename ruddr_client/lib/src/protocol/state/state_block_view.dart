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
import '../state/state_entry.dart' as _ihh8cmdj;
import '../state/state_item_kind.dart' as _id0ql02t;
import '../state/state_line.dart' as _ifxqry38;
import '../state/state_member.dart' as _iy3lt2t0;
import '../state/state_news.dart' as _ibxb3vdn;
import '../state/state_wait.dart' as _inpseyye;

/// An item of a chat's state as the app shows it (design page 8; quiet.md,
/// The state): its title over its lines, the members on it, and when it
/// last changed or was dropped; what it is, and where it stands.
abstract class StateBlockView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateBlockView._({
    required this.block,
    this.title,
    required this.members,
    required this.lines,
    required this.changedAt,
    this.droppedAt,
    required this.thread,
    _id0ql02t.StateItemKind? kind,
    this.steps,
    this.step,
    bool? upNext,
    this.waits,
    int? version,
    this.news,
  }) : kind = kind ?? _id0ql02t.StateItemKind.fix,
       upNext = upNext ?? false,
       version = version ?? 0;

  factory StateBlockView({
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required List<_ifxqry38.StateLine> lines,
    required DateTime changedAt,
    DateTime? droppedAt,
    required List<_ihh8cmdj.StateEntry> thread,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps,
    String? step,
    bool? upNext,
    _inpseyye.StateWait? waits,
    int? version,
    _ibxb3vdn.StateNews? news,
  }) = _StateBlockViewImpl;

  factory StateBlockView.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateBlockView(
      block: jsonSerialization['block'] as String,
      title: jsonSerialization['title'] as String?,
      members: _iiuo4gst.Protocol().deserialize<List<_iy3lt2t0.StateMember>>(
        jsonSerialization['members'],
      ),
      lines: _iiuo4gst.Protocol().deserialize<List<_ifxqry38.StateLine>>(
        jsonSerialization['lines'],
      ),
      changedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['changedAt'],
      ),
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
      thread: _iiuo4gst.Protocol().deserialize<List<_ihh8cmdj.StateEntry>>(
        jsonSerialization['thread'],
      ),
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
      waits: jsonSerialization['waits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_inpseyye.StateWait>(
              jsonSerialization['waits'],
            ),
      version: jsonSerialization['version'] as int?,
      news: jsonSerialization['news'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ibxb3vdn.StateNews>(
              jsonSerialization['news'],
            ),
    );
  }

  /// Its id in its chat: `now`, the headline, or as `s24`.
  String block;

  /// Null for `now`. A fact's label.
  String? title;

  List<_iy3lt2t0.StateMember> members;

  /// Its lines, the newest first, up to the version its row points at: its
  /// history.
  List<_ifxqry38.StateLine> lines;

  /// When its latest version was written, in UTC.
  DateTime changedAt;

  /// When it was dropped, in UTC: a feature or a fix done, under Done
  /// until you clear it, or a fact or a flag out of the panel, its history
  /// kept. Null while it's open.
  DateTime? droppedAt;

  /// Its thread (quiet.md, Questions on a block): your questions on it and
  /// its agent's answers, in the order the server took them.
  List<_ihh8cmdj.StateEntry> thread;

  /// What it is: a block of `ruddr state set` is a fix with no stage.
  _id0ql02t.StateItemKind kind;

  /// A feature's steps, in order; null for the rest.
  List<String>? steps;

  /// The step a feature is at, or a fix's stage; null for none.
  String? step;

  /// Whether it's up next, not started yet.
  bool upNext;

  /// The decision it waits on, while that decision waits; null for none,
  /// and once it's settled.
  _inpseyye.StateWait? waits;

  /// Its latest version's number, which `state.read` takes as the
  /// version shown; 0 from a server that didn't send it.
  int version;

  /// What changed on it since you read it, on any device; null for
  /// nothing, and for the headline, a fact, and a flag out of the panel.
  _ibxb3vdn.StateNews? news;

  /// Returns a shallow copy of this [StateBlockView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateBlockView copyWith({
    String? block,
    String? title,
    List<_iy3lt2t0.StateMember>? members,
    List<_ifxqry38.StateLine>? lines,
    DateTime? changedAt,
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
    List<_ihh8cmdj.StateEntry>? thread,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps = const _isc.$UndefinedList<String>(),
    String? step,
    bool? upNext,
    _inpseyye.StateWait? waits = const _UndefinedStateBlockView$waits(),
    int? version,
    _ibxb3vdn.StateNews? news = const _UndefinedStateBlockView$news(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateBlockView',
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJson()),
      'lines': lines.toJson(valueToJson: (v) => v.toJson()),
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'thread': thread.toJson(valueToJson: (v) => v.toJson()),
      'kind': kind.toJson(),
      if (steps != null) 'steps': steps?.toJson(),
      if (step != null) 'step': step,
      'upNext': upNext,
      if (waits != null) 'waits': waits?.toJson(),
      'version': version,
      if (news != null) 'news': news?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateBlockView',
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'lines': lines.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'thread': thread.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'kind': kind.toJson(),
      if (steps != null) 'steps': steps?.toJson(),
      if (step != null) 'step': step,
      'upNext': upNext,
      if (waits != null) 'waits': waits?.toJsonForProtocol(),
      'version': version,
      if (news != null) 'news': news?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedStateBlockView$waits extends _isc.UndefinedSentinel
    implements _inpseyye.StateWait {
  const _UndefinedStateBlockView$waits();
}

class _UndefinedStateBlockView$news extends _isc.UndefinedSentinel
    implements _ibxb3vdn.StateNews {
  const _UndefinedStateBlockView$news();
}

class _StateBlockViewImpl extends StateBlockView {
  _StateBlockViewImpl({
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required List<_ifxqry38.StateLine> lines,
    required DateTime changedAt,
    DateTime? droppedAt,
    required List<_ihh8cmdj.StateEntry> thread,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps,
    String? step,
    bool? upNext,
    _inpseyye.StateWait? waits,
    int? version,
    _ibxb3vdn.StateNews? news,
  }) : super._(
         block: block,
         title: title,
         members: members,
         lines: lines,
         changedAt: changedAt,
         droppedAt: droppedAt,
         thread: thread,
         kind: kind,
         steps: steps,
         step: step,
         upNext: upNext,
         waits: waits,
         version: version,
         news: news,
       );

  /// Returns a shallow copy of this [StateBlockView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateBlockView copyWith({
    String? block,
    Object? title = _Undefined,
    List<_iy3lt2t0.StateMember>? members,
    List<_ifxqry38.StateLine>? lines,
    DateTime? changedAt,
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
    List<_ihh8cmdj.StateEntry>? thread,
    _id0ql02t.StateItemKind? kind,
    List<String>? steps = const _isc.$UndefinedList<String>(),
    Object? step = _Undefined,
    bool? upNext,
    _inpseyye.StateWait? waits = const _UndefinedStateBlockView$waits(),
    int? version,
    _ibxb3vdn.StateNews? news = const _UndefinedStateBlockView$news(),
  }) {
    return StateBlockView(
      block: block ?? this.block,
      title: title is String? ? title : this.title,
      members: members ?? this.members.map((e0) => e0.copyWith()).toList(),
      lines: lines ?? this.lines.map((e0) => e0.copyWith()).toList(),
      changedAt: changedAt ?? this.changedAt,
      droppedAt: droppedAt is _isc.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
      thread: thread ?? this.thread.map((e0) => e0.copyWith()).toList(),
      kind: kind ?? this.kind,
      steps: steps is _isc.UndefinedSentinel
          ? this.steps?.map((e0) => e0).toList()
          : steps,
      step: step is String? ? step : this.step,
      upNext: upNext ?? this.upNext,
      waits: waits is _isc.UndefinedSentinel ? this.waits?.copyWith() : waits,
      version: version ?? this.version,
      news: news is _isc.UndefinedSentinel ? this.news?.copyWith() : news,
    );
  }
}
