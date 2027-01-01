/// A message's words as Ruddr reads them (shell.md, *Formatted messages*;
/// A386): the one parse of their Markdown, which the app's bubble draws and
/// its lines read, and which the server reaches too, so that what it writes
/// of a message, as a call's notified title, reads as the app's own. What
/// the words name, the chats a mention or a number names and the chips you
/// picked, is read here as data; the app draws it. Apart from the client's
/// main library, as it holds no protocol.
library;

import 'dart:convert';

import 'package:markdown/markdown.dart' as md;

import 'github_alerts.dart';
import 'github_tags.dart';

/// A chat's id: the server's chat row (SPEC §6).
extension type const ChatId(int value) {}

/// A chat's name as the list shows it: a member by its name in its team,
/// [member], never by its first prompt or its transcript's title, which
/// name nothing in the app (L232); else its [title]; else New chat.
String chatNameOf({String? member, String? title}) =>
    member ?? title ?? 'New chat';

/// A token of an image's in a message's words, `[image 1]`, its number the
/// group.
final imageTokens = RegExp(r'\[image ([1-9][0-9]*)\]');

/// What a chip in your words names: a skill `$` lists, a command `/` lists
/// at the message's start, or a file `#` lists.
enum ChipKind { skill, command, file }

/// What a chip in a box's words stands for (A85, A175): an agent a mention
/// names ([Mention]), or a skill, a command or a file you picked
/// ([ShortcutChip]).
sealed class BoxChip {
  const BoxChip();

  /// The chip as your words go out of the box: into your draft, onto the
  /// clipboard and to Search, from which it comes back as its chip.
  String get written;
}

/// A skill `$` lists, a command `/` lists, or a file `#` lists, picked in a
/// box's words (A175; shortcuts.md, *What the agent gets*): its [kind] and
/// what it names, [value], the skill's or the command's name, or the file's
/// path.
final class ShortcutChip extends BoxChip {
  const ShortcutChip(this.kind, this.value);

  final ChipKind kind;
  final String value;

  /// The mark it's typed with: `$`, `/` or `#`, which its chip draws.
  String get mark => switch (kind) {
    ChipKind.skill => r'$',
    ChipKind.command => '/',
    ChipKind.file => '#',
  };

  /// As you'd type it: `$test`, `/compact`, `#docs/features/terminal.md`,
  /// a path with a space quoted, `#"a b.md"`.
  @override
  String get written => kind == ChipKind.file && value.contains(_space)
      ? '#"$value"'
      : '$mark$value';

  static final _space = RegExp(r'\s');

  @override
  bool operator ==(Object other) =>
      other is ShortcutChip && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => 'ShortcutChip(${kind.name}, $value)';
}

/// An agent a mention names: its [chat], by the [name] the mention calls
/// it.
final class Mention extends BoxChip {
  const Mention(this.chat, this.name);

  final ChatId chat;
  final String name;

  /// The mention as your words go out of the box, and as the agent gets
  /// them (mentions.md, *A mention sends nothing anywhere*):
  /// `@app-implementer (chat 8)`.
  @override
  String get written => '@$name (chat ${chat.value})';

  @override
  bool operator ==(Object other) =>
      other is Mention && other.chat == chat && other.name == name;

  @override
  int get hashCode => Object.hash(chat, name);

  @override
  String toString() => 'Mention(${chat.value}, $name)';
}

/// Every chat the app lists by its number, archived and ended ones too, each
/// by its name as it is now: what a chat written by its number, `chat 26`,
/// names (mentions.md, *A chat written by its number is its chip too*;
/// L181).
final class ChatNames {
  /// Each chat of [names] by its name.
  const ChatNames(this._names);

  /// Each chat of [names] by its number, as a call names those its title
  /// numbers (S376; a call's `titleChats`), one with no name yet as the
  /// rail names it ([chatNameOf]), New chat.
  factory ChatNames.byNumber(Map<int, String?> names) => ChatNames({
    for (final MapEntry(key: number, value: name) in names.entries)
      ChatId(number): chatNameOf(title: name),
  });

  static const none = ChatNames({});

  final Map<ChatId, String> _names;

  /// Chat [number] as a mention of it, by its name now; null for a number
  /// the app lists no chat by.
  Mention? numbered(int number) => switch (_names[ChatId(number)]) {
    final name? => Mention(ChatId(number), name),
    null => null,
  };

  bool get isEmpty => _names.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is ChatNames && _mapEquals(other._names, _names);

  @override
  int get hashCode => Object.hashAllUnordered(
    _names.entries.map((each) => Object.hash(each.key, each.value)),
  );
}

/// A chat written by its number, as agents write one: `chat 26` or
/// `chat:26`, its first letter in either case, its number the first group;
/// or a list of them, `chats 16 and 25` or `chats 16, 25, and 27`, with `or`
/// for `and` too, the list after `chats ` the second group (L185). It
/// comes after no letter, digit, `_`, `-`, `@` or `/`, and before no letter,
/// digit or `_`, so that `chat 26's` leaves its 's, and `webchat 2` or
/// `chat 26th` names none.
final chatNumbers = RegExp(
  r'(?<![A-Za-z0-9_@/-])[Cc]hat'
  r'(?:[ :]([0-9]+)|s ([0-9]+(?:, [0-9]+)*,? (?:and|or) [0-9]+))'
  r'(?![A-Za-z0-9_])',
);

/// The numbers in a list of chats ([chatNumbers]' second group).
final chatListNumbers = RegExp('[0-9]+');

/// What the app lists that a mention can name, as a box and a message read
/// it, for the chat open (mentions.md, *Every message draws its mentions as
/// chips*): each chat by the names a mention written out may call it
/// ([names]), each name a bare @ gives to its chat ([bare]): the open
/// chat's team's first, then the chats' under Every chat, but a name two of
/// those go by, which names neither (L271), and the open chat's own; and
/// each chat by its number ([chats]).
final class MentionTargets {
  const MentionTargets({
    required this.names,
    required this.bare,
    required this.chats,
  });

