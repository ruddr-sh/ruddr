import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/github_alerts.dart';
import 'package:ruddr_client/github_tags.dart';
import 'package:ruddr_client/message_words.dart';
import 'package:ruddr_client/word_edits.dart' show EditSide;
import 'package:url_launcher/url_launcher.dart';

import '../backend/backend.dart' show agentProvider, chatsProvider;
import '../model/agents.dart';
import '../model/code_grammar.dart' show CodeGrammar, grammarOf, grammarOfFence;
import '../model/named_file.dart';
import '../model/picture.dart' show InGitHubWords;
import '../model/project.dart';
import '../model/review.dart' show CodeTokens;
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../model/word_changes.dart' show wordsChangedIn;
import '../theme/highlight.dart' show changedWordsGround, codeLinesOf, codeSpan;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/key_cap.dart';
import '../widgets/still_list.dart' show StillItem;
import '../widgets/table_columns.dart' show SharedColumnWidth;
import '../widgets/whole_pixels.dart';
import '../widgets/wide_block.dart';
import '../widgets/written_words.dart';
import 'alert_head.dart';
import 'box_lists.dart';
import 'code_lines.dart';
import 'diagram.dart';
import 'found_words.dart' show foundMarked;
import 'glance_pane.dart' show GlanceHere, GlancePane;
import 'github_picture.dart';
import 'image_marks.dart';
import 'issue_view.dart' show openIssueLinked, openNumberLinked;
import 'live_pages.dart';
import 'mentions.dart';
import 'message_fold.dart';
import 'named_files.dart' show NamedFileChip, SaidIn, namedFileProvider;
import 'open_chat.dart';
import 'page_web.dart' show LinkWay, SiteLink;
import 'trail.dart';
import 'written_by.dart';

// A message's words as they're read, which the server reads too (A386).
export 'package:ruddr_client/message_words.dart'
    show firstLineOf, markedImagesIn, messageWordsOf, writtenCommandIn;

/// A message's words where they show on a line, or a title's few, as its
/// bubble reads them (A69): their bold, italic, struck and code words drawn
/// so, a link as its words and an image as its own, and never a mark as
/// written; after [lead], the app's own words before them, as written, in
/// [leadStyle] over the line's when given.
///
/// Its [first] line alone, by default where it shows on one, as [maxLines]
/// or the [DefaultTextStyle]'s holds it: the words of the first block that
/// has any, such as a paragraph, a heading, a list's item or a code block's
/// code, up to their first line break. A block's words are all those of its
/// own line, formatted or not, and none of a block it holds, such as a list
/// in a list's item. Otherwise every block's words, each block on lines of
/// its own, a list's item after its disc or its number. Where Markdown reads
/// none, its first line, or its words, as written. Words that hold no
/// blocks, [inline], as a table's cell's, are read as GitHub reads a cell.
///
/// A mention written out reads `@name` alone, and so does a chat [chats]
/// lists written by its number, `chat 26` (L181), as the rail's line and a
/// notification's have it. A line that draws [chips], as a run's and an
/// information line's do (L248), draws each chat the app lists written by
/// its number as its chip instead, as a message does, as tall as the line.
///
/// Its words read [written] are as written, Markdown's marks too, as a
/// tool's summary is: only its chats by their numbers are read, by the
/// same syntax.
///
/// Those said [onGitHub], or among what was said there ([SaidOnGitHub]), show
/// none of their tags (L772).
class MessageLine extends StatelessWidget {
  const MessageLine(
    this.text, {
    super.key,
    this.lead = '',
    this.leadStyle,
    this.style,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textAlign,
    this.first,
    this.inline = false,
    this.chats = ChatNames.none,
    this.chips = false,
    this.written = false,
    this.onGitHub = false,
    this.find = '',
  });

  final String text;
  final String lead;
  final TextStyle? leadStyle;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final TextAlign? textAlign;
  final bool? first;
  final bool inline;
  final ChatNames chats;

  /// Whether each chat the app lists written by its number draws as its
  /// chip, which opens it, as a message's does; [chats] is then the app's
  /// own.
  final bool chips;

  /// Whether its words are as written, Markdown left unread.
  final bool written;

  final bool onGitHub;

  /// What a Find looks for, marked where it stands in its words
  /// ([foundMarked]); none in a line with [chips].
  final String find;

  @override
  Widget build(BuildContext context) {
    if (chips && chatNumbers.hasMatch(text)) {
      return Consumer(
        builder: (context, ref, _) =>
            _line(context, ref.watch(chatNamesProvider)),
      );
    }
    return _line(context, chips ? ChatNames.none : chats);
  }

  Widget _line(BuildContext context, ChatNames chats) {
    final around = DefaultTextStyle.of(context);
    final words = around.style.merge(style);
    final fontSize = words.fontSize ?? FontSizes.m;
    final palette = Palette.of(context);
    final runs = lineRunsOf(
      text,
      first: !written && (first ?? (maxLines ?? around.maxLines) == 1),
      inline: inline,
      chats: chats,
      chips: chips,
      written: written,
      onGitHub: onGitHub || SaidOnGitHub.around(context),
    );
    return Text.rich(
      TextSpan(
        children: [
          if (lead.isNotEmpty) TextSpan(text: lead, style: leadStyle),
          if (find.isNotEmpty && !chips)
            ...foundMarked(
              [
                for (final run in runs)
                  TextSpan(
                    text: run.words,
                    style: run.marks.style(palette, fontSize),
                  ),
              ],
              find,
              palette,
            )
          else
            for (final run in runs)
              switch (run.chip) {
                // As tall as the line, so that nothing around the line
                // cuts it (L248).
                final mention? => AmongWords(
                  alignment: PlaceholderAlignment.middle,
                  child: Consumer(
                    builder: (context, ref, _) => MentionChip(
                      mention: mention,
                      fontSize: fontSize,
                      line: fontSize * (words.height ?? Fonts.height),
                      onTap: () => openMentioned(ref, mention),
                    ),
                  ),
                ),
                null => TextSpan(
                  text: run.words,
                  style: run.marks.style(palette, fontSize),
                ),
              },
        ],
      ),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textAlign: textAlign,
    );
  }
}

/// [text]'s words as [MessageLine] draws them, in a type of [fontSize]: its
/// [first] line alone, or else all its blocks', a block a line; read as a
/// table's cell where [inline]; each chat [chats] lists written by its
/// number `@name`; with none of the tags of words said [onGitHub].
List<TextSpan> messageLineSpans(
  String text, {
  required Palette palette,
  required double fontSize,
  bool first = true,
  bool inline = false,
  ChatNames chats = ChatNames.none,
  bool onGitHub = false,
}) => [
  for (final run in lineRunsOf(
    text,
    first: first,
    inline: inline,
    chats: chats,
    onGitHub: onGitHub,
  ))
    TextSpan(text: run.words, style: run.marks.style(palette, fontSize)),
];

/// [markdown] with the marker of each of GitHub's alerts in it as that alert's
/// name, as it's drawn over its words (A714), its `[!NOTE]` as long as before:
/// every other character stands where it stood.
String withAlertsNamed(String markdown) {
  if (!markdown.contains('[!')) return markdown;
  final starts = <int>[];
  final lines = <md.Line>[];
  var from = 0;
  for (final end in _lineEnds.allMatches(markdown)) {
    starts.add(from);
    lines.add(md.Line(markdown.substring(from, end.start)));
    from = end.end;
  }
  starts.add(from);
  lines.add(md.Line(markdown.substring(from)));
  final alerts = _Alerts();
  md.BlockParser(
    lines,
    md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      blockSyntaxes: [alerts],
      encodeHtml: false,
    ),
  ).parseLines();
  final units = [...markdown.codeUnits];
  for (final (at, line) in lines.indexed) {
    if (alerts.taken[line] case final kind?) {
      final marker = starts[at] + line.content.indexOf('[');
      units.setAll(marker, '  ${kind.label} '.codeUnits);
    }
  }
  return String.fromCharCodes(units);
}

final _lineEnds = RegExp(r'\r\n|\n|\r');

/// GitHub's alerts as a bubble's parser reads them, noting the line of each
/// one's marker.
class _Alerts extends AlertSyntax {
  final taken = Map<md.Line, AlertKind>.identity();

  @override
  md.Node parse(md.BlockParser parser) {
    final marker = parser.current;
    final quote = super.parse(parser);
    if (alertOf(quote) case final kind?) taken[marker] = kind;
    return quote;
  }
}

/// An issue's or a pull request's [title] as GitHub reads one, in a type of
/// [fontSize]: its code spans drawn as [messageLineSpans] draws them, and
/// every other mark as typed ([titleRunsOf]).
List<TextSpan> gitHubTitleSpans(
  String title, {
  required Palette palette,
  required double fontSize,
}) => titleSpansOf(titleRunsOf(title), palette: palette, fontSize: fontSize);

/// A title's [runs], GitHub's ([titleRunsOf]) or a page's own
/// ([AgentPage.titleRuns]), drawn in a type of [fontSize] as
/// [messageLineSpans] draws a line's.
List<TextSpan> titleSpansOf(
  List<LineRun> runs, {
  required Palette palette,
  required double fontSize,
}) => [
  for (final run in runs)
    TextSpan(text: run.words, style: run.marks.style(palette, fontSize)),
];

