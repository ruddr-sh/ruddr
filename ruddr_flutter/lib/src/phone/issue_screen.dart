import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import '../shell/issue_view.dart';
import '../shell/phone_line.dart';

/// An issue on its own screen (A473; github.md, *Issues on the phone*;
/// design page 120), over what opened it, its project's list, a pull
/// request's badge or the chat whose agent linked it, which stands under it
/// as you left it: the desktop's view of it ([IssueView]), which frames
/// itself for the phone. ← goes back to what's under it.
class IssueScreen extends ConsumerWidget {
  const IssueScreen({
    super.key,
    required this.project,
    required this.opened,
    required this.onBack,
  });

  final Project project;

  /// How it opened in its project's view; null for one the side panel holds
  /// beside its chat, in a desktop's window narrowed since, whose threads
  /// stand as the panel keeps them (A752).
  final IssueOpened? opened;

  /// Closes it, as ← does.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = opened == null
        ? ref.panelHere((panel) => panel.issueShown)
        : null;
    return IssueView(
      project: project,
      opened: opened ?? held!.opened,
      held: held,
      onBack: onBack,
    );
  }
}