  static const none = MentionTargets(
    names: {},
    bare: {},
    chats: ChatNames.none,
  );

  /// The names each chat may be written out by: its name, the rail's for
  /// one not titled yet, its name in its team, and `coordinator` for a
  /// team's coordinator.
  final Map<ChatId, Set<String>> names;

  /// The chat each name a bare @ names.
  final Map<String, ChatId> bare;

  /// Every chat the app lists, by its number.
  final ChatNames chats;

  /// The mention written out as `@<name> (chat <chat>)`, where [chat] is
  /// one the app lists and [name] one it goes by; else null.
  Mention? writtenAs(String name, ChatId chat) =>
      (names[chat]?.contains(name) ?? false) ? Mention(chat, name) : null;

  @override
  bool operator ==(Object other) =>
      other is MentionTargets &&
      _mapEquals(other.bare, bare) &&
      other.chats == chats &&
      other.names.length == names.length &&
      names.entries.every(
        (entry) => _setEquals(other.names[entry.key], entry.value),
      );

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(
      bare.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    names.length,
    chats,
  );
}

/// Whether [a] and [b] hold the same keys, each with the same value.
bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) =>
    identical(a, b) ||
    (a.length == b.length &&
        a.entries.every(
          (entry) => b.containsKey(entry.key) && b[entry.key] == entry.value,
        ));

/// Whether [a] and [b] hold the same values, [a] none for none.
bool _setEquals<T>(Set<T>? a, Set<T> b) =>
    a != null && a.length == b.length && a.containsAll(b);

/// A mention written out, `@name (chat N)`: its name and its chat's number
/// the groups. Its @ comes after no letter, digit, `_`, `-` or other @, as
/// an @ that names someone does (SPEC §20, *Names*).
final writtenMentions = RegExp(
  r'(?<![A-Za-z0-9_@-])@([^@\n]{1,80}?) \(chat ([0-9]+)\)',
);

/// What your words to an agent read as the skills, the commands and the
/// files you picked, as that agent got them (A175; shortcuts.md, *What the
/// agent gets*): the agent's marks before a skill's name, a command's and a
/// file's path, none where it takes none, and the names of the [skills] and
/// the [commands] its box listed.
final class AgentPicks {
  const AgentPicks({
    this.skillMark,
    this.commandMark,
    this.fileMark,
    this.skills = const [],
    this.commands = const [],
  });

  final String? skillMark;
  final String? commandMark;
  final String? fileMark;
  final List<String> skills;
  final List<String> commands;
}

/// The tag a message's parse gives a mention ([parseMessage]), its name its
/// words, which the bubble draws as its chip: the mention it stands for is
/// [mentionIn]'s.
const mentionTag = 'mention';

/// The mention [element], of [mentionTag], stands for.
Mention mentionIn(md.Element element) => Mention(
  ChatId(int.parse(element.attributes['chat']!)),
  element.textContent,
);

/// The tag a message's parse gives a skill, a command or a file you picked
/// ([parseMessage]), its value its words, which the bubble draws as its
/// chip: the chip it stands for is [pickIn]'s.
const pickTag = 'pick';

/// The pick [element], of [pickTag], stands for.
ShortcutChip pickIn(md.Element element) => ShortcutChip(
  ChipKind.values.byName(element.attributes['kind']!),
  element.textContent,
);

/// What a line that stands for a message, or a draft, of [count] pictures and
/// no words says (L682): never their names, which nobody chose on a phone or
/// from the clipboard.
String picturesLine(int count) => count == 1 ? 'Picture' : '$count pictures';

/// What a line that stands for [text], words that carry [pictures], says
/// (L682, L684): the words, or with none but the pictures' own tokens,
/// [picturesLine].
String lineWordsOf(String text, int pictures) =>
    pictures > 0 && text.replaceAll(imageTokens, '').trim().isEmpty
    ? picturesLine(pictures)
    : text;

/// The tag a message's parse gives an image's token ([parseMessage]), its
/// number its words, which the bubble draws as the image's numbered marker:
/// the number is [imageIn]'s.
const imageTag = 'image-mark';

/// The number of the image whose token [element], of [imageTag], is.
int imageIn(md.Element element) => int.parse(element.textContent);

/// The element [mention] parses to: its name its words, its chat's number
/// its attribute.
md.Element _mentionElement(Mention mention) =>
    md.Element.text(mentionTag, mention.name)
      ..attributes['chat'] = '${mention.chat.value}';

/// The element [chip] parses to: its value its words, its kind its
/// attribute.
md.Element _pickElement(ShortcutChip chip) =>
    md.Element.text(pickTag, chip.value)..attributes['kind'] = chip.kind.name;

/// The attribute that keeps the words of a chat written by its number
/// ([_ChatByNumber]), or of a number of GitHub's ([_GitHubNumber]), as they
/// were written.
const _written = 'written';

/// The code unit of the @ a mention starts with.
const _at = 0x40;

/// What a message's Markdown parses to, which a bubble draws (shell.md,
/// *Formatted messages*): GitHub's flavour of Markdown, its HTML kept as
/// written, each mention of an agent [targets] has a [mentionTag] element,
/// and each token of one of the [images] the message carried an
/// [imageTag] element, and each chat it lists written by its number,
/// `chat 26`, that chat's mention. Your words to an agent draw each skill,
/// command and file you picked back as its [pickTag] element, as [picks],
/// the agent's marks and what its box listed for it, name them.
///
/// A quote that is one of GitHub's alerts says which ([alertOf]; A714). Words
/// said on GitHub in [repository], as `owner/name`, have each number they
/// name, `#12` or `owner/name#12`, as a link to it, as GitHub draws them
/// ([_GitHubNumber]; A770). With [onGitHub], they were said there, wherever that
/// is, and each tag of GitHub's in them is what it makes ([tagsDrawn]; L772); an
/// agent's, and yours to one, keep theirs as written.
List<md.Node> parseMessage(
  String text, {
  MentionTargets targets = MentionTargets.none,
  int images = 0,
  AgentPicks? picks,
  String? repository,
  bool onGitHub = false,
}) => _parse(
  text,
  targets: targets,
  images: images,
  picks: picks,
  repository: repository,
  onGitHub: onGitHub,
);