/// The marks a line draws as the bubble's own (MessageText's sheet and its
/// code spans), a page's words too (page_blocks.dart).
extension LineMarksDrawn on LineMarks {
  /// Their style on words of [fontSize]: code in the bubble's code type, as
  /// much smaller than the words as a bubble's, its weight and slant its
  /// own.
  TextStyle? style(Palette palette, double fontSize) =>
      !(bold || italic || struck || code)
      ? null
      : TextStyle(
          fontFamily: code ? Fonts.code : null,
          fontFamilyFallback: code ? Fonts.fallback : null,
          fontSize: code ? fontSize * _CodeSpan._size / FontSizes.m : null,
          color: code ? palette.code : null,
          fontWeight: code
              ? FontWeight.w400
              : bold
              ? FontWeight.w600
              : null,
          fontStyle: code
              ? FontStyle.normal
              : italic
              ? FontStyle.italic
              : null,
          decoration: struck ? TextDecoration.lineThrough : null,
        );
}

/// Whether a link to [href] opens: one to a page on the web. A link of any
/// other kind draws as its words alone, since it opens nothing.
bool opensLink(String? href) => webAddressOf(href) != null;

/// Opens a link as url_launcher's `launchUrl` does, which tests stand in for.
final launchLinkProvider =
    Provider<Future<bool> Function(Uri link, {LaunchMode mode})>(
      (ref) => launchUrl,
    );

/// Opens [link], one of an agent's words or of its page's, [from]'s, the chat
/// open unless given, by the one door both have (live.md, *A link on a page*;
/// A727): an issue of the chat's own project as that issue, beside the chat,
/// and on its own screen on the phone ([openIssueLinked]), else a live page
/// ([openWebPage]). One in words said on GitHub ([SaidOnGitHub]), as what it
/// is in any of your projects ([openNumberLinked]; A770). With Shift held, at a
/// glance over the pane it stands in ([GlancePane]; A808).
void openLinked(
  BuildContext context,
  WidgetRef ref,
  Uri link, {
  ChatId? from,
}) => _openLinked(
  context,
  ref,
  link,
  from: from,
  here: GlancePane.asked(context, ref),
);

void _openLinked(
  BuildContext context,
  WidgetRef ref,
  Uri link, {
  ChatId? from,
  required GlanceHere? here,
}) {
  if (here != null || SaidOnGitHub.holds(context)) {
    return unawaited(
      openNumberLinked(context, ref, link, from: from, here: here),
    );
  }
  if (openIssueLinked(context, ref, link, from: from)) return;
  openSite(context, ref, link, from: from, here: null);
}

/// Opens what a page of Ruddr's asks for, [asked] in its view drawn at
/// [context], beside it, the page staying where you left it (A727): a link
/// clicked, as the same link in a message opens, and one Shift+clicked too,
/// where a Glance can stand ([openLinked]); a middle click and a window it asks
/// for, as from a site ([LivePagesNotifier.linked]).
void openPageLink(
  BuildContext context,
  WidgetRef ref,
  SiteLink asked, {
  ChatId? from,
}) {
  if (asked.way == LinkWay.behind || asked.window != null) {
    return ref
        .read(livePagesProvider.notifier)
        .linked(
          asked,
          chat: from ?? ref.read(openChatIdProvider),
          place: PlaceHere.of(context, ref),
        );
  }
  _openLinked(
    context,
    ref,
    asked.url,
    from: from,
    here: asked.way == LinkWay.glance ? GlancePane.of(context, ref) : null,
  );
}

/// Opens the page at [url], a link's or an artifact's (decisions.md, *Any
/// page by its address*), as a live page among the chat's ([openLivePage];
/// live.md): on the desktop under the side panel's Pages, docked beside the
/// chat unless the panel has the window, and on the phone on its own
/// screen, claude.ai's too, Chrome's tab a choice in its ⋯ (live/p4 B;
/// A93); its head naming [from], the chat it came from, else the chat
/// open. It goes back to where [context] stands ([PlaceHere]), as to a
/// decision whose words link it. With Shift held, it opens at a glance over the
/// pane [context] stands in ([GlancePane]; A808).
void openWebPage(
  BuildContext context,
  WidgetRef ref,
  Uri url, {
  ChatId? from,
}) => openSite(
  context,
  ref,
  url,
  from: from,
  here: GlancePane.asked(context, ref),
);

/// [openWebPage], once its press said whether it's at a glance, [here].
void openSite(
  BuildContext context,
  WidgetRef ref,
  Uri url, {
  ChatId? from,
  required GlanceHere? here,
}) {
  final chat = from ?? ref.read(openChatIdProvider);
  if (here != null) return here.site(url, chat: chat);
  openLivePage(ref.read, url, from: chat, place: PlaceHere.of(context, ref));
}

/// Opens [url], where a door marked ↗ leads: in your browser, or, with Shift
/// held, at a glance over the pane the door stands in, which [ref] is of
/// ([GlancePane]; live.md, *A Glance*; A808).
void openOutside(WidgetRef ref, Uri url) {
  if (GlancePane.asked(ref.context, ref) case final here?) {
    return here.site(url, chat: ref.read(openChatIdProvider));
  }
  unawaited(
    ref.read(launchLinkProvider)(url, mode: LaunchMode.externalApplication),
  );
}

/// The words under it were said on GitHub, in [repository], as `owner/name`,
/// null where it isn't known (A770): each issue and pull request they name by
/// its number, `#12` or `owner/name#12`, is a link, as GitHub draws them, and
/// a link opens what it is ([openNumberLinked]). Their tags are drawn as GitHub
/// draws them, never shown (L772). Their pictures are read from them where they are
/// there, [at], and stand in their places (A813).
class SaidOnGitHub extends InheritedWidget {
  const SaidOnGitHub({
    super.key,
    required this.repository,
    this.at,
    required super.child,
  });

  final String? repository;

  /// The page there that has these words; null for words on none yet, or on several.
  final InGitHubWords? at;

  /// Where the words at [context] are there; null for words that aren't yet.
  static InGitHubWords? placeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SaidOnGitHub>()?.at;

  /// The repository the words at [context] were said in; null for words said
  /// elsewhere.
  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SaidOnGitHub>()?.repository;

  /// Whether the words at [context] were said on GitHub, as they're drawn.
  static bool around(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SaidOnGitHub>() != null;

  /// Whether what stands at [context] was said on GitHub, as a press on it
  /// finds it.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SaidOnGitHub>() != null;

  @override
  bool updateShouldNotify(SaidOnGitHub oldWidget) =>
      oldWidget.repository != repository || oldWidget.at != at;
}

/// Plain [text] said on GitHub, as a commit's message, whose numbers are links
/// as a comment's are ([SaidOnGitHub]; [gitHubNumbersIn]); on one [line] alone,
/// as its subject is, cut at its end with ….
class GitHubPlainText extends HookConsumerWidget {
  const GitHubPlainText(
    this.text, {
    super.key,
    required this.style,
    this.line = false,
  });

  final String text;
  final TextStyle style;
  final bool line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = SaidOnGitHub.of(context);
    final numbers = useMemoized(
      () => [
        if (repository != null)
          for (final (:start, :end, :link) in gitHubNumbersIn(text, repository))
            (
              start: start,
              end: end,
              press: TapGestureRecognizer()
                ..onTap = () => openLinked(context, ref, link),
            ),
      ],
      [text, repository],
    );
    useEffect(
      () => () {
        for (final number in numbers) {
          number.press.dispose();
        }
      },
      [numbers],
    );
    final maxLines = line ? 1 : null;
    final overflow = line ? TextOverflow.ellipsis : null;
    if (numbers.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        softWrap: !line,
        overflow: overflow,
      );
    }
    final palette = Palette.of(context);
    final spans = <TextSpan>[];
    var from = 0;
    for (final (:start, :end, :press) in numbers) {
      spans
        ..add(TextSpan(text: text.substring(from, start)))
        ..add(
          TextSpan(
            text: text.substring(start, end),
            style: TextStyle(
              decoration: TextDecoration.underline,
              decorationColor: palette.accent,
            ),
            recognizer: press,
          ),
        );
      from = end;
    }
    return Text.rich(
      TextSpan(
        children: [
          ...spans,
          TextSpan(text: text.substring(from)),
        ],
      ),
      style: style,
      maxLines: maxLines,
      softWrap: !line,
      overflow: overflow,
    );
  }
}

/// What your words to [agent] draw back as the chips you picked (A175): its
/// marks, and the skills and the commands [lists], what its box listed,
/// name; none where they went to no agent.
AgentPicks? _picksOf(AgentDescriptor? agent, ChatShortcuts? lists) =>
    switch (agent) {
      final agent? => AgentPicks(
        skillMark: agent.skillMark,
        commandMark: agent.commandMark,
        fileMark: agent.fileMark,
        skills: [for (final each in lists?.skills ?? const []) each.name],
        commands: [for (final each in lists?.commands ?? const []) each.name],
      ),
      null => null,
    };

/// A table's cell, drawn in [style].
typedef DrawnCell = Widget Function(TextStyle style);

