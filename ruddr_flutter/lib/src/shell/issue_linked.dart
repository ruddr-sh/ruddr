import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../model/project.dart' show ProjectId;
import 'new_chat.dart' show newChatProvider;
import 'open_chat.dart';
import 'rail_state.dart' show openPageProvider;

/// The issue an agent's link opened over the chat it wrote it in, on the
/// phone: that [chat], its project, its number and the repository it's an
/// issue of.
typedef IssueLinked = ({
  ChatId chat,
  ProjectId project,
  int number,
  String repository,
});

/// The issue an agent's link last opened over its chat, on the phone; null
/// while none is. It goes as a chat opens, the one under it too, or none
/// does ([OpenChat]), which so can't be watched here; as the project reads
/// another repository (A493), whose issue of that number is another; and as
/// the window takes the desktop's frame, which has no such screen. Where it
/// shows, [issueOverChatProvider] says.
final issueLinkedProvider = NotifierProvider<IssueLinkedShown, IssueLinked?>(
  IssueLinkedShown.new,
);

class IssueLinkedShown extends Notifier<IssueLinked?> {
  /// What its project reads, followed while it's open.
  ProviderSubscription<String?>? _reads;

  @override
  IssueLinked? build() => null;

  void open(IssueLinked issue) {
    _reads?.close();
    _reads = ref.listen(projectGitHubProvider(issue.project), (_, reads) {
      if (reads != issue.repository) back();
    });
    state = issue;
  }

  /// Back to the chat under it, where it was.
  void back() {
    _reads?.close();
    _reads = null;
    state = null;
  }
}

/// That issue while it shows over its chat, with no new chat or project's
/// view in the chat's place: what opens from it then opens over it, and
/// goes back to it.
final issueOverChatProvider = Provider<IssueLinked?>((ref) {
  final linked = ref.watch(issueLinkedProvider);
  return linked != null &&
          ref.watch(openChatIdProvider) == linked.chat &&
          ref.watch(newChatProvider) == null &&
          ref.watch(openPageProvider) == null
      ? linked
      : null;
});