/// [text] parsed as [parseMessage] has it; read as a line's words
/// ([line]), each mention written out reads its name alone
/// ([_MentionAsName]), and each chat [chats] lists written by its number
/// `@name`, or its mention where the line draws [chips].
///
/// A text the parser fails on is one paragraph, as written: it throws on
/// some, as on a table right after a footnote's mark, `[^1]| a | b |`, or
/// one that nests too deep, and one message must never cost what's around
/// it (S758).
List<md.Node> _parse(
  String text, {
  MentionTargets targets = MentionTargets.none,
  ChatNames chats = ChatNames.none,
  int images = 0,
  bool line = false,
  bool chips = false,
  AgentPicks? picks,
  String? repository,
  bool onGitHub = false,
}) {
  final tags = onGitHub && text.contains('<');
  List<md.Node> nodes;
  try {
    nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
      blockSyntaxes: [AlertSyntax(), if (tags) const TagBlockSyntax()],
      inlineSyntaxes: [
        if (tags) TagSyntax(),
        ImageWordsSyntax(),
        NearAddressSyntax(),
        if (line) _MentionAsName(),
        if (line && !chats.isEmpty) _ChatByNumber(chats, line: !chips),
        if (targets.names.isNotEmpty || targets.bare.isNotEmpty)
          _WrittenMention(targets),
        if (targets.bare.isNotEmpty) _Mention(targets.bare),
        if (picks != null) ..._WrittenPicks.of(text, picks),
        if (!targets.chats.isEmpty) _ChatByNumber(targets.chats),
        if (images > 0) _ImageToken(images),
        if (repository != null) _GitHubNumber(repository),
      ],
    ).parseLines(const LineSplitter().convert(text));
    if (tags) {
      // A block of HTML's words aren't Markdown: GitHub finds its numbers alone
      // in them.
      final plain = md.Document(
        extensionSet: md.ExtensionSet.none,
        encodeHtml: false,
        withDefaultInlineSyntaxes: false,
        inlineSyntaxes: [
          md.DecodeHtmlSyntax(),
          if (repository != null) _GitHubNumber(repository),
        ],
      );
      nodes = tagsDrawn(nodes, read: plain.parseInline);
    }
  } on Error {
    return [md.Element.text('p', text)];
  }
  return targets.chats.isEmpty && chats.isEmpty && repository == null
      ? nodes
      : _asWrittenInLinks(nodes);
}

/// Where [text], plain words said on GitHub in [repository], as a commit's
/// message, names an issue's or a pull request's number, and the link each is
/// ([_GitHubNumber]); none in what stands between backticks, which is code
/// there too.
List<({int start, int end, Uri link})> gitHubNumbersIn(
  String text,
  String repository,
) {
  final code = [
    for (final match in _codeBetween.allMatches(text)) (match.start, match.end),
  ];
  return [
    for (final match in _GitHubNumber.written.allMatches(text))
      if (!code.any((each) => match.start >= each.$1 && match.end <= each.$2))
        (
          start: match.start,
          end: match.end,
          link: numberOnGitHub(match[1] ?? repository, int.parse(match[2]!)),
        ),
  ];
}

/// Code in plain words: what stands between a run of backticks and the next one
/// as long, over several lines too.
final _codeBetween = RegExp(r'(?<!`)(`+)(?!`)[^]*?(?<!`)\1(?!`)');

/// The page on GitHub of [repository]'s issue or pull request [number]: an
/// issue's, which GitHub takes to the pull request's where it's one.
Uri numberOnGitHub(String repository, int number) =>
    Uri.https('github.com', '/$repository/issues/$number');

/// An issue's or a pull request's number as GitHub's words name one (A770),
/// `#12` of the [repository] they're said in, or another's, `owner/name#12`:
/// a link to it, its words as written. It comes after no letter or digit of any
/// script, `_`, `/`, `#`, `&`, `-` or `.`, and before no letter, digit or `_`, so
/// that `v#12`, `café#12`, an address's `/#12` or `#12th` names none. One in code stays as
/// written, and one in a link's own words is the link's
/// ([_asWrittenInLinks]).
class _GitHubNumber extends md.InlineSyntax {
  _GitHubNumber(this.repository) : super(_number);

  final String repository;

  static const _number =
      r'(?:([A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+))?#([1-9][0-9]{0,8})';
  static const _word = r'\p{L}\p{M}\p{N}_';

  /// It in any words, with what stands before and after it.
  static final written = RegExp(
    '(?<![$_word/#&.-])$_number(?![$_word])',
    unicode: true,
  );

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final match = written.matchAsPrefix(
      parser.source,
      startMatchPos ?? parser.pos,
    );
    if (match == null) return false;
    parser.writeText();
    if (onMatch(parser, match)) parser.consume(match.end - match.start);
    return true;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final whole = match[0]!;
    parser.addNode(
      md.Element.text('a', whole)
        ..attributes['href'] =
            '${numberOnGitHub(match[1] ?? repository, int.parse(match[2]!))}'
        ..attributes[_written] = whole,
    );
    return true;
  }
}

