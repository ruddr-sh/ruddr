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

/// The lines of one of a version's code references, `[[path:lines]]` on a
/// line of its own (decisions.md, Embeds), as the file had them when its
/// block was written, read from the folder of the chat that wrote it. A
/// reference the server couldn't read there has none, and shows its path
/// and lines only.
abstract class DecisionCode
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionCode._({
    required this.block,
    required this.reference,
    required this.firstLine,
    required this.lines,
  });

  factory DecisionCode({
    required String block,
    required String reference,
    required int firstLine,
    required List<String> lines,
  }) = _DecisionCodeImpl;

  factory DecisionCode.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionCode(
      block: jsonSerialization['block'] as String,
      reference: jsonSerialization['reference'] as String,
      firstLine: jsonSerialization['firstLine'] as int,
      lines: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// Its block: `ctx` or an option's id.
  String block;

  /// The reference as written between the brackets, as
  /// `PROTOTYPES.md:113-116`.
  String reference;

  /// The number of its first line, from 1.
  int firstLine;

  /// Its lines, as the file had them, each without its line break; cut at
  /// the file's end.
  List<String> lines;

  /// Returns a shallow copy of this [DecisionCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionCode copyWith({
    String? block,
    String? reference,
    int? firstLine,
    List<String>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionCode',
      'block': block,
      'reference': reference,
      'firstLine': firstLine,
      'lines': lines.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionCode',
      'block': block,
      'reference': reference,
      'firstLine': firstLine,
      'lines': lines.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _DecisionCodeImpl extends DecisionCode {
  _DecisionCodeImpl({
    required String block,
    required String reference,
    required int firstLine,
    required List<String> lines,
  }) : super._(
         block: block,
         reference: reference,
         firstLine: firstLine,
         lines: lines,
       );

  /// Returns a shallow copy of this [DecisionCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionCode copyWith({
    String? block,
    String? reference,
    int? firstLine,
    List<String>? lines,
  }) {
    return DecisionCode(
      block: block ?? this.block,
      reference: reference ?? this.reference,
      firstLine: firstLine ?? this.firstLine,
      lines: lines ?? this.lines.map((e0) => e0).toList(),
    );
  }
}
