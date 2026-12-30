import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/pull_on_github.dart';

/// Comment in a GitHub thread's box (S492; gh-reply/p1 A; review.md, A
/// GitHub thread): your words become your reply on GitHub, into your
/// review, as the thread's draft, yours, which Post review sends; its agent
/// hears nothing of it. A Comment sent with the app's id for it is taken
/// once, through the one writer of your drafts, as your edit of a draft is
/// (S497): sent again, it writes nothing, so it never takes the place of
/// words another device wrote since. And the review's box, Note or
/// Comment, which it keeps for every device, a new review's Note. To a
/// fake GitHub alone.
void main() {
  withServerpod('Comment in a GitHub thread', (sessionBuilder, endpoints) {
    const topic = PullOnGitHub.topic;

    /// [pull]'s review's thread, as the page keeps it.
    List<Map<String, Object?>> threadOf(PullOnGitHub pull) =>
        pull.world.pageThreadOf(pull.first, topic);

    /// PR acme/rocket-sled#7, one commit changing lib/sled.dart's line 2,
    /// its decisions typing your notes into its agent with [typesNotes].
    Future<PullOnGitHub> brakesPull({bool typesNotes = false}) => pullOnGitHub(
      sessionBuilder,
      author: 'sled-maker',
      description: 'Softer brakes for the hill.',
      commits: [
        (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
      ],
      typesNotes: typesNotes,
    );

    /// Each entry of [pull]'s review's thread, as its kind, its id, its
    /// send id, and whether it's a draft.
    List<String> entriesOf(PullOnGitHub pull) => [
      for (final entry in threadOf(pull))
        '${entry['kind']} ${entry['id']} ${entry['sendId']} ${entry['draft']}',
    ];

    /// Each draft in [pull]'s review's thread, as its id, its words and its
    /// send id.
    List<String> draftsIn(PullOnGitHub pull) => [
      for (final entry in threadOf(pull))
        if (entry['kind'] == 'draft')
          '${entry['id']} "${entry['text']}" ${entry['sendId']}',
    ];

    /// The box the state in [events] last told holds.
    ReviewBox? boxToldIn(List<ReviewEvent> events) =>
        events.lastWhere((event) => event.state != null).state!.box;

    group(
      'Given the PR\'s review read by a device, rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(typesNotes: true);
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you Comment "Thanks, fixed." in it, '
          'and send the notes, '
          'and note A "Docked." on layout/p1, a decision off the page,',
          () {
            late PageEntry commented;
            late String watched;

            setUpAll(() async {
              commented = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
              );
              await pull.world.pages.sendNotes(pull.pageId);
              await pull.world.noteOffPage(
                pull.first,
                topic: 'layout',
                text: 'Docked.',
              );
              watched = await pull.world.nextWatch(pull.first);
            });

            test(
              'then the thread holds a note in rider\'s thread with no words of yours, quoting its comment, then your draft "Thanks, fixed." in it, marked yours.',
              () {
                expect(
                  [
                    for (final entry in threadOf(pull))
                      (
                        entry['kind'],
                        entry['id'],
                        entry['note'],
                        entry['github'],
                        entry['path'],
                        entry['element'],
                        entry['text'],
                        entry['yours'],
                      ),
                  ],
                  [
                    (
                      'note',
                      'n1',
                      null,
                      101,
                      'lib/sled.dart:2',
                      '@rider: Why 2?',
                      '',
                      null,
                    ),
                    (
                      'draft',
                      'n2',
                      'n1',
                      null,
                      null,
                      null,
                      'Thanks, fixed.',
                      true,
                    ),
                  ],
                );
              },
            );

            test('then the Comment answers with your draft\'s entry.', () {
              expect(
                (
                  commented.kind,
                  commented.id,
                  commented.note,
                  commented.text,
                  commented.yours,
                ),
                (PageEntryKind.draft, 'n2', 'n1', 'Thanks, fixed.', true),
              );
            });

            test('then its agent is given the decision\'s note alone.', () {
              expect(watched, 'layout/p1 note n1 on A · “Docked.”');
            });

            test('then GitHub got no write.', () {
              expect(pull.github.writes, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, its notes going at once, rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(typesNotes: true);
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.pages.setNotes(pull.pageId, PageNotes.atOnce);
        });

        test(
          'when you Comment "Thanks, fixed." in it, and note A "Docked." on layout/p1, a decision off the page, '
          'then its agent is given the decision\'s note alone.',
          () async {
            await endpoints.reviews.commentOnGitHub(
              asOwner(sessionBuilder),
              pull.pageId,
              101,
              'Thanks, fixed.',
            );
            await pull.world.noteOffPage(
              pull.first,
              topic: 'layout',
              text: 'Docked.',
            );
            final watched = await pull.world.nextWatch(pull.first);

            expect(watched, 'layout/p1 note n1 on A · “Docked.”');
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your note "What do we say?" in rider\'s thread "Why 2?" on lib/sled.dart:2, and its agent\'s draft "For the hill." for it, written with `ruddr note draft`,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.noteOnGitHub(
            pull.pageId,
            101,
            'What do we say?',
            draft: false,
          );
          await pull.world.pages.draft(
            pull.first.token,
            '$topic/n1',
            'For the hill.',
          );
        });

        group(
          'when you Comment "For the hill, and grip." in it, '
          'and Post\'s sheet opens,',
          () {
            late PageEntry commented;
            late ReviewPostSheet sheet;

            setUpAll(() async {
              commented = await pull.world.reviews.commentOnGitHub(
                pull.pageId,
                101,
                'For the hill, and grip.',
              );
              sheet = await pull.world.reviews.postSheet(pull.pageId);
            });

            test(
              'then your words are a draft in your note\'s thread, marked yours.',
              () {
                expect(
                  (
                    commented.kind,
                    commented.note,
                    commented.text,
                    commented.yours,
                  ),
                  (PageEntryKind.draft, 'n1', 'For the hill, and grip.', true),
                );
              },
            );

            test(
              'then Post\'s sheet holds your words, not its agent\'s, as the reply in rider\'s thread on lib/sled.dart:2.',
              () {
                expect(
                  [
                    for (final reply in sheet.replies)
                      (
                        reply.note,
                        reply.to,
                        reply.path,
                        reply.line,
                        reply.body,
                      ),
                  ],
                  [('n1', 101, 'lib/sled.dart', 2, 'For the hill, and grip.')],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, and your Comment "Thanks, fixed." in rider\'s thread "Why 2?" on lib/sled.dart:2, which held no note of yours,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.commentOnGitHub(
            pull.pageId,
            101,
            'Thanks, fixed.',
          );
        });

        group(
          'when Post\'s sheet opens and you Post it with Comment and no words,',
          () {
            late ReviewPosted posted;

            setUpAll(() async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);
              posted = await pull.world.reviews.post(
                pull.pageId,
                ReviewVerdict.comment,
                '',
                sheet.stamp,
              );
            });

            test('then GitHub got your reply in rider\'s thread alone.', () {
              expect(
                [
                  for (final write in pull.github.writes)
                    [write.path, write.body],
                ],
                [
                  [
                    '${PullOnGitHub.api}/pulls/7/comments/101/replies',
                    {'body': 'Thanks, fixed.'},
                  ],
                ],
              );
            });

            test('then Post says it sent one reply, and no review.', () {
              expect(
                (posted.url, posted.comments, posted.replies),
                (
                  null,
                  0,
                  1,
                ),
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, and your Comment "Thanks, fixed." waiting in rider\'s thread "Why 2?" on lib/sled.dart:2, which held no note of yours (A620),',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull();
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.commentOnGitHub(
            pull.pageId,
            101,
            'Thanks, fixed.',
          );
        });

        /// The words of the reply Post\'s sheet holds in rider\'s thread.
        Future<List<String>> replying() async => [
          for (final reply in (await pull.world.reviews.postSheet(
            pull.pageId,
          )).replies)
            reply.body,
        ];

        Future<Object?> agentDrafts() => failureOf(
          () => pull.world.pages.draft(
            pull.first.token,
            '$topic/n1',
            'For the hill.',
          ),
        );

        test(
          'when you Comment "Softer pads." in it too, '
          'then the one reply there holds both, a blank line between.',
          () async {
            await pull.world.reviews.commentOnGitHub(
              pull.pageId,
              101,
              'Softer pads.',
              joins: true,
            );

            expect(await replying(), ['Thanks, fixed.\n\nSofter pads.']);
          },
        );

        test(
          'when its agent drafts "For the hill." there, '
          'then the draft is refused, and yours stays.',
          () async {
            final refusal = await agentDrafts();

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'the owner\'s own comment on $topic/n1 waits for Post, and no '
                'draft replaces that: say yours in your chat',
              ),
            );
            expect(await replying(), ['Thanks, fixed.']);
          },
        );

        test(
          'when you ask Draft comment there, "Say why.", and its agent drafts "For the hill.", '
          'then its draft stands in the place of yours.',
          () async {
            await pull.world.reviews.noteOnGitHub(
              pull.pageId,
              101,
              'Say why.',
              draft: true,
            );

            final refusal = await agentDrafts();

            expect(refusal, isNull);
            expect(await replying(), ['For the hill.']);
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your note "Why 2?" on lib/sled.dart:2, nothing on GitHub there, and its agent\'s draft "Say why 2." in the note\'s thread,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull(typesNotes: true);
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          await pull.open();
          await pull.readByDevice();
          await pull.world.pages.setNotes(pull.pageId, PageNotes.atOnce);
          await pull.world.pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:2',
            element: '',
            address: pull.head,
            text: 'Why 2?',
          );
          await pull.world.nextWatch(pull.first);
          await pull.world.pages.draft(
            pull.first.token,
            '$topic/n1',
            'Say why 2.',
          );
        });

        /// Your comment "Softer pads." on the note's lines, sent with the send
        /// id "c1" as you see it, under its agent's draft "Say why 2.".
        Future<void> comment() => endpoints.reviews.editDraft(
          asOwner(sessionBuilder),
          pull.pageId,
          'n1',
          'Say why 2.\n\nSofter pads.',
          sendId: 'c1',
          adds: 'Softer pads.',
        );

        test(
          'when you comment "Softer pads." on the note\'s lines, '
          'then the one draft there holds both, a blank line between (A620; A786).',
          () async {
            await comment();

            expect(
              draftsIn(pull).last,
              'n3 "Say why 2.\n\nSofter pads." c1',
            );
          },
        );

        test(
          'when you comment "Softer pads." on the note\'s lines, and it\'s sent again under its id, '
          'then the draft there holds it once (S497).',
          () async {
            await comment();
            await comment();

            expect(draftsIn(pull), [
              'n2 "Say why 2." null',
              'n3 "Say why 2.\n\nSofter pads." c1',
            ]);
          },
        );

        test(
          'when its agent drafts "Say why 2, not 3." there, and you comment "Softer pads." as you saw it before that, '
          'then the one draft there holds your words under its last (A620; A786).',
          () async {
            await pull.world.pages.draft(
              pull.first.token,
              '$topic/n1',
              'Say why 2, not 3.',
            );

            await comment();

            expect(
              draftsIn(pull).last,
              'n4 "Say why 2, not 3.\n\nSofter pads." c1',
            );
          },
        );

        test(
          'when that comment comes as a server from before A786 reads it, without your words beside both, '
          'then the one draft there still holds both.',
          () async {
            await endpoints.reviews.editDraft(
              asOwner(sessionBuilder),
              pull.pageId,
              'n1',
              'Say why 2.\n\nSofter pads.',
              sendId: 'c1',
            );

            expect(
              draftsIn(pull).last,
              'n3 "Say why 2.\n\nSofter pads." c1',
            );
          },
        );

        test(
          'when you edit the draft to "Why not 3?", '
          'then that stands in its place.',
          () async {
            await endpoints.reviews.editDraft(
              asOwner(sessionBuilder),
              pull.pageId,
              'n1',
              'Why not 3?',
              sendId: 'd1',
            );

            expect(draftsIn(pull).last, 'n3 "Why not 3?" d1');
          },
        );
      },
    );

    group('Given the PR\'s review read by a device, its box set to Comment,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await brakesPull();
        RuddrServices.decisions = pull.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        await pull.open();
        final events = await pull.readByDevice();
        await endpoints.reviews.setBox(
          asOwner(sessionBuilder),
          pull.pageId,
          ReviewBox.comment,
        );
        await until(
          () => boxToldIn(events) == ReviewBox.comment,
          what: 'the device told the box',
        );
      });

      group(
        'when the review of #8, a second PR of the repository, opens on the same chat, and a device reads each,',
        () {
          late List<ReviewEvent> second;
          late List<ReviewEvent> first;

          setUpAll(() async {
            final page = await pull.openAnother(8);
            second = await pull.world.reviewViewing(page);
            first = await pull.world.reviewViewing(pull.pageId);
            await until(
              () => [second, first].every(
                (events) => events.any((event) => event.state != null),
              ),
              what: 'both reviews\' states',
            );
          });

          test('then the new review\'s box writes notes.', () {
            expect(boxToldIn(second), ReviewBox.note);
          });

          test('then the first\'s box still writes comments.', () {
            expect(boxToldIn(first), ReviewBox.comment);
          });
        },
      );
    });

    group('Given the PR\'s review read by a device,', () {
      late PullOnGitHub pull;
      late List<ReviewEvent> events;

      setUp(() async {
        pull = await brakesPull();
        RuddrServices.decisions = pull.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        await pull.open();
        events = await pull.readByDevice();
      });

      group('when you set its box to Comment,', () {
        late List<ReviewEvent> another;

        setUp(() async {
          await endpoints.reviews.setBox(
            asOwner(sessionBuilder),
            pull.pageId,
            ReviewBox.comment,
          );
          await until(
            () => boxToldIn(events) == ReviewBox.comment,
            what: 'the device told the box',
          );
          another = await pull.world.reviewViewing(pull.pageId);
        });

        test('then the device reading it is told Comment.', () {
          expect(boxToldIn(events), ReviewBox.comment);
        });

        test('then another device reading it reads Comment.', () {
          expect(boxToldIn(another), ReviewBox.comment);
        });
      });

      group('when an agent\'s process sets its box to Comment,', () {
        late Object failure;
        late List<ReviewEvent> another;

        setUp(() async {
          failure = await endpoints.reviews
              .setBox(asAgent(sessionBuilder), pull.pageId, ReviewBox.comment)
              .then<Object>((_) => 'taken', onError: (Object e) => e);
          another = await pull.world.reviewViewing(pull.pageId);
        });

        test('then it\'s refused, as it speaks for you.', () {
          expect(
            failure,
            isA<AgentException>().having(
              (e) => e.kind,
              'kind',
              AgentErrorKind.unauthorized,
            ),
          );
        });

        test('then a device reading it reads Note.', () {
          expect(boxToldIn(another), ReviewBox.note);
        });
      });
    });

    group(
      'Given the PR\'s review, its box set to Comment before any device read it,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull();
          await pull.open();
          await pull.world.reviews.setBox(pull.pageId, ReviewBox.comment);
        });

        test(
          'when the server starts again and a device reads it, '
          'then it reads Comment.',
          () async {
            await pull.world.restart();
            final events = await pull.readByDevice();

            expect(boxToldIn(events), ReviewBox.comment);
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, and rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull();
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you Comment "Thanks, fixed." in it with the send id "c1", '
          'and send that again with that id (S497),',
          () {
            late PageEntry first;
            late PageEntry again;

            setUp(() async {
              first = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
              again = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
            });

            test('then the second is answered with the first\'s draft.', () {
              expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
            });

            test(
              'then the review\'s thread holds the note it began in rider\'s thread and one draft, with its send id.',
              () {
                expect(entriesOf(pull), [
                  'note n1 null null',
                  'draft n2 c1 null',
                ]);
              },
            );
          },
        );

        group(
          'when you Comment "Thanks, fixed." in it with the send id "c1", another device edits that draft to "Thanks, fixed in 3f2." with "d2", '
          'and the Comment is sent again with "c1", as the app sends one whose answer it lost (S497; round 2\'s flag),',
          () {
            late PageEntry first;
            late PageEntry again;

            setUp(() async {
              first = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
              await endpoints.reviews.editDraft(
                asOwner(sessionBuilder),
                pull.pageId,
                'n1',
                'Thanks, fixed in 3f2.',
                sendId: 'd2',
              );
              again = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
            });

            test('then the repeat is answered with the first\'s draft.', () {
              expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
            });

            test(
              'then the thread\'s drafts are the Comment\'s and the other device\'s edit, "Thanks, fixed in 3f2." the last, its words standing.',
              () {
                expect(draftsIn(pull), [
                  'n2 "Thanks, fixed." c1',
                  'n3 "Thanks, fixed in 3f2." d2',
                ]);
              },
            );
          },
        );

        group(
          'when you Comment "Thanks, fixed." in it with the send id "c1", the server starts again, '
          'and the Comment is sent again with "c1" before any device reads the review again, as the app sends one whose answer it lost (S504),',
          () {
            late PageEntry first;
            late PageEntry again;

            setUp(() async {
              first = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
              await pull.world.restart();
              RuddrServices.decisions = pull.world.decisions;
              again = await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
            });

            test('then the repeat is answered with the first\'s draft.', () {
              expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
            });

            test(
              'then the review\'s thread holds the note it began in rider\'s thread and one draft, with its send id.',
              () {
                expect(entriesOf(pull), [
                  'note n1 null null',
                  'draft n2 c1 null',
                ]);
              },
            );
          },
        );

        group(
          'when you Comment "Thanks, fixed." in it with the send id "c1", the server starts again, '
          'and you Comment "Also the hill." in it with the new send id "c2" before any device reads the review again (S504),',
          () {
            late Object failure;

            setUp(() async {
              await endpoints.reviews.commentOnGitHub(
                asOwner(sessionBuilder),
                pull.pageId,
                101,
                'Thanks, fixed.',
                sendId: 'c1',
              );
              await pull.world.restart();
              RuddrServices.decisions = pull.world.decisions;
              failure = await endpoints.reviews
                  .commentOnGitHub(
                    asOwner(sessionBuilder),
                    pull.pageId,
                    101,
                    'Also the hill.',
                    sendId: 'c2',
                  )
                  .then<Object>((entry) => entry, onError: (Object e) => e);
            });

            test(
              'then it\'s refused, as GitHub\'s thread 101 is unread since the server started.',
              () {
                expect(
                  failure,
                  isA<AgentException>().having(
                    (e) => e.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                );
              },
            );

            test(
              'then the review\'s thread holds the first Comment\'s note and draft alone.',
              () {
                expect(entriesOf(pull), [
                  'note n1 null null',
                  'draft n2 c1 null',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, and rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
        });
        group('when an agent\'s process Comments "Thanks, fixed." in it,', () {
          late Object failure;

          setUpAll(() async {
            failure = await endpoints.reviews
                .commentOnGitHub(
                  asAgent(sessionBuilder),
                  pull.pageId,
                  101,
                  'Thanks, fixed.',
                )
                .then<Object>((entry) => entry, onError: (Object e) => e);
          });

          test('then it\'s refused, as it speaks for you.', () {
            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.unauthorized,
              ),
            );
          });

          test('then the review\'s thread holds nothing.', () {
            expect(threadOf(pull), isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