/// A web address written bare whose name has no dot, as
/// `http://localhost:3000/tide?berth=4`, a machine's, `http://harbor:8080`,
/// or `http://[::1]:3000`: a link, as GitHub's flavour makes one of an
/// address with a dot, and where it does, at a line's start, after a space,
/// or after `*`, `_`, `~`, `(` or `>`. It ends before what ends the sentence
/// around it ([addressIn]). One in code, or in a link's own words, stays as
/// written.
class NearAddressSyntax extends md.InlineSyntax {
  NearAddressSyntax() : super(_address, caseSensitive: false);

  /// Its scheme, its name or its IPv6 address, then its port and its path. A
  /// name that goes on, by a dot, or as the user an address names before its
  /// `@`, is none.
  static const _address =
      r'https?://(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?|\[[0-9a-f:.]+\])'
      r'(?::[0-9]{1,5})?(?![a-z0-9@%-]|_+\w|\.\w|:[\w@])(?:[/?#][^\s<]*)?';

  static const _before = '\n *_~(>';

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final at = startMatchPos ?? parser.pos;
    if (at > 0 && !_before.contains(parser.source[at - 1])) return false;
    final match = pattern.matchAsPrefix(parser.source, at);
    if (match == null) return false;
    final written = addressIn(match[0]!);
    final address = Uri.tryParse(written);
    if (address == null || address.host.isEmpty) return false;
    String kept(String words) => parser.encodeHtml
        ? const HtmlEscape(HtmlEscapeMode.attribute).convert(words)
        : words;
    parser
      ..writeText()
      ..addNode(
        md.Element.text('a', kept(written))
          ..attributes['href'] = kept('$address'),
      )
      ..consume(written.length);
    return true;
  }

  /// Never asked: [tryMatch] reads the whole of it.
  @override
  bool onMatch(md.InlineParser parser, Match match) => false;
}

/// What ends a sentence or a Markdown mark after an address.
const _closing = '''.,;:!?*_~'"''';

/// [written], an address and what stands against it, without what ends the
/// sentence after it: its marks, and a bracket it doesn't open itself.
String addressIn(String written) {
  // How many more of each bracket close in it than open, counted once, then
  // kept as its end moves back.
  final unopened = {
    for (final (opening, closing) in const [('(', ')'), ('[', ']'), ('{', '}')])
      closing:
          closing.allMatches(written).length -
          opening.allMatches(written).length,
  };
  var end = written.length;
  while (end > 0) {
    final last = written[end - 1];
    if (unopened[last] case final more? when more > 0) {
      unopened[last] = more - 1;
    } else if (!_closing.contains(last)) {
      break;
    }
    end--;
  }
  return written.substring(0, end);
}

/// An image, whose words are kept as they were written, which the bubble
/// and a line draw in its place: the parser's own writes them as an HTML
/// attribute holds them, `&quot;` for a quote, whether or not it keeps a
/// text's HTML as written.
class ImageWordsSyntax extends md.ImageSyntax {
  @override
  md.Element createNode(
    String destination,
    String? title, {
    required List<md.Node> Function() getChildren,
  }) {
    final words = getChildren();
    return super.createNode(destination, title, getChildren: () => words)
      ..attributes['alt'] = [
        for (final node in words)
          switch (node) {
            md.Element(tag: 'img', :final attributes) => attributes['alt'],
            _ => node.textContent,
          },
      ].join();
  }
}

final _onTheWeb = RegExp('^(https?:)?//', caseSensitive: false);

/// What stands for [picture], an `img`, among words: its own, or its file's name
/// where it has none; and its address for one on the web, which no page asks for
/// (review.md, *A Markdown file reads as its page*).
String pictureWordsOf(md.Element picture) {
  final address = picture.attributes['src'] ?? '';
  if (_onTheWeb.hasMatch(address)) return address;
  final words = picture.attributes['alt'] ?? '';
  if (words.trim().isNotEmpty) return words.replaceAll(fileBreaks, ' ');
  // One written whole in its address has no name.
  if (address.startsWith('data:')) return address.split(RegExp('[;,]')).first;
  final path = address.split(RegExp('[?#]')).first;
  final name = path
      .split('/')
      .lastWhere(
        (part) => part.isNotEmpty,
        orElse: () => address,
      );
  try {
    return Uri.decodeComponent(name);
  } on ArgumentError {
    return name;
  } on FormatException {
    return name;
  }
}

/// The numbers of the images, of the [images] a message of yours carried,
/// whose tokens its [text] holds where your bubble draws them as markers:
/// none in code, none past its images (A66).
Set<int> markedImagesIn(String text, int images) {
  if (images == 0 || !imageTokens.hasMatch(text)) return const {};
  final numbers = <int>{};
  void visit(md.Node node) {
    if (node is! md.Element) return;
    if (node.tag == imageTag) numbers.add(imageIn(node));
    node.children?.forEach(visit);
  }

  _parse(text, images: images).forEach(visit);
  return numbers;
}

/// The token of one of the [images] a message of yours carried, where it
/// stood in your words (A66): `[image 1]`, read among Markdown's own
/// syntaxes, so that one in code stays as written, which the bubble draws
/// as the image's numbered marker ([imageTag]). One whose number is past
/// the images stays as written.
class _ImageToken extends md.InlineSyntax {
  _ImageToken(this.images) : super(imageTokens.pattern, startCharacter: _open);

  final int images;

  /// The code unit of the `[` it starts with.
  static const _open = 0x5B;

  /// Leaves a token past the images to the other syntaxes, as written: an
  /// [onMatch] that declines leaves the parser where it stood, so the
  /// token is declined here, before it matches.
  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final match = pattern.matchAsPrefix(
      parser.source,
      startMatchPos ?? parser.pos,
    );
    final number = match == null ? null : int.tryParse(match[1]!);
    return number != null &&
        number <= images &&
        super.tryMatch(parser, startMatchPos);
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text(imageTag, match[1]!));
    return true;
  }
}

