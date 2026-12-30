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
import '../../chats/model/chat_review.dart' as _iz1ka6ux;
import '../../pages/page.dart' as _iss37yt6;
import '../../pages/page_entry.dart' as _iem4zisk;
import '../../pages/page_version.dart' as _idvbh6hx;

/// A page as a chat's model holds it (S154): what its card and its lines
/// draw.
abstract class ChatPageState
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPageState._({
    required this.page,
    this.version,
    required this.thread,
    required this.unread,
    required this.questions,
    this.review,
  });

  factory ChatPageState({
    required _iss37yt6.Page page,
    _idvbh6hx.PageVersion? version,
    required List<_iem4zisk.PageEntry> thread,
    required List<String> unread,
    required List<int> questions,
    _iz1ka6ux.ChatReview? review,
  }) = _ChatPageStateImpl;

  factory ChatPageState.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPageState(
      page: _iiuo4gst.Protocol().deserialize<_iss37yt6.Page>(
        jsonSerialization['page'],
      ),
      version: jsonSerialization['version'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_idvbh6hx.PageVersion>(
              jsonSerialization['version'],
            ),
      thread: _iiuo4gst.Protocol().deserialize<List<_iem4zisk.PageEntry>>(
        jsonSerialization['thread'],
      ),
      unread: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['unread'],
      ),
      questions: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['questions'],
      ),
      review: jsonSerialization['review'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iz1ka6ux.ChatReview>(
              jsonSerialization['review'],
            ),
    );
  }

  /// Its row, as pages.watch has it.
  _iss37yt6.Page page;

  /// Its latest version, as pages.get's snapshot has it; null for a
  /// review, which has none (S115).
  _idvbh6hx.PageVersion? version;

  /// Its thread's entries, in order. To a stream that names cards, those a
  /// card or a list reads alone, none of their words (S527, S1007): its
  /// latest version's, and each thread open, or with words of yours its agent
  /// wasn't given, whole; for a review, the latter alone.
  List<_iem4zisk.PageEntry> thread;

  /// The notes with a reply you haven't read, by id, in the thread's
  /// order, as pages.get's snapshot has them.
  List<String> unread;

  /// The decisions asked on it, its project's and topic's, by id: each
  /// is in the model's decisions, but to a stream that names cards, for one
  /// settled that its turn doesn't name (S1007).
  List<int> questions;

  /// A review's, what its card draws of it; null for any other page, and
  /// for one git can't read now.
  _iz1ka6ux.ChatReview? review;

  /// Returns a shallow copy of this [ChatPageState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPageState copyWith({
    _iss37yt6.Page? page,
    _idvbh6hx.PageVersion? version = const _UndefinedChatPageState$version(),
    List<_iem4zisk.PageEntry>? thread,
    List<String>? unread,
    List<int>? questions,
    _iz1ka6ux.ChatReview? review = const _UndefinedChatPageState$review(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPageState',
      'page': page.toJson(),
      if (version != null) 'version': version?.toJson(),
      'thread': thread.toJson(valueToJson: (v) => v.toJson()),
      'unread': unread.toJson(),
      'questions': questions.toJson(),
      if (review != null) 'review': review?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPageState',
      'page': page.toJsonForProtocol(),
      if (version != null) 'version': version?.toJsonForProtocol(),
      'thread': thread.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'unread': unread.toJson(),
      'questions': questions.toJson(),
      if (review != null) 'review': review?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedChatPageState$version extends _isc.UndefinedSentinel
    implements _idvbh6hx.PageVersion {
  const _UndefinedChatPageState$version();
}

class _UndefinedChatPageState$review extends _isc.UndefinedSentinel
    implements _iz1ka6ux.ChatReview {
  const _UndefinedChatPageState$review();
}

class _ChatPageStateImpl extends ChatPageState {
  _ChatPageStateImpl({
    required _iss37yt6.Page page,
    _idvbh6hx.PageVersion? version,
    required List<_iem4zisk.PageEntry> thread,
    required List<String> unread,
    required List<int> questions,
    _iz1ka6ux.ChatReview? review,
  }) : super._(
         page: page,
         version: version,
         thread: thread,
         unread: unread,
         questions: questions,
         review: review,
       );

  /// Returns a shallow copy of this [ChatPageState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPageState copyWith({
    _iss37yt6.Page? page,
    _idvbh6hx.PageVersion? version = const _UndefinedChatPageState$version(),
    List<_iem4zisk.PageEntry>? thread,
    List<String>? unread,
    List<int>? questions,
    _iz1ka6ux.ChatReview? review = const _UndefinedChatPageState$review(),
  }) {
    return ChatPageState(
      page: page ?? this.page.copyWith(),
      version: version is _isc.UndefinedSentinel
          ? this.version?.copyWith()
          : version,
      thread: thread ?? this.thread.map((e0) => e0.copyWith()).toList(),
      unread: unread ?? this.unread.map((e0) => e0).toList(),
      questions: questions ?? this.questions.map((e0) => e0).toList(),
      review: review is _isc.UndefinedSentinel
          ? this.review?.copyWith()
          : review,
    );
  }
}
