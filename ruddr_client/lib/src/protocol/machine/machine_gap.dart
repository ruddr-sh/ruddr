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
import '../agents/agent_kind.dart' as _i36msw6e;

/// Something this machine lacks (S137; platform.md, What every machine
/// needs), with what that turns off: what the server couldn't find at its
/// start, a tool, your login shell or what its settings file names; or
/// Cursor's SDK while it isn't here, on a machine with Grok (S575).
abstract class MachineGap
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineGap._({
    required this.what,
    required this.words,
    this.agent,
  });

  factory MachineGap({
    required String what,
    required String words,
    _i36msw6e.AgentKind? agent,
  }) = _MachineGapImpl;

  factory MachineGap.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineGap(
      what: jsonSerialization['what'] as String,
      words: jsonSerialization['words'] as String,
      agent: jsonSerialization['agent'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['agent'] as String),
            ),
    );
  }

  /// What it couldn't find: a tool's name, such as `gh` or `chromium`,
  /// `shell` for your login shell, `settings` for its settings file, or
  /// `cursor-sdk` for the SDK that reads Grok's chats.
  String what;

  /// What that turns off and why, in words, such as "Reviews of pull
  /// requests can't read GitHub: there's no gh on your login shell's PATH
  /// or in the usual places. Install it, or name it in settings.yaml."
  String words;

  /// The agent whose own program [what] is (S580), as `agy` is
  /// Antigravity's; null for the server's own tools, the shell, the
  /// settings, the CLI and a language's server, and from a server before
  /// S580.
  _i36msw6e.AgentKind? agent;

  /// Returns a shallow copy of this [MachineGap]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineGap copyWith({
    String? what,
    String? words,
    _i36msw6e.AgentKind? agent,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineGap',
      'what': what,
      'words': words,
      if (agent != null) 'agent': agent?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineGap',
      'what': what,
      'words': words,
      if (agent != null) 'agent': agent?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MachineGapImpl extends MachineGap {
  _MachineGapImpl({
    required String what,
    required String words,
    _i36msw6e.AgentKind? agent,
  }) : super._(
         what: what,
         words: words,
         agent: agent,
       );

  /// Returns a shallow copy of this [MachineGap]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineGap copyWith({
    String? what,
    String? words,
    Object? agent = _Undefined,
  }) {
    return MachineGap(
      what: what ?? this.what,
      words: words ?? this.words,
      agent: agent is _i36msw6e.AgentKind? ? agent : this.agent,
    );
  }
}
