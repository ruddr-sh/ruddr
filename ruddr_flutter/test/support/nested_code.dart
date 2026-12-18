import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat;
import 'package:ruddr_flutter/src/model/files.dart' show FilesPosition;
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import 'files_fixtures.dart';
import 'review_fixtures.dart';
import 'work_fixtures.dart';

// Code four scopes deep (A152), for the path bar, the scopes kept over the
// code, the cursor, its symbol's places and the brackets by depth, in a
// review and in Files alike. Every word of it is made up.

/// A picker four scopes deep: a class, whose method `pick` holds a function
/// `keep`, which holds a function `note`, whose 60 lines are long enough to
/// scroll through; then a second method, `drop`. Pick's parameter `model`
/// is declared on line 2 and read on line 3.
abstract final class NestedCode {
  static const path = 'lib/src/nested/picker.dart';

  /// A file beside it, in its folder.
  static const keeperPath = 'lib/src/nested/keeper.dart';
  static const keeper = ['void keepAll() {}'];

  /// Line [n] of note's body, 6 to 65, a bracket in its string.
  static String noteLine(int n) => "        log('($n) noted');";

  static final lines = [
    'class Picker {',
    '  void pick(Model model) {',
    '    final picked = model;',
    '    void keep(Model each) {',
    '      void note(String words) {',
    for (var n = 6; n <= 65; n++) noteLine(n),
    '      }',
    '      note(picked.name);',
    '    }',
    '    keep(picked);',
    '  }',
    '',
    '  void drop(Model model) {}',
    '}',
  ];

  /// Its lines by their numbers, from 1.
  static String line(int number) => lines[number - 1];

  /// Its symbols as Dart's server reads them, each from its first word to
  /// past its closing brace: Picker, holding pick and drop; pick holding
  /// keep, and keep holding note.
  static const symbols = [
    CodeSymbol(
      name: 'Picker',
      kind: 5,
      line: 1,
      endLine: 73,
      end: 1,
      nameLine: 1,
      nameStart: 6,
      nameLength: 6,
      children: [
        CodeSymbol(
          name: 'pick',
          kind: 6,
          line: 2,
          start: 2,
          endLine: 70,
          end: 3,
          nameLine: 2,
          nameStart: 7,
          nameLength: 4,
          children: [
            CodeSymbol(
              name: 'keep',
              kind: 12,
              line: 4,
              start: 4,
              endLine: 68,
              end: 5,
              nameLine: 4,
              nameStart: 9,
              nameLength: 4,
              children: [
                CodeSymbol(
                  name: 'note',
                  kind: 12,
                  line: 5,
                  start: 6,
                  endLine: 66,
                  end: 7,
                  nameLine: 5,
                  nameStart: 11,
                  nameLength: 4,
                ),
              ],
            ),
          ],
        ),
        CodeSymbol(
          name: 'drop',
          kind: 6,
          line: 72,
          start: 2,
          endLine: 72,
          end: 27,
          nameLine: 72,
          nameStart: 7,
          nameLength: 4,
        ),
      ],
    ),
  ];

  /// The names of the lines that name `model`, as Dart's server reads
  /// them.
  static const tokens = <int, List<CodeToken>>{
    2: [
      CodeToken(2, 4, CodeKind.keyword),
      CodeToken(7, 4, CodeKind.method),
      CodeToken(12, 5, CodeKind.type),
      CodeToken(18, 5, CodeKind.parameter),
    ],
    3: [
      CodeToken(4, 5, CodeKind.keyword),
      CodeToken(10, 6, CodeKind.variable),
      CodeToken(19, 5, CodeKind.parameter),
    ],
  };

  /// The places of `model`, as Dart's server marks them: declared on line
  /// 2, which writes it, and read on line 3.
  static const modelPlaces = <CodePlace>[
    (line: 2, start: 18, length: 5, write: true),
    (line: 3, start: 19, length: 5, write: false),
  ];

  /// The nested picker and its keeper, each added whole, the review's two
  /// files, its code read with [symbols] and the [lacks] of its server.
  static Review review({Set<CodePart> lacks = const {}}) =>
      ReviewPage.reviewOf(files: _files).withCode(
        path,
        ReviewFileCode(head: tokens, headSymbols: symbols, lacks: lacks),
      );

