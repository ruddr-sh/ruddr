import 'dart:convert' show utf8;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderParagraph;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart';
import '../model/log_text.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/follows_foot.dart';
import '../widgets/panel_box.dart';
import '../widgets/scrolled_in.dart';
import 'chat_draws.dart';
import 'on_its_way.dart';
import 'read_selection.dart';
import 'run_now_line.dart' show runEndingLabel;
import 'time.dart';

// What a command that runs under a chat's agent shows as it unfolds in the list of
// what runs there, In the background (A810; chat.md, *What runs under its agent*):
// the command itself, and what it printed so far.

/// A command a chat's agent left running, as the list has it while it's unfolded.
final commandRunProvider = StreamProvider.autoDispose.family<CommandRun, RunOf>(
  (ref, run) => ref.watch(backendProvider).watchCommandRun(run.chat, run.id),
  retry: (_, _) => null,
);

/// What stands for what a command printed while there is none of it to show, its
/// agent [named] so.
String nothingPrintedLabel(CommandRun command, {required String named}) =>
    switch (command.record) {
      RunRecord.atItsEnd when command.end == null => 'Shown once it ends',
      RunRecord.unread => "Ruddr can't read what $named's commands print yet",
      RunRecord.gone => "What it printed isn't kept any more",
      _ => command.end == null ? 'Nothing printed yet' : 'It printed nothing',
    };

/// The command [run] as it unfolds under its row in the list (A810): the command
/// itself, where its agent tells it, and what it printed, whose foot it follows as a
/// terminal does, until you scroll up. Past [_most] lines, that scrolls in a box of
/// its own. What you read there stands still as it prints on, and To the latest
/// brings the newest ([CommandRun.shownOver]). It unfolds again at the line you
/// read ([_PrintedSpot]).
class CommandRunShows extends HookConsumerWidget {
  const CommandRunShows({super.key, required this.run});

  final RunOf run;

