import 'dart:convert' show utf8;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderParagraph;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/counts.dart' show withThousands;

import '../backend/backend.dart';
import '../model/background_opened.dart';
import '../model/log_text.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/escape_order.dart';
import '../widgets/follows_foot.dart';
import '../widgets/panel_box.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/whole_or_none.dart';
import 'chat_draws.dart';
import 'chat_find_state.dart';
import 'find_field.dart' show FindKeys;
import 'find_through.dart';
import 'in_background.dart' show unnamedCommandLabel;
import 'last_acted.dart' show ActedIn;
import 'on_its_way.dart';
import 'on_show.dart' show OnShow;
import 'phone_line.dart' show phoneFrameProvider;
import 'read_selection.dart';
import 'run_now_line.dart' show runEndingLabel;
import 'thread_state.dart';
import 'thread_view.dart';
import 'time.dart';
import 'trail.dart';
import 'window_keys.dart' show findsWithin;

// What one of the things a chat's agent runs beside its turn shows once it's
// opened (A766; design page 150, *What a click opens*), in the side panel and on
// a screen of the phone's alike: a subagent's run, the chat's own thread in
// another place, and a command, with what it printed so far.

/// The run of a chat's subagent, [run], to read alone: nothing in it is written
/// to, as only its agent writes to it. Once you clicked in it, Ctrl+F opens its
/// Find, in its panel's head ([RunHead]), and Escape closes that first; on the
/// phone it has none.
class SubagentRunShows extends HookConsumerWidget {
  const SubagentRunShows({super.key, required this.run});

  final RunOf run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = runFindProvider(run);
    useEffect(() {
      final leaves = [
        FindKeys.opens(() {
          if (!context.mounted ||
              !OnShow.now(context) ||
              ref.read(phoneFrameProvider).stands ||
              findsWithin(ref) != ActedIn.panel) {
            return false;
          }
          ref.read(find.notifier).ask();
          return true;
        }),
        EscapeOrder.join(() {
          if (!context.mounted ||
              !OnShow.now(context) ||
              !ref.read(find).open) {
            return false;
          }
          ref.read(find.notifier).close();
          return true;
        }),
      ];
      return () {
        for (final leave in leaves) {
          leave();
        }
      };
    }, [run]);
    return ColoredBox(
      color: Palette.of(context).page,
      child: ScrolledIn(
        view: ScrolledView.thread,
        child: ThreadView(chat: run.chat, run: run.id),
      ),
    );
  }
}

/// The name of an opened [run] in its panel's head, [child], and in its place the
/// Find of a subagent's run while that's open, as a check's log has its. It goes
/// through what it found as a chat's does, from the newest to the older ones, and
/// says which one you're on. [child] alone for no [run].
class RunHead extends ConsumerWidget {
  const RunHead({super.key, required this.run, required this.child});

  static const hint = 'Find in this run';

  final Place? run;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (run case (PlaceKind.subagent, final RunOf run)) {
      final finding = ref.watch(runFindProvider(run));
      final finds = ref.read(runFindProvider(run).notifier);
      if (finding.open) {
        final count = finding.found.length;
        return FindThroughField.of(
          hint: hint,
          typed: finding.typed,
          says: switch (finding) {
            _ when !finding.told => null,
            ChatFinding(:final on?) =>
              '${withThousands(on + 1)} of ${withThousands(count)}',
            ChatFinding(reads: true) => null,
            ChatFinding(failed: _?) => "Couldn't look",
            _ => 'No results',
          },
          asks: finding.asks,
          look: finds.look,
          step: (by) => finds.onceFound(() {
            if (finds.stepped(by) case final at?) finds.go(at);
          }),
          close: finds.close,
        );
      }
    }
    return child;
  }
}

/// A command a chat's agent left running, as its view has it while that's open.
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

/// The command [run]: that it runs and since when, or how it ended and when; the
/// command itself; and what it printed, whose foot it follows as a terminal does,
/// until you scroll up. What you read there stands still as it prints on, and To
/// the latest brings the newest ([CommandRun.shownOver]). It opens again at the line
/// you read ([_PrintedSpot]).
class CommandRunShows extends HookConsumerWidget {
  const CommandRunShows({super.key, required this.run});

