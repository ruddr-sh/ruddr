import 'dart:io';

import '../agents/agent_program.dart';
import '../agents/ruled_box.dart';
import '../transcripts/adapter.dart' show leadingImagePlaceholders;

/// How Up takes Claude's queued messages back into its box (S57;
/// QueuePulls): Up pulls every queued prompt back into the input, one
/// `popAll` line each, and Ctrl+U and Backspace, in pairs, clear it line
/// by line, and do nothing on an empty box (S57's probes).
final class ClaudeQueuePull implements QueuePull {
  const ClaudeQueuePull();

  @override
  String? boxOn(String screen) => claudeBox(screen);

  @override
  List<String> keysFor(int lines) => [
    'up',
    for (var i = 0; i < lines; i++) ...['ctrl+u', 'backspace'],
  ];
}

/// How Claude may lose the Enter of a message typed into it: while it
/// pastes a big image (L103), or after a paste that holds a Bidi_Control
/// character (S335), which its program types none of
/// (ClaudeProgram.typable). Either way it holds the message in its box.
final class ClaudeLostEnter extends LostEnter {
  const ClaudeLostEnter()
    : super('Claude', claudeBox, pasted: '[Pasted text #');

  /// Whether `Pasting…` shows under its box, as it does while an image
  /// pastes (docs/probes/l103-probe.txt): below the box's closing rule,
  /// never in the box or the thread above it, which may quote it.
  @override
  bool pasting(String screen) {
    final lines = screen.split('\n');
    final rule = rulesIn(lines);
    if (rule.length < 2) return false;
    return lines.skip(rule.last + 1).any((line) => line.contains('Pasting…'));
  }

  /// `[Image #N]`, for each image, once its paste ends
  /// (docs/probes/l103-probe.txt).
  @override
  bool get marksImages => true;

  /// A whole path alone on its line (docs/probes/s72-probe.txt), that ends as
  /// one of the images it reads, of a file that's there.
  @override
  bool attaches(String line) {
    final path = line.trim();
    return _imagePath.hasMatch(path) && File(path).existsSync();
  }

  static final _imagePath = RegExp(
    r'^/.*\.(?:png|jpe?g|gif|webp)$',
    caseSensitive: false,
  );

  @override
  String? afterImages(String box) =>
      switch (leadingImagePlaceholders.matchAsPrefix(box)) {
        final marks? => box.substring(marks.end),
        null => null,
      };
}

/// Claude's hint in its empty box while messages are queued (2.1.322).
const _queueHint = 'Press up to edit queued messages';

/// The text in Claude's input box on [screen], as hc reads it (S57's
/// probe): the lines between the box's two rules, its `❯` and each line's
/// indent left out. Empty for an empty box, Claude's hint for its queue
/// included; null when the screen shows no box.
String? claudeBox(String screen) {
  final text = ruledBox(screen, pointer: '❯');
  return text == _queueHint ? '' : text;
}

/// Where Claude's input box is among [lines], its screen's ([ruledBoxIn]).
({int first, int end})? claudeBoxIn(List<String> lines) =>
    ruledBoxIn(lines, pointer: '❯');

/// The key that closes a panel or a menu of Claude's, among those its last line
/// names (S775's probe of 2.1.358): `←/→ to switch · esc to close`.
final _closes = RegExp(
  r'^esc to (?:close|cancel|clear|go back)$',
  caseSensitive: false,
);

/// Whether [screen] shows a panel or a menu of Claude's (S775), as `/config`,
/// `/status` and `/model` each open one in its box's place, its keys on the
/// screen's last line. Under its box that line may name a key too, as
/// `Continuing automatically at 7:30pm · Esc to cancel` while it waits for its
/// limit (S219), and it takes words then.
bool claudePanelOn(String screen) =>
    claudeBox(screen) == null &&
    namesPanelKeys(screen.trimRight().split('\n').last, closes: _closes);
