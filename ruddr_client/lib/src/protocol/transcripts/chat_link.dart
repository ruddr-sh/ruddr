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

/// A link that went by in a chat (S103; live.md, The chat's Pages): in
/// your words, its agent's, or an agent's to or from it, as the bubble
/// links them; in a call its agent made, as its line sums it up; or an
/// address one of its commands printed, local or not.
abstract class ChatLink
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatLink._({
    required this.url,
    required this.at,
    this.title,
    this.from,
    required this.local,
  });

  factory ChatLink({
    required String url,
    required DateTime at,
    String? title,
    String? from,
    required bool local,
  }) = _ChatLinkImpl;

  factory ChatLink.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatLink(
      url: jsonSerialization['url'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      title: jsonSerialization['title'] as String?,
      from: jsonSerialization['from'] as String?,
      local: _isc.BoolJsonExtension.fromJson(jsonSerialization['local']),
    );
  }

  /// Its address: http or https, its scheme and host lowercased, an empty
  /// path as `/`, the rest as written. A bare local address, as
  /// `localhost:5173`, reads as http.
  String url;

  /// When it last went by.
  DateTime at;

  /// The words of the latest Markdown link to it that aren't its address;
  /// null for none.
  String? title;

  /// The call it last went by in, as its line sums it up, as a command;
  /// null when that was a message.
  String? from;

  /// On your own machines: localhost and *.localhost, 127.0.0.0/8,
  /// 0.0.0.0, ::1, 10/8, 172.16/12, 192.168/16, *.local, and the
  /// tailnet's 100.64.0.0/10 and *.ts.net.
  bool local;

  /// Returns a shallow copy of this [ChatLink]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatLink copyWith({
    String? url,
    DateTime? at,
    String? title,
    String? from,
    bool? local,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatLink',
      'url': url,
      'at': at.toJson(),
      if (title != null) 'title': title,
      if (from != null) 'from': from,
      'local': local,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatLink',
      'url': url,
      'at': at.toJson(),
      if (title != null) 'title': title,
      if (from != null) 'from': from,
      'local': local,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatLinkImpl extends ChatLink {
  _ChatLinkImpl({
    required String url,
    required DateTime at,
    String? title,
    String? from,
    required bool local,
  }) : super._(
         url: url,
         at: at,
         title: title,
         from: from,
         local: local,
       );

  /// Returns a shallow copy of this [ChatLink]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatLink copyWith({
    String? url,
    DateTime? at,
    Object? title = _Undefined,
    Object? from = _Undefined,
    bool? local,
  }) {
    return ChatLink(
      url: url ?? this.url,
      at: at ?? this.at,
      title: title is String? ? title : this.title,
      from: from is String? ? from : this.from,
      local: local ?? this.local,
    );
  }
}