/// An @ naming an agent the app lists by one of the names in [bare]
/// (mentions.md, *Every message draws its mentions as chips*), its chat's
/// team's first, else every other chat's ([MentionTargets.bare]), which the
/// Markdown parser reads among its own syntaxes, so that one in code or in
/// a link's address stays as written. It reads an @ as the server does (SPEC
/// §20, *Names*): not after a letter, a digit, `_`, `-` or another @, nor
/// before one, so that an address or a longer name names no one, the
/// longest name first. An @ written out with its chat is the written
/// mention's, whatever its words start with ([_WrittenMention]). It parses
/// to a mention's element ([mentionTag]).
class _Mention extends md.InlineSyntax {
  _Mention(this.bare)
    : super(
        '(?<![A-Za-z0-9_@-])@('
        '${([...bare.keys]..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|')}'
        ')(?![A-Za-z0-9_-])',
        startCharacter: _at,
      );

  final Map<String, ChatId> bare;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final name = match[1]!;
    parser.addNode(_mentionElement(Mention(bare[name]!, name)));
    return true;
  }
}

/// A skill, a command or a file you picked, as your words reached their
/// agent in its own form (A175; shortcuts.md, *What the agent gets*): the
/// agent's mark before a skill's name the agent lists, before a command's
/// it lists at the message's start, and before a file's path, quoted where
/// it holds a space (Claude's `@`). Each parses to its pick's element
/// ([pickTag]), read among Markdown's syntaxes so that one in code or in
/// a link's address stays as written. A name the lists don't hold, and a
/// file of an agent that takes a path alone, with no mark, stays as
/// written: nothing marks it (the coordinator's answer 1 on A175). A file
/// is one the app lists, as an @ draws a chat's chip only where the app
/// lists the chat (mentions.md): of the chat's worktree, in Files' tree, or
/// on the machine, from `~/` or `/`; any other @ stays as written.
class _WrittenPicks extends md.InlineSyntax {
  _WrittenPicks(
    super.pattern,
    this.kind, {
    required String mark,
    this.once = false,
  }) : super(startCharacter: mark.codeUnitAt(0));

  final ChipKind kind;

  /// Whether it reads one alone, the first, as a command at the message's
  /// start.
  final bool once;
  var _read = false;

  /// The syntaxes [text], your words to an agent, reads its picks with, as
  /// [picks] name them: a file by its absolute path alone, as every pick
  /// sends one (A175's ruling), with nothing read of where it is.
  static List<md.InlineSyntax> of(String text, AgentPicks picks) {
    String names(List<String> of) => ([
      ...of,
    ]..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|');
    // An absolute path, quoted where it holds a space, else up to what ends
    // it.
    const quoted = r'/[^"\n]*';
    const bare = r'/[^\s"]*[^\s".,;:!?)\]]';
    final commandMark = picks.commandMark;
    final command = commandMark == null
        ? null
        : switch (writtenCommandIn(text, commandMark)) {
            final name? when picks.commands.contains(name) => name,
            _ => null,
          };
    return [
      if (command != null)
        _WrittenPicks(
          '${RegExp.escape(commandMark!)}(${RegExp.escape(command)})'
          r'(?![\w:-])',
          ChipKind.command,
          mark: commandMark,
          once: true,
        ),
      if (picks.skillMark case final mark? when picks.skills.isNotEmpty)
        _WrittenPicks(
          r'(?<![A-Za-z0-9_$/-])'
          '${RegExp.escape(mark)}(${names(picks.skills)})'
          r'(?![\w:-])',
          ChipKind.skill,
          mark: mark,
        ),
      if (picks.fileMark case final mark?)
        _WrittenPicks(
          '(?<![A-Za-z0-9_@-])${RegExp.escape(mark)}'
          '(?:"($quoted)"|($bare)'
          r'(?![^\s".,;:!?)\]]))',
          ChipKind.file,
          mark: mark,
        ),
    ];
  }

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) =>
      !(once && _read) && super.tryMatch(parser, startMatchPos);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    _read = true;
    parser.addNode(_pickElement(ShortcutChip(kind, match[1] ?? match[2]!)));
    return true;
  }
}

/// The command [text] starts with, after [mark], by its name, as an agent
/// takes one at a message's start; null for none.
String? writtenCommandIn(String text, String mark) {
  final words = text.trimLeft();
  if (!words.startsWith(mark)) return null;
  return RegExp(
    r'^[A-Za-z0-9](?:[\w:.-]*\w)?',
  ).stringMatch(words.substring(mark.length));
}

/// A mention as your words went out of the box, `@app-implementer (chat
/// 8)` (mentions.md, *A mention sends nothing anywhere*), which is its
/// chat's: of a chat [targets] lists, by a name it goes by, it parses to
/// the mention's element as a bare one does; any other, of a chat gone or
/// renamed, stays as written, whole, so that no name it starts with names
/// another chat (A85, rounds 1 and 2).
class _WrittenMention extends md.InlineSyntax {
  _WrittenMention(this.targets)
    : super(writtenMentions.pattern, startCharacter: _at);

  final MentionTargets targets;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(switch (targets.writtenAs(
      match[1]!,
      ChatId(int.parse(match[2]!)),
    )) {
      final mention? => _mentionElement(mention),
      null => md.Text(match[0]!),
    });
    return true;
  }
}

/// A chat written by its number, `chat 26` or `chat:26`, as agents write one
/// (mentions.md, *A chat written by its number is its chip too*; L181),
/// read among Markdown's own syntaxes, so that one in code or in a URL
/// stays as written: of a chat [chats] lists, it parses to that chat's
/// mention, by its name now, as a mention's element ([mentionTag]) that
/// keeps its words ([_written]), or, read as a line's words ([line]), to
/// `@name`, plain. A number the app lists no chat by stays as written.
/// `@name (chat N)` is the written mention's, whole, before this reads its
/// `chat N` ([_WrittenMention]).
///
/// A list of them, `chats 16 and 25` (L185), parses to a chip for each,
/// the word `chats` gone and the words between kept, only while the app
/// lists every chat in it; else the whole list stays as written. The first
/// chip keeps `chats 16`, the others their numbers, so that a link's words
/// read as written again.
class _ChatByNumber extends md.InlineSyntax {
  _ChatByNumber(this.chats, {this.line = false}) : super(chatNumbers.pattern);

