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

/// A text the app draws for a chat, as it asks which of its words name
/// files (S741; files.named): a message, a thread's, a note on a page, a
/// decision's words.
abstract class NamedText
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NamedText._({
    required this.words,
    required this.at,
  });

  factory NamedText({
    required List<String> words,
    required DateTime at,
  }) = _NamedTextImpl;

  factory NamedText.fromJson(Map<String, dynamic> jsonSerialization) {
    return NamedText(
      words: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['words'],
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Its words that may name a file: each code mark's, and each link's
  /// address, as its Markdown holds them.
  List<String> words;

  /// When it was written: what its chat's agent was at by then says which
  /// file it means.
  DateTime at;

  /// Returns a shallow copy of this [NamedText]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NamedText copyWith({
    List<String>? words,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NamedText',
      'words': words.toJson(),
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NamedText',
      'words': words.toJson(),
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _NamedTextImpl extends NamedText {
  _NamedTextImpl({
    required List<String> words,
    required DateTime at,
  }) : super._(
         words: words,
         at: at,
       );

  /// Returns a shallow copy of this [NamedText]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NamedText copyWith({
    List<String>? words,
    DateTime? at,
  }) {
    return NamedText(
      words: words ?? this.words.map((e0) => e0).toList(),
      at: at ?? this.at,
    );
  }
}
