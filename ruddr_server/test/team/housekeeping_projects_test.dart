import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/house_world.dart';

/// [future]'s value, or the error it ended in.
Future<Object?> _endOf(Future<Object?> future) =>
    future.then<Object?>((value) => value, onError: (Object error) => error);

/// Your housekeeping of projects, done by an agent on your ask (S358; SPEC
/// §20; design page 46, house a): `ruddr project new`, `rename`, `colour`
/// and `note` do what the app's New project, Rename, Colour and notes do,
/// from the agent's token, a project named by its name or its folder.
void main() {
  withServerpod('Your housekeeping: projects', (builder, _) {
    group(
      'Given project books with a coordinator in it, idle, and a folder ledger beside it, no project\'s,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late String ledger;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'books');
          lead = await world.coordinator('s358-lead');
          ledger = '${world.rename.parent}/ledger';
          await Directory(ledger).create();
        });

        group(
          'when the coordinator makes a project of ledger, no name piped in,',
          () {
            late String printed;
            late List<ProjectView> made;
            late List<HouseLineHeld> lines;

            setUpAll(() async {
              printed = await world.house.makeProject(
                world.tokenOf(lead),
                ledger,
                '',
              );
              made = [
                for (final project in await world.rename.projects.list())
                  if (project.folder == ledger) project,
              ];
              lines = await world.houseLinesOf(lead.chatId);
            });

            test('then the call prints the project made.', () {
              expect(printed, 'project ${made.single.id} · made');
            });

            test(
              'then the project is ledger\'s, named after its folder, with no colour.',
              () {
                expect(
                  [
                    for (final project in made) (project.name, project.color),
                  ],
                  [('ledger', null)],
                );
              },
            );

            test(
              'then the coordinator\'s chat holds one line of it: ledger made, by its folder, no name given.',
              () {
                expect(lines, [(ChatItemKind.madeProject, ledger, null, '')]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project almanacs with a coordinator in it, idle, and a folder ledger beside it, no project\'s,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late String ledger;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'almanacs');
          lead = await world.coordinator('s358-lead');
          ledger = '${world.rename.parent}/ledger';
          await Directory(ledger).create();
        });

        test(
          'when the coordinator makes a project of ledger twice at once, '
          'then one call prints it made and the other prints it there already, the same project.',
          () async {
            final printed = await Future.wait([
              world.house.makeProject(world.tokenOf(lead), ledger, ''),
              world.house.makeProject(world.tokenOf(lead), ledger, ''),
            ]);
            final made = [
              for (final project in await world.rename.projects.list())
                if (project.folder == ledger) project.id,
            ];

            expect(
              printed,
              unorderedEquals([
                'project ${made.single} · made',
                'project ${made.single} · there already',
              ]),
            );
          },
        );
      },
    );

    group('Given project invoices with a coordinator in it, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'invoices');
        lead = await world.coordinator('s358-lead');
      });

      group(
        'when the coordinator makes a project of a folder ledger that isn\'t there,',
        () {
          late String ledger;
          late Object? refusal;
          late bool made;

          setUpAll(() async {
            ledger = '${world.rename.parent}/ledger';
            refusal = await _endOf(
              world.house.makeProject(world.tokenOf(lead), ledger, 'Ledger'),
            );
            made = (await world.rename.projects.list()).any(
              (project) => project.folder == ledger,
            );
          });

          test('then it is refused: no folder is there.', () {
            expect(
              switch (refusal) {
                AgentException(:final kind, :final message) => (kind, message),
                _ => refusal,
              },
              (AgentErrorKind.notFound, 'no folder at $ledger'),
            );
          });

          test('then no project is made, and no folder.', () {
            expect((made, Directory(ledger).existsSync()), (false, false));
          });
        },
      );
    });

    group('Given project receipts with a coordinator in it, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'receipts');
        lead = await world.coordinator('s358-lead');
      });

      group(
        'when the coordinator recolours the project, named by its folder, \'#2F6FCF\',',
        () {
          late String printed;
          late ProjectView project;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.colourProject(
              world.tokenOf(lead),
              world.rename.folder,
              '#2F6FCF',
            );
            project = await world.rename.projects.view(world.rename.projectId);
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints the project recoloured.', () {
            expect(printed, 'project ${world.rename.projectId} · recoloured');
          });

          test('then the project\'s colour is #2f6fcf.', () {
            expect(project.color, '#2f6fcf');
          });

          test(
            'then the coordinator\'s chat holds one line of it: receipts, as Projects named it, recoloured #2f6fcf.',
            () {
              expect(lines, [
                (ChatItemKind.recolouredProject, 'receipts', null, '#2f6fcf'),
              ]);
            },
          );
        },
      );
    });

    group('Given project releases with a coordinator in it, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'releases');
        lead = await world.coordinator('s358-lead');
      });

      group(
        'when the coordinator writes a note on releases by its name, a blank line, Release checklist, then its steps,',
        () {
          late String printed;
          late List<NoteView> notes;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.writeNote(
              world.tokenOf(lead),
              'releases',
              '\nRelease checklist\nTag the build.\nPublish it.\n',
            );
            notes = await world.rename.projects.notes(world.rename.projectId);
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints the note written.', () {
            expect(printed, 'project ${world.rename.projectId} · note written');
          });

          test(
            'then the project has one note of yours, titled Release checklist, its steps its text.',
            () {
              expect(
                [for (final note in notes) (note.title, note.text, note.by)],
                [('Release checklist', 'Tag the build.\nPublish it.', null)],
              );
            },
          );

          test(
            'then the coordinator\'s chat holds one line of it: a note on releases, as Projects named it, titled Release checklist.',
            () {
              expect(lines, [
                (
                  ChatItemKind.wroteNote,
                  'releases',
                  null,
                  'Release checklist',
                ),
              ]);
            },
          );
        },
      );
    });

    group(
      'Given project twins with a coordinator in it, idle, and another project named twins in a folder of its own,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late String other;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'twins');
          lead = await world.coordinator('s358-lead');
          other = '${world.rename.parent}/twins-two';
          await Directory(other).create();
          await world.rename.projects.make(other, name: 'twins');
        });

        group('when the coordinator recolours twins by its name,', () {
          late Object? refusal;
          late List<String?> colours;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            refusal = await _endOf(
              world.house.colourProject(
                world.tokenOf(lead),
                'twins',
                '#2f6fcf',
              ),
            );
            colours = [
              for (final project in await world.rename.projects.list())
                if (project.name == 'twins') project.color,
            ];
            lines = await world.houseLinesOf(lead.chatId);
          });

          test(
            'then it is refused, naming both folders to name one by.',
            () {
              expect(
                switch (refusal) {
                  AgentException(:final kind, :final message) => (
                    kind,
                    message.endsWith(
                      'name one by its folder, '
                      '${world.rename.folder} or $other',
                    ),
                  ),
                  _ => refusal,
                },
                (AgentErrorKind.invalid, true),
              );
            },
          );

          test('then neither project takes the colour.', () {
            expect(colours, [null, null]);
          });

          test('then the coordinator\'s chat holds no line of it.', () {
            expect(lines, isEmpty);
          });
        });
      },
    );

    group(
      'Given project drafts with a coordinator in it, at work in a turn,',
      () {
        late HouseWorld world;
        late AgentView lead;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'drafts');
          lead = await world.coordinator('s358-lead');
          await world.rename.chats.status(lead.id, 'working');
        });

        group(
          'when the coordinator renames drafts to ledger, and then its turn ends,',
          () {
            late String printed;
            late ProjectRenaming? renamingAsAnswered;
            late List<HouseLineHeld> linesAsAnswered;
            late ProjectView renamed;
            late List<HouseLineHeld> lines;

            setUpAll(() async {
              final projects = world.rename.projects;
              printed = await untilDone(
                world.house.renameProject(
                  world.tokenOf(lead),
                  'drafts',
                  'ledger',
                ),
                'the rename\'s answer',
              );
              renamingAsAnswered = (await projects.view(
                world.rename.projectId,
              )).renaming;
              linesAsAnswered = await world.houseLinesOf(lead.chatId);
              await until(
                () =>
                    world.rename.chats.list.rowOf(lead.chatId)?.pausing ??
                    false,
                what: 'the coordinator pausing',
              );
              world.rename.chats.terminals.status(lead.id, 'done');
              await until(
                () => world.rename.events.any(
                  (event) =>
                      event.project?.id == world.rename.projectId &&
                      event.project?.name == 'ledger' &&
                      event.project?.renaming == null,
                ),
                what: 'the rename\'s end',
              );
              renamed = await projects.view(world.rename.projectId);
              await until(
                () => world.rename.chats.agents
                    .houseLinesOf(lead.chatId)
                    .isNotEmpty,
                what: 'the rename\'s line',
              );
              lines = await world.houseLinesOf(lead.chatId);
            });

            test(
              'then the call answers that the project renames, while its turn runs.',
              () {
                expect(
                  (printed, renamingAsAnswered?.name),
                  (
                    'project ${world.rename.projectId} · renaming',
                    'ledger',
                  ),
                );
              },
            );

            test('then the project is ledger, in its folder of that name.', () {
              expect(
                (renamed.name, renamed.folder),
                (
                  'ledger',
                  '${world.rename.parent}/ledger',
                ),
              );
            });

            test(
              'then the coordinator\'s chat holds no line of it while it renames, and one once it renamed: drafts renamed to ledger.',
              () {
                expect(
                  [linesAsAnswered, lines],
                  [
                    isEmpty,
                    [(ChatItemKind.renamedProject, 'drafts', null, 'ledger')],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given project journals with a coordinator in it, idle, and its member implementer in it, blocked on its own dialog,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView implementer;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'journals');
          lead = await world.coordinator('s358-lead');
          implementer = await world.member(
            lead,
            role: 'implementer',
            session: 's358-blocked',
          );
          await world.rename.chats.status(implementer.id, 'blocked');
        });

        group('when the coordinator renames journals to ledger,', () {
          late Object? refusal;
          late ProjectView project;
          late List<ProjectRenaming?> renamings;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            final events = world.rename.events.length;
            refusal = await _endOf(
              world.house.renameProject(
                world.tokenOf(lead),
                'journals',
                'ledger',
              ),
            );
            project = await world.rename.projects.view(world.rename.projectId);
            renamings = [
              for (final event in world.rename.events.skip(events))
                if (event.project?.id == world.rename.projectId)
                  event.project?.renaming,
            ];
            lines = await world.houseLinesOf(lead.chatId);
          });

          test(
            'then it is refused as blocked, naming the implementer\'s dialog, by its name to you.',
            () {
              expect(
                switch (refusal) {
                  AgentException(:final kind, :final message, :final says) => (
                    kind,
                    message,
                    says,
                  ),
                  _ => refusal,
                },
                (
                  AgentErrorKind.blocked,
                  'nothing paused: answer it first · chat '
                      '${implementer.chatId} is blocked on its own dialog',
                  'Nothing changed, as implementer waits for your answer. '
                      'Answer it first.',
                ),
              );
            },
          );

          test(
            'then the project never said it renames, and stays journals in its folder.',
            () {
              expect(
                (
                  renamings.whereType<ProjectRenaming>().length,
                  project.name,
                  project.folder,
                ),
                (0, 'journals', world.rename.folder),
              );
            },
          );

          test('then the coordinator\'s chat holds no line of it.', () {
            expect(lines, isEmpty);
          });
        });
      },
    );

    group(
      'Given project palettes with a coordinator in it, idle, its colour #2f6fcf,',
      () {
        late HouseWorld world;
        late AgentView lead;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'palettes');
          lead = await world.coordinator('s358-lead');
          await world.rename.projects.setColor(
            world.rename.projectId,
            '#2f6fcf',
          );
        });

        group(
          'when the coordinator recolours palettes \'#2F6FCF\', the colour it has,',
          () {
            late String printed;
            late ProjectView project;
            late List<HouseLineHeld> lines;

            setUpAll(() async {
              printed = await world.house.colourProject(
                world.tokenOf(lead),
                'palettes',
                '#2F6FCF',
              );
              project = await world.rename.projects.view(
                world.rename.projectId,
              );
              lines = await world.houseLinesOf(lead.chatId);
            });

            test('then the call prints the project unchanged.', () {
              expect(printed, 'project ${world.rename.projectId} · unchanged');
            });

            test(
              'then its colour is still #2f6fcf, and the coordinator\'s chat holds no line of it.',
              () {
                expect([project.color, lines], ['#2f6fcf', isEmpty]);
              },
            );
          },
        );
      },
    );

    group('Given project calendars with a coordinator in it, idle,', () {
      late HouseWorld world;
      late AgentView lead;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'calendars');
        lead = await world.coordinator('s358-lead');
      });

      group(
        'when the coordinator renames calendars to calendars, its own name,',
        () {
          late String printed;
          late ProjectView project;
          late List<HouseLineHeld> lines;

          setUpAll(() async {
            printed = await world.house.renameProject(
              world.tokenOf(lead),
              'calendars',
              'calendars',
            );
            project = await world.rename.projects.view(world.rename.projectId);
            lines = await world.houseLinesOf(lead.chatId);
          });

          test('then the call prints the project unchanged.', () {
            expect(printed, 'project ${world.rename.projectId} · unchanged');
          });

          test(
            'then it is still calendars in its folder, and the coordinator\'s chat holds no line of it.',
            () {
              expect(
                [project.name, project.folder, lines],
                ['calendars', world.rename.folder, isEmpty],
              );
            },
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
