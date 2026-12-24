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

/// Who took a step of a goal's or a loop's (S531; GoalLine.by,
/// ChatGoal.pausedBy), or of a routine's (S682; RoutineLine.by).
enum GoalActor implements _isc.SerializableModel {
  /// You: its command, typed in the box or in its terminal.
  you,

  /// Its agent, with a tool of its own: Grok's UpdateGoal, Claude's
  /// CronDelete or a ScheduleWakeup that stops its loop.
  agent,

  /// Its agent's program, on its own: Grok pausing a goal after three
  /// rounds without progress.
  program,
  unknown;

  static GoalActor fromJson(String name) {
    switch (name) {
      case 'you':
        return GoalActor.you;
      case 'agent':
        return GoalActor.agent;
      case 'program':
        return GoalActor.program;
      case 'unknown':
        return GoalActor.unknown;
      default:
        return GoalActor.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