/// A message's words as its bubble draws them (shell.md, *Formatted
/// messages*): its Markdown, in the bubble's own type, which
/// [DefaultTextStyle] gives, through flutter_markdown_plus. Lists, quotes,
/// code and tables are styled as app.css's `.bubble` has them; a code block
/// or a table keeps its lines whole and scrolls sideways when it is wider
/// than the bubble, and a code block's lines take the colours of the
/// language its fence names, as a review's code does (A272). A link to the
/// web opens; an image shows its words, fetching nothing; a line break is
/// one, as you typed it.
///
/// A code block has its own Copy inside its top right corner, for its code
/// alone, with room on its right for it; it shows with its message's Copy
/// (chat.md, *Hover and copy*).
///
/// [onPage], as the agent's words are drawn, with no bubble (chat.md, *The
/// agent writes on the page*): each block is as wide as what it holds, up to
/// the room it has, and a code block or a table stands on the surface ground
/// (the chat page's `.b-c` rules).
///
/// A mention of an agent the app lists is its chip, a click opening its
/// chat (mentions.md, *Every message draws its mentions as chips*): one
/// written out, `@app-implementer (chat 8)`, as your words go, and an @
/// naming one bare, as an agent's may, the team of the chat its place is
/// for first ([MentionsFor]), then every other chat
/// ([mentionTargetsProvider]). Every other @ stays as it was written.
///
/// Words [said] in a chat draw each file they name, in a code mark or by a
/// link, as its chip, which opens it beside the chat ([NamedFileChip];
/// A529): at once for one the server told of before, else once it tells;
/// what no chat says, as an issue's body, draws none.
///
/// Words said on GitHub ([SaidOnGitHub]) show none of their tags (L772;
/// github.md, *GitHub's words*): each is drawn as the Markdown that says the
/// same, words raised and lowered, a key as Ruddr's own ([KeyCap]), and what
/// folds as a fold ([MessageFold]). A picture stands in its place ([GitHubPicture];
/// A813). A table of its own is drawn by [table], when
/// given.
class MessageText extends ConsumerStatefulWidget {
  const MessageText(
    this.text, {
    super.key,
    this.onPage = false,
    this.images = 0,
    this.picks = false,
    this.said,
    this.codeGrammar,
    this.table,
  });

  final String text;

  /// Draws a table that stands on its own, each of its cells drawn in the style
  /// it's asked for; as a message's for null.
  final Widget Function(List<DrawnCell> head, List<List<DrawnCell>> rows)?
  table;

  /// The chat that said it, and when; null for what none did.
  final SaidIn? said;

  /// The grammar a code block fenced with no language is read with, by its
  /// id ([grammarOf]), as a hover's takes its file's (A272; review.md,
  /// *Round 5*); none for none, such a block plain.
  final String? codeGrammar;

  /// Whether it is drawn on the page rather than in a bubble.
  final bool onPage;

  /// How many images the message carried, whose tokens in it are drawn as
  /// their numbered markers (A66): those of yours.
  final int images;

  /// Whether it's your words to the agent of the chat its place is for
  /// ([MentionsFor]), which draw each skill, command and file you picked
  /// back as its chip, as that agent got it (A175).
  final bool picks;

  /// The room between blocks (app.css's `.bubble > * + *`).
  static const blockGap = 8.0;

  @override
  ConsumerState<MessageText> createState() => _MessageTextState();
}

