import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';

/// Send notes lets a page's whole batch go in one pass (S494; the
/// owner's 9.5 s Send of 11 checks, its count falling one by one): every
/// thread read at once, every row moved in one transaction, which sends
/// them, then each thread's send entry written at once, its record of
/// that, and the rows told to every device back to back, so what waits to
/// be sent falls to none in one step; its agent still gets one message,
/// its lines in the order you wrote them, a review's notes on itself
/// first, and its chat shows them in that order, as they come and opened
/// again, over a restart too. A thread that can't be read
/// fails the Send with nothing sent, and none written in, or kept over a
/// restart; one that can't keep its send entry is logged, and what was
/// sent stays sent. One with nothing waiting changes nothing.
void main() {
  withServerpod(
    'Send notes at once',
    (sessionBuilder, _) {
      /// Opens design/index.html, in [caller]'s [repository], as its page
      /// on "design", with its notes set together, and returns its row's id.
      Future<int> openTogether(
        DecisionWorld world,
        String repository,
        Teammate caller,
      ) async {
        await writeIn(
          repository,
          'design/index.html',
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        final pageId = (await world.pageRowsOf(caller)).single.id!;
        await world.pages.setNotes(pageId, PageNotes.together);
        return pageId;
      }

      /// Notes [text] on page [pageId]'s #d, “Drawn”, in its version 1.
      Future<void> noteOnPage(
        DecisionWorld world,
        int pageId,
        String text,
      ) async {
        await world.pages.note(
          pageId,
          version: 1,
          path: '#d',
          element: 'Drawn',
          text: text,
        );
      }

      /// Opens [count] checks on the page on "design", each "Is card [n]
      /// drawn?" on its #d-card, as design/c1 on; returns their rows' ids
      /// in that order.
      Future<List<int>> openChecks(
        DecisionWorld world,
        Teammate caller,
        int count,
      ) async {
        for (var n = 1; n <= count; n++) {
          await world.decisions.open(
            caller.token,
            topic: 'design',
            kind: DecisionKind.check,
            waits: true,
            markdown: '# Is card $n drawn?',
            pageAt: '#d-card',
          );
        }
        return [for (final row in await world.rowsOf(caller)) row.id!];
      }

      /// Answers check [id] Done with your [note], with the page's notes.
      Future<void> answerDone(DecisionWorld world, int id, String note) =>
          world.decisions.answer(
            id,
            version: 1,
            options: [],
            note: note,
            withNotes: true,
          );

      /// Answers each of [checks] Done with your note "Seen c[n]", with the
      /// page's notes, in their order.
      Future<void> answerEach(DecisionWorld world, List<int> checks) async {
        for (final (index, id) in checks.indexed) {
          await answerDone(world, id, 'Seen c${index + 1}');
        }
      }

      /// The send entries of decision [id]'s thread, as the app gets it.
      Future<int> sendsIn(DecisionWorld world, int id) async =>
          (await untilDone(
                world.decisions.get(id).first,
                'decision $id\'s thread',
              )).thread!
              .where((entry) => entry.kind == DecisionEntryKind.send)
              .length;

      /// How many of [checks]' rows, and the page [pageId]'s, hold yours
      /// waiting to be sent, as the server reads them now.
      Future<int> waitingIn(
        DecisionWorld world,
        Teammate caller,
        int pageId,
        List<int> checks,
      ) async => [
        for (final row in await world.pageRowsOf(caller))
          if (row.id == pageId && row.sentUpTo < 1 && row.watchedUpTo < 1) row,
        for (final row in await world.rowsOf(caller))
          if (checks.contains(row.id) &&
              row.sentUpTo < 1 &&
              row.watchedUpTo < 1)
            row,
      ].length;

      /// The words of the lines of yours [caller]'s chat holds, its page's
      /// and its questions', in its order, as the app reads them on opening
      /// it.
      Future<List<String>> linesIn(
        DecisionWorld world,
        Teammate caller,
      ) async => [
        for (final line in (await world.streams.page(caller.chatId)).items)
          ?_wordsOfYours(line),
      ];

      /// The words of the first [count] lines of yours [caller]'s chat is
      /// told as they come, its page's and its questions', in the order
      /// they come, followed from now.
      Future<List<String>> linesComing(
        DecisionWorld world,
        Teammate caller,
        int count,
      ) => world.decisions.chatLines
          .where((told) => told.chatId == caller.chatId)
          .expand((told) => [?_wordsOfYours(told.line)])
          .take(count)
          .toList();

      /// The line its agent's watch gives your note [text] on the page on
      /// "design", at #d, “Drawn”.
      String pageNoteLine(String text) =>
          'design page note n1 on #d “Drawn” · “$text”';

      /// The line its agent's watch gives your answer Done "Seen c[n]" on
      /// design/c[n].
      String doneLine(int n) =>
          'design/c$n answer n1: Done · “Seen c$n” · '
          'ruddr decision settle design/c$n';

      group(
        'Given the page on "design" open by its coordinator, its notes set together, your note "Card drawn." on its #d, and 11 checks, design/c1 to design/c11, each answered Done with a note of yours, "Seen c1" to "Seen c11", in that order, all waiting with its notes,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late List<int> checks;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            await noteOnPage(world, pageId, 'Card drawn.');
            checks = await openChecks(world, coordinator, 11);
            await answerEach(world, checks);
          });

          group('when you send its notes,', () {
            late _Told told;
            late List<String> watched;

            setUpAll(() async {
              told = _Told.follow(
                world.pages.watch(),
                world.decisions.watch(),
                pageId: pageId,
                checks: checks,
              );
              await told.ready;
              await world.pages.sendNotes(pageId);
              await told.stop();
              watched = (await world.nextWatch(coordinator)).split('\n');
            });

            test(
              'then its agent was given one message, your page note\'s line, then the 11 answers\' lines, in the order you wrote them.',
              () {
                expect(watched, [
                  pageNoteLine('Card drawn.'),
                  for (var n = 1; n <= 11; n++) doneLine(n),
                ]);
              },
            );

            test(
              'then every device took the page\'s row and the 11 checks\' rows, each sent, in one turn of the server\'s work, none waiting to be sent after it.',
              () {
                expect(
                  (told.turns.toSet().length, told.turns.length, told.waiting),
                  (1, 12, 0),
                );
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, and 2 checks, design/c1 and design/c2, with c1 answered Done with your note "Seen c1", then your note "Card drawn." on its #d, then c2 answered Done with your note "Seen c2", all waiting with its notes,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            final checks = await openChecks(world, coordinator, 2);
            await answerDone(world, checks[0], 'Seen c1');
            await noteOnPage(world, pageId, 'Card drawn.');
            await answerDone(world, checks[1], 'Seen c2');
          });

          group('when you send its notes, and the chat is opened again,', () {
            late List<String> watched;
            late List<String> came;
            late List<String> opened;

            setUpAll(() async {
              final coming = linesComing(world, coordinator, 3);
              await world.pages.sendNotes(pageId);
              came = await untilDone(coming, 'the chat\'s 3 lines');
              watched = (await world.nextWatch(coordinator)).split('\n');
              opened = await linesIn(world, coordinator);
            });

            test(
              'then its agent was given one message, c1\'s answer\'s line, your page note\'s line, then c2\'s answer\'s line, in the order you wrote them.',
              () {
                expect(watched, [
                  doneLine(1),
                  pageNoteLine('Card drawn.'),
                  doneLine(2),
                ]);
              },
            );

            test(
              'then the chat was told the lines as they came in the order its agent was given them, "Seen c1", "Card drawn.", then "Seen c2".',
              () {
                expect(came, ['Seen c1', 'Card drawn.', 'Seen c2']);
              },
            );

            test(
              'then the chat opened again holds the lines in the order its agent was given them, "Seen c1", "Card drawn.", then "Seen c2".',
              () {
                expect(opened, ['Seen c1', 'Card drawn.', 'Seen c2']);
              },
            );
          });
        },
      );

      group(
        'Given the review of the branch "picker", one commit beyond main, which adds lib/picker.dart\'s five lines, opened on its coordinator\'s chat, its notes going together, your note on lines 2 to 3 of lib/picker.dart at its head, "Why two lines?", then your note on the review itself, "Is the picker the whole of it?", both waiting with its notes,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String head;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            head = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:2-3',
              element: '',
              address: head,
              text: 'Why two lines?',
            );
            await world.pages.note(
              pageId,
              version: 0,
              path: reviewItselfPath,
              element: '',
              text: 'Is the picker the whole of it?',
            );
          });

          group('when you send its notes, and the chat is opened again,', () {
            late List<String> watched;
            late List<String> came;
            late List<String> opened;

            setUpAll(() async {
              final coming = linesComing(world, coordinator, 2);
              await world.pages.sendNotes(pageId);
              came = await untilDone(coming, 'the chat\'s 2 lines');
              watched = (await world.nextWatch(coordinator)).split('\n');
              opened = await linesIn(world, coordinator);
            });

            test(
              'then its agent was given one message, your note on the review itself first, then the one on lines 2 to 3 (S206).',
              () {
                expect(watched, [
                  'review-picker page note n2 on the review · '
                      '“Is the picker the whole of it?”',
                  'review-picker page note n1 on lib/picker.dart:2-3 at '
                      '${head.substring(0, 7)} · “Why two lines?”',
                  '  2 | line 2',
                  '  3 | line 3',
                ]);
              },
            );

            test(
              'then the chat was told the lines as they came in the order its agent was given them, "Is the picker the whole of it?", then "Why two lines?".',
              () {
                expect(came, [
                  'Is the picker the whole of it?',
                  'Why two lines?',
                ]);
              },
            );

            test(
              'then the chat opened again holds the lines in the order its agent was given them, "Is the picker the whole of it?", then "Why two lines?".',
              () {
                expect(opened, [
                  'Is the picker the whole of it?',
                  'Why two lines?',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, and a check, design/c1, with your note "Card drawn." on its #d and c1 answered Done with your note "Seen c1" at one time, both waiting with its notes, and the server started again,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            final now = DateTime.utc(2026, 12, 16, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => now,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            final checks = await openChecks(world, coordinator, 1);
            await noteOnPage(world, pageId, 'Card drawn.');
            await answerDone(world, checks.single, 'Seen c1');
            await world.restart();
          });

          group('when you send its notes, and the chat is opened again,', () {
            late List<String> watched;
            late List<String> came;
            late List<String> opened;

            setUpAll(() async {
              final coming = linesComing(world, coordinator, 2);
              await world.pages.sendNotes(pageId);
              came = await untilDone(coming, 'the chat\'s 2 lines');
              watched = (await world.nextWatch(coordinator)).split('\n');
              opened = await linesIn(world, coordinator);
            });

            test(
              'then its agent was given one message, your page note\'s line, then c1\'s answer\'s line.',
              () {
                expect(watched, [pageNoteLine('Card drawn.'), doneLine(1)]);
              },
            );

            test(
              'then the chat was told the lines as they came in the order its agent was given them, "Card drawn.", then "Seen c1".',
              () {
                expect(came, ['Card drawn.', 'Seen c1']);
              },
            );

            test(
              'then the chat opened again holds the lines in the order its agent was given them, "Card drawn.", then "Seen c1".',
              () {
                expect(opened, ['Card drawn.', 'Seen c1']);
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, your note "Card drawn." on its #d, and 11 checks, design/c1 to design/c11, each answered Done with a note of yours, "Seen c1" to "Seen c11", in that order, all waiting with its notes, and c6\'s thread read by none,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late List<int> checks;
          late File c6;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            await noteOnPage(world, pageId, 'Card drawn.');
            checks = await openChecks(world, coordinator, 11);
            await answerEach(world, checks);
            final rows = await world.rowsOf(coordinator);
            c6 = File('${world.directory}/${rows[5].folder}/thread.jsonl');
            await Process.run('chmod', ['a-r', c6.path]);
          });

          group(
            'when you send its notes, which fails, c6\'s thread is read again, the chat is opened, the server restarts, '
            'and you send them again,',
            () {
              late Object? failed;
              late List<int> sendsAfterIt;
              late List<String> linesAfterIt;
              late int waitedAfterIt;
              late int waitedOverTheRestart;
              late List<String> watched;
              late List<int> sends;

              setUpAll(() async {
                failed = await world.pages
                    .sendNotes(pageId)
                    .then<Object?>((_) => null, onError: (Object e) => e);
                await Process.run('chmod', ['u+r', c6.path]);
                sendsAfterIt = [
                  for (final id in checks) await sendsIn(world, id),
                ];
                linesAfterIt = await linesIn(world, coordinator);
                waitedAfterIt = await waitingIn(
                  world,
                  coordinator,
                  pageId,
                  checks,
                );
                await world.restart();
                waitedOverTheRestart = await waitingIn(
                  world,
                  coordinator,
                  pageId,
                  checks,
                );
                await world.pages.sendNotes(pageId);
                watched = (await world.nextWatch(coordinator)).split('\n');
                sends = [for (final id in checks) await sendsIn(world, id)];
              });

              test(
                'then the first Send failed, as c6\'s thread could not be read.',
                () {
                  expect(failed, isA<FileSystemException>());
                },
              );

              test(
                'then no check\'s thread held a send entry after the first.',
                () {
                  expect(sendsAfterIt, List.filled(11, 0));
                },
              );

              test(
                'then the chat, opened after the first, held none of your page note\'s or answers\' lines.',
                () {
                  expect(linesAfterIt, isEmpty);
                },
              );

              test(
                'then the page and all 11 checks still held yours waiting to be sent after the first.',
                () {
                  expect(waitedAfterIt, 12);
                },
              );

              test(
                'then the page and all 11 checks still held yours waiting to be sent over the restart.',
                () {
                  expect(waitedOverTheRestart, 12);
                },
              );

              test(
                'then its agent was given one message, by the second Send, your page note\'s line, then the 11 answers\' lines, each once, in the order you wrote them.',
                () {
                  expect(watched, [
                    pageNoteLine('Card drawn.'),
                    for (var n = 1; n <= 11; n++) doneLine(n),
                  ]);
                },
              );

              test('then each check\'s thread holds one send entry.', () {
                expect(sends, List.filled(11, 1));
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, your note "Card drawn." on its #d, and 11 checks, design/c1 to design/c11, each answered Done with a note of yours, "Seen c1" to "Seen c11", in that order, all waiting with its notes, and c6\'s folder written to by none,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late List<int> checks;
          late Directory c6;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            await noteOnPage(world, pageId, 'Card drawn.');
            checks = await openChecks(world, coordinator, 11);
            await answerEach(world, checks);
            final rows = await world.rowsOf(coordinator);
            c6 = Directory('${world.directory}/${rows[5].folder}');
            await Process.run('chmod', ['a-w', c6.path]);
          });

          group('when you send its notes, and the chat is opened,', () {
            late Object? failed;
            late List<String> watched;
            late int waited;
            late List<int> sends;
            late List<String> lines;

            setUpAll(() async {
              failed = await world.pages
                  .sendNotes(pageId)
                  .then<Object?>((_) => null, onError: (Object e) => e);
              await Process.run('chmod', ['u+w', c6.path]);
              watched = (await world.nextWatch(coordinator)).split('\n');
              waited = await waitingIn(world, coordinator, pageId, checks);
              sends = [for (final id in checks) await sendsIn(world, id)];
              lines = await linesIn(world, coordinator);
            });

            test('then the Send passed.', () {
              expect(failed, isNull);
            });

            test(
              'then its agent was given one message, your page note\'s line, then the 11 answers\' lines, in the order you wrote them.',
              () {
                expect(watched, [
                  pageNoteLine('Card drawn.'),
                  for (var n = 1; n <= 11; n++) doneLine(n),
                ]);
              },
            );

            test(
              'then neither the page nor any check holds yours waiting to be sent.',
              () {
                expect(waited, 0);
              },
            );

            test(
              'then c6\'s thread holds no send entry, and each other check\'s one.',
              () {
                expect(sends, [1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1]);
              },
            );

            test(
              'then the server logged that c6\'s thread could not keep its send.',
              () {
                expect(
                  world.logLines.where(
                    (line) => line.startsWith(
                      'design/c6: its send of yours after n0 up to n1 is sent, '
                      'and its thread can\'t keep it: ',
                    ),
                  ),
                  hasLength(1),
                );
              },
            );

            test(
              'then the chat holds your page note\'s line and the 11 answers\' lines.',
              () {
                expect(lines, hasLength(12));
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with 11 checks, design/c1 to design/c11, none answered or noted,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late List<int> checks;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openTogether(world, repository, coordinator);
            checks = await openChecks(world, coordinator, 11);
          });

          group('when you send its notes,', () {
            late _Told told;
            late List<int> sends;

            setUpAll(() async {
              told = _Told.follow(
                world.pages.watch(),
                world.decisions.watch(),
                pageId: pageId,
                checks: checks,
              );
              await told.ready;
              await world.pages.sendNotes(pageId);
              await told.stop();
              sends = [for (final id in checks) await sendsIn(world, id)];
            });

            test(
              'then no device was told of the page\'s row or any check\'s.',
              () {
                expect(told.told, 0);
              },
            );

            test('then no check\'s thread holds a send entry.', () {
              expect(sends, List.filled(11, 0));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The rows of page [_page] and of [_checks] the pages' and the
/// decisions' streams tell every device: how many, the turn of the
/// server's work each that moved what was sent of its row came in, as a
/// timer moves a counter once a turn while it follows them, and how many
/// of them still hold yours, n1, waiting to be sent as the last told them
/// (mechanics only).
final class _Told {
  _Told._(this._page, this._checks);

  /// Follows [pages] for page [pageId] and [decisions] for [checks], each
  /// stream's snapshot taken first ([ready]).
  factory _Told.follow(
    Stream<PageEvent> pages,
    Stream<DecisionEvent> decisions, {
    required int pageId,
    required List<int> checks,
  }) {
    final told = _Told._(pageId, checks);
    told._pages = pages.listen((event) {
      switch (event.kind) {
        case PageEventKind.snapshot:
          for (final row in event.pages ?? const <Page>[]) {
            if (row.id == pageId) told._pageRow = row;
          }
          if (!told._pagesReady.isCompleted) told._pagesReady.complete();
        case PageEventKind.changed:
          final row = event.page!;
          if (row.id != pageId) return;
          told._took(told._pageRow?.sentUpTo != row.sentUpTo);
          told._pageRow = row;
        default:
          return;
      }
    });
    told._decisions = decisions.listen((event) {
      switch (event.kind) {
        case DecisionEventKind.snapshot:
          for (final row in event.decisions ?? const <Decision>[]) {
            if (checks.contains(row.id)) told._rows[row.id!] = row;
          }
          if (!told._decisionsReady.isCompleted) {
            told._decisionsReady.complete();
          }
        case DecisionEventKind.changed:
          final row = event.decision!;
          if (!checks.contains(row.id)) return;
          told._took(told._rows[row.id]?.sentUpTo != row.sentUpTo);
          told._rows[row.id!] = row;
        default:
          return;
      }
    });
    void tick() {
      told._turn++;
      told._timer = Timer(Duration.zero, tick);
    }

    tick();
    return told;
  }

  final int _page;
  final List<int> _checks;
  Page? _pageRow;
  final _rows = <int, Decision>{};
  final _pagesReady = Completer<void>();
  final _decisionsReady = Completer<void>();
  late final StreamSubscription<PageEvent> _pages;
  late final StreamSubscription<DecisionEvent> _decisions;
  Timer? _timer;
  var _turn = 0;

  /// How many rows of the page and the checks were told.
  var told = 0;

  /// The turn each row told that moved what was sent of its page or check
  /// came in, in the order they came.
  final turns = <int>[];

  /// Done once both streams' snapshots came.
  Future<void> get ready => untilDone(
    Future.wait([_pagesReady.future, _decisionsReady.future]),
    'the pages\' and the decisions\' snapshots',
  );

  /// How many of the page and the checks hold yours, n1, waiting to be
  /// sent, as the rows told last have them.
  int get waiting => [
    if (_pageRow case final row?
        when row.id == _page && row.sentUpTo < 1 && row.watchedUpTo < 1)
      row.id,
    for (final id in _checks)
      if (_rows[id] case final row?
          when row.sentUpTo < 1 && row.watchedUpTo < 1)
        id,
  ].length;

  /// Takes a row told, which [moved] what was sent of it or not.
  void _took(bool moved) {
    told++;
    if (moved) turns.add(_turn);
  }

  /// Stops following, once what was told has come.
  Future<void> stop() async {
    await pumpEventQueue();
    _timer?.cancel();
    await _pages.cancel();
    await _decisions.cancel();
  }
}

/// The words of [line] when it's one of yours, a page's line or a
/// question's (mechanics only); null for any other line.
String? _wordsOfYours(ChatItem line) => switch (line.kind) {
  ChatItemKind.pageLine => line.pageEntry?.text,
  ChatItemKind.decisionLine => line.entry?.text,
  _ => null,
};
