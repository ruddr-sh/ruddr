import 'package:ruddr_server/src/generated/protocol.dart';

/// What the server refuses [call] with; null for one it answers.
Future<AgentException?> refusalOf(Future<Object?> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (refusal) {
    return refusal;
  }
}
