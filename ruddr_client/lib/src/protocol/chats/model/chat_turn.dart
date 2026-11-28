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
import '../../transcripts/chat_item.dart' as _irgn1u0z;
import '../../transcripts/chat_page_lead.dart' as _ij49d4qn;

/// A chat's foot as its model holds it (S154): its newest page, the turn
/// the server keeps (S151) and, but for a member's, the history above it
/// that fills the first view of the devices' chat panel (A170), with what
/// the thread holds as it reaches it, so that it draws as it would with
/// everything before it.
abstract class ChatTurn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatTurn._({
    required this.items,
    this.lead,
    this.before,
    this.fillKey,
  });

  factory ChatTurn({
    required List<_irgn1u0z.ChatItem> items,
    _ij49d4qn.ChatPageLead? lead,
    String? before,
    String? fillKey,
  }) = _ChatTurnImpl;

  factory ChatTurn.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatTurn(
      items: _iiuo4gst.Protocol().deserialize<List<_irgn1u0z.ChatItem>>(
        jsonSerialization['items'],
      ),
      lead: jsonSerialization['lead'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ij49d4qn.ChatPageLead>(
              jsonSerialization['lead'],
            ),
      before: jsonSerialization['before'] as String?,
      fillKey: jsonSerialization['fillKey'] as String?,
    );
  }

  /// Its items, oldest first: the history above the turn that fills the
  /// view, as it's drawn, each run there held as it shows open, its last
  /// four lines, the lines before them a rest (ChatItemKind.runRest); then
  /// the turn's, the transcript's, the server's records' lines among them
  /// by their time; then the messages queued now. Any but your and its
  /// agent's words with a text, a summary or a result over 1,024
  /// characters comes cut, its whole length said (ChatItem.wholeLength).
  List<_irgn1u0z.ChatItem> items;

  /// What the thread holds as it reaches the first item (S74): all it
  /// draws in its first frame from before it. Null only where the server
  /// can't tell, a turn longer than the pages it keeps.
  _ij49d4qn.ChatPageLead? lead;

  /// `chat.history`'s cursor for the page above it, or for the page that
  /// holds its first item, whose items it holds the app drops by their
  /// ids; null when it starts the chat.
  String? before;

  /// The fill this turn leaves out, a team member's (A170; the owner,
  /// 2026-11-27, 22:40), by the key the server issued it with: the turn's
  /// boundary, its `before`, and the view it fills. The thread reads it
  /// with `chat.fill` as the chat opens, and takes only a reply for this
  /// key. Null when the turn holds its fill, or has none to hold.
  String? fillKey;

  /// Returns a shallow copy of this [ChatTurn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatTurn copyWith({
    List<_irgn1u0z.ChatItem>? items,
    _ij49d4qn.ChatPageLead? lead = const _UndefinedChatTurn$lead(),
    String? before,
    String? fillKey,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatTurn',
      'items': items.toJson(valueToJson: (v) => v.toJson()),
      if (lead != null) 'lead': lead?.toJson(),
      if (before != null) 'before': before,
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatTurn',
      'items': items.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (lead != null) 'lead': lead?.toJsonForProtocol(),
      if (before != null) 'before': before,
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatTurn$lead extends _isc.UndefinedSentinel
    implements _ij49d4qn.ChatPageLead {
  const _UndefinedChatTurn$lead();
}

class _ChatTurnImpl extends ChatTurn {
  _ChatTurnImpl({
    required List<_irgn1u0z.ChatItem> items,
    _ij49d4qn.ChatPageLead? lead,
    String? before,
    String? fillKey,
  }) : super._(
         items: items,
         lead: lead,
         before: before,
         fillKey: fillKey,
       );

  /// Returns a shallow copy of this [ChatTurn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatTurn copyWith({
    List<_irgn1u0z.ChatItem>? items,
    _ij49d4qn.ChatPageLead? lead = const _UndefinedChatTurn$lead(),
    Object? before = _Undefined,
    Object? fillKey = _Undefined,
  }) {
    return ChatTurn(
      items: items ?? this.items.map((e0) => e0.copyWith()).toList(),
      lead: lead is _isc.UndefinedSentinel ? this.lead?.copyWith() : lead,
      before: before is String? ? before : this.before,
      fillKey: fillKey is String? ? fillKey : this.fillKey,
    );
  }
}
