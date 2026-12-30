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
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;

/// A change to a Markdown file you edited where you read it (S408;
/// docs.md, Read, Edit, Markdown): lines `from` to `to`, from 1, of the
/// text you edited, a page's version or a file in Files as you opened it,
/// whose place `lines` take: a block's lines, or a hunk of the whole
/// file's. One that only adds lines has `to` one less than `from`, its
/// lines going before line `from`; one that only takes lines out has no
/// `lines`.
@_isc.immutable
abstract class MarkdownChange
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const MarkdownChange._({
    required this.from,
    required this.to,
    required this.lines,
    this.was,
    this.at,
  });

  const factory MarkdownChange({
    required int from,
    required int to,
    required List<String> lines,
    List<String>? was,
    int? at,
  }) = _MarkdownChangeImpl;

  factory MarkdownChange.fromJson(Map<String, dynamic> jsonSerialization) {
    return MarkdownChange(
      from: jsonSerialization['from'] as int,
      to: jsonSerialization['to'] as int,
      lines: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['lines'],
      ),
      was: jsonSerialization['was'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['was'],
            ),
      at: jsonSerialization['at'] as int?,
    );
  }

  final int from;

  final int to;

  final List<String> lines;

  /// The lines it takes the place of, as the text you edited has them: the
  /// server's, in what it answers and keeps; null in what you send.
  final List<String>? was;

  /// Where its lines start in the file as saved, from 1: the server's, for
  /// one that saved; null otherwise.
  final int? at;

  /// Returns a shallow copy of this [MarkdownChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MarkdownChange copyWith({
    int? from,
    int? to,
    List<String>? lines,
    List<String>? was = const _isc.$UndefinedList<String>(),
    int? at,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is MarkdownChange &&
            (identical(
                  other.from,
                  from,
                ) ||
                other.from == from) &&
            (identical(
                  other.to,
                  to,
                ) ||
                other.to == to) &&
            const _iss.DeepCollectionEquality().equals(
              other.lines,
              lines,
            ) &&
            const _iss.DeepCollectionEquality().equals(
              other.was,
              was,
            ) &&
            (identical(
                  other.at,
                  at,
                ) ||
                other.at == at);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      from,
      to,
      const _iss.DeepCollectionEquality().hash(lines),
      const _iss.DeepCollectionEquality().hash(was),
      at,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MarkdownChange',
      'from': from,
      'to': to,
      'lines': lines.toJson(),
      if (was != null) 'was': was?.toJson(),
      if (at != null) 'at': at,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MarkdownChange',
      'from': from,
      'to': to,
      'lines': lines.toJson(),
      if (was != null) 'was': was?.toJson(),
      if (at != null) 'at': at,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MarkdownChangeImpl extends MarkdownChange {
  const _MarkdownChangeImpl({
    required int from,
    required int to,
    required List<String> lines,
    List<String>? was,
    int? at,
  }) : super._(
         from: from,
         to: to,
         lines: lines,
         was: was,
         at: at,
       );

  /// Returns a shallow copy of this [MarkdownChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MarkdownChange copyWith({
    int? from,
    int? to,
    List<String>? lines,
    List<String>? was = const _isc.$UndefinedList<String>(),
    Object? at = _Undefined,
  }) {
    return MarkdownChange(
      from: from ?? this.from,
      to: to ?? this.to,
      lines: lines ?? this.lines.map((e0) => e0).toList(),
      was: was is _isc.UndefinedSentinel
          ? this.was?.map((e0) => e0).toList()
          : was,
      at: at is int? ? at : this.at,
    );
  }
}