  final RunOf run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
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
        wait: switch (read) {
          _ when command != null => null,
          AsyncError(:final error) => ViewFailed.of(
            "Couldn't read the command",
            error,
            again: () => ref.invalidate(commandRunProvider(run)),
          ),
          _ => const ViewReading('Reading the command'),
        },
        chat: run.chat,
        builder: (context) {
          final CommandRun(:of, :printed, :from) = command!;
          final itself =
              command.command ?? (of.code ?? false ? of.words : null);
          return ScrolledIn(
            view: ScrolledView.thread,
            child: FollowsFoot(
              opensAtFoot: true,
              spot: spot,
              // Back at its foot, it takes the newest.
              onAway: (_) => back.value++,
              entries: from + printed.length,
              padding: EdgeInsets.symmetric(
                horizontal: phone ? 16 : 14,
                vertical: 13,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelBox(child: _Stands(command: command)),
                  if (itself != null) ...[
                    const PanelBoxName('Its command'),
                    PanelBox(child: _Code(itself)),
                  ],
                  const PanelBoxName('What it printed'),
                  PanelBox(
                    child: printed.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
                            child: Text(
                              nothingPrintedLabel(
                                command,
                                named: agent == null
                                    ? ''
                                    : ref.watch(agentProvider(agent.kind)).name,
                              ),
                              style: TextStyle(
                                fontSize: FontSizes.s,
                                color: palette.ink3,
                              ),
                            ),
                          )
                        : _Printed(command, spot: spot),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Whether [command] still runs, and since when; or how it ended, in red where it
/// failed, and when.
class _Stands extends HookConsumerWidget {
  const _Stands({required this.command});

  final CommandRun command;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final CommandRun(:of, :end) = command;
    final at = end == null ? of.since : end.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : stampLabelChanges(at, now),
    );
    final when = at == null ? null : sinceTimeLabel(at, now, Hours.of(context));
    final code = end?.how == RunEnding.failed ? end?.exitCode : null;
    final size = phone ? 15.0 : FontSizes.s;
    return Container(
      constraints: BoxConstraints(minHeight: phone ? 48 : 39),
      padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 13, vertical: 8),
      child: Row(
        spacing: 12,
        children: [
          Text(
            switch (end) {
              null => 'Running',
              final end => [
                runEndingLabel(end),
                if (code != null) 'exit code $code',
              ].join(', '),
            },
            style: TextStyle(
              fontSize: size,
              color: end?.how == RunEnding.failed
                  ? palette.negative
                  : palette.ink,
            ),
          ),
          if (when != null)
            Expanded(
              child: Text(
                end == null ? 'Since $when' : _ended(at!, now, when),
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: size, color: palette.ink3),
              ),
            ),
        ],
      ),
    );
  }

  /// When it ended: at its time today, else on its day.
  static String _ended(DateTime at, DateTime now, String when) =>
      sameDay(at, now)
      ? 'At $when'
      : '${when[0].toUpperCase()}${when.substring(1)}';
}

/// [text], a command, set as code, its lines breaking where the room ends (page
/// 150's `.code`).
class _Code extends StatelessWidget {
  const _Code(this.text);

  final String text;

  static const room = EdgeInsets.fromLTRB(13, 11, 13, 12);

  static TextStyle styleOf(BuildContext context) => TextStyle(
    fontFamily: Fonts.mono,
    fontSize: 12,
    height: 1.6,
    color: Palette.of(context).ink,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: room,
    child: Text(text.trimRight(), style: styleOf(context)),
  );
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
    final style = _Code.styleOf(context);
    return Padding(
      padding: _Code.room,
      child: Column(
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
      ),
    );
  }
}

/// Where each command stood as you left its view, for it to open so again: at its
/// foot; or with the line you read at its view's top, however wide that is by then,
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

/// What the head over an opened run says of it: its name, [builder] given what it
/// was started for, or its kind where that isn't told; or, by
/// [RunTitle.detail], what it is, its kind and its model, nothing for a command.
/// Given null for no [run], and until what it says comes.
class RunTitle extends ConsumerWidget {
  const RunTitle({super.key, required this.run, required this.builder})
    : _detail = false;

  const RunTitle.detail({super.key, required this.run, required this.builder})
    : _detail = true;

  final Place? run;
  final Widget Function(String? words) builder;
  final bool _detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) => builder(switch (run) {
    (PlaceKind.subagent, final RunOf run) => ref.watch(
      runThreadProvider(run).select(
        (thread) => _detail ? runDetailOf(thread.run) : runTitleOf(thread.run),
      ),
    ),
    (PlaceKind.command, _) when _detail => '',
    (PlaceKind.command, final RunOf run) => ref.watch(
      commandRunProvider(run).select(
        (read) => switch (read.value) {
          final read? => read.of.words ?? read.command ?? unnamedCommandLabel,
          null => '',
        },
      ),
    ),
    _ => null,
  });
}

/// What the head over an opened [run] says it is, at the end of the room its name
/// leaves it: its kind and its model where they stand whole, else its kind alone,
/// else nothing, never a piece of either. Nothing for a command.
class RunDetail extends ConsumerWidget {
  const RunDetail({super.key, required this.run, required this.style});

  final Place run;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:whole, :kind) = switch (run) {
      (PlaceKind.subagent, final RunOf run) => ref.watch(
        runThreadProvider(run).select(
          (thread) =>
              (whole: runDetailOf(thread.run), kind: _kindOf(thread.run)),
        ),
      ),
      _ => (whole: '', kind: null),
    };
    Widget words(String words) =>
        Text(words, maxLines: 1, softWrap: false, style: style);
    final least = WholeOrNone(child: words(kind ?? whole));
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: kind == null || kind == whole
          ? least
          : WholeOrElse(between: false, whole: words(whole), instead: least),
    );
  }
}

/// What [run] was started for, or its kind; nothing until it's told.
String runTitleOf(SubagentRun? run) =>
    run?.subagent.words ??
    run?.subagent.type ??
    (run == null ? '' : 'A subagent');

/// [run]'s kind, where its name isn't that already ([runTitleOf]).
String? _kindOf(SubagentRun? run) =>
    run?.subagent.words == null ? null : run?.subagent.type;

/// What [run] is: its kind and its model, `Explore · Haiku 5.5`, what isn't told
/// left out.
String runDetailOf(SubagentRun? run) =>
    [?_kindOf(run), ?run?.subagent.model].join(' · ');
