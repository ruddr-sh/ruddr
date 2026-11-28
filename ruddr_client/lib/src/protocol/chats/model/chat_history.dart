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
import '../../chats/model/chat_decision.dart' as _i7j7082w;
import '../../chats/model/chat_page_state.dart' as _i6yt8h2b;
import '../../transcripts/chat_item.dart' as _irgn1u0z;
import '../../transcripts/chat_page_lead.dart' as _ij49d4qn;

/// A page of a chat's history above its current turn as its model's
/// device draws it (S154; chat.history): its items as a model's are, cut,
/// and the decisions and pages its cards and lines hold, each as it
/// stands, so that a card in history draws in its final form.
abstract class ChatHistory
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatHistory._({
    required this.items,
    this.before,
    this.lead,
    required this.decisions,
    required this.pages,
    this.fillKey,
  });

  factory ChatHistory({
    required List<_irgn1u0z.ChatItem> items,
    String? before,
    _ij49d4qn.ChatPageLead? lead,
    required List<_i7j7082w.ChatDecision> decisions,
    required List<_i6yt8h2b.ChatPageState> pages,
    String? fillKey,
  }) = _ChatHistoryImpl;

  factory ChatHistory.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatHistory(
      items: _iiuo4gst.Protocol().deserialize<List<_irgn1u0z.ChatItem>>(
        jsonSerialization['items'],
      ),
      before: jsonSerialization['before'] as String?,
      lead: jsonSerialization['lead'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ij49d4qn.ChatPageLead>(
              jsonSerialization['lead'],
            ),
      decisions: _iiuo4gst.Protocol().deserialize<List<_i7j7082w.ChatDecision>>(
        jsonSerialization['decisions'],
      ),
      pages: _iiuo4gst.Protocol().deserialize<List<_i6yt8h2b.ChatPageState>>(
        jsonSerialization['pages'],
      ),
      fillKey: jsonSerialization['fillKey'] as String?,
    );
  }

  /// Oldest to newest, as chat.page's, cut as a model's turn is
  /// (ChatItem.wholeLength), and chat.item reads one whole with the
  /// cursor this page was read by.
  List<_irgn1u0z.ChatItem> items;

  /// The cursor for the next older page; null at the chat's start.
  String? before;

  /// What the thread holds as it reaches the first item (S74), as
  /// chat.page's.
  _ij49d4qn.ChatPageLead? lead;

  /// The decisions whose card or line its items hold, and the questions
  /// of its pages, as each stands.
  List<_i7j7082w.ChatDecision> decisions;

  /// The pages whose card or line its items hold, as each stands.
  List<_i6yt8h2b.ChatPageState> pages;

  /// For a fill (`chat.fill`; A170), the key it filled for, as the
  /// server issues it now: the turn's boundary and the view it read with.
  /// Null for a page of history.
  String? fillKey;

  /// Returns a shallow copy of this [ChatHistory]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatHistory copyWith({
    List<_irgn1u0z.ChatItem>? items,
    String? before,
    _ij49d4qn.ChatPageLead? lead = const _UndefinedChatHistory$lead(),
    List<_i7j7082w.ChatDecision>? decisions,
    List<_i6yt8h2b.ChatPageState>? pages,
    String? fillKey,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatHistory',
      'items': items.toJson(valueToJson: (v) => v.toJson()),
      if (before != null) 'before': before,
      if (lead != null) 'lead': lead?.toJson(),
      'decisions': decisions.toJson(valueToJson: (v) => v.toJson()),
      'pages': pages.toJson(valueToJson: (v) => v.toJson()),
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatHistory',
      'items': items.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (before != null) 'before': before,
      if (lead != null) 'lead': lead?.toJsonForProtocol(),
      'decisions': decisions.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'pages': pages.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatHistory$lead extends _isc.UndefinedSentinel
    implements _ij49d4qn.ChatPageLead {
  const _UndefinedChatHistory$lead();
}

class _ChatHistoryImpl extends ChatHistory {
  _ChatHistoryImpl({
    required List<_irgn1u0z.ChatItem> items,
    String? before,
    _ij49d4qn.ChatPageLead? lead,
    required List<_i7j7082w.ChatDecision> decisions,
    required List<_i6yt8h2b.ChatPageState> pages,
    String? fillKey,
  }) : super._(
         items: items,
         before: before,
         lead: lead,
         decisions: decisions,
         pages: pages,
         fillKey: fillKey,
       );

  /// Returns a shallow copy of this [ChatHistory]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatHistory copyWith({
    List<_irgn1u0z.ChatItem>? items,
    Object? before = _Undefined,
    _ij49d4qn.ChatPageLead? lead = const _UndefinedChatHistory$lead(),
    List<_i7j7082w.ChatDecision>? decisions,
    List<_i6yt8h2b.ChatPageState>? pages,
    Object? fillKey = _Undefined,
  }) {
    return ChatHistory(
      items: items ?? this.items.map((e0) => e0.copyWith()).toList(),
      before: before is String? ? before : this.before,
      lead: lead is _isc.UndefinedSentinel ? this.lead?.copyWith() : lead,
      decisions:
          decisions ?? this.decisions.map((e0) => e0.copyWith()).toList(),
      pages: pages ?? this.pages.map((e0) => e0.copyWith()).toList(),
      fillKey: fillKey is String? ? fillKey : this.fillKey,
    );
  }
}
