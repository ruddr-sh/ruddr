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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../reviews/review_checks_state.dart' as _iu4s6ksc;

/// One check of a PR's last commit (S698): a check run, or a commit
/// status, GitHub's older kind.
abstract class ReviewChecksRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChecksRow._({
    required this.id,
    required this.name,
    required this.state,
    this.waits,
    this.startedAt,
    this.endedAt,
    this.url,
    this.step,
  });

  factory ReviewChecksRow({
    required String id,
    required String name,
    required _iu4s6ksc.ReviewChecksState state,
    bool? waits,
    DateTime? startedAt,
    DateTime? endedAt,
    String? url,
    String? step,
  }) = _ReviewChecksRowImpl;

  factory ReviewChecksRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChecksRow(
      id: jsonSerialization['id'] as String,
      name: jsonSerialization['name'] as String,
      state: _iu4s6ksc.ReviewChecksState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      waits: jsonSerialization['waits'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['waits']),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      url: jsonSerialization['url'] as String?,
      step: jsonSerialization['step'] as String?,
    );
  }

  /// Its key among its commit's checks. A check run that runs again comes
  /// under a new one, and the one before it goes; a commit status posted
  /// again keeps its own.
  String id;

  /// As GitHub names it, a matrix's job with its own part.
  String name;

  _iu4s6ksc.ReviewChecksState state;

  /// Whether one that's `running` waits its turn, as for a machine, and hasn't
  /// begun (S1038): an app from before it reads one as running. Null for a
  /// commit status, of which GitHub doesn't say, for one that ended, and from a
  /// server before S1038.
  bool? waits;

  /// When it began, in UTC. Null while it waits its turn, and for a commit
  /// status that ended, as GitHub keeps no start of one.
  DateTime? startedAt;

  /// When it ended, in UTC; null while it runs.
  DateTime? endedAt;

  /// Its page: a check run's on GitHub, or where a commit status links to.
  /// Null for a status that links nowhere.
  String? url;

  /// The step a failed job of Actions failed at, by its name. It's read
  /// after the failure is told, for the first ten that failed: null until
  /// then, past the tenth, and for any other check.
  String? step;

  /// Returns a shallow copy of this [ReviewChecksRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChecksRow copyWith({
    String? id,
    String? name,
    _iu4s6ksc.ReviewChecksState? state,
    bool? waits,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    String? url,
    String? step,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChecksRow',
      'id': id,
      'name': name,
      'state': state.toJson(),
      if (waits != null) 'waits': waits,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (url != null) 'url': url,
      if (step != null) 'step': step,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChecksRow',
      'id': id,
      'name': name,
      'state': state.toJson(),
      if (waits != null) 'waits': waits,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (url != null) 'url': url,
      if (step != null) 'step': step,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewChecksRowImpl extends ReviewChecksRow {
  _ReviewChecksRowImpl({
    required String id,
    required String name,
    required _iu4s6ksc.ReviewChecksState state,
    bool? waits,
    DateTime? startedAt,
    DateTime? endedAt,
    String? url,
    String? step,
  }) : super._(
         id: id,
         name: name,
         state: state,
         waits: waits,
         startedAt: startedAt,
         endedAt: endedAt,
         url: url,
         step: step,
       );

  /// Returns a shallow copy of this [ReviewChecksRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChecksRow copyWith({
    String? id,
    String? name,
    _iu4s6ksc.ReviewChecksState? state,
    Object? waits = _Undefined,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    Object? url = _Undefined,
    Object? step = _Undefined,
  }) {
    return ReviewChecksRow(
      id: id ?? this.id,
      name: name ?? this.name,
      state: state ?? this.state,
      waits: waits is bool? ? waits : this.waits,
      startedAt: startedAt is _isc.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      url: url is String? ? url : this.url,
      step: step is String? ? step : this.step,
    );
  }
}