  final ChatNames chats;
  final bool line;

  /// The code units of the `c` and the `C` it starts with.
  static const _lower = 0x63, _upper = 0x43;

  /// The tag of a chat by its number as a line reads it, its words `@name`,
  /// which a line draws plain.
  static const _lineTag = 'chat-name';

  /// Leaves a number the app lists no chat by to the other syntaxes, as
  /// written, as [_ImageToken.tryMatch] does.
  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final at = startMatchPos ?? parser.pos;
    final unit = parser.source.codeUnitAt(at);
    if (unit != _lower && unit != _upper) return false;
    final match = pattern.matchAsPrefix(parser.source, at);
    final numbers = match == null ? null : _numbersIn(match);
    return numbers != null &&
        numbers.every((number) => chats.numbered(number) != null) &&
        super.tryMatch(parser, startMatchPos);
  }

  /// The numbers [match] writes: its one chat's, or each of its list's.
  static List<int>? _numbersIn(Match match) => switch ((match[1], match[2])) {
    (final one?, _) => [int.parse(one)],
    (null, final list?) => [
      for (final number in chatListNumbers.allMatches(list))
        int.parse(number[0]!),
    ],
    (null, null) => null,
  };

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final whole = match[0]!;
    final list = match[2];
    if (list == null) {
      parser.addNode(_chip(int.parse(match[1]!), whole));
      return true;
    }
    // `chats `, which the first chip keeps.
    final lead = whole.substring(0, whole.length - list.length);
    var from = 0;
    for (final number in chatListNumbers.allMatches(list)) {
      if (number.start > from) {
        parser.addNode(md.Text(list.substring(from, number.start)));
      }
      parser.addNode(
        _chip(
          int.parse(number[0]!),
          from == 0 ? '$lead${number[0]}' : number[0]!,
        ),
      );
      from = number.end;
    }
    return true;
  }

  /// Chat [number]'s chip, or its `@name` on a line, keeping [written].
  md.Element _chip(int number, String written) {
    final mention = chats.numbered(number)!;
    return (line
          ? md.Element.text(_lineTag, '@${mention.name}')
          : _mentionElement(mention))
      ..attributes[_written] = written;
  }
}

/// [nodes], with each chat written by its number inside a link's words
/// back as written ([_ChatByNumber]), and each number of GitHub's
/// ([_GitHubNumber]): a link's words are the link's, and a chip or a link in
/// them would take a click away from it.
List<md.Node> _asWrittenInLinks(List<md.Node> nodes) {
  void unmark(md.Element element, {required bool inLink}) {
    final children = element.children;
    if (children == null) return;
    final linked = inLink || element.tag == 'a';
    for (final (index, child) in children.indexed) {
      if (child is! md.Element) continue;
      switch (child.attributes[_written]) {
        case final words? when linked:
          children[index] = md.Text(words);
        case null:
          unmark(child, inLink: linked);
        case _:
      }
    }
  }

  for (final node in nodes) {
    if (node is md.Element) unmark(node, inLink: false);
  }
  return nodes;
}

/// A mention written out, `@app-reviewer (chat 92)`, as a line's words read
/// it, the rail's and a notification's, read most (the coordinator's gate on
/// A85): `@app-reviewer`, plain, its chat's number left out; one in code
/// stays as written.
class _MentionAsName extends md.InlineSyntax {
  _MentionAsName() : super(writtenMentions.pattern, startCharacter: _at);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Text('@${match[1]}'));
    return true;
  }
}

/// The first line of a message's words as its Markdown reads them, with no
/// marks: those its line draws ([lineRunsOf]), each chat [chats] lists
/// written by its number `@name`, and none of the tags of words said
/// [onGitHub].
String firstLineOf(
  String text, {
  ChatNames chats = ChatNames.none,
  bool onGitHub = false,
}) => lineRunsOf(
  text,
  first: true,
  chats: chats,
  onGitHub: onGitHub,
).map((run) => run.words).join();

/// A message's words as its bubble reads them, with no marks, every
/// block's, a block a line, as its lines read them where they show them
/// all ([lineRunsOf]), or as a table's cell's where [inline]: what a Find
/// looks in for the words you see (A295), whatever marks they're written
/// with, and whatever tags, for words said [onGitHub].
String messageWordsOf(
  String text, {
  bool inline = false,
  bool onGitHub = false,
}) => lineRunsOf(
  text,
  first: false,
  inline: inline,
  onGitHub: onGitHub,
).map((run) => run.words).join();

/// The runs of an issue's or a pull request's [title], as GitHub reads one:
/// its code spans, their backticks off, and nothing else, so that
/// `__init__`, `**` and a link's brackets stand as typed.
List<LineRun> titleRunsOf(String title) {
  final runs = <LineRun>[];
  _runsOf(
    md.Document(
      extensionSet: md.ExtensionSet.none,
      encodeHtml: false,
      withDefaultInlineSyntaxes: false,
      inlineSyntaxes: [md.CodeSyntax()],
    ).parseInline(title),
    const LineMarks(),
    runs,
    first: false,
  );
  return runs;
}

/// The name of a chat started on an issue or a pull request titled [title]:
/// its words, as GitHub reads them ([titleRunsOf]).
String startedNameOf(String title) => titleWordsOf(title);

/// An issue's or a pull request's [title] as its words alone, as GitHub
/// reads them ([titleRunsOf]), where nothing draws its code: read aloud, in
/// a toast or in a sentence.
String titleWordsOf(String title) =>
    titleRunsOf(title).map((run) => run.words).join();

