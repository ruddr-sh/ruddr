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

/// What step of a goal's or a loop's a line tells (S531; GoalLine).
enum GoalStep implements _isc.SerializableModel {
  /// You set it: your message, its words.
  started,

  /// Claude checked the goal as it would stop, and it isn't met yet: the
  /// turn it goes on with opens with it, with Claude's reason.
  notMet,

  /// A turn its agent started toward the goal by itself, as Grok's goal
  /// turns: it opens that turn.
  goalTurn,

  /// A loop fired: it opens the turn the firing starts, at its time, with
  /// the loop's words where its line names them.
  fired,

  /// The goal was paused: by you, with your `/goal pause` or your
  /// interrupt, or by its agent's program, as Grok after its rounds with
  /// no call.
  paused,

  /// You resumed the goal: your `/goal resume`, or your message.
  resumed,

  /// You cleared the goal.
  cleared,

  /// A loop stopped.
  stopped,

  /// Ruddr set the loop again with its words, on a resume, as Claude
  /// drops a loop at its own pace on a resume (S532; goals.md, A resume
  /// brings each back as it ran): Ruddr's line, never your message.
  setAgain,

  /// The goal is met: it closes it, with its checks, time and tokens
  /// where its agent tells them.
  met,
  unknown;

  static GoalStep fromJson(String name) {
    switch (name) {
      case 'started':
        return GoalStep.started;
      case 'notMet':
        return GoalStep.notMet;
      case 'goalTurn':
        return GoalStep.goalTurn;
      case 'fired':
        return GoalStep.fired;
      case 'paused':
        return GoalStep.paused;
      case 'resumed':
        return GoalStep.resumed;
      case 'cleared':
        return GoalStep.cleared;
      case 'stopped':
        return GoalStep.stopped;
      case 'setAgain':
        return GoalStep.setAgain;
      case 'met':
        return GoalStep.met;
      case 'unknown':
        return GoalStep.unknown;
      default:
        return GoalStep.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
