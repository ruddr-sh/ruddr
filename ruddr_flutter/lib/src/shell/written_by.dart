import 'package:flutter/widgets.dart';

import '../model/chat.dart';

/// The agent that wrote what a thread's piece under it draws (A458;
/// other-agents.md, *A chat moves to another agent*), as the thread reads
/// it from the lines that part a chat's agents ([writersOf]): what stands
/// above a move's line is the agent's it moved from, and a message of
/// yours there was read by that agent's marks and lists.
class WrittenBy extends InheritedWidget {
  const WrittenBy({super.key, required this.agent, required super.child});

  final AgentKind agent;

  /// The agent that wrote what [context] draws in a thread; none outside
  /// one, where the chat's own agent stands for it.
  static AgentKind? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WrittenBy>()?.agent;

  @override
  bool updateShouldNotify(WrittenBy oldWidget) => oldWidget.agent != agent;
}