  /// The same review once a third commit moved its head, its files the
  /// same.
  static Review reviewAtThird() => ReviewPage.atThird(
    files: _files,
  ).withCode(path, ReviewFileCode(head: tokens, headSymbols: symbols));

  static final _files = [
    ReviewFile(
      path: path,
      status: ReviewFileStatus.added,
      changes: [_added('n1', lines)],
    ),
    ReviewFile(
      path: keeperPath,
      status: ReviewFileStatus.added,
      changes: [_added('n2', keeper)],
    ),
  ];

  /// A change adding [lines] whole.
  static ReviewChange _added(String id, List<String> lines) => ReviewChange(
    id: id,
    newStart: 1,
    newCount: lines.length,
    commits: const [ReviewPage.second],
    lines: [
      for (final (at, text) in lines.indexed)
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: at + 1,
          text: text,
          commit: ReviewPage.second,
        ),
    ],
  );

  /// A backend with the nested picker's [review], its texts given once
  /// shown, as the server's are, the [places] of its symbols, by their
  /// positions, the picker's [blame], and its [chats], the review's own
  /// unless given.
  static FakeBackend reviewBackend({
    Review? review,
    Map<ReviewPosition, List<CodePlace>> places = const {},
    CodeBlame? blame,
    List<Chat>? chats,
  }) => ReviewPage.backend(
    chats: chats,
    review: review ?? NestedCode.review(),
    files: {
      (ReviewPage.id, path, CodeSide.head): lines,
      (ReviewPage.id, keeperPath, CodeSide.head): keeper,
    },
    places: places,
    blames: {path: ?blame},
  )..sendsTexts = true;

  /// What A152 landed the picker in, its member, its round, and its
  /// commit's subject (A153).
  static const landed = CodeLanded(
    unit: 'A152',
    member: 'app-implementer',
    round: 3,
  );
  static const landedSubject = 'feat: The picker keeps its scopes';

  /// The picker's blame as git reads it (S199), [now] the window's clock,
  /// at [head], the review's, or none in Files: its first two lines Dana
  /// Reyes's of 20 September, a commit the review doesn't list; line 4 not
  /// committed yet; every other line [by] a unit, [landed] unless given,
  /// two hours before [now], in the review's second commit, which its
  /// team's review holds where [held] (L364).
  static CodeBlame blameAt(
    DateTime now, {
    String? head,
    CodeLanded by = landed,
    bool held = false,
  }) => CodeBlame(
    path: path,
    head: head,
    commits: [
      CodeBlameCommit(
        sha: ReviewPage.second,
        author: 'Robin Vale',
        at: now.subtract(const Duration(hours: 2)),
        subject: landedSubject,
        landed: [by],
        held: held,
      ),
      CodeBlameCommit(
        sha: 'd4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4',
        author: 'Dana Reyes',
        at: DateTime(2026, 9, 20, 10, 15),
        subject: 'refactor: Pick reads its model once',
      ),
      const CodeBlameCommit(
        sha: '0000000000000000000000000000000000000000',
        uncommitted: true,
      ),
    ],
    lines: [
      for (var number = 1; number <= lines.length; number++)
        switch (number) {
          1 || 2 => 1,
          4 => 2,
          _ => 0,
        },
    ],
  );

  /// Where `model`, on line 3, stands in the review's code.
  static const modelInReview = (
    page: ReviewPage.id,
    path: path,
    side: CodeSide.head,
    line: 3,
    start: 19,
  );

  /// Where `model`, on line 3, stands in kestrel's worktree.
  static const modelInFiles = (
    worktree: CodeFiles.kestrel,
    path: path,
    line: 3,
    start: 19,
  );

  /// kestrel's Code with the nested picker and its keeper among its files,
  /// their names and symbols as Dart's server reads them, and the [places]
  /// of their symbols, by their positions; its [chats], kestrel's work's
  /// unless given; and Design pages' team's review, [teamReview], which
  /// opens on its chat, where given (L364).
  static FakeBackend filesBackend({
    Map<FilesPosition, List<CodePlace>> places = const {},
    CodeBlame? blame,
    List<Chat>? chats,
    Review? teamReview,
  }) => CodeFiles.backend(
    chats: chats ?? CodeWork.chats,
    worktrees: CodeFiles.worktrees,
    files: [
      ...CodeFiles.files,
      CodeFiles.dart(path, '${lines.join('\n')}\n'),
      CodeFiles.dart(keeperPath, '${keeper.join('\n')}\n'),
    ],
    tokens: {...CodeFiles.tokens, (CodeFiles.kestrel, path): tokens},
    symbols: {(CodeFiles.kestrel, path): symbols},
    places: places,
    blames: {(CodeFiles.kestrel, path): ?blame},
    pages: [if (teamReview != null) ReviewPage.row],
    pageViews: {if (teamReview != null) ReviewPage.id: ReviewPage.viewOf()},
    reviews: {ReviewPage.id: ?teamReview},
    reviewOpens: {if (teamReview != null) ReviewPage.chat.id: ReviewPage.row},
  );
}