class _MessageTextState extends ConsumerState<MessageText>
    implements MarkdownBuilderDelegate {
  /// What opens each link drawn, which goes with the blocks.
  final _links = <GestureRecognizer>[];

  /// The code blocks too long to read on the window's thread, by their
  /// text and grammar, each asked for on a thread of its own once: none
  /// while it's read there, then its tokens, which it keeps while it shows,
  /// however many other reads the grammars have kept since.
  final _readApart = <(String, String), CodeTokens?>{};

  /// The blocks drawn, and what they were drawn from: the screen's pixels a
  /// point, and the lines' (lineRatioOf), last; and what a mention can name
  /// ([MentionTargets]).
  List<Widget>? _blocks;
  (
    String,
    bool,
    TextStyle,
    Palette,
    double,
    double?,
    int,
    MentionTargets,
    AgentDescriptor?,
    ChatShortcuts?,
    ProjectId?,
    String?,
    ({String? text, String? grammar}),
    SaidIn?,
    String?,
    bool,
    InGitHubWords?,
  )?
  _drawnFrom;

  /// The message as it was read, a node a block, its words that may name a
  /// file ([_namesIn]), and what they name, as it was drawn.
  List<md.Node> _parsed = const [];
  Set<String> _names = const {};
  Map<String, NamedFile> _named = const {};

  /// The project whose worktrees a file's chip shows its path inside, as
  /// it was drawn.
  ProjectId? _project;

  /// How many of its folds are drawn so far, each known by its place among them.
  var _folds = 0;

  /// What these words' folds are known by, where they're no comment's.
  final _foldsOwn = Object();

  /// Whether a picture of GitHub's is drawn among them, and how many blocks are
  /// drawn so far: each then holds its place as one comes over it ([StillItem]).
  var _pictured = false;
  var _held = 0;

  @override
  void dispose() {
    _forgetLinks();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = DefaultTextStyle.of(context).style;
    final palette = Palette.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final chat = MentionsFor.of(context, ref);
    final targets = ref.watch(mentionTargetsProvider(chat));
    // The chat's agent, folder, role and project alone, so that it builds
    // nothing as the chat's row changes otherwise.
    final row = !widget.picks || chat == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (all) => switch (all.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull) {
                final each? => (
                  kind: each.kind,
                  folder: each.folder,
                  role: each.role,
                  project: each.projectId,
                ),
                null => null,
              },
            ),
          );
    // The agent your words in it went to: the chat's, or, above a move's
    // line, the one it moved from (A458), whose own lists read them, as a
    // new chat of it lists them in the chat's folder and role.
    final writer = WrittenBy.of(context);
    final kind = row == null ? null : writer ?? row.kind;
    final agent = kind == null ? null : ref.watch(agentProvider(kind));
    // By their names alone, which are all it reads (A175, round 1).
    final lists = row == null || kind == null
        ? null
        : ref.watch(
            shortcutsProvider(switch (row.folder) {
              final folder? when kind != row.kind => NewChatListsFor(
                kind,
                folder,
                role: row.role,
                project: row.project,
              ),
              _ => ChatListsFor(chat!),
            }).select((lists) => lists.value?.named),
          );
    final project = row?.project;
    final from = (
      widget.text,
      widget.onPage,
      text,
      palette,
      ratio,
      lineRatioOf(context),
      widget.images,
      targets,
      agent,
      lists,
      project,
      widget.codeGrammar,
      switch (SuggestedLines.of(context)) {
        final lines? => (text: lines.text, grammar: lines.grammar),
        null => (text: null, grammar: null),
      },
      widget.said,
      SaidOnGitHub.of(context),
      SaidOnGitHub.around(context),
      SaidOnGitHub.placeOf(context),
    );
    final said = widget.said;
    if (_drawnFrom != from) {
      _blocks = null;
      _project = project;
      _parsed = parseMessage(
        widget.text,
        targets: targets,
        images: widget.images,
        picks: _picksOf(agent, lists),
        repository: from.$15,
        onGitHub: from.$16,
      );
      _names = said == null ? const {} : _namesIn(_parsed);
      _drawnFrom = from;
    }
    final named = {
      if (said case (:final chat, :final at))
        for (final words in _names)
          words: ?ref.watch(
            namedFileProvider((chat: chat, at: at, words: words)),
          ),
    };
    if (_blocks == null || !mapEquals(named, _named)) {
      _forgetLinks();
      _named = named;
      _folds = _held = 0;
      _pictured = false;
      _blocks = _draw(text, palette, ratio, from.$13);
    }
    // CSS sets a line's extra height evenly above and below its glyphs, and
    // the package holds each block's lines to its type's height.
    return DefaultTextHeightBehavior(
      textHeightBehavior: const TextHeightBehavior(
        leadingDistribution: TextLeadingDistribution.even,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.onPage
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: _blocks!,
      ),
    );
  }

  /// The blocks of the message, in [text]'s type on a screen that draws
  /// [ratio] pixels a point.
  List<Widget> _draw(
    TextStyle text,
    Palette palette,
    double ratio,
    ({String? text, String? grammar}) suggested,
  ) {
    final onPage = widget.onPage;
    final sheet = _sheet(text, palette, ratio);
    // A builder builds one run of blocks at a time: a diagram's code, drawn
    // only once it can't be read, takes one of its own.
    late final MarkdownBuilder Function([
      MarkdownStyleSheet? own,
      double codeSize,
    ])
    markdown;
    late final List<Widget> Function(List<md.Node> nodes) blocksOf;
    // A mermaid block, wherever it is, as its diagram, or as the code block
    // it is where it can't be read.
    Widget diagram(_DiagramBlock block) => Diagram(
      source: block.pre.textContent,
      onPage: onPage,
      asCode: () {
        final code = markdown().build([block.pre]).single;
        return block.top ? _onPageWhole(code) : code;
      },
    );
    // A table, wherever it is: its columns share the room it has, and it
    // scrolls sideways past its longest words ([SharedColumnWidth]). On the
    // page, one of the message's own stands on its surface.
    Widget table(_TableBlock block) {
      if (widget.table case final draws? when block.top) {
        final cells = _cellsOf(block.table, (nodes, style) {
          final size = style.fontSize ?? FontSizes.m;
          final cell = markdown(
            sheet.copyWith(p: style),
            size * _CodeSpan._size / FontSizes.m,
          ).build([md.Element('p', nodes)]).single;
          return _pictured ? _still(cell) : cell;
        });
        return draws(cells.head, cells.rows);
      }
      final drawn = CustomPaint(
        foregroundPainter: _LastFoot(
          BorderSide(color: palette.line),
          ratio: ratio,
        ),
        child: switch (markdown().build([block.table]).single) {
          // The package clips it to its border's corners.
          ClipRRect(:final borderRadius, child: final Table table)
              when _pictured =>
            ClipRRect(borderRadius: borderRadius, child: _stillCells(table)),
          final table => table,
        },
      );
      return block.top
          ? _onPageWhole(
              _onSurface(
                palette,
                (padding) => WideBlock(padding: padding, child: drawn),
              ),
            )
          : WideBlock(child: drawn);
    }

    // Its name in a line of its own, and the blocks it holds drawn once, as it
    // first opens. In a table's cell, in the cell's type.
    Widget fold(_FoldBlock block, [MarkdownStyleSheet? own]) => MessageFold(
      own: _foldsOwn,
      at: block.at,
      open: block.open,
      gap: MessageText.blockGap,
      name: markdown(own).build([md.Element('p', block.name)]).single,
      holds: () => block.drawn ??= Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: onPage
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: blocksOf(block.held),
      ),
    );

    markdown = ([own, codeSize = _CodeSpan._size]) => MarkdownBuilder(
      delegate: this,
      selectable: false,
      styleSheet: own ?? sheet,
      // On the page, a block inside a list or a quote is as wide as what it
      // holds too.
      fitContent: onPage,
      imageDirectory: null,
      imageBuilder: null,
      checkboxBuilder: null,
      bulletBuilder: _bullet,
      builders: {
        _CodeSpan.tag: _CodeSpan(
          palette,
          (link) => createLink('', link, ''),
          size: codeSize,
        ),
        _SmallWords.tag: _SmallWords(
          palette,
          (link) => createLink('', link, ''),
        ),
        _KeyMark.tag: _KeyMark(),
        _NameMark.tag: _NameMark(
          // In your bubble, on the page's ground, as your own picks.
          ground: onPage ? null : palette.page,
          said: widget.said,
          named: _named,
        ),
        _CodeLines.tag: _CodeLines(
          sheet,
          (code, fence) => _codeLines(palette, code, fence),
          ground: _codeGround(palette),
          fills: !onPage,
        ),
        _ImageMark.tag: _ImageMark(),
        _PictureMark.tag: _PictureMark(_drawnFrom!.$17),
        _BlockMark.tag: _BlockMark(diagram: diagram, table: table, fold: fold),
        _FoldInCell.tag: _FoldInCell(
          (block) => fold(block, own ?? sheet.copyWith(p: sheet.tableBody)),
        ),
        _MentionMark.tag: _MentionMark(
          // In your bubble, on the page's ground (design page 16's
          // `.msg.me .bubble .mn`).
          ground: onPage ? null : palette.page,
          open: (mention) => openMentioned(ref, mention),
        ),
        // As your bubble draws a mention (design page 39's `.msg.me
        // .bubble .mn`).
        _PickMark.tag: _PickMark(
          ground: onPage ? null : palette.page,
          project: _project,
        ),
      },
      paddingBuilders: const {},
      listItemCrossAxisAlignment: MarkdownListItemCrossAxisAlignment.baseline,
      softLineBreak: true,
    );
    // Each block on its own, so that blocks sit a gap apart while a list's
    // items sit closer.
    blocksOf = (nodes) {
      final builder = markdown();
      final blocks = <Widget>[];
      for (final node in nodes) {
        final tag = node is md.Element ? node.tag : null;
        final drawn = switch (alertTone(alertOf(node), palette)) {
          final tone? => markdown(
            sheet.copyWith(blockquoteDecoration: _quoteBar(tone)),
          ),
          null => builder,
        };
        for (final block in drawn.build([node])) {
          if (blocks.isNotEmpty) {
            blocks.add(const SizedBox(height: MessageText.blockGap));
          }
          blocks.add(switch (node) {
            // A suggestion as the change it makes to its thread's lines
            // (review.md, *Round 6*'s *A note's card*).
            md.Element(tag: 'pre') when _fenceOf(node) == suggestionFence =>
              _onPageWhole(
                SuggestedChange(
                  was: suggested.text,
                  now: node.textContent.replaceFirst(RegExp(r'\n$'), ''),
                  grammar: suggested.grammar,
                  style: _CodeSpan.block(
                    text,
                  ).copyWith(color: palette.codeInks.ink),
                ),
              ),
            _ when tag == 'pre' => _onPageWhole(block),
            _ when _pictured && tag == 'p' && _isAmongIn(node) => _loosened(
              block,
            ),
            _ => block,
          });
        }
      }
      if (!_pictured) return blocks;
      return [for (final block in blocks) _stillIn(block)];
    };
    return blocksOf(_shown(_parsed, top: true));
  }

  /// [block], as the package draws it, where a picture stands among the message's
  /// words: what's read in it is each a block that a list holds still, so that one
  /// that comes over what you read moves none of it (A813). A quote's blocks and a
  /// list's are each their own, however deep, and so is a table's cell
  /// ([_stillCells]).
  Widget _stillIn(Widget block) => switch (block) {
    SizedBox(child: null) => block,
    Column(:final children) => Column(
      mainAxisSize: block.mainAxisSize,
      crossAxisAlignment: block.crossAxisAlignment,
      children: [for (final child in children) _stillIn(child)],
    ),
    // A quote, in from its bar.
    DecoratedBox(
      :final decoration,
      child: Padding(:final padding, child: final Column held),
    ) =>
      DecoratedBox(
        decoration: decoration,
        child: Padding(padding: padding, child: _stillIn(held)),
      ),
    // A list's item, by its mark.
    Row(
      children: [final mark, Flexible(:final fit, child: final Column held)],
    ) =>
      Row(
        mainAxisSize: block.mainAxisSize,
        crossAxisAlignment: block.crossAxisAlignment,
        textBaseline: block.textBaseline,
        children: [
          mark,
          Flexible(fit: fit, child: _stillIn(held)),
        ],
      ),
    _ => _still(block),
  };

  /// [table], what each of its cells holds a block of its own.
  Widget _stillCells(Table table) => Table(
    defaultColumnWidth: table.defaultColumnWidth,
    defaultVerticalAlignment: table.defaultVerticalAlignment,
    border: table.border,
    children: [
      for (final row in table.children)
        TableRow(
          decoration: row.decoration,
          children: [
            for (final cell in row.children)
              switch (cell) {
                TableCell(:final child) => TableCell(
                  verticalAlignment: cell.verticalAlignment,
                  child: _still(child),
                ),
                _ => _still(cell),
              },
          ],
        ),
    ],
  );

  Widget _still(Widget read) =>
      StillItem(id: (_foldsOwn, _held++), ofWords: true, child: read);

  /// [block] on the page as wide as what it holds, out to a whole pixel, so
  /// its edge draws crisp; in a bubble, as wide as the bubble.
  Widget _onPageWhole(Widget block) =>
      widget.onPage ? WholePixelWidth(child: block) : block;

  /// How wide the line around a code block is.
  static const _codeLine = 1.0;

  /// A code block's ground ([codeGroundOf]).
  Color _codeGround(Palette palette) =>
      codeGroundOf(palette, onPage: widget.onPage);

  /// A [table] on the page, on the surface ground with its corners rounded
  /// and room inside it (the chat page's `.b-c .msg.agent .bubble table`),
  /// which it's given, for its bar's lane to stand in; in a bubble, as it is.
  Widget _onSurface(
    Palette palette,
    Widget Function(EdgeInsets padding) table,
  ) => !widget.onPage
      ? table(EdgeInsets.zero)
      : DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            // A table, a box in the page (look.md, *Corners*).
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: table(const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
        );

  /// app.css's `.bubble` rules for what Markdown draws, on [text], the
  /// bubble's type, on a screen that draws [ratio] pixels a point.
  MarkdownStyleSheet _sheet(TextStyle text, Palette palette, double ratio) {
    final strong = text.copyWith(fontWeight: FontWeight.w600);
    // A table's type is smaller, and its line the type's own, as the page
    // draws it (Chrome rounds its ascent and descent, to 17 px).
    final table = text.copyWith(
      fontSize: FontSizes.s,
      height: 17 / FontSizes.s,
    );
    const cell = EdgeInsets.fromLTRB(0, 4, 14, 5);
    final line = BorderSide(color: palette.line);
    return MarkdownStyleSheet(
      // A link keeps a line its words have from around them, as History's
      // strike through an old block's, beside its underline.
      a: TextStyle(
        decoration: TextDecoration.combine([
          ?text.decoration,
          TextDecoration.underline,
        ]),
        decorationColor: palette.accent,
      ),
      p: text,
      pPadding: EdgeInsets.zero,
      code: _CodeSpan.block(text),
      // Headings in the bubble's own type, as its bold.
      h1: strong,
      h1Padding: EdgeInsets.zero,
      h2: strong,
      h2Padding: EdgeInsets.zero,
      h3: strong,
      h3Padding: EdgeInsets.zero,
      h4: strong,
      h4Padding: EdgeInsets.zero,
      h5: strong,
      h5Padding: EdgeInsets.zero,
      h6: strong,
      h6Padding: EdgeInsets.zero,
      em: const TextStyle(fontStyle: FontStyle.italic),
      strong: const TextStyle(fontWeight: FontWeight.w600),
      del: const TextStyle(decoration: TextDecoration.lineThrough),
      blockquote: text.copyWith(color: palette.ink2),
      img: text,
      checkbox: text.copyWith(color: palette.ink3),
      // A list's items, two apart (`.bubble li + li`).
      blockSpacing: 2,
      listIndent: _listIndent,
      listBullet: text,
      listBulletPadding: EdgeInsets.zero,
      tableHead: TextStyle(fontWeight: FontWeight.w600, color: palette.ink2),
      tableBody: table,
      tableHeadAlign: TextAlign.left,
      tablePadding: EdgeInsets.zero,
      // Each row's line along its foot, which the cell's room under it makes
      // room for: the last row's is the table's own (_LastFoot).
      tableBorder: _RowLines(line, ratio: ratio),
      // Each column as wide as what it holds, and past the room it has, the
      // wide ones sharing it. The table's own scroll ([WideBlock]) keeps a
      // selection across its cells apart.
      tableColumnWidth: const SharedColumnWidth(),
      // A cell whose words wrap starts level with those beside it.
      tableVerticalAlignment: TableCellVerticalAlignment.top,
      tableCellsPadding: cell,
      tableHeadCellsPadding: cell,
      blockquotePadding: const EdgeInsets.only(left: 10),
      blockquoteDecoration: _quoteBar(palette.line2),
      // Its room inside, past the line around it: a [CodeBlock] keeps its
      // Copy's itself.
      codeblockPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      codeblockDecoration: BoxDecoration(
        color: _codeGround(palette),
        borderRadius: BorderRadius.circular(Radii.card),
        border: PixelBorder.allOf(
          context,
          color: palette.line,
          width: _codeLine,
        ),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: PixelBorder.of(context, top: line),
      ),
    );
  }

  /// The bar down a quote's side.
  BoxDecoration _quoteBar(Color color) => BoxDecoration(
    border: PixelBorder.of(context, left: BorderSide(color: color, width: 2)),
  );

  /// A list item's room before its words (`.bubble ul`'s padding).
  static const _listIndent = 18.0;

  /// A list's mark, in the room before its item: a disc, or the item's
  /// number and a stop.
  Widget _bullet(MarkdownBulletParameters bullet) => ListMark(
    number: switch (bullet.style) {
      BulletStyle.unorderedList => null,
      BulletStyle.orderedList => bullet.index + 1,
    },
  );

  /// [nodes] as the bubble shows them: a link that opens nothing as its
  /// words, an image as its words, a code span as its own element, what
  /// names a file as its chip's (A529), a mermaid block, at the [top] of
  /// the message or in a list or a quote, as its diagram's (decisions.md,
  /// *Embeds*; A346), a table in either place as its own (scroll.md, *What's
  /// wider than its room*), and one of GitHub's alerts with its name over its
  /// words (A714). What GitHub's words fold, their keys, and those they raise or
  /// lower are each an element of its own too (L772): the ones that have a [line]
  /// to themselves are small on it.
  List<md.Node> _shown(
    List<md.Node> nodes, {
    String? link,
    bool top = false,
    bool line = false,
    bool cell = false,
    bool among = false,
  }) => [
    for (final (at, node) in nodes.indexed)
      ...switch (node) {
        md.Element(tag: foldTag, children: [final name, ...final held]) => [
          _FoldBlock(
            at: _folds++,
            open: node.attributes.containsKey(openAttribute),
            name: _shown(
              (name as md.Element).children ?? const [],
              link: link,
              line: true,
            ),
            held: _shown(held, link: link, top: true),
            inCell: cell,
          ),
        ],
        // It stands on a line of its own, with no break to it.
        md.Element(tag: 'br')
            when cell && (_isFold(nodes, at - 1) || _isFold(nodes, at + 1)) =>
          const [],
        md.Element(tag: keyTag) => [
          md.Element.text(_KeyMark.tag, node.textContent),
        ],
        md.Element(tag: raisedTag || loweredTag, :final children?)
            when _drawnFrom!.$16 =>
          _small(
            _shown(children, link: link),
            line && _aloneOnLine(nodes, at)
                ? _Stands.alone
                : node.tag == raisedTag
                ? _Stands.raised
                : _Stands.lowered,
            link: link,
          ),
        md.Element() when link == null && _named.containsKey(_nameIn(node)) => [
          md.Element.text(_NameMark.tag, node.textContent)
            ..attributes[_NameMark.words] = _nameIn(node)!,
        ],
        md.Element(tag: 'a') when !opensLink(node.attributes['href']) => _shown(
          node.children ?? const [],
          link: link,
          among: among,
        ),
        md.Element(tag: 'a') => [
          _copy(
            node,
            _shown(
              node.children ?? const [],
              link: node.attributes['href'],
              among: among,
            ),
          ),
        ],
        md.Element(tag: 'img', :final attributes) when _drawnFrom!.$16 => [
          _pictureOf(
            PictureWritten.of(
              attributes,
              dark: attributes[darkAttribute],
              light: attributes[lightAttribute],
              link: link,
            ),
            among: among,
          ),
        ],
        md.Element(tag: 'img') => [md.Text(node.attributes['alt'] ?? '')],
        md.Element(tag: 'pre') when _fenceOf(node) == 'mermaid' => [
          _DiagramBlock(node, top: top),
        ],
        md.Element(tag: 'pre') => [node],
        md.Element(tag: 'table', :final children?) => [
          _TableBlock(_copy(node, _shown(children, link: link)), top: top),
        ],
        md.Element(:final children?) when alertOf(node) != null => [
          _copy(node, [
            _AlertName(alertOf(node)!),
            ..._shown(children, link: link),
          ]),
        ],
        md.Element(tag: 'code') => [
          md.Element(_CodeSpan.tag, node.children)
            ..attributes.addAll({'href': ?link}),
        ],
        md.Element(tag: 'p', :final children?)
            when _drawnFrom!.$16 && children.any(_holdsPicture) =>
          [
            for (final part in _picturesApart(children))
              _copy(
                node,
                _shown(
                  part,
                  link: link,
                  line: true,
                  among: top && !part.every(_isPictures),
                ),
              ),
          ],
        md.Element(children: final children?) => [
          _copy(
            node,
            _shown(
              children,
              link: link,
              line: const {'p', 'li', 'td', 'th'}.contains(node.tag),
              cell: const {'td', 'th'}.contains(node.tag),
              among: among,
            ),
          ),
        ],
        _ => [node],
      },
  ];

  _PictureNode _pictureOf(PictureWritten written, {required bool among}) {
    _pictured = true;
    return _PictureNode(written, among: among);
  }

  static bool _isFold(List<md.Node> nodes, int at) =>
      at >= 0 &&
      at < nodes.length &&
      (nodes[at] is md.Element && (nodes[at] as md.Element).tag == foldTag);

  static bool _saysNothing(md.Node node) => switch (node) {
    _PictureNode() => false,
    md.Element(:final children?) => children.every(_saysNothing),
    _ => node.textContent.trim().isEmpty,
  };

  /// Whether [node] is a picture, or a link of one.
  static bool _holdsPicture(md.Node node) => switch (node) {
    md.Element(tag: 'img') => true,
    md.Element(tag: 'a', :final children?) => children.any(_holdsPicture),
    _ => false,
  };

  static bool _isRoom(md.Node node) =>
      node is md.Text && node.text.trim().isEmpty;

  static bool _isPictures(md.Node node) => _holdsPicture(node) || _isRoom(node);

  /// Whether [node], a paragraph, has a picture among its words.
  static bool _isAmongIn(md.Node node) => switch (node) {
    _PictureNode(:final among) => among,
    md.Element(:final children?) => children.any(_isAmongIn),
    _ => false,
  };

  /// [block], a paragraph's, its lines as tall as what stands in them, as a picture
  /// among its words: the package holds each to its type's height.
  static Widget _loosened(Widget block) => switch (block) {
    Text(:final textSpan?) => Text.rich(
      textSpan,
      key: block.key,
      textAlign: block.textAlign,
      textScaler: block.textScaler,
    ),
    Wrap(:final children) => Wrap(
      alignment: block.alignment,
      crossAxisAlignment: block.crossAxisAlignment,
      children: [for (final child in children) _loosened(child)],
    ),
    Column(:final children) => Column(
      mainAxisSize: block.mainAxisSize,
      crossAxisAlignment: block.crossAxisAlignment,
      children: [for (final child in children) _loosened(child)],
    ),
    _ => block,
  };

  /// [nodes], a paragraph's words, in as many as stand apart: those of each line
  /// that's pictures alone, and those between them.
  static List<List<md.Node>> _picturesApart(List<md.Node> nodes) {
    final parts = <List<md.Node>>[];
    var words = <md.Node>[];
    var line = <md.Node>[];
    void ends() {
      if (words.any((node) => !_isRoom(node))) parts.add(words);
      words = [];
    }

    void breaks(md.Node? mark) {
      final pictures = line.any(_holdsPicture) && line.every(_isPictures);
      if (pictures) {
        ends();
        parts.add(line);
      } else {
        // The break before it goes with a picture's line over it.
        words.addAll([...line, ?mark]);
      }
      line = [];
    }

    for (final node in nodes) {
      switch (node) {
        case md.Element(tag: 'br'):
          breaks(node);
        case md.Text(:final text) when text.contains('\n'):
          final lines = text.split('\n');
          for (final (at, said) in lines.indexed) {
            if (said.isNotEmpty) line.add(md.Text(said));
            if (at < lines.length - 1) breaks(md.Text('\n'));
          }
        case _:
          line.add(node);
      }
    }
    breaks(null);
    ends();
    return [for (final part in parts) _withNoBreakAtItsEnd(part)];
  }

  static List<md.Node> _withNoBreakAtItsEnd(List<md.Node> nodes) {
    var to = nodes.length;
    while (to > 0 &&
        (_isRoom(nodes[to - 1]) ||
            nodes[to - 1] is md.Element &&
                (nodes[to - 1] as md.Element).tag == 'br')) {
      to--;
    }
    return nodes.sublist(0, to);
  }

  /// Whether the one [at] in [nodes], a block's own words, has its line to
  /// itself.
  static bool _aloneOnLine(List<md.Node> nodes, int at) {
    bool breaks(md.Node node) => node is md.Element && node.tag == 'br';
    return (at == 0 ||
            breaks(nodes[at - 1]) ||
            nodes[at - 1] is md.Text &&
                _endsLine.hasMatch(nodes[at - 1].textContent)) &&
        (at == nodes.length - 1 ||
            breaks(nodes[at + 1]) ||
            nodes[at + 1] is md.Text &&
                _startsLine.hasMatch(nodes[at + 1].textContent));
  }

  static final _endsLine = RegExp(r'\n *$');
  static final _startsLine = RegExp(r'^ *\n');

  /// [nodes] with their words small, where they [stands]: raised or lowered, a
  /// word at a time, so that their line breaks between them.
  List<md.Node> _small(List<md.Node> nodes, _Stands stands, {String? link}) => [
    for (final node in nodes)
      ...switch (node) {
        md.Text(:final text) => [
          for (final part
              in stands == _Stands.alone
                  ? [text]
                  : _wordOrRoom.allMatches(text).map((match) => match[0]!))
            part.trim().isEmpty
                ? md.Text(part)
                : md.Element.text(_SmallWords.tag, part, {
                    _SmallWords.stands: stands.name,
                    'href': ?link,
                  }),
        ],
        md.Element(:final tag, :final children?)
            when tag != _CodeSpan.tag &&
                tag != _KeyMark.tag &&
                tag != _SmallWords.tag =>
          [
            _copy(
              node,
              _small(
                children,
                stands,
                link: tag == 'a' ? node.attributes['href'] : link,
              ),
            ),
          ],
        _ => [node],
      },
  ];

  static final _wordOrRoom = RegExp(r'\s+|\S+');

  /// [table]'s cells as [MessageText.table] asks for them, each drawn by [draw]
  /// in the style it's given.
  static ({List<DrawnCell> head, List<List<DrawnCell>> rows}) _cellsOf(
    md.Element table,
    Widget Function(List<md.Node> nodes, TextStyle style) draw,
  ) {
    List<List<DrawnCell>> rowsOf(String part) => [
      for (final each in table.children!.cast<md.Element>())
        if (each.tag == part)
          for (final row in each.children!.cast<md.Element>())
            [
              for (final cell in row.children!.cast<md.Element>())
                (style) => _saysNothing(cell)
                    ? const SizedBox.shrink()
                    : draw(cell.children!, style),
            ],
    ];
    return (
      head: rowsOf('thead').firstOrNull ?? const [],
      rows: rowsOf('tbody'),
    );
  }

  /// The words of [nodes] that may name a file ([_nameIn]), but in a link
  /// to the web, which opens that.
  static Set<String> _namesIn(List<md.Node> nodes) => {
    for (final node in nodes.whereType<md.Element>())
      if (_nameIn(node) case final words?)
        words
      else if (node.tag != 'pre' &&
          !(node.tag == 'a' && opensLink(node.attributes['href'])))
        ..._namesIn(node.children ?? const []),
  };

  /// The words by which [node] may name a file: a code span's own, or the
  /// address of a link that opens nothing; none for any other, as one to
  /// mail.
  static String? _nameIn(md.Element node) {
    final words = switch (node.tag) {
      'code' => node.textContent,
      'a' when !opensLink(node.attributes['href']) => node.attributes['href'],
      _ => null,
    };
    return words == null ||
            words.trim().isEmpty ||
            words.startsWith('mailto:') ||
            node.textContent.isEmpty
        ? null
        : words;
  }

  md.Element _copy(md.Element element, List<md.Node> children) =>
      md.Element(element.tag, children)..attributes.addAll(element.attributes);

  void _forgetLinks() {
    for (final link in _links) {
      link.dispose();
    }
    _links.clear();
  }

  @override
  GestureRecognizer createLink(String text, String? href, String title) {
    final link = TapGestureRecognizer()
      ..onTap = () => openLinked(context, ref, Uri.parse(href!));
    _links.add(link);
    return link;
  }

  @override
  TextSpan formatText(MarkdownStyleSheet styleSheet, String code) => TextSpan(
    style: styleSheet.code,
    text: code.replaceAll(RegExp(r'\n$'), ''),
  );

  /// The lines of a code block's [code], without the line break that ends it,
  /// in the colours of the grammar of the language its [fence] names, else,
  /// fenced with none, [MessageText.codeGrammar]'s, as a review's and Files'
  /// code take them (theme/highlight.dart): read now when that can't stall
  /// the window, else plain until read on a thread of its own, once
  /// ([_readApart]).
  List<TextSpan> _codeLines(Palette palette, String code, String? fence) {
    final text = code.replaceFirst(RegExp(r'\n$'), '');
    final grammar = fence == null ? widget.codeGrammar : grammarOfFence(fence);
    if (grammar == null) return codeLinesOf(text, const {}, palette);
    final grammars = CodeGrammar.shared;
    final apart = (text, grammar);
    final tokens = grammars.readNow(text, grammar) ?? _readApart[apart];
    if (tokens == null && !_readApart.containsKey(apart)) {
      _readApart[apart] = null;
      unawaited(
        grammars.readSoon(text, grammar).then((read) {
          if (!mounted) return;
          setState(() {
            _readApart[apart] = read;
            _blocks = null;
          });
        }),
      );
    }
    return codeLinesOf(text, tokens ?? const {}, palette);
  }
}

