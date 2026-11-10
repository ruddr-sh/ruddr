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
import '../state/state_line.dart' as _ifxqry38;
import '../state/state_member.dart' as _iy3lt2t0;

/// A block of a chat's state as the app shows it (quiet.md, The state):
/// its title over its lines, the members on it, and when it last changed
/// or was dropped.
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
  });

  factory StateBlockView({
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required List<_ifxqry38.StateLine> lines,
    required DateTime changedAt,
    DateTime? droppedAt,
    required List<_ihh8cmdj.StateEntry> thread,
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
    );
  }

  /// Its id in its chat: `now`, the headline, or as `s24`.
  String block;

  /// Null for `now`.
  String? title;

  List<_iy3lt2t0.StateMember> members;

  /// Its lines, the newest first, up to the version its row points at.
  List<_ifxqry38.StateLine> lines;

  /// When its latest version was written, in UTC.
  DateTime changedAt;

  /// When it was dropped, in UTC, under Done today until it goes; null
  /// while it's open.
  DateTime? droppedAt;

  /// Its thread (quiet.md, Questions on a block): your questions on it and
  /// its agent's answers, in the order the server took them.
  List<_ihh8cmdj.StateEntry> thread;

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
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateBlockViewImpl extends StateBlockView {
  _StateBlockViewImpl({
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required List<_ifxqry38.StateLine> lines,
    required DateTime changedAt,
    DateTime? droppedAt,
    required List<_ihh8cmdj.StateEntry> thread,
  }) : super._(
         block: block,
         title: title,
         members: members,
         lines: lines,
         changedAt: changedAt,
         droppedAt: droppedAt,
         thread: thread,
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
    );
  }
}