/// What a Find looks in for an issue's or a pull request's [title]: its
/// words as they're drawn ([titleWordsOf]), so that words typed across its
/// code find it, and as it was typed, so that a backtick does too.
List<String> titleTextsOf(String title) => [titleWordsOf(title), title];

/// The runs of [text]'s line, or of its lines, as a message's line draws
/// them (A69): their bold, italic, struck and code words so marked, a link
/// as its words and an image as its own, and never a mark as written.
///
/// Its [first] line alone: the words of the first block that has any, such
/// as a paragraph, a heading, a list's item or a code block's code, up to
/// their first line break. A block's words are all those of its own line,
/// formatted or not, and none of a block it holds, such as a list in a
/// list's item. Otherwise every block's words, each block on lines of its
/// own, a list's item after its disc or its number. One of GitHub's alerts'
/// first words stand after its name, `Note: ` (A714). Where Markdown reads
/// none, its first line, or its words, as written. Words that hold no
/// blocks, [inline], as a table's cell's, are read as GitHub reads a cell.
///
/// A mention written out reads `@name` alone, and so does a chat [chats]
/// lists written by its number, `chat 26` (L181), as the rail's line and a
/// notification's have it. A line that draws [chips], as a run's and an
/// information line's do (L248), has each chat it lists written by its
/// number as its chip's run instead ([LineRun.chip]).
///
/// Words read [written] are a run as written, Markdown's marks too, as a
/// tool's summary is: only its chats by their numbers are read, by the same
/// syntax.
///
/// Words said [onGitHub] show none of their tags ([tagsDrawn]; L772): what folds
/// reads by its name, then what it holds. Those of a cell, [inline], stand as
/// written.
///
/// Each text keeps its runs once read: a long message is read once, however
/// often its row is drawn. Words that write no chat by its number read
/// alike whatever [chats] lists.
List<LineRun> lineRunsOf(
  String text, {
  required bool first,
  bool inline = false,
  ChatNames chats = ChatNames.none,
  bool chips = false,
  bool written = false,
  bool onGitHub = false,
}) {
  final named = chats.isEmpty || !chatNumbers.hasMatch(text)
      ? ChatNames.none
      : chats;
  if (written && named.isEmpty) return [LineRun(text)];
  final tags = onGitHub && text.contains('<');
  final key = (text, first, inline, named, chips, written, tags);
  if (_read.remove(key) case final runs?) return _read[key] = runs;
  if (_read.length == _readMost) _read.remove(_read.keys.first);
  return _read[key] = written
      ? _readWritten(text, chats: named)
      : inline
      ? _readCell(text, first: first, chats: named, chips: chips)
      : _readLines(
          text,
          first: first,
          chats: named,
          chips: chips,
          onGitHub: tags,
        );
}

final _read =
    <(String, bool, bool, ChatNames, bool, bool, bool), List<LineRun>>{};

/// The runs of [text] as written, each chat [chats] lists by its number its
/// chip's, read by the syntax a message reads them with ([_ChatByNumber])
/// and no other.
List<LineRun> _readWritten(String text, {required ChatNames chats}) {
  final runs = <LineRun>[];
  _runsOf(
    md.Document(
      extensionSet: md.ExtensionSet.none,
      encodeHtml: false,
      withDefaultInlineSyntaxes: false,
      inlineSyntaxes: [_ChatByNumber(chats)],
    ).parseInline(text),
    const LineMarks(),
    runs,
    first: false,
  );
  return runs;
}

/// How many texts' lines are kept read: more than a screen shows at once.
const _readMost = 512;

/// The runs of [text] read as GitHub reads a table's cell, its words alone.
List<LineRun> _readCell(
  String text, {
  required bool first,
  required ChatNames chats,
  bool chips = false,
}) {
  final runs = <LineRun>[];
  _runsOf(
    _asWrittenInLinks(
      md.Document(
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
        inlineSyntaxes: [
          ImageWordsSyntax(),
          NearAddressSyntax(),
          _MentionAsName(),
          if (!chats.isEmpty) _ChatByNumber(chats, line: !chips),
        ],
      ).parseInline(text),
    ),
    const LineMarks(),
    runs,
    first: first,
  );
  return runs.any((run) => run.words.trim().isNotEmpty)
      ? _trimmed(runs)
      : [LineRun(text.trim())];
}

List<LineRun> _readLines(
  String text, {
  required bool first,
  required ChatNames chats,
  bool chips = false,
  bool onGitHub = false,
}) {
  final lines = <List<LineRun>>[];
  // What the next line leads with on lines of their own: its list item's
  // disc, or its number and a stop, as the bubble draws them.
  String? item;
  // And with an alert's name, before its first words, wherever they show.
  String? alert;
  void visit(List<md.Node> nodes, {md.Element? list}) {
    var own = <md.Node>[];
    void close() {
      if (first && lines.isNotEmpty) return;
      final runs = <LineRun>[];
      _runsOf(own, const LineMarks(), runs, first: first);
      own = [];
      if (!runs.any((run) => run.words.trim().isNotEmpty)) return;
      lines.add([
        if (alert case final name?) LineRun(name),
        if (item case final lead? when !first) LineRun(lead),
        ...runs,
      ]);
      item = null;
      alert = null;
    }

    for (final (index, node) in nodes.indexed) {
      if (node is md.Element && _blocks.contains(node.tag)) {
        close();
        if (node.tag == 'li' && list != null) {
          item = list.tag == 'ol'
              ? '${(int.tryParse(list.attributes['start'] ?? '') ?? 1) + index}. '
              : '• ';
        }
        if (alertOf(node) case final kind?) alert = '${kind.label}: ';
        visit(node.children ?? const [], list: node);
        item = null;
        if (node.tag == 'blockquote') alert = null;
      } else {
        own.add(node);
      }
    }
    close();
  }

  final read = _parse(
    text,
    chats: chats,
    line: true,
    chips: chips,
    onGitHub: onGitHub,
  );
  visit(read);
  if (lines.isEmpty) {
    // A comment alone, as an issue template's, says nothing.
    if (onGitHub && read.isEmpty) return const [LineRun('')];
    final written = text.trim();
    return [LineRun(first ? written.split('\n').first.trim() : written)];
  }
  return [
    for (final (index, line) in lines.indexed) ...[
      if (index > 0) const LineRun('\n'),
      ..._trimmed(line),
    ],
  ];
}

