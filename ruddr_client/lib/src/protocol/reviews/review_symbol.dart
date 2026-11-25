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
import '../reviews/review_symbol.dart' as _it52n749;

/// A symbol a file's code declares (S198; review.md, Round 4, The code),
/// as its language's server reads it (`textDocument/documentSymbol`),
/// with those it holds: the tree the path bar names the symbols around
/// the cursor from, and the scopes kept over the code's top line.
abstract class ReviewSymbol
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewSymbol._({
    required this.name,
    required this.kind,
    required this.line,
    required this.start,
    required this.endLine,
    required this.end,
    required this.nameLine,
    required this.nameStart,
    required this.nameLength,
    required this.children,
  });

  factory ReviewSymbol({
    required String name,
    required int kind,
    required int line,
    required int start,
    required int endLine,
    required int end,
    required int nameLine,
    required int nameStart,
    required int nameLength,
    required List<_it52n749.ReviewSymbol> children,
  }) = _ReviewSymbolImpl;

  factory ReviewSymbol.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewSymbol(
      name: jsonSerialization['name'] as String,
      kind: jsonSerialization['kind'] as int,
      line: jsonSerialization['line'] as int,
      start: jsonSerialization['start'] as int,
      endLine: jsonSerialization['endLine'] as int,
      end: jsonSerialization['end'] as int,
      nameLine: jsonSerialization['nameLine'] as int,
      nameStart: jsonSerialization['nameStart'] as int,
      nameLength: jsonSerialization['nameLength'] as int,
      children: _iiuo4gst.Protocol().deserialize<List<_it52n749.ReviewSymbol>>(
        jsonSerialization['children'],
      ),
    );
  }

  String name;

  /// Its kind, as LSP numbers them: 5 a class, 6 a method, 10 an enum,
  /// 11 an interface, 12 a function, 23 a struct…
  int kind;

  /// Its whole span, the lines opening and closing its scope included:
  /// its first line and its last, from 1, as [ReviewToken.line] counts
  /// them, and where it starts on its first and ends on its last, in
  /// UTF-16 code units.
  int line;

  int start;

  int endLine;

  int end;

  /// Its name's span, where a symbol goes to: its line, from 1, where it
  /// starts and how long it is, as a token's.
  int nameLine;

  int nameStart;

  int nameLength;

  /// The symbols it holds, in the file's order.
  List<_it52n749.ReviewSymbol> children;

  /// Returns a shallow copy of this [ReviewSymbol]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewSymbol copyWith({
    String? name,
    int? kind,
    int? line,
    int? start,
    int? endLine,
    int? end,
    int? nameLine,
    int? nameStart,
    int? nameLength,
    List<_it52n749.ReviewSymbol>? children,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewSymbol',
      'name': name,
      'kind': kind,
      'line': line,
      'start': start,
      'endLine': endLine,
      'end': end,
      'nameLine': nameLine,
      'nameStart': nameStart,
      'nameLength': nameLength,
      'children': children.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewSymbol',
      'name': name,
      'kind': kind,
      'line': line,
      'start': start,
      'endLine': endLine,
      'end': end,
      'nameLine': nameLine,
      'nameStart': nameStart,
      'nameLength': nameLength,
      'children': children.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewSymbolImpl extends ReviewSymbol {
  _ReviewSymbolImpl({
    required String name,
    required int kind,
    required int line,
    required int start,
    required int endLine,
    required int end,
    required int nameLine,
    required int nameStart,
    required int nameLength,
    required List<_it52n749.ReviewSymbol> children,
  }) : super._(
         name: name,
         kind: kind,
         line: line,
         start: start,
         endLine: endLine,
         end: end,
         nameLine: nameLine,
         nameStart: nameStart,
         nameLength: nameLength,
         children: children,
       );

  /// Returns a shallow copy of this [ReviewSymbol]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewSymbol copyWith({
    String? name,
    int? kind,
    int? line,
    int? start,
    int? endLine,
    int? end,
    int? nameLine,
    int? nameStart,
    int? nameLength,
    List<_it52n749.ReviewSymbol>? children,
  }) {
    return ReviewSymbol(
      name: name ?? this.name,
      kind: kind ?? this.kind,
      line: line ?? this.line,
      start: start ?? this.start,
      endLine: endLine ?? this.endLine,
      end: end ?? this.end,
      nameLine: nameLine ?? this.nameLine,
      nameStart: nameStart ?? this.nameStart,
      nameLength: nameLength ?? this.nameLength,
      children: children ?? this.children.map((e0) => e0.copyWith()).toList(),
    );
  }
}
