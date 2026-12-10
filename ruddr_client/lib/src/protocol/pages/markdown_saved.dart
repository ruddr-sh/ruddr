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
import '../pages/markdown_change.dart' as _i721k7ri;

/// What a save of your changes to a Markdown file did (S408; docs.md,
/// Read, Edit, Markdown): the page's version it wrote, null for a file in
/// Files, which has none, or when none saved; the changes that saved, and
/// those that didn't, whose lines its agent changed since the text you
/// edited (docs.md, Build notes): nothing is overwritten.
abstract class MarkdownSaved
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MarkdownSaved._({
    this.version,
    required this.saved,
    required this.refused,
  });

  factory MarkdownSaved({
    int? version,
    required List<_i721k7ri.MarkdownChange> saved,
    required List<_i721k7ri.MarkdownChange> refused,
  }) = _MarkdownSavedImpl;

  factory MarkdownSaved.fromJson(Map<String, dynamic> jsonSerialization) {
    return MarkdownSaved(
      version: jsonSerialization['version'] as int?,
      saved: _iiuo4gst.Protocol().deserialize<List<_i721k7ri.MarkdownChange>>(
        jsonSerialization['saved'],
      ),
      refused: _iiuo4gst.Protocol().deserialize<List<_i721k7ri.MarkdownChange>>(
        jsonSerialization['refused'],
      ),
    );
  }

  int? version;

  List<_i721k7ri.MarkdownChange> saved;

  List<_i721k7ri.MarkdownChange> refused;

  /// Returns a shallow copy of this [MarkdownSaved]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MarkdownSaved copyWith({
    int? version,
    List<_i721k7ri.MarkdownChange>? saved,
    List<_i721k7ri.MarkdownChange>? refused,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MarkdownSaved',
      if (version != null) 'version': version,
      'saved': saved.toJson(valueToJson: (v) => v.toJson()),
      'refused': refused.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MarkdownSaved',
      if (version != null) 'version': version,
      'saved': saved.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'refused': refused.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MarkdownSavedImpl extends MarkdownSaved {
  _MarkdownSavedImpl({
    int? version,
    required List<_i721k7ri.MarkdownChange> saved,
    required List<_i721k7ri.MarkdownChange> refused,
  }) : super._(
         version: version,
         saved: saved,
         refused: refused,
       );

  /// Returns a shallow copy of this [MarkdownSaved]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MarkdownSaved copyWith({
    Object? version = _Undefined,
    List<_i721k7ri.MarkdownChange>? saved,
    List<_i721k7ri.MarkdownChange>? refused,
  }) {
    return MarkdownSaved(
      version: version is int? ? version : this.version,
      saved: saved ?? this.saved.map((e0) => e0.copyWith()).toList(),
      refused: refused ?? this.refused.map((e0) => e0.copyWith()).toList(),
    );
  }
}
