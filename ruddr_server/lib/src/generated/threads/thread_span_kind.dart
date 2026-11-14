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
import 'package:serverpod/serverpod.dart' as _is;

/// What a thread's span holds (S94).
enum ThreadSpanKind implements _is.SerializableModel {
  /// The chat's message the thread started from (Reply in thread): it
  /// stays in the chat, and starts the thread's pages too.
  from,

  /// A message of yours in the thread that its agent took while it worked
  /// on something else: the thread's alone, and the turn it came in stays
  /// the chat's.
  message,

  /// A message of yours in the thread that started its agent's turn, and
  /// that turn, to its end or to your next message: the thread's alone.
  turn;

  static ThreadSpanKind fromJson(String name) {
    switch (name) {
      case 'from':
        return ThreadSpanKind.from;
      case 'message':
        return ThreadSpanKind.message;
      case 'turn':
        return ThreadSpanKind.turn;
      default:
        return ThreadSpanKind.message;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
