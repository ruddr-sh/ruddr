import 'dart:async';

import '../chats/chat_list.dart';
import '../decisions/ref_follow.dart';
import '../generated/protocol.dart';
import 'agent_machine.dart' show CompactWindows;
import 'agent_programs.dart';
import 'agent_service.dart';
import 'settings_file.dart';

/// Each agent's own settings, followed as their file is written, for what
/// they save that shows or acts at once:
/// - What it starts on with nothing named (S743), as a pick it saves for new
///   sessions, from any device or its terminal, moves it: the rows' list
///   tells each device ([ChatList.startsOnMoved]).
/// - The auto-compact windows (S596; docs/probes/s596-probe.md), for an agent
///   whose running session takes them only by its own command
///   (AgentProgram.windowCommand): Claude's, whose sessions read them as they
///   start and keep them. Each write tells its live chats' records
///   ([AgentService.windowsChanged]), which type the window for the model
///   each runs on at its rest where it's another than its session's, and the
///   rows ([ChatList.windowsChanged]), whose figure says the window each
///   session runs with.
final class SettingsFollow {
  SettingsFollow({
    required this.agents,
    required this.settings,
    this.list,
    this.every = const Duration(seconds: 5),
    this.settle = const Duration(milliseconds: 300),
    this.watch,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final AgentService agents;

  /// Each agent's own settings, by its kind, as the server reads them.
  final Map<AgentKind, AgentSettings> settings;

  /// The rows, which it tells; none where no list runs.
  final ChatList? list;

  /// How often a file whose folder can't be watched is read instead.
  final Duration every;

  /// How long its file stays still after a write before it's read.
  final Duration settle;

  /// What a folder is watched with: [Directory.watch]'s events, unless a
  /// test gives its own.
  final FolderWatch? watch;

  final void Function(String message) _log;
  final _follows = <RefFollow>[];

  /// The windows each agent's settings saved as they were last read: a
  /// write that changed none of them, as one of another setting's, tells
  /// nothing.
  final _read = <AgentKind, CompactWindows>{};

  /// Each agent's read, waiting for its file to be still.
  final _settles = <AgentKind, Timer>{};

  /// Follows each agent's file, telling its chats once as it starts, as the
  /// file may have been written since they last read it.
  Future<void> start() async {
    for (final MapEntry(key: kind, value: saved) in settings.entries) {
      final path = saved.path;
      if (path == null) continue;
      _follows.add(
        await RefFollow.file(
          path: path,
          every: every,
          moved: () => _settling(kind),
          failed: (error) => _log(
            'could not watch $path (${error.runtimeType}): '
            'it is read every ${every.inSeconds} s',
          ),
          watch: watch,
        ),
      );
    }
  }

  /// [kind]'s file was written: read once it's been still for [settle],
  /// so a write in several steps is read whole.
  void _settling(AgentKind kind) {
    _settles[kind]?.cancel();
    _settles[kind] = Timer(settle, () {
      _settles.remove(kind);
      _written(kind);
    });
  }

  /// [kind]'s settings may save another default now, or other windows: told
  /// where they do.
  void _written(AgentKind kind) {
    list?.startsOnMoved(kind);
    final saved = settings[kind];
    if (saved is! WindowSettings ||
        programOf(kind)?.windowCommand('auto') == null) {
      return;
    }
    final windows = saved.windows;
    if (windows == null || _read[kind] == windows) return;
    _read[kind] = windows;
    agents.windowsChanged(kind);
    list?.windowsChanged();
  }

  /// Follows them no more.
  Future<void> stop() async {
    for (final settle in _settles.values) {
      settle.cancel();
    }
    _settles.clear();
    for (final follow in _follows) {
      await follow.stop();
    }
    _follows.clear();
  }
}
