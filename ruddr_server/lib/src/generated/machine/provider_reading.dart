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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../machine/provider_subscription.dart' as _iueqhv92;

/// A vendor's last reading (S145; machine.md, Providers): when the server
/// last heard its windows, from any of its sources, and what its account
/// holds besides them. A vendor with no reading has none.
abstract class ProviderReading
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ProviderReading._({
    this.vendor,
    this.readAt,
    this.resetsLeft,
    this.subscriptions,
  });

  factory ProviderReading({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt,
    int? resetsLeft,
    List<_iueqhv92.ProviderSubscription>? subscriptions,
  }) = _ProviderReadingImpl;

  factory ProviderReading.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProviderReading(
      vendor: jsonSerialization['vendor'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['vendor'] as String),
            ),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      resetsLeft: jsonSerialization['resetsLeft'] as int?,
      subscriptions: jsonSerialization['subscriptions'] == null
          ? null
          : _i9eg9cwp.Protocol()
                .deserialize<List<_iueqhv92.ProviderSubscription>>(
                  jsonSerialization['subscriptions'],
                ),
    );
  }

  _i36msw6e.AgentKind? vendor;

  /// When its newest windows were read, for the panel's "read 2 min ago".
  DateTime? readAt;

  /// How many resets Codex's account holds, as its last read said; null
  /// for Claude, or before Codex's account was read.
  int? resetsLeft;

  /// Its subscriptions (S203), Main's first: Claude's, each with its own
  /// windows; null for an agent that takes none, as Codex.
  List<_iueqhv92.ProviderSubscription>? subscriptions;

  /// Returns a shallow copy of this [ProviderReading]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ProviderReading copyWith({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt = const _is.$UndefinedDateTime(),
    int? resetsLeft,
    List<_iueqhv92.ProviderSubscription>? subscriptions =
        const _is.$UndefinedList<_iueqhv92.ProviderSubscription>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProviderReading',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resetsLeft != null) 'resetsLeft': resetsLeft,
      if (subscriptions != null)
        'subscriptions': subscriptions?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProviderReading',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resetsLeft != null) 'resetsLeft': resetsLeft,
      if (subscriptions != null)
        'subscriptions': subscriptions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProviderReadingImpl extends ProviderReading {
  _ProviderReadingImpl({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt,
    int? resetsLeft,
    List<_iueqhv92.ProviderSubscription>? subscriptions,
  }) : super._(
         vendor: vendor,
         readAt: readAt,
         resetsLeft: resetsLeft,
         subscriptions: subscriptions,
       );

  /// Returns a shallow copy of this [ProviderReading]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ProviderReading copyWith({
    Object? vendor = _Undefined,
    DateTime? readAt = const _is.$UndefinedDateTime(),
    Object? resetsLeft = _Undefined,
    List<_iueqhv92.ProviderSubscription>? subscriptions =
        const _is.$UndefinedList<_iueqhv92.ProviderSubscription>(),
  }) {
    return ProviderReading(
      vendor: vendor is _i36msw6e.AgentKind? ? vendor : this.vendor,
      readAt: readAt is _is.UndefinedSentinel ? this.readAt : readAt,
      resetsLeft: resetsLeft is int? ? resetsLeft : this.resetsLeft,
      subscriptions: subscriptions is _is.UndefinedSentinel
          ? this.subscriptions?.map((e0) => e0.copyWith()).toList()
          : subscriptions,
    );
  }
}
