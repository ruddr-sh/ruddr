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

/// What Pause all's sheet reads beside the chats' rows (S699; SPEC §21;
/// agents.watchPauseAll): who has stopped, and who is back, are the rows'
/// own (pausedAt).
abstract class PauseAllTold
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PauseAllTold._({
    this.holds,
    this.takes,
    this.stopsBy,
    required this.returning,
    this.restartedAt,
    this.resumesAfterRestart,
    this.compactFirst,
  });

  factory PauseAllTold({
    List<int>? holds,
    List<int>? takes,
    DateTime? stopsBy,
    required List<int> returning,
    DateTime? restartedAt,
    bool? resumesAfterRestart,
    bool? compactFirst,
  }) = _PauseAllToldImpl;

  factory PauseAllTold.fromJson(Map<String, dynamic> jsonSerialization) {
    return PauseAllTold(
      holds: jsonSerialization['holds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['holds'],
            ),
      takes: jsonSerialization['takes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['takes'],
            ),
      stopsBy: jsonSerialization['stopsBy'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['stopsBy']),
      returning: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['returning'],
      ),
      restartedAt: jsonSerialization['restartedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['restartedAt'],
            ),
      resumesAfterRestart: jsonSerialization['resumesAfterRestart'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['resumesAfterRestart'],
            ),
      compactFirst: jsonSerialization['compactFirst'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['compactFirst']),
    );
  }

  /// The chats Pause all holds (S771), one set from its pull, before the
  /// first row says so (inPauseAll), until they're let go: it loses one that
  /// ends, or that you resume, archive or delete by itself. Resume all, or a
  /// restart, empties it as it names them in [returning]. Null from a server
  /// before it, whose rows say it alone, and while the server starts, until
  /// it knows its agents.
  List<int>? holds;

  /// The chats Pause all would take, pulled now (S771): whose agents run,
  /// are on their way or would come back by themselves, never one whose
  /// agent has ended. Empty while it holds any; as it brings them back, those
  /// on their way among them. Null as [holds] is.
  List<int>? takes;

  /// While it pauses, when its last agent stops at the latest, in UTC: a
  /// minute after its pull, new at each. Null once all have stopped, and
  /// with no Pause all; and for one that compacts first (compactFirst),
  /// which nobody can say the end of, until Pause now: a minute after that.
  DateTime? stopsBy;

  /// The chats being brought back, those already back too, until all are;
  /// then empty. One that can't come back holds it no longer than the
  /// others; one you paused, archived or deleted meanwhile leaves it.
  List<int> returning;

  /// While [returning] holds any that a restart of the machine brought back
  /// (S700), when it restarted, in UTC; null after a Resume all.
  DateTime? restartedAt;

  /// Whether they resume by themselves once the machine has restarted
  /// (S700; agents.setResumesAfterRestart): your switch, on until you turn
  /// it off, whether a pause stands or not. Null from a server before S700,
  /// which brings none back.
  bool? resumesAfterRestart;

  /// Whether Pause all was pulled with Compact large contexts first (S708;
  /// handbrake/p2 C): those over 150k compact before they stop. True from
  /// its pull until none is held, Pause now included; false with no Pause
  /// all, and for one that compacts nobody. Null from a server before it.
  bool? compactFirst;

  /// Returns a shallow copy of this [PauseAllTold]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PauseAllTold copyWith({
    List<int>? holds = const _isc.$UndefinedList<int>(),
    List<int>? takes = const _isc.$UndefinedList<int>(),
    DateTime? stopsBy = const _isc.$UndefinedDateTime(),
    List<int>? returning,
    DateTime? restartedAt = const _isc.$UndefinedDateTime(),
    bool? resumesAfterRestart,
    bool? compactFirst,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PauseAllTold',
      if (holds != null) 'holds': holds?.toJson(),
      if (takes != null) 'takes': takes?.toJson(),
      if (stopsBy != null) 'stopsBy': stopsBy?.toJson(),
      'returning': returning.toJson(),
      if (restartedAt != null) 'restartedAt': restartedAt?.toJson(),
      if (resumesAfterRestart != null)
        'resumesAfterRestart': resumesAfterRestart,
      if (compactFirst != null) 'compactFirst': compactFirst,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PauseAllTold',
      if (holds != null) 'holds': holds?.toJson(),
      if (takes != null) 'takes': takes?.toJson(),
      if (stopsBy != null) 'stopsBy': stopsBy?.toJson(),
      'returning': returning.toJson(),
      if (restartedAt != null) 'restartedAt': restartedAt?.toJson(),
      if (resumesAfterRestart != null)
        'resumesAfterRestart': resumesAfterRestart,
      if (compactFirst != null) 'compactFirst': compactFirst,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PauseAllToldImpl extends PauseAllTold {
  _PauseAllToldImpl({
    List<int>? holds,
    List<int>? takes,
    DateTime? stopsBy,
    required List<int> returning,
    DateTime? restartedAt,
    bool? resumesAfterRestart,
    bool? compactFirst,
  }) : super._(
         holds: holds,
         takes: takes,
         stopsBy: stopsBy,
         returning: returning,
         restartedAt: restartedAt,
         resumesAfterRestart: resumesAfterRestart,
         compactFirst: compactFirst,
       );

  /// Returns a shallow copy of this [PauseAllTold]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PauseAllTold copyWith({
    List<int>? holds = const _isc.$UndefinedList<int>(),
    List<int>? takes = const _isc.$UndefinedList<int>(),
    DateTime? stopsBy = const _isc.$UndefinedDateTime(),
    List<int>? returning,
    DateTime? restartedAt = const _isc.$UndefinedDateTime(),
    Object? resumesAfterRestart = _Undefined,
    Object? compactFirst = _Undefined,
  }) {
    return PauseAllTold(
      holds: holds is _isc.UndefinedSentinel
          ? this.holds?.map((e0) => e0).toList()
          : holds,
      takes: takes is _isc.UndefinedSentinel
          ? this.takes?.map((e0) => e0).toList()
          : takes,
      stopsBy: stopsBy is _isc.UndefinedSentinel ? this.stopsBy : stopsBy,
      returning: returning ?? this.returning.map((e0) => e0).toList(),
      restartedAt: restartedAt is _isc.UndefinedSentinel
          ? this.restartedAt
          : restartedAt,
      resumesAfterRestart: resumesAfterRestart is bool?
          ? resumesAfterRestart
          : this.resumesAfterRestart,
      compactFirst: compactFirst is bool? ? compactFirst : this.compactFirst,
    );
  }
}
