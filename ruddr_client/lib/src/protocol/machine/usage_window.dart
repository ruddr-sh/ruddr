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
    this.restartedAt,
    this.minutes,
    this.readAt,
    this.plan,
    this.subscriptionId,
  });

  factory UsageWindow({
    _i36msw6e.AgentKind? vendor,
    _i5itut1t.UsageWindowKind? kind,
    String? name,
    double? usedPercent,
    DateTime? resetsAt,
    DateTime? restartedAt,
    int? minutes,
    DateTime? readAt,
    String? plan,
    int? subscriptionId,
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
      restartedAt: jsonSerialization['restartedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['restartedAt'],
            ),
      minutes: jsonSerialization['minutes'] as int?,
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      plan: jsonSerialization['plan'] as String?,
      subscriptionId: jsonSerialization['subscriptionId'] as int?,
    );
  }

  _i36msw6e.AgentKind? vendor;

  _i5itut1t.UsageWindowKind? kind;

  /// A model's own window's name, as Fable.
  String? name;

  /// How much of it is used, in percent.
  double? usedPercent;

  DateTime? resetsAt;

  /// When a newer account reading found less used with the same reset.
  /// The pace starts there until this window ends.
  DateTime? restartedAt;

  /// How long the window runs, in minutes (S145): 300 for the five hours,
  /// 10080 for a week, a model's own window's too, or what Codex says of
  /// its own; null when unknown. The app places the pace mark by it.
  int? minutes;

  /// When it was read.
  DateTime? readAt;

  /// The plan its account named as it read it (S411): Grok's tier, as
  /// Premium, which the app weighs its part of Grok's combined bar by;
  /// null for a source that names none.
  String? plan;

  /// The subscription it was read of, by its id (S411; S383 round 3's
  /// ruling), in the machine's windows (Machine.remaining), which are the
  /// one's new chats start on, and in each subscription's own: null for
  /// Main's.
  int? subscriptionId;

  /// Returns a shallow copy of this [UsageWindow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UsageWindow copyWith({
    _i36msw6e.AgentKind? vendor,
    _i5itut1t.UsageWindowKind? kind,
    String? name,
    double? usedPercent,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    DateTime? restartedAt = const _isc.$UndefinedDateTime(),
    int? minutes,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    String? plan,
    int? subscriptionId,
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
      if (restartedAt != null) 'restartedAt': restartedAt?.toJson(),
      if (minutes != null) 'minutes': minutes,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (plan != null) 'plan': plan,
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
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
      if (restartedAt != null) 'restartedAt': restartedAt?.toJson(),
      if (minutes != null) 'minutes': minutes,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (plan != null) 'plan': plan,
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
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
    DateTime? restartedAt,
    int? minutes,
    DateTime? readAt,
    String? plan,
    int? subscriptionId,
  }) : super._(
         vendor: vendor,
         kind: kind,
         name: name,
         usedPercent: usedPercent,
         resetsAt: resetsAt,
         restartedAt: restartedAt,
         minutes: minutes,
         readAt: readAt,
         plan: plan,
         subscriptionId: subscriptionId,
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
    DateTime? restartedAt = const _isc.$UndefinedDateTime(),
    Object? minutes = _Undefined,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? plan = _Undefined,
    Object? subscriptionId = _Undefined,
  }) {
    return UsageWindow(
      vendor: vendor is _i36msw6e.AgentKind? ? vendor : this.vendor,
      kind: kind is _i5itut1t.UsageWindowKind? ? kind : this.kind,
      name: name is String? ? name : this.name,
      usedPercent: usedPercent is double? ? usedPercent : this.usedPercent,
      resetsAt: resetsAt is _isc.UndefinedSentinel ? this.resetsAt : resetsAt,
      restartedAt: restartedAt is _isc.UndefinedSentinel
          ? this.restartedAt
          : restartedAt,
      minutes: minutes is int? ? minutes : this.minutes,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      plan: plan is String? ? plan : this.plan,
      subscriptionId: subscriptionId is int?
          ? subscriptionId
          : this.subscriptionId,
    );
  }
}