  /// How many lines of what it printed show at once.
  static const _most = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(commandRunProvider(run));
    final left = ref.watch(_commandsLeftProvider);
    final spot = useMemoized(() => _PrintedSpot(left, run), [run]);
    // The one text it holds, the last it took.
    final held = useRef<CommandRun?>(null);
    final command = held.value = read.value?.shownOver(
      held.value,
      atFoot: spot.atFoot,
    );
    final back = useState(0);
    final agent = useDrawn(ref, drawnOf(run.chat, (chat) => (kind: chat.kind)));
    return ReadSelection(
      chat: run.chat,
      child: WaitsFor(
        wait: command == null ? commandWait(ref, run, read) : null,
        chat: run.chat,
        expand: false,
        // Its row has waited already, before it unfolded.
        atOnce: true,
        builder: (context) {
          final CommandRun(:of, :printed, :from) = command!;
          final itself =
              command.command ?? (of.code ?? false ? of.words : null);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              if (itself != null)
                Semantics(
                  container: true,
                  label: 'Its command',
                  child: Text(itself.trimRight(), style: codeStyle(context)),
                ),
              Semantics(
                container: true,
                label: 'What it printed',
                child: printed.isEmpty
                    ? Text(
                        nothingPrintedLabel(
                          command,
                          named: agent == null
                              ? ''
                              : ref.watch(agentProvider(agent.kind)).name,
                        ),
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: Palette.of(context).ink3,
                        ),
                      )
                    : PanelBox(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight:
                                _most *
                                    TextSize.line(
                                      context,
                                      codeStyle(context).fontSize!,
                                      height: codeStyle(context).height!,
                                    ) +
                                _Printed.room.vertical,
                          ),
                          child: ScrolledIn(
                            view: ScrolledView.thread,
                            child: FollowsFoot(
                              opensAtFoot: true,
                              spot: spot,
                              // Back at its foot, it takes the newest.
                              onAway: (_) => back.value++,
                              entries: from + printed.length,
                              padding: _Printed.room,
                              child: _Printed(command, spot: spot),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The type of the command and of what it printed, set as code (page 150's
  /// `.code`), whose lines break where the room ends.
  static TextStyle codeStyle(BuildContext context) => TextStyle(
    fontFamily: Fonts.mono,
    fontSize: 12,
    height: 1.6,
    color: Palette.of(context).ink,
  );
}

/// What stands for the command [run] while [read] has none of it: that it's read,
/// or that it couldn't be, with what reads it again.
ViewWait commandWait(WidgetRef ref, RunOf run, AsyncValue<CommandRun> read) =>
    switch (read) {
      AsyncError(:final error) => ViewFailed.of(
        "Couldn't read the command",
        error,
        again: () => ref.invalidate(commandRunProvider(run)),
      ),
      _ => const ViewReading('Reading the command'),
    };

/// How the command ended whose [end] this is, and when, under its name in the list,
/// in red where it failed.
class CommandEnded extends StatelessWidget {
  const CommandEnded(this.end, {super.key, required this.style});

  final RunEnd end;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final RunEnd(:how, :at, :exitCode) = end;
    final failed = how == RunEnding.failed;
    return Row(
      children: [
        Flexible(
          child: Text(
            [
              runEndingLabel(end),
              if (failed && exitCode != null) 'exit code $exitCode',
            ].join(', '),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: failed
                ? style.copyWith(color: Palette.of(context).negative)
                : style,
          ),
        ),
        if (at != null)
          Stamp(
            at,
            says: (at, now, hours) =>
                ' · ${sameDay(at, now) ? 'at ' : ''}'
                '${sinceTimeLabel(at, now, hours)}',
            style: style,
            maxLines: 1,
          ),
      ],
    );
  }
}

/// Some of the lines a command printed, as they're drawn together: their [text],
/// where in it each [starts], and the byte of all it printed that each begins at.
typedef _Stretch = ({String text, List<int> starts, List<int> bytes});

/// What [command] printed, set as code: each line as a terminal leaves it
/// ([logTextOf]), and … over them where it printed more before. They're drawn a
/// stretch at a time, a new one from the first line past each [_bytes] of all it
/// printed: whatever comes at its foot, or goes from its head, lays out none of
/// the others again.
class _Printed extends StatefulWidget {
  const _Printed(this.command, {required this.spot});

  final CommandRun command;
  final _PrintedSpot spot;

  static const _bytes = 4096;

  /// The room around it in its box.
  static const room = EdgeInsets.fromLTRB(13, 11, 13, 12);

  static List<_Stretch> _stretchesOf(CommandRun command) {
    final stretches = <_Stretch>[];
    final text = StringBuffer();
    var starts = <int>[];
    var bytes = <int>[];
    void ends() {
      if (starts.isEmpty) return;
      stretches.add((text: text.toString(), starts: starts, bytes: bytes));
      text.clear();
      starts = [];
      bytes = [];
    }

    var byte = command.from;
    for (final line in command.printed.trimRight().split('\n')) {
      if (starts.isNotEmpty) {
        if (byte ~/ _bytes != bytes.first ~/ _bytes) {
          ends();
        } else {
          text.write('\n');
        }
      }
      starts.add(text.length);
      bytes.add(byte);
      text.write(logTextOf(line).text);
      byte += utf8.encode(line).length + 1;
    }
    ends();
    return stretches;
  }

  @override
  State<_Printed> createState() => _PrintedState();
}

class _PrintedState extends State<_Printed> {
  late List<_Stretch> _stretches;

  /// Each stretch's own, by the byte it begins at, which it keeps its text's
  /// layout by.
  final _keys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    widget.spot._drawn = this;
    _cuts();
  }

  @override
  void didUpdateWidget(_Printed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spot != oldWidget.spot) {
      oldWidget.spot._drawn = null;
      widget.spot._drawn = this;
    }
    if (widget.command.from != oldWidget.command.from ||
        widget.command.printed != oldWidget.command.printed) {
      _cuts();
    }
  }

  void _cuts() {
    _stretches = _Printed._stretchesOf(widget.command);
    final begins = {for (final stretch in _stretches) stretch.bytes.first};
    _keys.removeWhere((byte, _) => !begins.contains(byte));
  }

  @override
  void dispose() {
    widget.spot._drawn = null;
    super.dispose();
  }

  /// How far down its scroll the line that holds [byte] stands; its oldest line
  /// where that's gone. Null before it's laid out.
  double? topOf(int byte) {
    final stretch =
        _stretches.reversed
            .where((stretch) => stretch.bytes.first <= byte)
            .firstOrNull ??
        _stretches.first;
    final text = _textOf(stretch);
    if (text == null) return null;
    final begins = TextPosition(
      offset: stretch.starts[_lineOf(stretch.bytes, byte)],
    );
    return _downTo(text, text.getOffsetForCaret(begins, Rect.zero).dy);
  }

  /// The byte that the line begins at that stands [at] down its scroll; null for
  /// what stands over them all.
  int? byteAt(double at) {
    for (final stretch in _stretches.reversed) {
      final text = _textOf(stretch);
      if (text == null) return null;
      // A line's top counts as its own, wherever its pixel was rounded to.
      final down = at + .5 - _downTo(text, 0);
      if (down < 0) continue;
      final letter = text.getPositionForOffset(Offset(0, down)).offset;
      return stretch.bytes[_lineOf(stretch.starts, letter)];
    }
    return null;
  }

  /// Which line of a stretch holds [at], of where each of its lines [begin]; its
  /// first where none does.
  static int _lineOf(List<int> begin, int at) {
    final after = begin.indexWhere((each) => each > at);
    return switch (after) {
      -1 => begin.length - 1,
      0 => 0,
      _ => after - 1,
    };
  }

  /// How far down its scroll what stands [down] in [text] does.
  static double _downTo(RenderParagraph text, double down) =>
      RenderAbstractViewport.of(
        text,
      ).getOffsetToReveal(text, 0, rect: Rect.fromLTWH(0, down, 0, 0)).offset;

  RenderParagraph? _textOf(_Stretch stretch) {
    RenderParagraph? found;
    void visit(RenderObject object) {
      if (object is RenderParagraph) {
        found = object;
      } else {
        object.visitChildren(visit);
      }
    }

    final box = _keys[stretch.bytes.first]?.currentContext?.findRenderObject();
    if (box != null) visit(box);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final style = CommandRunShows.codeStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.command.cut) Text('…', style: style),
        for (final stretch in _stretches)
          Text(
            key: _keys[stretch.bytes.first] ??= GlobalKey(),
            stretch.text,
            style: style,
          ),
      ],
    );
  }
}

