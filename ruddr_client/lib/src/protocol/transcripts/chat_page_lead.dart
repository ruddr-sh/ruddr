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

/// What the app's thread holds as it reaches a page's first item, by
/// entriesOf's names (S74; thread.dart, entriesOf), read from all the
/// chat's items before the page: so that entriesOf seeded with it draws the
/// page as it would with all of them.
@_isc.immutable
abstract class ChatPageLead
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const ChatPageLead._({
    required this.yours,
    required this.turnEnded,
    required this.yourCalls,
    this.runId,
    this.runAt,
  });

  const factory ChatPageLead({
    required bool yours,
    required bool turnEnded,
    required List<String> yourCalls,
    String? runId,
    int? runAt,
  }) = _ChatPageLeadImpl;

  factory ChatPageLead.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPageLead(
      yours: _isc.BoolJsonExtension.fromJson(jsonSerialization['yours']),
      turnEnded: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['turnEnded'],
      ),
      yourCalls: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['yourCalls'],
      ),
      runId: jsonSerialization['runId'] as String?,
      runAt: jsonSerialization['runAt'] as int?,
    );
  }

  /// Whether the turn is yours.
  final bool yours;

  /// Whether a user line now starts a turn: the agent's latest step was
  /// its words, or nothing came before in the chat.
  final bool turnEnded;

  /// The calls made in turns of yours, by their toolCallId, that the page's
  /// notices name, in the order the notices name them.
  final List<String> yourCalls;

  /// The run open as the page begins (S238), whose line its first line
  /// of a run may be: the id of the run's first line, and how many places
  /// it reached before the page, the place its next line takes, [runAt]. No
  /// id and 0 places when the thread's last piece before the page is no
  /// run. Both null when untold: the run's start lies further back than
  /// the lead reads (§9.2), and a thread's page tells none.
  final String? runId;

  final int? runAt;

  /// Returns a shallow copy of this [ChatPageLead]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPageLead copyWith({
    bool? yours,
    bool? turnEnded,
    List<String>? yourCalls,
    String? runId,
    int? runAt,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatPageLead &&
            (identical(
                  other.yours,
                  yours,
                ) ||
                other.yours == yours) &&
            (identical(
                  other.turnEnded,
                  turnEnded,
                ) ||
                other.turnEnded == turnEnded) &&
            const _iss.DeepCollectionEquality().equals(
              other.yourCalls,
              yourCalls,
            ) &&
            (identical(
                  other.runId,
                  runId,
                ) ||
                other.runId == runId) &&
            (identical(
                  other.runAt,
                  runAt,
                ) ||
                other.runAt == runAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      yours,
      turnEnded,
      const _iss.DeepCollectionEquality().hash(yourCalls),
      runId,
      runAt,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPageLead',
      'yours': yours,
      'turnEnded': turnEnded,
      'yourCalls': yourCalls.toJson(),
      if (runId != null) 'runId': runId,
      if (runAt != null) 'runAt': runAt,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPageLead',
      'yours': yours,
      'turnEnded': turnEnded,
      'yourCalls': yourCalls.toJson(),
      if (runId != null) 'runId': runId,
      if (runAt != null) 'runAt': runAt,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatPageLeadImpl extends ChatPageLead {
  const _ChatPageLeadImpl({
    required bool yours,
    required bool turnEnded,
    required List<String> yourCalls,
    String? runId,
    int? runAt,
  }) : super._(
         yours: yours,
         turnEnded: turnEnded,
         yourCalls: yourCalls,
         runId: runId,
         runAt: runAt,
       );

  /// Returns a shallow copy of this [ChatPageLead]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPageLead copyWith({
    bool? yours,
    bool? turnEnded,
    List<String>? yourCalls,
    Object? runId = _Undefined,
    Object? runAt = _Undefined,
  }) {
    return ChatPageLead(
      yours: yours ?? this.yours,
      turnEnded: turnEnded ?? this.turnEnded,
      yourCalls: yourCalls ?? this.yourCalls.map((e0) => e0).toList(),
      runId: runId is String? ? runId : this.runId,
      runAt: runAt is int? ? runAt : this.runAt,
    );
  }
}
