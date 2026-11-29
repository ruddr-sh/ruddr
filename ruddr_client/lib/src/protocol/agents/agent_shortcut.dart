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
import '../agents/shortcut_kind.dart' as _i1fqn0x0;
import '../agents/shortcut_source.dart' as _i8yu9mfi;

/// One skill or command a chat's agent lists (S230; shortcuts.md, Each
/// agent lists its own), as the agent answers it: its name, which the box
/// shows with no mark and the agent gets in its own form
/// ([ChatShortcuts.skillMark]), its description, the hint of what it
/// takes, and where it comes from.
abstract class AgentShortcut
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentShortcut._({
    required this.kind,
    required this.name,
    required this.description,
    this.hint,
    required this.source,
    this.plugin,
  });

  factory AgentShortcut({
    required _i1fqn0x0.ShortcutKind kind,
    required String name,
    required String description,
    String? hint,
    required _i8yu9mfi.ShortcutSource source,
    String? plugin,
  }) = _AgentShortcutImpl;

  factory AgentShortcut.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentShortcut(
      kind: _i1fqn0x0.ShortcutKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      name: jsonSerialization['name'] as String,
      description: jsonSerialization['description'] as String,
      hint: jsonSerialization['hint'] as String?,
      source: _i8yu9mfi.ShortcutSource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      plugin: jsonSerialization['plugin'] as String?,
    );
  }

  _i1fqn0x0.ShortcutKind kind;

  String name;

  String description;

  /// What it takes after its name, as the agent hints it (`[<target>]`);
  /// null for none.
  String? hint;

  _i8yu9mfi.ShortcutSource source;

  /// The plugin it comes from, as the agent names it; null for none or
  /// one it doesn't name.
  String? plugin;

  /// Returns a shallow copy of this [AgentShortcut]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentShortcut copyWith({
    _i1fqn0x0.ShortcutKind? kind,
    String? name,
    String? description,
    String? hint,
    _i8yu9mfi.ShortcutSource? source,
    String? plugin,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentShortcut',
      'kind': kind.toJson(),
      'name': name,
      'description': description,
      if (hint != null) 'hint': hint,
      'source': source.toJson(),
      if (plugin != null) 'plugin': plugin,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentShortcut',
      'kind': kind.toJson(),
      'name': name,
      'description': description,
      if (hint != null) 'hint': hint,
      'source': source.toJson(),
      if (plugin != null) 'plugin': plugin,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentShortcutImpl extends AgentShortcut {
  _AgentShortcutImpl({
    required _i1fqn0x0.ShortcutKind kind,
    required String name,
    required String description,
    String? hint,
    required _i8yu9mfi.ShortcutSource source,
    String? plugin,
  }) : super._(
         kind: kind,
         name: name,
         description: description,
         hint: hint,
         source: source,
         plugin: plugin,
       );

  /// Returns a shallow copy of this [AgentShortcut]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentShortcut copyWith({
    _i1fqn0x0.ShortcutKind? kind,
    String? name,
    String? description,
    Object? hint = _Undefined,
    _i8yu9mfi.ShortcutSource? source,
    Object? plugin = _Undefined,
  }) {
    return AgentShortcut(
      kind: kind ?? this.kind,
      name: name ?? this.name,
      description: description ?? this.description,
      hint: hint is String? ? hint : this.hint,
      source: source ?? this.source,
      plugin: plugin is String? ? plugin : this.plugin,
    );
  }
}