/// [line]'s runs without the room before its first words and after its
/// last, such as the line break that ends a code block's code.
List<LineRun> _trimmed(List<LineRun> line) {
  final runs = [...line];
  while (runs.first.words.trim().isEmpty) {
    runs.removeAt(0);
  }
  while (runs.last.words.trim().isEmpty) {
    runs.removeLast();
  }
  final start = runs.first;
  if (start.chip == null) {
    runs.first = LineRun(start.words.trimLeft(), start.marks);
  }
  final end = runs.last;
  if (end.chip == null) runs.last = LineRun(end.words.trimRight(), end.marks);
  return runs;
}

/// Adds the runs of [nodes], a block's own, with [marks] and each node's
/// own, to [runs]: up to the first line break past its first words when
/// [first], which it returns whether it reached; with [ofPage], as a page reads
/// them ([wordRunsOf]). A chat's mention adds its chip's run.
bool _runsOf(
  List<md.Node> nodes,
  LineMarks marks,
  List<LineRun> runs, {
  required bool first,
  bool ofPage = false,
}) {
  bool add(String words) {
    final begun = runs.any((run) => run.words.trim().isNotEmpty);
    final from = first && !begun ? words.trimLeft() : words;
    final end = first ? from.indexOf('\n') : -1;
    runs.add(LineRun(end < 0 ? from : from.substring(0, end), marks));
    return end >= 0;
  }

  bool picture(md.Element element) {
    runs.add(
      LineRun(
        pictureWordsOf(element),
        marks._ofPicture(element),
      ),
    );
    return false;
  }

  bool chip(md.Element mention) {
    runs.add(LineRun.chip(mentionIn(mention)));
    return false;
  }

  for (final node in nodes) {
    final ended = switch (node) {
      md.Text(:final text) => add(
        ofPage ? text.replaceAll(fileBreaks, ' ') : text,
      ),
      md.Element(tag: mentionTag) => chip(node),
      md.Element(tag: 'br') => add('\n'),
      md.Element(tag: 'img') when ofPage => picture(node),
      md.Element(tag: 'img') => add(node.attributes['alt'] ?? ''),
      md.Element(:final children?) => _runsOf(
        children,
        marks._and(node),
        runs,
        first: first,
        ofPage: ofPage,
      ),
      _ => false,
    };
    if (ended) return true;
  }
  return false;
}

/// The runs of [nodes], the words of one block of a page, as a page reads
/// them: a line break of its file is a space, and one of its own stays. A picture
/// is its words ([pictureWordsOf]), in a run of its own ([LineMarks.picture]).
List<LineRun> wordRunsOf(List<md.Node> nodes) {
  final runs = <LineRun>[];
  _runsOf(nodes, const LineMarks(), runs, first: false, ofPage: true);
  return runs;
}

/// A line break in a paragraph's file, with the spaces around it.
final fileBreaks = RegExp(r' ?\n *');

/// Some of a line's words, and the [marks] they are drawn with.
final class LineRun {
  const LineRun(this.words, [this.marks = const LineMarks()]) : chip = null;

  /// A chat's chip ([chip]), its words `@name`, as a line reads it.
  LineRun.chip(Mention this.chip)
    : words = '@${chip.name}',
      marks = const LineMarks();

  final String words;
  final LineMarks marks;

  /// The chat whose chip it draws in place of its words; null for words.
  final Mention? chip;
}

/// The marks a line draws: bold, italic, struck and code, as the bubble's
/// own; and the address of the [link] that holds it, and of the [picture] it
/// stands for, none for none.
final class LineMarks {
  const LineMarks({
    this.bold = false,
    this.italic = false,
    this.struck = false,
    this.code = false,
    this.link,
    this.picture,
    this.alt,
  });

  final bool bold;
  final bool italic;
  final bool struck;
  final bool code;
  final String? link;

  /// Told of a page's words alone ([wordRunsOf]).
  final String? picture;

  /// The words the file gives that picture, whatever stands for it here
  /// ([pictureWordsOf]); null for none.
  final String? alt;

  /// Whether words with these marks are drawn as those with [other]'s, in a
  /// link or not, wherever each goes.
  bool drawsAs(LineMarks other) =>
      other.bold == bold &&
      other.italic == italic &&
      other.struck == struck &&
      other.code == code;

  /// These marks and [element]'s, a Markdown one.
  LineMarks _and(md.Element element) => LineMarks(
    bold: bold || element.tag == 'strong',
    italic: italic || element.tag == 'em',
    struck: struck || element.tag == 'del',
    code: code || element.tag == 'code',
    link: element.tag == 'a' ? element.attributes['href'] : link,
  );

  LineMarks _ofPicture(md.Element picture) => LineMarks(
    bold: bold,
    italic: italic,
    struck: struck,
    code: code,
    link: link,
    picture: picture.attributes['src'] ?? '',
    alt: picture.attributes['alt'],
  );
}

/// The tags of the blocks Markdown parses to, which hold lines of their own;
/// every other tag is formatting within a line, such as bold or a code span.
const _blocks = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'blockquote',
  'pre',
  'hr',
  'ul',
  'ol',
  'li',
  'table',
  'thead',
  'tbody',
  'tr',
  'th',
  'td',
  'section',
  foldTag,
  summaryTag,
};
