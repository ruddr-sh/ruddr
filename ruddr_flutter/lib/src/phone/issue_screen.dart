import 'package:flutter/widgets.dart';

import '../model/project.dart';
import '../shell/issue_view.dart';

/// An issue on its own screen (A473; github.md, *Issues on the phone*;
/// design page 120), over what opened it, its project's list, a pull
/// request's badge or the chat whose agent linked it, which stands under it
/// as you left it: the desktop's view of it ([IssueView]), which frames
/// itself for the phone. ← goes back to what's under it.
class IssueScreen extends StatelessWidget {
  const IssueScreen({
    super.key,
    required this.project,
    required this.opened,
    required this.onBack,
  });

  final Project project;
  final IssueOpened opened;

  /// Closes it, as ← does.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) =>
      IssueView(project: project, opened: opened, onBack: onBack);
}
