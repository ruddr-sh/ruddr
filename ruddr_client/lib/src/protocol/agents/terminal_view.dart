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
import 'dart:typed_data' as _idt;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/terminal_view_kind.dart' as _ikdqh5bf;

/// What an app's view of a chat's live terminal tells the server, on
/// agents.sizedTerminal's stream (S228; terminal.md, Its size), and of a
/// sign-in's, on machine.signInSubscription's (S351): its size
/// first, as it opens, and again as it changes; how many bytes of the
/// output it has drawn, in all, as it draws them; and, from the view that
/// holds the keys, what it types (terminal/p2 A).
abstract class TerminalView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TerminalView._({
    required this.kind,
    this.drawn,
    this.cols,
    this.rows,
    this.bytes,
  });

  factory TerminalView({
    required _ikdqh5bf.TerminalViewKind kind,
    int? drawn,
    int? cols,
    int? rows,
    _idt.ByteData? bytes,
  }) = _TerminalViewImpl;

  factory TerminalView.fromJson(Map<String, dynamic> jsonSerialization) {
    return TerminalView(
      kind: _ikdqh5bf.TerminalViewKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      drawn: jsonSerialization['drawn'] as int?,
      cols: jsonSerialization['cols'] as int?,
      rows: jsonSerialization['rows'] as int?,
      bytes: jsonSerialization['bytes'] == null
          ? null
          : _isc.ByteDataJsonExtension.fromJson(jsonSerialization['bytes']),
    );
  }

  _ikdqh5bf.TerminalViewKind kind;

  /// drawn: how many bytes of the stream's output it has drawn, in all.
  int? drawn;

  /// size: its width and height in cells, at its font: the terminal is
  /// sized to the narrowest view open on it.
  int? cols;

  int? rows;

  /// input: the bytes it types into the terminal, as a terminal sends a
  /// key press or a paste, in the program's modes (terminal.md, Your keys
  /// reach the program as bytes).
  _idt.ByteData? bytes;

  /// Returns a shallow copy of this [TerminalView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TerminalView copyWith({
    _ikdqh5bf.TerminalViewKind? kind,
    int? drawn,
    int? cols,
    int? rows,
    _idt.ByteData? bytes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TerminalView',
      'kind': kind.toJson(),
      if (drawn != null) 'drawn': drawn,
      if (cols != null) 'cols': cols,
      if (rows != null) 'rows': rows,
      if (bytes != null) 'bytes': bytes?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TerminalView',
      'kind': kind.toJson(),
      if (drawn != null) 'drawn': drawn,
      if (cols != null) 'cols': cols,
      if (rows != null) 'rows': rows,
      if (bytes != null) 'bytes': bytes?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TerminalViewImpl extends TerminalView {
  _TerminalViewImpl({
    required _ikdqh5bf.TerminalViewKind kind,
    int? drawn,
    int? cols,
    int? rows,
    _idt.ByteData? bytes,
  }) : super._(
         kind: kind,
         drawn: drawn,
         cols: cols,
         rows: rows,
         bytes: bytes,
       );

  /// Returns a shallow copy of this [TerminalView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TerminalView copyWith({
    _ikdqh5bf.TerminalViewKind? kind,
    Object? drawn = _Undefined,
    Object? cols = _Undefined,
    Object? rows = _Undefined,
    Object? bytes = _Undefined,
  }) {
    return TerminalView(
      kind: kind ?? this.kind,
      drawn: drawn is int? ? drawn : this.drawn,
      cols: cols is int? ? cols : this.cols,
      rows: rows is int? ? rows : this.rows,
      bytes: bytes is _idt.ByteData? ? bytes : this.bytes?.clone(),
    );
  }
}