/// A list's mark at the end of the room before its item: a disc, or the item's
/// [number] and a stop.
class ListMark extends StatelessWidget {
  const ListMark({super.key, this.number});

  final int? number;

  @override
  Widget build(BuildContext context) => switch (number) {
    // On the item's first line, where the disc places itself.
    null => Text.rich(
      TextSpan(
        children: [
          // Its foot on the baseline, which a bubble measuring its width
          // first can find with no baseline of the disc's own.
          AmongWords(
            alignment: PlaceholderAlignment.aboveBaseline,
            baseline: TextBaseline.alphabetic,
            child: const ListDisc(),
          ),
        ],
      ),
      textAlign: TextAlign.end,
    ),
    final number => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Text(
        '$number.',
        textAlign: TextAlign.end,
        softWrap: false,
        overflow: TextOverflow.visible,
      ),
    ),
  };
}

/// A list item's disc, in the colour of the words around it, drawn as Chrome
/// draws `list-style: disc` (app.css's `.bubble ul`), in whole pixels from
/// the type's ascent: two thirds of it, halved, across; its foot above the
/// baseline by what the rest of the ascent leaves; and its start before the
/// item's words by those two thirds and Chrome's own room. It sits at the end
/// of the room before them.
class ListDisc extends StatelessWidget {
  const ListDisc({super.key});

