import '../agents/agent_versions.dart';
import '../generated/protocol.dart' show AgentKind, MachineGap;
import 'grok_reader.dart';
import 'grok_sdk.dart';

/// Cursor's SDK on the server's own machine (S575): fetched where Grok is,
/// and said among what the machine lacks while it isn't here.
extension GrokSdkHere on GrokSdk {
  /// Fetches it once Grok is on this machine: now, where its [home] holds
  /// the Node its reader runs on; else once [versions] finds Grok's CLI, as
  /// when you install it later. A machine with no Grok fetches nothing.
  void follow(AgentVersions versions, {required String? home}) {
    if (home != null && GrokReader.nodeOf(home) != null) start();
    versions.whenFound((kind) async {
      if (kind == AgentKind.grok && versions.installed(kind) != null) start();
    });
  }

  /// What Grok's chats lack on this machine while it isn't here, and why, as
  /// the machine's list of what's missing says it; null with no Grok, or
  /// once it's here.
  MachineGap? get gap {
    if (!wanted || ready != null) return null;
    return MachineGap(
      what: 'cursor-sdk',
      words: switch (failure) {
        null =>
          'Grok\'s chats can\'t be read yet: Cursor\'s SDK, which reads them, '
              'is on its way from npm.',
        final failure =>
          'Grok\'s chats can\'t be read: Cursor\'s SDK, which reads them, '
              'didn\'t come from npm: $failure. Ruddr tries again automatically, '
              'and as soon as a Grok chat is read.',
      },
    );
  }
}
