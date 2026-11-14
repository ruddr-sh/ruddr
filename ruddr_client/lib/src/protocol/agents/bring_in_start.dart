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
import '../agents/bring_in_outcome.dart' as _ikfrlpq4;
import '../agents/coming_in.dart' as _i9s76aw9;

/// What bringing a found session in started (S100; agents.md, No form):
/// its chat, at once, and how its session is coming.
abstract class BringInStart
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  BringInStart._({
    required this.outcome,
    required this.chatId,
    this.coming,
  });

  factory BringInStart({
    required _ikfrlpq4.BringInOutcome outcome,
    required int chatId,
    _i9s76aw9.ComingIn? coming,
  }) = _BringInStartImpl;

  factory BringInStart.fromJson(Map<String, dynamic> jsonSerialization) {
    return BringInStart(
      outcome: _ikfrlpq4.BringInOutcome.fromJson(
        (jsonSerialization['outcome'] as String),
      ),
      chatId: jsonSerialization['chatId'] as int,
      coming: jsonSerialization['coming'] == null
          ? null
          : _i9s76aw9.ComingIn.fromJson(
              (jsonSerialization['coming'] as String),
            ),
    );
  }

  _ikfrlpq4.BringInOutcome outcome;

  int chatId;

  /// How it's coming; null once it's in.
  _i9s76aw9.ComingIn? coming;

  /// Returns a shallow copy of this [BringInStart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  BringInStart copyWith({
    _ikfrlpq4.BringInOutcome? outcome,
    int? chatId,
    _i9s76aw9.ComingIn? coming,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'BringInStart',
      'outcome': outcome.toJson(),
      'chatId': chatId,
      if (coming != null) 'coming': coming?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'BringInStart',
      'outcome': outcome.toJson(),
      'chatId': chatId,
      if (coming != null) 'coming': coming?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _BringInStartImpl extends BringInStart {
  _BringInStartImpl({
    required _ikfrlpq4.BringInOutcome outcome,
    required int chatId,
    _i9s76aw9.ComingIn? coming,
  }) : super._(
         outcome: outcome,
         chatId: chatId,
         coming: coming,
       );

  /// Returns a shallow copy of this [BringInStart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  BringInStart copyWith({
    _ikfrlpq4.BringInOutcome? outcome,
    int? chatId,
    Object? coming = _Undefined,
  }) {
    return BringInStart(
      outcome: outcome ?? this.outcome,
      chatId: chatId ?? this.chatId,
      coming: coming is _i9s76aw9.ComingIn? ? coming : this.coming,
    );
  }
}