  /// Geist's ascent, a share of its size.
  static const _ascent = 1.005;

  /// The room Chrome keeps between a marker and its item's words.
  static const _room = 7;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final ascent = ((style.fontSize ?? FontSizes.m) * _ascent).round();
    final twoThirds = ascent * 2 ~/ 3;
    final across = (twoThirds + 1) ~/ 2;
    final top = 3 * (ascent - twoThirds) ~/ 2;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        end: (twoThirds + _room - across).toDouble(),
        bottom: (ascent - top - across).toDouble(),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: style.color),
        child: SizedBox.square(dimension: across.toDouble()),
      ),
    );
  }
}

/// Draws [line] along the foot of [row], inside it, as the page draws a
/// cell's `border-bottom` (app.css's `.bubble td`): on whole pixels of a
/// screen that draws [ratio] pixels a point, in the line's full colour.
void _drawFoot(Canvas canvas, Rect row, BorderSide line, double ratio) {
  // As thick as the whole pixels of the screen it covers, one at least.
  final thick = math.max(1, (line.width * ratio).floorToDouble()) / ratio;
  // Not smoothed, so the rasterizer fills whole pixels of the screen in the
  // line's full colour wherever the table sits, as a marker across the chat
  // draws its lines: the table's place moves with the scroll.
  canvas.drawRect(
    Rect.fromLTRB(row.left, row.bottom - thick, row.right, row.bottom),
    Paint()
      ..color = line.color
      ..isAntiAlias = false,
  );
}

