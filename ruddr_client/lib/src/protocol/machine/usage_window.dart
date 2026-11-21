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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// One of a vendor's usage windows (SPEC §23), as last read: Claude's from
/// its status line and its account, Codex's from its rollouts and its
/// account (S145). Past its reset it reads 0% used, with no reset, until a
/// newer reading.
abstract class UsageWindow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UsageWindow._({
    this.vendor,
    this.kind,
    this.name,
    this.usedPercent,
    this.resetsAt,
    this.minutes,
    this.readAt,
  });

  factory UsageWindow({
    _i36msw6e.AgentKind? vendor,
    _i5itut1t.UsageWindowKind? kind,
    String? name,
    double? usedPercent,
    DateTime? resetsAt,
    int? minutes,
    DateTime? readAt,
  }) = _UsageWindowImpl;

  factory UsageWindow.fromJson(Map<String, dynamic> jsonSerialization) {
    return UsageWindow(
      vendor: jsonSerialization['vendor'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['vendor'] as String),
            ),
      kind: jsonSerialization['kind'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['kind'] as String),
            ),
      name: jsonSerialization['name'] as String?,
      usedPercent: (jsonSerialization['usedPercent'] as num?)?.toDouble(),
      resetsAt: jsonSerialization['resetsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['resetsAt']),
      minutes: jsonSerialization['minutes'] as int?,
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
    );
  }

  _i36msw6e.AgentKind? vendor;

  _i5itut1t.UsageWindowKind? kind;

  /// A model's own window's name, as Fable.
  String? name;

  /// How much of it is used, in percent.
  double? usedPercent;

  DateTime? resetsAt;

  /// How long the window runs, in minutes (S145): 300 for the five hours,
  /// 10080 for a week, a model's own window's too, or what Codex says of
  /// its own; null when unknown. The app places the pace mark by it.
  int? minutes;

  /// When it was read.
  DateTime? readAt;

  /// Returns a shallow copy of this [UsageWindow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UsageWindow copyWith({
    _i36msw6e.AgentKind? vendor,
    _i5itut1t.UsageWindowKind? kind,
    String? name,
    double? usedPercent,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    int? minutes,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UsageWindow',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (kind != null) 'kind': kind?.toJson(),
      if (name != null) 'name': name,
      if (usedPercent != null) 'usedPercent': usedPercent,
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (minutes != null) 'minutes': minutes,
      if (readAt != null) 'readAt': readAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UsageWindow',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (kind != null) 'kind': kind?.toJson(),
      if (name != null) 'name': name,
      if (usedPercent != null) 'usedPercent': usedPercent,
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (minutes != null) 'minutes': minutes,
      if (readAt != null) 'readAt': readAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UsageWindowImpl extends UsageWindow {
  _UsageWindowImpl({
    _i36msw6e.AgentKind? vendor,
    _i5itut1t.UsageWindowKind? kind,
    String? name,
    double? usedPercent,
    DateTime? resetsAt,
    int? minutes,
    DateTime? readAt,
  }) : super._(
         vendor: vendor,
         kind: kind,
         name: name,
         usedPercent: usedPercent,
         resetsAt: resetsAt,
         minutes: minutes,
         readAt: readAt,
       );

  /// Returns a shallow copy of this [UsageWindow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UsageWindow copyWith({
    Object? vendor = _Undefined,
    Object? kind = _Undefined,
    Object? name = _Undefined,
    Object? usedPercent = _Undefined,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    Object? minutes = _Undefined,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
  }) {
    return UsageWindow(
      vendor: vendor is _i36msw6e.AgentKind? ? vendor : this.vendor,
      kind: kind is _i5itut1t.UsageWindowKind? ? kind : this.kind,
      name: name is String? ? name : this.name,
      usedPercent: usedPercent is double? ? usedPercent : this.usedPercent,
      resetsAt: resetsAt is _isc.UndefinedSentinel ? this.resetsAt : resetsAt,
      minutes: minutes is int? ? minutes : this.minutes,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
    );
  }
}
