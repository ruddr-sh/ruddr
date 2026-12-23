/// The form of a `NOTICES`: the copyrights and licences of what a build of
/// ours holds, as Flutter writes an app's own, each text once, under the
/// names it covers, and [separator] between two (S584).
///
/// The app reads Flutter's, those gathered in its assets and its server's
/// (ruddr_flutter/lib/src/licences.dart), and the tools that write the last
/// two (tool/notices.dart, tool/gather_notices.dart) write and read them
/// here. Those run with the Dart SDK alone, before any `pub get`, so this
/// imports no package.
library;

/// What Flutter puts between two texts of a `NOTICES`.
final separator = '\n${'-' * 80}\n';

/// One text, and the names it covers.
class Notice {
  Notice(Iterable<String> names, String text)
    : names = {...names},
      text = tidied(text);

  /// The [text] of [name], which something else carries: [version] says at
  /// which version, and in what.
  Notice.of(String name, String version, String text)
    : this([name], '${_headOf(['$name $version'])}\n\n${tidied(text)}');

  final Set<String> names;

  final String text;

  /// What it says it's of, where it was gathered from what carries it: each
  /// one's name and version. None for a LICENSE as its package has it.
  List<String> get of => _head.firstMatch(text)?[1]!.split('; ') ?? const [];

  /// Its text without the line that says what it's [of].
  String get body => text.replaceFirst(_head, '');

  /// [body]'s words, however its lines break: the same for each copy of one
  /// text.
  String get words => body.split(RegExp(r'\s+')).join(' ').trim();
}

final _head = RegExp(r'^Of (.+):\n\n');

String _headOf(Iterable<String> of) => 'Of ${of.join('; ')}:';

/// [text] with no blank lines around it, nor a line that would read as the
/// end of it.
String tidied(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\uFEFF', '')
    .replaceAll(separator, '\n${'-' * 79}\n')
    .replaceFirst(RegExp(r'^(?:[ \t]*\n)+'), '')
    .trimRight();

/// [notices] as a `NOTICES` file.
String written(Iterable<Notice> notices) =>
    '${notices.map((n) => '${n.names.join('\n')}\n\n${n.text}').join(separator)}\n';

/// The notices of a file [written] so, also where Git gave its lines
/// Windows' ends, as it does in a checkout there.
List<Notice> read(String file) => [
  for (final part in file.replaceAll('\r\n', '\n').split(separator))
    if (part.indexOf('\n\n') case final end when end > 0)
      Notice(part.substring(0, end).split('\n'), part.substring(end + 2)),
];

/// [notices] with each text once, by its [Notice.words], under every name it
/// covers and saying all it's of, by name and then by text, so the same
/// notices always give the same file.
List<Notice> merged(Iterable<Notice> notices) {
  final copies = <String, List<Notice>>{};
  for (final notice in notices) {
    (copies[notice.words] ??= []).add(notice);
  }
  return [
    for (final same in copies.values)
      Notice(
        {for (final notice in same) ...notice.names}.toList()..sort(byName),
        [
          if ({for (final notice in same) ...notice.of} case final of
              when of.isNotEmpty)
            _headOf(of.toList()..sort(byName)),
          same.first.body,
        ].join('\n\n'),
      ),
  ]..sort((a, b) {
    final byFirst = byName(a.names.first, b.names.first);
    return byFirst != 0 ? byFirst : a.text.compareTo(b.text);
  });
}

int byName(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