/// A table's lines between its rows, each along the foot of the row above
/// it ([_drawFoot]), where [TableBorder] centres them on the boundary, so
/// that each draws across two rows of pixels, paler. The last row's line is
/// [_LastFoot]'s.
@immutable
class _RowLines extends TableBorder {
  const _RowLines(this.line, {required this.ratio})
    : super(horizontalInside: line);

  final BorderSide line;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    required Iterable<double> rows,
    required Iterable<double> columns,
  }) {
    for (final foot in rows) {
      _drawFoot(
        canvas,
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.top + foot),
        line,
        ratio,
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _RowLines && other.line == line && other.ratio == ratio;

  @override
  int get hashCode => Object.hash(line, ratio);
}

/// A table's last row's line, along the foot of the table ([_drawFoot]),
/// drawn over it: the package clips a table with lines, smoothly, which
/// would pale a line inside its foot wherever the table ends between two
/// rows of pixels.
class _LastFoot extends CustomPainter {
  _LastFoot(this.line, {required this.ratio});

  final BorderSide line;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) =>
      _drawFoot(canvas, Offset.zero & size, line, ratio);

  @override
  bool shouldRepaint(_LastFoot oldDelegate) =>
      oldDelegate.line != line || oldDelegate.ratio != ratio;
}

/// A code block's lines (`.bubble pre code`), as a [CodeBlock] draws them in
/// place of the package's own scroll, with its Copy and its Wrap, wherever
/// Markdown puts it, on [ground]; [fills] in your bubble, as wide as it. They
/// take the colours of the language their fence names, as a review's and Files'
/// code does (A272).
class _CodeLines extends MarkdownElementBuilder {
  _CodeLines(
    this.sheet,
    this.format, {
    required this.ground,
    required this.fills,
  });

  /// The tag of a code block, whose lines are the text inside it.
  static const tag = 'pre';

  final MarkdownStyleSheet sheet;

  /// Its lines, coloured by the grammar of the language its fence names,
  /// none for none (A272).
  final List<TextSpan> Function(String code, String? fence) format;
  final Color ground;
  final bool fills;

  /// The language the block's fence names after its backticks, as the
  /// parser gives its code's class (`language-dart`); none for none.
  String? _fence;

  @override
  void visitElementBefore(md.Element element) => _fence = _fenceOf(element);

  @override
  Widget visitText(md.Text text, TextStyle? preferredStyle) {
    final style = sheet.code!;
    return CodeBlock(
      lines: format(text.text, _fence),
      type: (
        style: style,
        // Each line as tall as its type, as the package holds a block's.
        strut: StrutStyle(
          fontFamily: style.fontFamily,
          fontSize: style.fontSize,
          height: style.height,
          leading: 0,
          forceStrutHeight: true,
        ),
      ),
      ground: ground,
      padding: sheet.codeblockPadding!.resolve(TextDirection.ltr),
      fills: fills,
    );
  }
}

/// A code span: its words in code's type and a colour of their own, with no
/// ground and no line around them (the chat page's `.bubble code`), where a
/// code block keeps its ground. Opens its link when a link holds it.
///
/// Its words are a run of the line's own, so they break where their text
/// can, as the words around them do, and a span with no break in it, such
/// as a long path, breaks anywhere rather than run past the line (L79): a
/// box of their own, laid out apart, wrapped inside itself over the words
/// after it.
class _CodeSpan extends MarkdownElementBuilder {
  _CodeSpan(this.palette, this.linkTo, {required this.size});

  /// The tag the bubble gives a code span, apart from a code block's.
  static const tag = 'code-span';

  final Palette palette;

  /// What opens [link] when its words are tapped.
  final GestureRecognizer Function(String link) linkTo;
  final double size;

  /// A code block's lines (`.bubble pre code`), on [text], the bubble's type.
  static TextStyle block(TextStyle text) => text.copyWith(
    fontFamily: Fonts.code,
    fontSize: _size,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.normal,
    height: 1.5,
  );

  static const _size = 12.0;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    // The type's own height, as CSS draws an inline box; its weight and
    // slant its own too, as `font` resets them. The package merges it into
    // the line's words.
    return Text.rich(
      TextSpan(
        text: element.textContent,
        recognizer: switch (element.attributes['href']) {
          final link? => linkTo(link),
          null => null,
        },
        style: TextStyle(
          inherit: false,
          fontFamily: Fonts.code,
          fontFamilyFallback: Fonts.fallback,
          fontSize: size,
          color: palette.code,
          decoration: parentStyle?.decoration,
          decorationColor: parentStyle?.decorationColor,
        ),
      ),
    );
  }
}

/// Where GitHub's small words, its `sup` and `sub`, stand: raised or lowered
/// among the others, or, with a line to themselves, on it.
enum _Stands { raised, lowered, alone }

/// GitHub's small words (design page 162's `.gws`, `.gwu` and `.gwsl`), which
/// open their link when a link holds them.
class _SmallWords extends MarkdownElementBuilder {
  _SmallWords(this.palette, this.linkTo);

  /// The tag the bubble gives them, and what on it says where they stand
  /// ([_Stands]).
  static const tag = 'small-words', stands = 'stands';

  final Palette palette;

  /// What opens [link] when its words are tapped.
  final GestureRecognizer Function(String link) linkTo;

  /// Their size, a share of that of the words around them.
  static const _among = .76, _alone = .8;

  /// How far they're raised and lowered, a share of their own size.
  static const _raised = .42, _lowered = .22;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final link = element.attributes['href'];
    final around = parentStyle ?? const TextStyle();
    final size = around.fontSize ?? FontSizes.m;
    final stands = _Stands.values.byName(
      element.attributes[_SmallWords.stands]!,
    );
    final words = TextSpan(
      text: element.textContent,
      recognizer: link == null ? null : linkTo(link),
      style: around.copyWith(
        fontSize: size * (stands == _Stands.alone ? _alone : _among),
        color: stands == _Stands.alone ? palette.ink2 : null,
      ),
    );
    final up = switch (stands) {
      _Stands.raised => _raised,
      _Stands.lowered => -_lowered,
      _Stands.alone => null,
    };
    return Text.rich(
      up == null
          ? words
          : TextSpan(
              children: [
                AmongWords(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  // Moved once laid out, so that its line stands no taller.
                  child: Transform.translate(
                    offset: Offset(0, -up * size * _among),
                    child: Text.rich(words),
                  ),
                ),
              ],
            ),
    );
  }
}

/// A key in GitHub's words, its `kbd`, as Ruddr's own ([KeyCap]).
class _KeyMark extends MarkdownElementBuilder {
  /// The tag the bubble gives a key.
  static const tag = 'key';

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      children: [
        AmongWords(
          alignment: PlaceholderAlignment.middle,
          child: KeyCap(element.textContent),
        ),
      ],
    ),
  );
}

/// A file named in words [said] in a chat, as its chip on [ground]
/// ([NamedFileChip]), by what the words name, [named] (A529).
class _NameMark extends MarkdownElementBuilder {
  _NameMark({required this.ground, required this.said, required this.named});

  /// The tag the bubble gives one, and what on it tells the words the
  /// server was asked of.
  static const tag = 'file-name', words = 'words';

  final Color? ground;
  final SaidIn? said;
  final Map<String, NamedFile> named;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final asked = element.attributes[words]!;
    return Text.rich(
      TextSpan(
        children: [
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: NamedFileChip(
              said: said!,
              words: asked,
              named: named[asked]!,
              written: element.textContent,
              ground: ground,
              fontSize: _CodeSpan._size,
            ),
          ),
        ],
      ),
    );
  }
}

/// An image's token in your words, as its numbered marker (A66).
class _ImageMark extends MarkdownElementBuilder {
  /// The tag the bubble gives an image's token.
  static const tag = imageTag;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      children: [
        AmongWords(
          alignment: PlaceholderAlignment.middle,
          child: ImageMarker(number: imageIn(element)),
        ),
      ],
    ),
  );
}

/// A picture in words said on GitHub, where Markdown put it (A813): [among] a
/// paragraph's words, in their line, or beside them, a thing of its own.
class _PictureNode extends md.Element {
  _PictureNode(this.written, {required this.among})
    : super.empty(_PictureMark.tag);

  final PictureWritten written;
  final bool among;
}

/// A picture in words said on GitHub [at] a page there, among them
/// ([GitHubPicture]).
class _PictureMark extends MarkdownElementBuilder {
  _PictureMark(this.at);

  /// The tag the bubble gives one.
  static const tag = 'github-picture';

  final InGitHubWords? at;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final _PictureNode(:written, :among) = element as _PictureNode;
    final picture = GitHubPicture(written: written, at: at);
    if (!among) return picture;
    return Text.rich(
      TextSpan(
        children: [
          AmongWords(alignment: PlaceholderAlignment.middle, child: picture),
        ],
      ),
    );
  }
}

/// A mention in a message's words, as its chip ([MentionChip]), on
/// [ground], a click on it opening its chat through [open].
class _MentionMark extends MarkdownElementBuilder {
  _MentionMark({required this.ground, required this.open});

  /// The tag the bubble gives a mention.
  static const tag = mentionTag;

  final Color? ground;
  final void Function(Mention mention) open;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final mention = mentionIn(element);
    return Text.rich(
      TextSpan(
        children: [
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: MentionChip(
              mention: mention,
              ground: ground,
              fontSize: parentStyle?.fontSize,
              onTap: () => open(mention),
            ),
          ),
        ],
      ),
    );
  }
}