/// Blocks whose guide VS Code stands apart from where their opening line
/// starts its words (A355): an `if` whose condition wraps onto a second
/// line, its opening brace ending that one, and a call whose arguments run
/// over lines, its closing parenthesis after the last. Every word of it is
/// made up.
abstract final class GuideCode {
  static const path = 'lib/guides.dart';

  /// The `if` in its function: its braces on lines 3 and 5, its body on 4.
  static const wrapped = [
    'void check(bool first, bool second) {',
    '  if (first ||',
    '      second) {',
    '    work();',
    '  }',
    '}',
  ];

  /// The call in its function: its parentheses on lines 2 and 4.
  static const call = ['void run() {', '  foo(', '    a,', '    b);', '}'];

  /// A review whose one change adds [lines], all of the file.
  static FakeBackend reviewBackend(List<String> lines) =>
      oneChangeBackend(path: path, lines: lines, first: 1, last: lines.length);

  /// A review whose one change replaces [removed] with [added], the line
  /// between [opening] and [closing], which stand around it unchanged.
  static FakeBackend replacedBackend({
    required String opening,
    required String removed,
    required String added,
    required String closing,
  }) => ReviewPage.backend(
    review: ReviewPage.reviewOf(
      files: [
        ReviewFile(
          path: path,
          changes: [
            ReviewChange(
              id: 'replaced',
              oldStart: 1,
              oldCount: 3,
              newStart: 1,
              newCount: 3,
              commits: const [ReviewPage.second],
              lines: [
                ReviewLine(
                  kind: ReviewLineKind.context,
                  oldLine: 1,
                  newLine: 1,
                  text: opening,
                ),
                ReviewLine(
                  kind: ReviewLineKind.removed,
                  oldLine: 2,
                  text: removed,
                  commit: ReviewPage.second,
                ),
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: 2,
                  text: added,
                  commit: ReviewPage.second,
                ),
                ReviewLine(
                  kind: ReviewLineKind.context,
                  oldLine: 3,
                  newLine: 3,
                  text: closing,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    files: {
      (ReviewPage.id, path, CodeSide.base): [opening, removed, closing],
      (ReviewPage.id, path, CodeSide.head): [opening, added, closing],
    },
  )..sendsTexts = true;

  /// kestrel's Code with [lines] among its files.
  static FakeBackend filesBackend(List<String> lines) => CodeFiles.backend(
    chats: CodeWork.chats,
    worktrees: CodeFiles.worktrees,
    files: [...CodeFiles.files, CodeFiles.dart(path, '${lines.join('\n')}\n')],
  );
}

/// A review of one file at [path], its [lines] at the head, whose lines
/// [first] to [last] were added, the rest standing around them; its code
/// read with the [symbols] its language's server declares, its text given
/// once shown, as the server's is, and its [blame].
FakeBackend oneChangeBackend({
  required String path,
  required List<String> lines,
  required int first,
  required int last,
  List<CodeSymbol> symbols = const [],
  CodeBlame? blame,
}) {
  final change = ReviewChange(
    id: 'one',
    newStart: first,
    newCount: last - first + 1,
    commits: const [ReviewPage.second],
    lines: [
      for (var number = first; number <= last; number++)
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: number,
          text: lines[number - 1],
          commit: ReviewPage.second,
        ),
    ],
  );
  return ReviewPage.backend(
    review: ReviewPage.reviewOf(
      files: [
        ReviewFile(path: path, changes: [change]),
      ],
    ).withCode(path, ReviewFileCode(headSymbols: symbols)),
    files: {(ReviewPage.id, path, CodeSide.head): lines},
    blames: {path: ?blame},
  )..sendsTexts = true;
}
