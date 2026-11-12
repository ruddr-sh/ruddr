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

/// What the app's thread holds as it reaches a page's first item, by
/// entriesOf's names (S74; thread.dart, entriesOf), read from all the
/// chat's items before the page: so that entriesOf seeded with it draws the
/// page as it would with all of them.
abstract class ChatPageLead
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPageLead._({
    required this.yours,
    required this.turnEnded,
    required this.yourCalls,
  });

  factory ChatPageLead({
    required bool yours,
    required bool turnEnded,
    required List<String> yourCalls,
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
    );
  }

  /// Whether the turn is yours.
  bool yours;

  /// Whether a user line now starts a turn: the agent's latest step was
  /// its words, or nothing came before in the chat.
  bool turnEnded;

  /// The calls made in turns of yours, by their toolCallId, that the page's
  /// notices name, in the order the notices name them.
  List<String> yourCalls;

  /// Returns a shallow copy of this [ChatPageLead]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPageLead copyWith({
    bool? yours,
    bool? turnEnded,
    List<String>? yourCalls,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPageLead',
      'yours': yours,
      'turnEnded': turnEnded,
      'yourCalls': yourCalls.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPageLead',
      'yours': yours,
      'turnEnded': turnEnded,
      'yourCalls': yourCalls.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatPageLeadImpl extends ChatPageLead {
  _ChatPageLeadImpl({
    required bool yours,
    required bool turnEnded,
    required List<String> yourCalls,
  }) : super._(
         yours: yours,
         turnEnded: turnEnded,
         yourCalls: yourCalls,
       );

  /// Returns a shallow copy of this [ChatPageLead]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPageLead copyWith({
    bool? yours,
    bool? turnEnded,
    List<String>? yourCalls,
  }) {
    return ChatPageLead(
      yours: yours ?? this.yours,
      turnEnded: turnEnded ?? this.turnEnded,
      yourCalls: yourCalls ?? this.yourCalls.map((e0) => e0).toList(),
    );
  }
}
