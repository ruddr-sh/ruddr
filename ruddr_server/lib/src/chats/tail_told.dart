import '../generated/protocol.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/entry.dart' show RunningCalls;

/// A live tail's events as an app's stream of it tells them (SPEC §12.4): a
/// chat's (ChatStreams), and a subagent's run's (S976; BackgroundViews). What
/// a tail tells beside a thread's lines and its turns' ends, its row or its own
/// stream says.
final class TailTold {
  /// [leavesOut] says which items it tells none of, as those a chat's own line
  /// stands for (S244, S549).
  TailTold({this._leavesOut});

  final bool Function(ChatItem item)? _leavesOut;

  /// The calls its app holds running, whose ends it tells in their place
  /// (S279), and no other's: those it told, and those its page draws.
  final _running = <String>{};

  /// Its app holds [items] too, a page's.
  void holds(Iterable<ChatItem> items) => _running.addAll([
    for (final item in items)
      if (RunningCalls.runs(item)) item.id,
  ]);

  /// [event] as the app gets it; null for one that tells it nothing.
  ChatEvent? of(TailEvent event) => switch (event) {
    // A run of tries' line stands for what each try draws (S244): its error
    // and Ruddr's resume stay out, as a limit's agent's error does (S549).
    // Then the calls it told that stopped.
    TailItems(
      :final items,
      :final removedIds,
      :final pulledIds,
      :final ended,
    ) =>
      switch (_shownOf(items, ended, removedIds)) {
        final shown
            when shown.isEmpty &&
                (items.isNotEmpty || ended.isNotEmpty) &&
                removedIds.isEmpty &&
                pulledIds.isEmpty =>
          null,
        final shown => ChatEvent(
          kind: ChatEventKind.items,
          items: shown,
          removedIds: removedIds,
          pulledIds: pulledIds,
        ),
      },
    TailTurnFinished(:final duration) => ChatEvent(
      kind: ChatEventKind.turnFinished,
      duration: duration,
    ),
    TailSwitched() => ChatEvent(kind: ChatEventKind.transcriptSwitched),
    // The rail's row tells the context, the window with it; the queue's moves
    // come as items; a turn that ended short, its row's interruption (S146);
    // an interrupt, its own line; a turn nothing typed, its notice's line and
    // the row's work; its agent's version, its record's (S147); its words for
    // what it does now, its row's status (S255); the server's typed note, its
    // record's proof (S296); the calls its open turn runs as it starts, its
    // row's (S279), whose ends it tells only of those it told.
    TailCallsRunning() ||
    TailTurnStarted() ||
    TailWords() ||
    TailTurnBegan() ||
    TailTurnFailed() ||
    TailTurnInterrupted() ||
    TailVersion() ||
    TailTitle() ||
    TailRunsOn() ||
    TailWindow() ||
    TailWrote() ||
    TailContext() ||
    TailDequeued() ||
    TailNoteIn() ||
    TailThreadSpan() ||
    TailLoopStop() => null,
  };

  /// [items] it tells, then the calls among [ended] it told running; those
  /// [removed] it holds no more.
  List<ChatItem> _shownOf(
    List<ChatItem> items,
    List<ChatItem> ended,
    List<String> removed,
  ) {
    final shown = [
      for (final item in items)
        if (!(_leavesOut?.call(item) ?? false)) item,
    ];
    holds(shown);
    _running.removeAll(removed);
    return [
      ...shown,
      for (final call in ended)
        if (_running.remove(call.id)) call,
    ];
  }
}
