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
import '../../chats/model/chat_review.dart' as _iz1ka6ux;
import '../../pages/page.dart' as _iss37yt6;
import '../../pages/page_entry.dart' as _iem4zisk;

/// What moved of a page a card-taking stream holds (S527; chat-open/p2
/// A): since that stream last told it, as its card reads it (ChatModels'
/// cards), none of what didn't move. The app applies it to the card it
/// holds, and to nothing else.
abstract class ChatPageMove
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ChatPageMove._({
    required this.pageId,
    this.page,
    this.entries,
    this.questions,
    this.review,
  });

  factory ChatPageMove({
    required int pageId,
    _iss37yt6.Page? page,
    List<_iem4zisk.PageEntry>? entries,
    List<int>? questions,
    _iz1ka6ux.ChatReview? review,
  }) = _ChatPageMoveImpl;

  factory ChatPageMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPageMove(
      pageId: jsonSerialization['pageId'] as int,
      page: jsonSerialization['page'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iss37yt6.Page>(
              jsonSerialization['page'],
            ),
      entries: jsonSerialization['entries'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iem4zisk.PageEntry>>(
              jsonSerialization['entries'],
            ),
      questions: jsonSerialization['questions'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['questions'],
            ),
      review: jsonSerialization['review'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iz1ka6ux.ChatReview>(
              jsonSerialization['review'],
            ),
    );
  }

  /// The page that moved.
  int pageId;

  /// Its row, as pages.watch has it, once it moved; null while it stands
  /// as told.
  _iss37yt6.Page? page;

  /// Its thread's entries after those told, in order, each as its card
  /// reads it: its kind, id, time and what it points at, none of its
  /// words; null for none its card reads (S1007).
  List<_iem4zisk.PageEntry>? entries;

  /// The decisions asked on it, by id, all of them, once one was asked or
  /// left it; null while they stand as told.
  List<int>? questions;

  /// A review's card, once what it draws moved; null while it stands as
  /// told.
  _iz1ka6ux.ChatReview? review;

  /// Returns a shallow copy of this [ChatPageMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatPageMove copyWith({
    int? pageId,
    _iss37yt6.Page? page = const _UndefinedChatPageMove$page(),
    List<_iem4zisk.PageEntry>? entries =
        const _is.$UndefinedList<_iem4zisk.PageEntry>(),
    List<int>? questions = const _is.$UndefinedList<int>(),
    _iz1ka6ux.ChatReview? review = const _UndefinedChatPageMove$review(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPageMove',
      'pageId': pageId,
      if (page != null) 'page': page?.toJson(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJson()),
      if (questions != null) 'questions': questions?.toJson(),
      if (review != null) 'review': review?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPageMove',
      'pageId': pageId,
      if (page != null) 'page': page?.toJsonForProtocol(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (questions != null) 'questions': questions?.toJson(),
      if (review != null) 'review': review?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _UndefinedChatPageMove$page extends _is.UndefinedSentinel
    implements _iss37yt6.Page {
  const _UndefinedChatPageMove$page();
}

class _UndefinedChatPageMove$review extends _is.UndefinedSentinel
    implements _iz1ka6ux.ChatReview {
  const _UndefinedChatPageMove$review();
}

class _ChatPageMoveImpl extends ChatPageMove {
  _ChatPageMoveImpl({
    required int pageId,
    _iss37yt6.Page? page,
    List<_iem4zisk.PageEntry>? entries,
    List<int>? questions,
    _iz1ka6ux.ChatReview? review,
  }) : super._(
         pageId: pageId,
         page: page,
         entries: entries,
         questions: questions,
         review: review,
       );

  /// Returns a shallow copy of this [ChatPageMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatPageMove copyWith({
    int? pageId,
    _iss37yt6.Page? page = const _UndefinedChatPageMove$page(),
    List<_iem4zisk.PageEntry>? entries =
        const _is.$UndefinedList<_iem4zisk.PageEntry>(),
    List<int>? questions = const _is.$UndefinedList<int>(),
    _iz1ka6ux.ChatReview? review = const _UndefinedChatPageMove$review(),
  }) {
    return ChatPageMove(
      pageId: pageId ?? this.pageId,
      page: page is _is.UndefinedSentinel ? this.page?.copyWith() : page,
      entries: entries is _is.UndefinedSentinel
          ? this.entries?.map((e0) => e0.copyWith()).toList()
          : entries,
      questions: questions is _is.UndefinedSentinel
          ? this.questions?.map((e0) => e0).toList()
          : questions,
      review: review is _is.UndefinedSentinel
          ? this.review?.copyWith()
          : review,
    );
  }
}
