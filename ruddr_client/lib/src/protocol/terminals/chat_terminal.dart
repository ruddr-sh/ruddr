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

/// A terminal of yours, started from a chat (S378; terminal.md, *A chat's
/// own terminals*, terminal/p5 D, p7 B, p8 A): a login shell in hc, its
/// team's, listed with what hc reports of it alone. It's never an agent.
abstract class ChatTerminal
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatTerminal._({
    required this.address,
    required this.chatId,
    required this.name,
    required this.running,
    required this.startedAt,
    this.endedAt,
    this.seenAt,
    this.printing,
    this.printedAt,
    this.unseen,
  });

  factory ChatTerminal({
    required String address,
    required int chatId,
    required String name,
    required bool running,
    required DateTime startedAt,
    DateTime? endedAt,
    DateTime? seenAt,
    bool? printing,
    DateTime? printedAt,
    bool? unseen,
  }) = _ChatTerminalImpl;

  factory ChatTerminal.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatTerminal(
      address: jsonSerialization['address'] as String,
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String,
      running: _isc.BoolJsonExtension.fromJson(jsonSerialization['running']),
      startedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['startedAt'],
      ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      printing: jsonSerialization['printing'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['printing']),
      printedAt: jsonSerialization['printedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['printedAt']),
      unseen: jsonSerialization['unseen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['unseen']),
    );
  }

  /// Its address in hc, as `t7`: its id, for its view and its ×.
  String address;

  /// The team's chat it's listed under: the coordinator's, whichever of
  /// the team's chats started it, and the one whose folder it started in.
  int chatId;

  /// What runs in it: its title, as hc reports it, else its command.
  String name;

  /// Whether its shell still runs. One that ended stays listed, its last
  /// screen kept, until its × closes it.
  bool running;

  /// When hc started it.
  DateTime startedAt;

  /// When its shell ended, as hc reports it; null while it runs.
  DateTime? endedAt;

  /// When you last looked at it, on any device: the server's clock as
  /// its view last opened or closed; null for never.
  DateTime? seenAt;

  /// Whether it's printing now, as the server's watch of its output sees
  /// it (S393; hc's `terminal.wait`): from a print until it printed
  /// nothing for a few seconds. False once its shell ended, and after a
  /// restart until it prints again; null from a server before S393.
  bool? printing;

  /// When it last printed, as the server's watch of its output saw it:
  /// as it started printing, then as it turned quiet. Kept in hc, so it
  /// stands across a restart until it prints again, what it printed while
  /// no server watched it unseen; null when no server saw it print.
  DateTime? printedAt;

  /// Whether it printed since you last looked at it: [printedAt] after
  /// [seenAt], or ever printed when never looked at, while no view is open
  /// on it, as one open is you looking. Its tab's dot, its chat's door's,
  /// and its project's Terminals' (terminal/p5 D, p8 A); null from a
  /// server before S393.
  bool? unseen;

  /// Returns a shallow copy of this [ChatTerminal]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatTerminal copyWith({
    String? address,
    int? chatId,
    String? name,
    bool? running,
    DateTime? startedAt,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    bool? printing,
    DateTime? printedAt = const _isc.$UndefinedDateTime(),
    bool? unseen,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatTerminal',
      'address': address,
      'chatId': chatId,
      'name': name,
      'running': running,
      'startedAt': startedAt.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (printing != null) 'printing': printing,
      if (printedAt != null) 'printedAt': printedAt?.toJson(),
      if (unseen != null) 'unseen': unseen,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatTerminal',
      'address': address,
      'chatId': chatId,
      'name': name,
      'running': running,
      'startedAt': startedAt.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (printing != null) 'printing': printing,
      if (printedAt != null) 'printedAt': printedAt?.toJson(),
      if (unseen != null) 'unseen': unseen,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatTerminalImpl extends ChatTerminal {
  _ChatTerminalImpl({
    required String address,
    required int chatId,
    required String name,
    required bool running,
    required DateTime startedAt,
    DateTime? endedAt,
    DateTime? seenAt,
    bool? printing,
    DateTime? printedAt,
    bool? unseen,
  }) : super._(
         address: address,
         chatId: chatId,
         name: name,
         running: running,
         startedAt: startedAt,
         endedAt: endedAt,
         seenAt: seenAt,
         printing: printing,
         printedAt: printedAt,
         unseen: unseen,
       );

  /// Returns a shallow copy of this [ChatTerminal]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatTerminal copyWith({
    String? address,
    int? chatId,
    String? name,
    bool? running,
    DateTime? startedAt,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    Object? printing = _Undefined,
    DateTime? printedAt = const _isc.$UndefinedDateTime(),
    Object? unseen = _Undefined,
  }) {
    return ChatTerminal(
      address: address ?? this.address,
      chatId: chatId ?? this.chatId,
      name: name ?? this.name,
      running: running ?? this.running,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      printing: printing is bool? ? printing : this.printing,
      printedAt: printedAt is _isc.UndefinedSentinel
          ? this.printedAt
          : printedAt,
      unseen: unseen is bool? ? unseen : this.unseen,
    );
  }
}
