/// What a chat's agent is named by, the same wherever the app or the server
/// names it, as an @ names it (mentions.md; L454): `coordinator` for a chat
/// that has members, its name in its team for a member ([memberName]), and
/// any other chat's own name ([chatName]).
String agentNameOf({
  required bool hasMembers,
  required String? memberName,
  required String chatName,
}) => hasMembers ? 'coordinator' : memberName ?? chatName;
