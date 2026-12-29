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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/agent_shortcut.dart' as _iuv4y889;

/// What a box lists for the agent that will read it (S230; shortcuts.md):
/// the skills `$` opens and the commands `/` opens, as that agent lists
/// them in that folder, in its role, each once, the commands its terminal
/// keeps left out; and, by name, the commands its terminal keeps, which a
/// message never takes, of which those whose pick the agent's card makes
/// ([card]: picker.md) open the card instead.
abstract class ChatShortcuts
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatShortcuts._({
    required this.agent,
    required this.skills,
    required this.commands,
    required this.kept,
    this.keptAlone,
    required this.card,
    this.askedAt,
  });

  factory ChatShortcuts({
    required _i36msw6e.AgentKind agent,
    required List<_iuv4y889.AgentShortcut> skills,
    required List<_iuv4y889.AgentShortcut> commands,
    required List<String> kept,
    List<String>? keptAlone,
    required List<String> card,
    DateTime? askedAt,
  }) = _ChatShortcutsImpl;

  factory ChatShortcuts.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatShortcuts(
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      skills: _iiuo4gst.Protocol().deserialize<List<_iuv4y889.AgentShortcut>>(
        jsonSerialization['skills'],
      ),
      commands: _iiuo4gst.Protocol().deserialize<List<_iuv4y889.AgentShortcut>>(
        jsonSerialization['commands'],
      ),
      kept: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['kept'],
      ),
      keptAlone: jsonSerialization['keptAlone'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['keptAlone'],
            ),
      card: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['card'],
      ),
      askedAt: jsonSerialization['askedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['askedAt']),
    );
  }

  _i36msw6e.AgentKind agent;

  List<_iuv4y889.AgentShortcut> skills;

  List<_iuv4y889.AgentShortcut> commands;

  /// The commands its terminal keeps, by name with no mark: those bound to
  /// its terminal, and those that ask for answers in it (p2 A). Typed
  /// whole, each says so where the list would open, and Send sends
  /// nothing.
  List<String> kept;

  /// The commands its terminal keeps typed alone, and runs with words after
  /// them, by name with no mark, as Codex's `goal` (S775): [commands] has
  /// them. Null from a server before S775.
  List<String>? keptAlone;

  /// Of [kept], those the agent's card does (`model`, `effort`): typed
  /// whole, they open the card.
  List<String> card;

  /// When the agent was asked for these, in the folder and the session
  /// they're for; null for an agent that can't list, whose lists are
  /// empty.
  DateTime? askedAt;

  /// Returns a shallow copy of this [ChatShortcuts]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatShortcuts copyWith({
    _i36msw6e.AgentKind? agent,
    List<_iuv4y889.AgentShortcut>? skills,
    List<_iuv4y889.AgentShortcut>? commands,
    List<String>? kept,
    List<String>? keptAlone = const _isc.$UndefinedList<String>(),
    List<String>? card,
    DateTime? askedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatShortcuts',
      'agent': agent.toJson(),
      'skills': skills.toJson(valueToJson: (v) => v.toJson()),
      'commands': commands.toJson(valueToJson: (v) => v.toJson()),
      'kept': kept.toJson(),
      if (keptAlone != null) 'keptAlone': keptAlone?.toJson(),
      'card': card.toJson(),
      if (askedAt != null) 'askedAt': askedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatShortcuts',
      'agent': agent.toJson(),
      'skills': skills.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commands': commands.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'kept': kept.toJson(),
      if (keptAlone != null) 'keptAlone': keptAlone?.toJson(),
      'card': card.toJson(),
      if (askedAt != null) 'askedAt': askedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatShortcutsImpl extends ChatShortcuts {
  _ChatShortcutsImpl({
    required _i36msw6e.AgentKind agent,
    required List<_iuv4y889.AgentShortcut> skills,
    required List<_iuv4y889.AgentShortcut> commands,
    required List<String> kept,
    List<String>? keptAlone,
    required List<String> card,
    DateTime? askedAt,
  }) : super._(
         agent: agent,
         skills: skills,
         commands: commands,
         kept: kept,
         keptAlone: keptAlone,
         card: card,
         askedAt: askedAt,
       );

  /// Returns a shallow copy of this [ChatShortcuts]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatShortcuts copyWith({
    _i36msw6e.AgentKind? agent,
    List<_iuv4y889.AgentShortcut>? skills,
    List<_iuv4y889.AgentShortcut>? commands,
    List<String>? kept,
    List<String>? keptAlone = const _isc.$UndefinedList<String>(),
    List<String>? card,
    DateTime? askedAt = const _isc.$UndefinedDateTime(),
  }) {
    return ChatShortcuts(
      agent: agent ?? this.agent,
      skills: skills ?? this.skills.map((e0) => e0.copyWith()).toList(),
      commands: commands ?? this.commands.map((e0) => e0.copyWith()).toList(),
      kept: kept ?? this.kept.map((e0) => e0).toList(),
      keptAlone: keptAlone is _isc.UndefinedSentinel
          ? this.keptAlone?.map((e0) => e0).toList()
          : keptAlone,
      card: card ?? this.card.map((e0) => e0).toList(),
      askedAt: askedAt is _isc.UndefinedSentinel ? this.askedAt : askedAt,
    );
  }
}
