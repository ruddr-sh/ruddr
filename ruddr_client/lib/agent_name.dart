/// What a chat's agent is named by, the same wherever the app or the server
/// names it, as an @ names it (mentions.md; threads.md, *An agent goes by
/// its name*; L454, L539): a member by its name in its team
/// ([memberName]), and any other chat by its own name ([chatName]), one
/// with members too, never by its role.
String agentNameOf({required String? memberName, required String chatName}) =>
    memberName ?? chatName;
