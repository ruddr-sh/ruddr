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
import '../transcripts/chat_item.dart' as _icynvqfu;
import '../transcripts/chat_page_lead.dart' as _i22l2xzg;

/// A page of a chat's history, newest first (SPEC §9.2).
abstract class ChatPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPage._({
    required this.items,
    this.before,
    this.lead,
  });

  factory ChatPage({
    required List<_icynvqfu.ChatItem> items,
    String? before,
    _i22l2xzg.ChatPageLead? lead,
  }) = _ChatPageImpl;

  factory ChatPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPage(
      items: _iiuo4gst.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
        jsonSerialization['items'],
      ),
      before: jsonSerialization['before'] as String?,
      lead: jsonSerialization['lead'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i22l2xzg.ChatPageLead>(
              jsonSerialization['lead'],
            ),
    );
  }

  /// Oldest to newest.
  List<_icynvqfu.ChatItem> items;

  /// The cursor for the next older page; null at the chat's start.
  String? before;

  /// What the app's thread holds as it reaches the page's first item
  /// (S74), read from the lines before it. Null where the server can't
  /// tell: what tells it lies further back than a page scans (§9.2). A
  /// server before S74 tells none.
  _i22l2xzg.ChatPageLead? lead;

  /// Returns a shallow copy of this [ChatPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPage copyWith({
    List<_icynvqfu.ChatItem>? items,
    String? before,
    _i22l2xzg.ChatPageLead? lead = const _UndefinedChatPage$lead(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPage',
      'items': items.toJson(valueToJson: (v) => v.toJson()),
      if (before != null) 'before': before,
      if (lead != null) 'lead': lead?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPage',
      'items': items.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (before != null) 'before': before,
      if (lead != null) 'lead': lead?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatPage$lead extends _isc.UndefinedSentinel
    implements _i22l2xzg.ChatPageLead {
  const _UndefinedChatPage$lead();
}

class _ChatPageImpl extends ChatPage {
  _ChatPageImpl({
    required List<_icynvqfu.ChatItem> items,
    String? before,
    _i22l2xzg.ChatPageLead? lead,
  }) : super._(
         items: items,
         before: before,
         lead: lead,
       );

  /// Returns a shallow copy of this [ChatPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPage copyWith({
    List<_icynvqfu.ChatItem>? items,
    Object? before = _Undefined,
    _i22l2xzg.ChatPageLead? lead = const _UndefinedChatPage$lead(),
  }) {
    return ChatPage(
      items: items ?? this.items.map((e0) => e0.copyWith()).toList(),
      before: before is String? ? before : this.before,
      lead: lead is _isc.UndefinedSentinel ? this.lead?.copyWith() : lead,
    );
  }
}