/// A skill, a command or a file you picked, in your words, as its chip
/// ([ShortcutChipView]) on [ground], a file's path from [project]'s
/// worktree that holds it.
class _PickMark extends MarkdownElementBuilder {
  _PickMark({required this.ground, required this.project});

  /// The tag the bubble gives a pick.
  static const tag = pickTag;

  final Color? ground;
  final ProjectId? project;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      children: [
        AmongWords(
          alignment: PlaceholderAlignment.middle,
          child: ShortcutChipView(
            chip: pickIn(element),
            ground: ground,
            fontSize: parentStyle?.fontSize,
            project: project,
          ),
        ),
      ],
    ),
  );
}

/// The language code block [pre]'s fence names after its backticks, as the
/// parser gives its code's class (`language-dart`); none for none.
String? _fenceOf(md.Element pre) {
  final named = pre.children
      ?.whereType<md.Element>()
      .where((child) => child.tag == 'code')
      .firstOrNull
      ?.attributes['class'];
  const marked = 'language-';
  return named != null && named.startsWith(marked)
      ? named.substring(marked.length)
      : null;
}

/// A mermaid block where Markdown put it (decisions.md, *Embeds*; A346): its
/// code block, [pre], at the [top] of the message, as a block of its own,
/// or in a list or a quote.
class _DiagramBlock extends md.Element {
  _DiagramBlock(this.pre, {required this.top}) : super.empty(_BlockMark.tag);

  final md.Element pre;
  final bool top;
}

/// A table, at the message's [top] or in a list or a quote.
class _TableBlock extends md.Element {
  _TableBlock(this.table, {required this.top}) : super.empty(_BlockMark.tag);

  final md.Element table;
  final bool top;
}

/// What folds in GitHub's words, their `details` (L772): the words of its [name],
/// the blocks it [held], and which of the message's folds it is, [at].
class _FoldBlock extends md.Element {
  _FoldBlock({
    required this.at,
    required this.open,
    required this.name,
    required this.held,
    required bool inCell,
  }) : super.empty(inCell ? _FoldInCell.tag : _BlockMark.tag);

  final int at;
  final bool open;
  final List<md.Node> name;
  final List<md.Node> held;

  /// What it holds, once drawn.
  Widget? drawn;
}

/// The line over an alert's words, its [kind]'s name (A714).
class _AlertName extends md.Element {
  _AlertName(this.kind) : super.empty(_BlockMark.tag);

  final AlertKind kind;
}

/// A mermaid block, wherever Markdown puts it, drawn by [diagram] ([Diagram]),
/// a table by [table] ([WideBlock]), what folds by [fold] ([MessageFold]), and an
/// alert's name ([AlertHead]); any
/// other element of its tag, as a footnotes' section, as the package draws it.
class _BlockMark extends MarkdownElementBuilder {
  _BlockMark({required this.diagram, required this.table, required this.fold});

  /// The tag of a mermaid block ([_DiagramBlock]), of a table ([_TableBlock]),
  /// of what folds ([_FoldBlock]) and of an alert's name ([_AlertName]): one the package draws as a block
  /// of its own already, with nothing around it, so that no builder
  /// of the app's says it draws a block. The package adds the tag of each
  /// builder that does to its one list of block tags each time it builds
  /// (flutter_markdown_plus 1.0.12's `MarkdownBuilder.build`), which every
  /// later build of every message reads through.
  static const tag = 'section';

  final Widget Function(_DiagramBlock block) diagram;
  final Widget Function(_TableBlock block) table;
  final Widget Function(_FoldBlock block) fold;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => switch (element) {
    final _DiagramBlock block => diagram(block),
    final _TableBlock block => table(block),
    final _FoldBlock block => fold(block),
    _AlertName(:final kind) => AlertHead(kind),
    _ => null,
  };
}

/// What folds in a table's cell, on a line of its own among the cell's words, as
/// [fold] draws it.
class _FoldInCell extends MarkdownElementBuilder {
  _FoldInCell(this.fold);

  static const tag = 'fold-in-cell';

  final Widget Function(_FoldBlock block) fold;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => SizedBox(width: double.infinity, child: fold(element as _FoldBlock));
}

/// The fence a suggestion's block goes by, as GitHub reads it
/// (```` ```suggestion ````): the lines that would stand in place of its
/// thread's (review.md, *Round 6*'s *A note's card*).
const suggestionFence = 'suggestion';

/// [lines], a thread's, in a ```` ```suggestion ```` block, as a note's
/// card's suggestion puts them in (review.md, *A note's card*); and where
/// the caret stands in it, at the end of their last line, to change them.
({String block, int caret}) suggestionOf(String lines) {
  final open = '```$suggestionFence\n$lines';
  return (block: '$open\n```', caret: open.length);
}

/// The lines of the thread a message is written in, as they read where it
/// was written, and the grammar their file is read with: what a suggestion
/// in it would change, drawn as removed before its own lines
/// ([SuggestedChange]). None outside a review's thread or card.
class SuggestedLines extends InheritedWidget {
  const SuggestedLines({
    super.key,
    required this.text,
    this.grammar,
    required super.child,
  });

  final String? text;
  final String? grammar;

  static SuggestedLines? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SuggestedLines>();

  @override
  bool updateShouldNotify(SuggestedLines oldWidget) =>
      oldWidget.text != text || oldWidget.grammar != grammar;
}

/// A suggestion drawn as the change it makes, as the thread will draw it
/// and Preview does (review.md, *Round 6*'s *A note's card*; page 93's
/// `.sugg`): under its head, Suggested change, the lines it changes,
/// [was], removed, then its own, [now], added, on the code's grounds and
/// signs, in their file's [grammar]'s colours, the words it changes within a
/// line marked as the code marks them ([wordsChangedIn]). With no lines known,
/// as outside a review, its own stand alone. Its box has no ground of its
/// own, as `.sugg` has none: its head stands on what holds it, the
/// composer's grey in Preview (review-r6/p3 A, #note-d).
///
/// A long line of it goes on under itself, at its own indent, but in one drawn
/// with letters, which stands whole (scroll.md, *What's wider than its room*).
/// A selection copies its lines without their signs.
class SuggestedChange extends StatelessWidget {
  const SuggestedChange({
    super.key,
    required this.was,
    required this.now,
    required this.style,
    this.grammar,
  });

  final String? was;
  final String now;
  final String? grammar;

  /// Its lines' type, a code block's in the message.
  final TextStyle style;

  /// What its head says.
  static const label = 'Suggested change';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final was = this.was?.split('\n') ?? const <String>[];
    final now = this.now.split('\n');
    final changed = wordsChangedIn([
      for (final text in was) (side: EditSide.removed, text: text),
      for (final text in now) (side: EditSide.added, text: text),
    ]);
    final starts = <int>[];
    var end = 0;
    for (final line in [...was, ...now]) {
      starts.add(end);
      end += line.length + 1;
    }
    final code = [...was, ...now].join('\n');
    final wraps = !isDrawnWithLetters(code);
    List<Widget> side(List<String> lines, {required bool added}) {
      final first = added ? was.length : 0;
      final grammar = this.grammar;
      final tokens = grammar == null
          ? null
          : CodeGrammar.shared.readNow(lines.join('\n'), grammar);
      return [
        for (final (at, line) in lines.indexed)
          SuggestedLine(
            key: ValueKey((added, at)),
            text: line,
            added: added,
            style: style,
            span: codeSpan(
              line,
              tokens?[at + 1] ?? const [],
              style,
              palette,
              words: changed[first + at],
              wordsGround: changedWordsGround(palette, added: added),
            ),
            from: starts[first + at],
            wraps: wraps,
          ),
      ];
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control(26)),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              border: PixelBorder.of(
                context,
                bottom: BorderSide(color: palette.line),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: FontSizes.xs,
                fontWeight: FontWeight.w500,
                color: palette.ink3,
              ),
            ),
          ),
          WideBlock(
            lines: false,
            child: WrittenWords(
              text: code,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...side(was, added: false),
                  ...side(now, added: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of a [SuggestedChange], [added] or removed: its sign, − or +,
/// on its first row, no part of a selection, and its [text], which [wraps] at
/// its own indent, on an added line's ground or a removed one's, as the code
/// draws them ([CodeInks.added], [CodeInks.removed]).
class SuggestedLine extends StatelessWidget {
  const SuggestedLine({
    super.key,
    required this.text,
    required this.added,
    required this.style,
    required this.span,
    required this.from,
    required this.wraps,
  });

  final String text;
  final bool added;
  final TextStyle style;
  final TextSpan span;

  /// Where it starts in the change's text ([WrittenWords]).
  final int from;
  final bool wraps;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      label: '${added ? 'Added' : 'Removed'}: $text',
      excludeSemantics: true,
      child: Container(
        color: added ? palette.codeInks.added : palette.codeInks.removed,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionContainer.disabled(
              child: SizedBox(
                width: 14,
                child: Text(
                  added ? '+' : '−',
                  style: style.copyWith(
                    color: added ? palette.positive : palette.negative,
                  ),
                ),
              ),
            ),
            Expanded(
              child: CodeLines(
                lines: [span],
                type: (style: style, strut: null),
                wrap: wraps,
                from: from,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