/// Where each command stood as you folded it or left the list, for it to unfold so
/// again: at its foot; or with the line you read at its view's top, however wide that is by then,
/// by the [byte] of all it printed that the line begins at, null with what's over
/// what it printed at the top; or that far [down].
typedef _CommandLeft = ({bool atFoot, int? byte, double down});

final _commandsLeftProvider = Provider<Map<RunOf, _CommandLeft>>((_) => {});

/// Where a view of [run] stands, kept in [_left] as it goes ([_CommandLeft]).
class _PrintedSpot extends FootSpot {
  _PrintedSpot(this._left, this.run) : _was = _left[run] {
    atFoot = _was?.atFoot ?? true;
  }

  final Map<RunOf, _CommandLeft> _left;
  final RunOf run;

  /// How it was left before it opened.
  final _CommandLeft? _was;

  /// What it printed, as the view draws it.
  _PrintedState? _drawn;

  @override
  double? get opensAt => switch (_was) {
    (atFoot: _, :final byte?, down: _) => _drawn?.topOf(byte),
    (atFoot: _, byte: null, :final down) => down,
    null => 0,
  };

  @override
  void keep(double at) {
    final drawn = _drawn;
    if (drawn == null) return;
    _left[run] = (atFoot: atFoot, byte: drawn.byteAt(at), down: at);
  }

  @override
  set atFoot(bool to) {
    super.atFoot = to;
    if (_left[run] case final left?) {
      _left[run] = (atFoot: to, byte: left.byte, down: left.down);
    }
  }
}
