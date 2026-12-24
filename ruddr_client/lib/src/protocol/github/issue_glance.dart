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
import '../github/issue_comment.dart' as _ims93ibg;
import '../github/issue_reply.dart' as _irz8w52g;

/// An issue a pull request closes, as its glance shows it (github-prs/p4
/// A; github.md, *Pull requests, Collaborators*; design page 98's
/// `.glance`): its head, its opening post and its comments as a thread,
/// oldest first, and your reply waiting for Post, read as the lanes are
/// (github.md, *Reads and refresh*).
abstract class IssueGlance
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueGlance._({
    required this.number,
    required this.title,
    required this.open,
    required this.labels,
    required this.url,
    required this.post,
    required this.comments,
    this.reply,
    required this.login,
  });

  factory IssueGlance({
    required int number,
    required String title,
    required bool open,
    required List<String> labels,
    required String url,
    required _ims93ibg.IssueComment post,
    required List<_ims93ibg.IssueComment> comments,
    _irz8w52g.IssueReply? reply,
    required String login,
  }) = _IssueGlanceImpl;

  factory IssueGlance.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueGlance(
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      open: _isc.BoolJsonExtension.fromJson(jsonSerialization['open']),
      labels: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['labels'],
      ),
      url: jsonSerialization['url'] as String,
      post: _iiuo4gst.Protocol().deserialize<_ims93ibg.IssueComment>(
        jsonSerialization['post'],
      ),
      comments: _iiuo4gst.Protocol().deserialize<List<_ims93ibg.IssueComment>>(
        jsonSerialization['comments'],
      ),
      reply: jsonSerialization['reply'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_irz8w52g.IssueReply>(
              jsonSerialization['reply'],
            ),
      login: jsonSerialization['login'] as String,
    );
  }

  int number;

  String title;

  /// Whether it's still open, else closed.
  bool open;

  /// Its labels' names, in GitHub's order.
  List<String> labels;

  /// Its address on GitHub, which the glance's door opens.
  String url;

  /// Its opening post, its author's and when it was opened.
  _ims93ibg.IssueComment post;

  /// Its comments, oldest first.
  List<_ims93ibg.IssueComment> comments;

  /// Your reply waiting for Post; null while there's none.
  _irz8w52g.IssueReply? reply;

  /// Your login on GitHub, the gh login's, whose face your reply draws.
  String login;

  /// Returns a shallow copy of this [IssueGlance]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueGlance copyWith({
    int? number,
    String? title,
    bool? open,
    List<String>? labels,
    String? url,
    _ims93ibg.IssueComment? post,
    List<_ims93ibg.IssueComment>? comments,
    _irz8w52g.IssueReply? reply = const _UndefinedIssueGlance$reply(),
    String? login,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueGlance',
      'number': number,
      'title': title,
      'open': open,
      'labels': labels.toJson(),
      'url': url,
      'post': post.toJson(),
      'comments': comments.toJson(valueToJson: (v) => v.toJson()),
      if (reply != null) 'reply': reply?.toJson(),
      'login': login,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueGlance',
      'number': number,
      'title': title,
      'open': open,
      'labels': labels.toJson(),
      'url': url,
      'post': post.toJsonForProtocol(),
      'comments': comments.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (reply != null) 'reply': reply?.toJsonForProtocol(),
      'login': login,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedIssueGlance$reply extends _isc.UndefinedSentinel
    implements _irz8w52g.IssueReply {
  const _UndefinedIssueGlance$reply();
}

class _IssueGlanceImpl extends IssueGlance {
  _IssueGlanceImpl({
    required int number,
    required String title,
    required bool open,
    required List<String> labels,
    required String url,
    required _ims93ibg.IssueComment post,
    required List<_ims93ibg.IssueComment> comments,
    _irz8w52g.IssueReply? reply,
    required String login,
  }) : super._(
         number: number,
         title: title,
         open: open,
         labels: labels,
         url: url,
         post: post,
         comments: comments,
         reply: reply,
         login: login,
       );

  /// Returns a shallow copy of this [IssueGlance]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueGlance copyWith({
    int? number,
    String? title,
    bool? open,
    List<String>? labels,
    String? url,
    _ims93ibg.IssueComment? post,
    List<_ims93ibg.IssueComment>? comments,
    _irz8w52g.IssueReply? reply = const _UndefinedIssueGlance$reply(),
    String? login,
  }) {
    return IssueGlance(
      number: number ?? this.number,
      title: title ?? this.title,
      open: open ?? this.open,
      labels: labels ?? this.labels.map((e0) => e0).toList(),
      url: url ?? this.url,
      post: post ?? this.post.copyWith(),
      comments: comments ?? this.comments.map((e0) => e0.copyWith()).toList(),
      reply: reply is _isc.UndefinedSentinel ? this.reply?.copyWith() : reply,
      login: login ?? this.login,
    );
  }
}
