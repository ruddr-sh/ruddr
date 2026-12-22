import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/skill_lines.dart';
import 'package:ruddr_server/src/claude/claude_reads.dart'
    show pluginSkillNameOf;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show BackgroundReader;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeSkillLoad,
        claudeSkillsPutBack,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A skill that changes reaches each running Claude that loaded it before
/// (S289; SPEC §8.6): Claude keeps a skill's text as it loaded it, so at
/// its next idle moment a session whose transcript holds an older text of
/// one of Ruddr's skills than its file's now is typed one line saying so,
/// once, as the decisions' service types what an agent is owed; one that
/// never loaded it, or loaded the text it has now, is typed none.
void main() {
  withServerpod(
    'A changed skill reaches the Claudes that loaded it',
    (
      builder,
      _,
    ) {
      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<({String text, String state})> sent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-older',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
              ],
            );
            sent = _sendsTo(world, agent);
          });

          test(
            'when its turn ends, '
            'then the quiet skill\'s line is typed into it once, at its rest.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => sent.isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(sent, [
                (
                  text:
                      '<ruddr-watch>\n'
                      'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                      'loaded it: load it again with the Skill tool.\n'
                      '</ruddr-watch>',
                  state: 'done',
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill as it reads now, '
        'and the ruddr skill when it read "Work through Ruddr, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            final ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-current',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as now.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the ruddr skill\'s line alone is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session never loaded the quiet skill, '
        'and loaded the ruddr skill when it read "Work through Ruddr, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            final ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-never',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the ruddr skill\'s line alone is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", '
        'and loaded it again as it reads now, '
        'and loaded the ruddr skill when it read "Work through Ruddr, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            final ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-again',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-quiet-again',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as now.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the ruddr skill\'s line alone is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session holds the quiet skill as a compaction put it back, when it read "Work quietly, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-put-back',
              state: 'working',
              lines: [
                claudeSkillsPutBack('put-back', DateTime.now(), [
                  (
                    name: 'ruddr-quiet:quiet',
                    folder: quiet,
                    body: 'Work quietly, as before.',
                  ),
                ]),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the quiet skill\'s line is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", through the former service\'s hooks folder, a link to the hooks\' folder as the rename left it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final data = await _scratch('data.');
            final hooks = '$data/ruddr/hooks';
            await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            await Directory('$data/command').create();
            await Link('$data/command/hooks').create(hooks);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-former',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: '$data/command/hooks/ruddr-quiet/skills/quiet',
                  body: 'Work quietly, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the quiet skill\'s line is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", through the former service\'s hooks folder, a link to the hooks\' folder as the rename left it, '
        'and loaded it again as it reads now through the hooks\' folder, '
        'and loaded the ruddr skill when it read "Work through Ruddr, as before.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final data = await _scratch('data.');
            final hooks = '$data/ruddr/hooks';
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            final ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            await Directory('$data/command').create();
            await Link('$data/command/hooks').create(hooks);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-former-then-hooks',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet-former',
                  DateTime.now(),
                  folder: '$data/command/hooks/ruddr-quiet/skills/quiet',
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-quiet-hooks',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as now.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the ruddr skill\'s line alone is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", through the former service\'s hooks folder, a link to the hooks\' folder as the rename left it, '
        'and loaded it again as it read then through the hooks\' folder,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final data = await _scratch('data.');
            final hooks = '$data/ruddr/hooks';
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            await Directory('$data/command').create();
            await Link('$data/command/hooks').create(hooks);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-both-folders',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet-former',
                  DateTime.now(),
                  folder: '$data/command/hooks/ruddr-quiet/skills/quiet',
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-quiet-hooks',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
              ],
            );
          });

          test(
            'when its turn ends, '
            'then the quiet skill\'s line is typed into it once.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", '
        'and the ruddr skill as it reads now,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String ruddr;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-once',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as now.',
                ),
              ],
            );
          });

          test(
            'when its turn ends and the quiet skill\'s line is typed in, '
            'and the ruddr skill changes to "Work through Ruddr, as next.", '
            'and the session takes the line in a turn that loads no skill, '
            'then the ruddr skill\'s line follows the quiet skill\'s, which goes in once.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s first line to be typed in',
              );
              await File(
                '$ruddr/SKILL.md',
              ).writeAsString(
                _skillFile('ruddr', 'Work through Ruddr, as next.'),
              );
              // The quiet skill's line, the first: the server may have typed
              // the ruddr skill's by now, its chat still resting (L508).
              await _turnTaking(world, agent, world.typedInto(agent.id).first);
              await until(
                () => world.typedInto(agent.id).length > 1,
                what: 'chat ${agent.chatId}\'s next line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a resting chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", '
        'and the ruddr skill as it reads now, '
        'and took the quiet skill\'s line in a turn that loaded no skill,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String ruddr;
          late List<String> typedBefore;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 's289-restart',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as now.',
                ),
              ],
            );
            await world.status(agent.id, 'done');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'chat ${agent.chatId}\'s first line to be typed in',
            );
            await _turnTaking(world, agent, world.typedInto(agent.id).single);
            typedBefore = world.typedInto(agent.id);
          });

          test(
            'when the ruddr skill changes to "Work through Ruddr, as next.", '
            'and the server restarts, '
            'then the server after it types the ruddr skill\'s line alone into it.',
            () async {
              await File(
                '$ruddr/SKILL.md',
              ).writeAsString(
                _skillFile('ruddr', 'Work through Ruddr, as next.'),
              );
              await world.close();
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                hooksDirectory: world.agents.hooksDirectory,
                relaunching: true,
                decisions: true,
              );
              await until(
                () => after.typedInto(agent.id).length > typedBefore.length,
                what: 'chat ${agent.chatId}\'s line after the restart',
              );

              expect(after.typedInto(agent.id).sublist(typedBefore.length), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );
      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill as it reads now,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String quiet;
          late List<({String text, String state})> sent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 'l348-changes',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as now.',
                ),
              ],
            );
            sent = _sendsTo(world, agent);
          });

          test(
            'when the quiet skill changes to "Work quietly, as next.", and its turn ends, '
            'then the quiet skill\'s line is typed into it once, at its rest.',
            () async {
              await File(
                '$quiet/SKILL.md',
              ).writeAsString(_skillFile('quiet', 'Work quietly, as next.'));
              await world.status(agent.id, 'done');
              await until(
                () => sent.isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(sent, [
                (
                  text:
                      '<ruddr-watch>\n'
                      'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                      'loaded it: load it again with the Skill tool.\n'
                      '</ruddr-watch>',
                  state: 'done',
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a resting chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", '
        'and took the quiet skill\'s line in a turn that loaded no skill,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String quiet;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 'l348-put-back',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
              ],
            );
            await world.status(agent.id, 'done');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'chat ${agent.chatId}\'s first line to be typed in',
            );
            await _turnTaking(world, agent, world.typedInto(agent.id).single);
          });

          test(
            'when a turn of its compacts it, the compaction putting back the quiet skill as it read "Work quietly, as before.", '
            'then the quiet skill\'s line is typed into it again.',
            () async {
              await _turnWith(world, agent, [
                claudeCompaction(
                  'compact-l348',
                  DateTime.now(),
                  trigger: 'auto',
                  before: 160000,
                  after: 20000,
                ),
                claudeSkillsPutBack('put-back-l348', DateTime.now(), [
                  (
                    name: 'ruddr-quiet:quiet',
                    folder: quiet,
                    body: 'Work quietly, as before.',
                  ),
                ]),
              ]);
              await until(
                () => world.typedInto(agent.id).length > 1,
                what: 'chat ${agent.chatId}\'s next line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a resting chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now." and ruddr skill "Work through Ruddr, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", and the ruddr skill as it reads now, '
        'and took the quiet skill\'s line in a turn that loaded no skill,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String quiet;
          late String ruddr;
          late List<String> typedBefore;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            ruddr = await _skillIn(
              hooks,
              plugin: 'ruddr',
              skill: 'ruddr',
              body: 'Work through Ruddr, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 'l348-loads-new',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
                claudeSkillLoad(
                  'load-ruddr',
                  DateTime.now(),
                  folder: ruddr,
                  body: 'Work through Ruddr, as now.',
                ),
              ],
            );
            await world.status(agent.id, 'done');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'chat ${agent.chatId}\'s first line to be typed in',
            );
            await _turnTaking(world, agent, world.typedInto(agent.id).single);
            typedBefore = world.typedInto(agent.id);
          });

          test(
            'when a turn of its compacts it, the compaction putting back the quiet skill as it read "Work quietly, as before.", and loads the quiet skill as it reads now, '
            'and the ruddr skill changes to "Work through Ruddr, as next.", and another turn of its ends, '
            'then the ruddr skill\'s line alone is typed into it after the quiet skill\'s.',
            () async {
              await _turnWith(world, agent, [
                claudeCompaction(
                  'compact-l348',
                  DateTime.now(),
                  trigger: 'auto',
                  before: 160000,
                  after: 20000,
                ),
                claudeSkillsPutBack('put-back-l348', DateTime.now(), [
                  (
                    name: 'ruddr-quiet:quiet',
                    folder: quiet,
                    body: 'Work quietly, as before.',
                  ),
                  (
                    name: 'ruddr:ruddr',
                    folder: ruddr,
                    body: 'Work through Ruddr, as now.',
                  ),
                ]),
                claudeSkillLoad(
                  'load-quiet-again',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as now.',
                ),
              ]);
              await File(
                '$ruddr/SKILL.md',
              ).writeAsString(
                _skillFile('ruddr', 'Work through Ruddr, as next.'),
              );
              await _turnWith(world, agent, const []);
              await until(
                () => world.typedInto(agent.id).length > typedBefore.length,
                what: 'chat ${agent.chatId}\'s next line to be typed in',
              );

              expect(world.typedInto(agent.id).sublist(typedBefore.length), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                    'load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a working chat on Claude, launched by a server whose hooks\' quiet skill reads "Work quietly, as now.", '
        'and whose session loaded the quiet skill when it read "Work quietly, as before.", then left a task running in the background,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final hooks = await _scratch('hooks.');
            final quiet = await _skillIn(
              hooks,
              plugin: 'ruddr-quiet',
              skill: 'quiet',
              body: 'Work quietly, as now.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              relaunching: true,
              decisions: true,
            );
            agent = await claudeIn(
              world,
              session: 'l348-background',
              state: 'working',
              lines: [
                claudeSkillLoad(
                  'load-quiet',
                  DateTime.now(),
                  folder: quiet,
                  body: 'Work quietly, as before.',
                ),
              ],
            );
            // Its process's task, after its terminal was made, as its record
            // holds it.
            final at = DateTime.now();
            await appendLines(transcriptOf(world, agent), [
              claudeBackgroundCall('l348', 'sleep 600', at),
              claudeTaskStarted('l348', at),
            ]);
            await until(
              () => world.agents.backgroundRunning(agent.chatId).isNotEmpty,
              what: 'chat ${agent.chatId}\'s task to be held running',
            );
          });

          test(
            'when its turn ends, its task still running, '
            'then the quiet skill\'s line is typed into it.',
            () async {
              await world.status(agent.id, 'done');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'chat ${agent.chatId}\'s line to be typed in',
              );

              expect(world.typedInto(agent.id), [
                '<ruddr-watch>\n'
                    'Ruddr\'s `ruddr-quiet:quiet` skill changed since you '
                    'loaded it: load it again with the Skill tool.\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group(
    'Given Ruddr\'s skill lines over hooks whose ruddr skill reads "Work through Ruddr, as now.", '
    'and a Claude session whose transcript loaded the ruddr skill as it reads now,',
    () {
      late SkillLines lines;
      late BackgroundReader reader;
      late String ruddr;
      late String transcript;

      setUp(() async {
        final hooks = await _scratch('hooks.');
        ruddr = await _skillIn(
          hooks,
          plugin: 'ruddr',
          skill: 'ruddr',
          body: 'Work through Ruddr, as now.',
        );
        transcript = '${await _scratch('transcript.')}/s392-look.jsonl';
        await writeLines(transcript, [
          claudeSkillLoad(
            'load-ruddr',
            DateTime.now(),
            folder: ruddr,
            body: 'Work through Ruddr, as now.',
          ),
          claudeTurnEnd('end-load', DateTime.now()),
        ]);
        reader = BackgroundReader.of(AgentKind.claude, transcript)!;
        lines = SkillLines(hooksDirectory: hooks)
          ..nameOf = ((_, folder) => pluginSkillNameOf(folder));
        addTearDown(lines.close);
      });

      test(
        'when a look at it reads what the session holds, '
        'and before the look reads the skill\'s file, a turn of the session compacts it, the compaction putting back the ruddr skill as it read "Work through Ruddr, as now.", '
        'and the ruddr skill changes to "Work through Ruddr, as next.", '
        'and another look at it follows, '
        'then the session is owed the ruddr skill\'s line once (S392).',
        () async {
          var first = true;
          lines.held = (_) async {
            final held = await reader.skillsHeld();
            if (first) {
              first = false;
              await appendLines(transcript, [
                claudeCompaction(
                  'compact-s392',
                  DateTime.now(),
                  trigger: 'auto',
                  before: 160000,
                  after: 20000,
                ),
                claudeSkillsPutBack('put-back-s392', DateTime.now(), [
                  (
                    name: 'ruddr:ruddr',
                    folder: ruddr,
                    body: 'Work through Ruddr, as now.',
                  ),
                ]),
                claudeTurnEnd('end-s392', DateTime.now()),
              ]);
              await File(
                '$ruddr/SKILL.md',
              ).writeAsString(
                _skillFile('ruddr', 'Work through Ruddr, as next.'),
              );
            }
            return held;
          };
          await lines.look(9);
          await lines.look(9);

          expect(
            [for (final owed in lines.owedTo(9)) owed.line],
            [
              'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                  'load it again with the Skill tool.',
            ],
          );
        },
      );
    },
  );
}

/// What the server types into [agent] from now on, each with hc's status
/// for it as it's typed.
List<({String text, String state})> _sendsTo(
  PauseWorld world,
  AgentView agent,
) {
  final sent = <({String text, String state})>[];
  world.terminals.answeringSend = (terminal, text) {
    if (terminal != agent.id) return;
    final status = world.terminals.records[terminal]!['status'] as Map?;
    sent.add((text: text, state: '${status?['state']}'));
  };
  return sent;
}

/// [agent]'s session takes [prompt] in a turn of its own, as Claude records
/// one, and rests: hc says it works, its transcript holds the prompt, a
/// reply and the turn's end, and hc says it's done.
Future<void> _turnTaking(
  PauseWorld world,
  AgentView agent,
  String prompt,
) async {
  await world.status(agent.id, 'working');
  final at = DateTime.now();
  final turn = at.microsecondsSinceEpoch;
  await appendLines(transcriptOf(world, agent), [
    claudePrompt('prompt-$turn', prompt, at),
    claudeReply('reply-$turn', 'Noted.', at, tokens: 40000),
    claudeTurnEnd('end-$turn', at),
  ]);
  await world.status(agent.id, 'done');
}

/// A turn of [agent]'s session that writes [lines], then rests: hc says
/// it works, its transcript holds the lines and the turn's end, and hc
/// says it's done.
Future<void> _turnWith(
  PauseWorld world,
  AgentView agent,
  List<String> lines,
) async {
  await world.status(agent.id, 'working');
  final at = DateTime.now();
  await appendLines(transcriptOf(world, agent), [
    ...lines,
    claudeTurnEnd('end-${at.microsecondsSinceEpoch}', at),
  ]);
  await world.status(agent.id, 'done');
}

/// A scratch folder named from [prefix], removed after the test.
Future<String> _scratch(String prefix) async {
  final folder = await Directory.systemTemp.createTemp(prefix);
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// Writes plugin [plugin]'s skill [skill] in the hooks' folder [hooks], its
/// body [body], as Ruddr's plugins hold theirs: the plugin's manifest
/// naming it, and the skill's file, its body after its front matter.
/// Returns the skill's folder.
Future<String> _skillIn(
  String hooks, {
  required String plugin,
  required String skill,
  required String body,
}) async {
  final manifest = File('$hooks/$plugin/.claude-plugin/plugin.json');
  await manifest.parent.create(recursive: true);
  await manifest.writeAsString(jsonEncode({'name': plugin}));
  final folder = '$hooks/$plugin/skills/$skill';
  await Directory(folder).create(recursive: true);
  await File('$folder/SKILL.md').writeAsString(_skillFile(skill, body));
  return folder;
}

/// Skill [skill]'s file, its front matter, then [body].
String _skillFile(String skill, String body) =>
    '---\nname: $skill\ndescription: One of Ruddr\'s skills.\n---\n\n$body\n';
