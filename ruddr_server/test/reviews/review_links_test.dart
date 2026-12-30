import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';
import 'support/work_records.dart';

/// Where an address in a review's Markdown file leads (S946; review.md, *A
/// Markdown file reads as its page*): a file of the repository as it was at an end
/// of the review, or at a commit of its history. The docs are made up.
void main() {
  withServerpod('A link in a review\'s Markdown', (sessionBuilder, endpoints) {
    /// Where a link to [address] leads from the file at [from] in review [pageId],
    /// as its repository was at [at]: a path and a heading; null for nowhere.
    Future<(String, String?)?> leads(
      int pageId,
      String address, {
      required String from,
      required String at,
    }) async {
      final linked = await endpoints.reviews.linked(
        asOwner(sessionBuilder),
        pageId,
        from,
        at,
        address,
      );
      return linked == null ? null : (linked.path, linked.heading);
    }

    group(
      'Given the review of a Docusaurus site in site/, whose settings put docs at the top, fleet_docs at /fleet, and no slash after an address, '
      'and whose guides are 01-mooring.md, lines.md, 07-night.md at its slug /sailing/legs/at-night, 08-moon.md at /sailing/legs/by-moonlight, 09-fog.md at in-fog and 10-squall.md at /sailing/in-a-squall, its key in quotes,',
      () {
        const guides = 'site/docs/05-guides';
        const mooring = '$guides/01-mooring.md';
        const night = '$guides/07-night.md';
        late int pageId;
        late String head;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await commitChanges(
            repository,
            'docs: Lay the site out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'docs/charts.md': '# Charts\n',
              'site/docusaurus.config.ts': '''
import type {Config} from '@docusaurus/types';

const config: Config = {
  title: 'Harbor', // Not { path: 'old_docs', routeBasePath: 'old' }.
  url: 'https://harbor.example',
  baseUrl: '/',
  trailingSlash: false,
  presets: [
    ['classic', { docs: { routeBasePath: '/' }, blog: false }],
  ],
  plugins: [
    [
      '@docusaurus/plugin-content-docs',
      { id: 'fleet', path: 'fleet_docs', routeBasePath: 'fleet' },
    ],
  ],
};

export default config;
''',
              mooring: '# Mooring\n',
              '$guides/lines.md': '# Lines\n',
              night: '---\nslug: /sailing/legs/at-night\n---\n\n# Night\n',
              '$guides/08-moon.md':
                  '---\ntitle: Moon\nslug: "/sailing/legs/by-moonlight"\n---\n',
              '$guides/09-fog.md': '---\nslug: in-fog\n---\n\n# Fog\n',
              '$guides/10-squall.md':
                  "---\n'slug': /sailing/in-a-squall\n---\n\n# Squall\n",
              'site/docs/06-concepts/index.mdx': '# Concepts\n',
              'site/docs/06-concepts/02-models.md':
                  '# Models\n\n```yaml\nslug: /models-of-old\n```\n',
              'site/docs/06-concepts/log.md': '# Log\n',
              'site/docs/06-concepts/log.mdx': '# Log\n',
              'site/docs/07-reference/README.md': '# Reference\n',
              'site/docs/08-notes/2026-11-08-launch.md': '# Launch\n',
              'site/docs/09-tides/09-tides.md': '# Tides\n',
              'site/docs/10-knots/01-knots.md': '# Knots\n',
              'site/fleet_docs/01-boats/02-dinghies.md': '# Dinghies\n',
            },
          );
          head = await commitChanges(
            repository,
            'docs: Moor at slack water',
            branch: 'moor',
            at: '2026-11-15T09:00:00Z',
            files: {mooring: '# Mooring\n\nMoor at slack water.\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        test(
          'when a link in mooring names /fleet/boats/dinghies, '
          'then it leads to the page of fleet_docs there.',
          () async {
            expect(
              await leads(
                pageId,
                '/fleet/boats/dinghies#sails',
                from: mooring,
                at: head,
              ),
              ('site/fleet_docs/01-boats/02-dinghies.md', 'sails'),
            );
          },
        );

        test(
          'when a link in night names ../../concepts/models, '
          'then it starts from its slug, and leads to 06-concepts/02-models.md.',
          () async {
            expect(
              await leads(
                pageId,
                '../../concepts/models',
                from: night,
                at: head,
              ),
              ('site/docs/06-concepts/02-models.md', null),
            );
          },
        );

        test(
          'when a link in night names by-moonlight, '
          'then it leads to the page whose slug is beside its own.',
          () async {
            expect(
              await leads(pageId, 'by-moonlight', from: night, at: head),
              ('$guides/08-moon.md', null),
            );
          },
        );

        test(
          'when a link in mooring names ../sailing/legs/at-night, '
          'then it leads to the page with that slug.',
          () async {
            expect(
              await leads(
                pageId,
                '../sailing/legs/at-night',
                from: mooring,
                at: head,
              ),
              (night, null),
            );
          },
        );

        test(
          'when a link in mooring names in-fog, a slug with no / in front, '
          'then it leads to the page that has it in the same folder.',
          () async {
            expect(await leads(pageId, 'in-fog', from: mooring, at: head), (
              '$guides/09-fog.md',
              null,
            ));
          },
        );

        test(
          'when a link names /sailing/in-a-squall, a slug whose key is in quotes, '
          'then it leads to that page.',
          () async {
            expect(
              await leads(
                pageId,
                '/sailing/in-a-squall',
                from: mooring,
                at: head,
              ),
              ('$guides/10-squall.md', null),
            );
          },
        );

        test(
          'when a link in squall names legs/at-night, '
          'then it starts from its slug, whose key is in quotes, and leads to night.',
          () async {
            expect(
              await leads(
                pageId,
                'legs/at-night',
                from: '$guides/10-squall.md',
                at: head,
              ),
              (night, null),
            );
          },
        );

        test(
          'when a link in night names lines.md, '
          'then it starts from its file\'s folder, and leads to the file beside it.',
          () async {
            expect(await leads(pageId, 'lines.md', from: night, at: head), (
              '$guides/lines.md',
              null,
            ));
          },
        );

        test(
          'when a link in night names ../concepts/models, which no page has for its address, '
          'then it leads to the page its file\'s path names, the numbers left out.',
          () async {
            expect(
              await leads(pageId, '../concepts/models', from: night, at: head),
              ('site/docs/06-concepts/02-models.md', null),
            );
          },
        );

        test(
          'when a link names /models-of-old, a slug written in a page\'s code alone, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, '/models-of-old', from: mooring, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link in the index of 06-concepts names concepts/models, '
          'then it starts beside the folder, whose address has no slash after it.',
          () async {
            expect(
              await leads(
                pageId,
                'concepts/models',
                from: 'site/docs/06-concepts/index.mdx',
                at: head,
              ),
              ('site/docs/06-concepts/02-models.md', null),
            );
          },
        );

        test(
          'when a link names ../concepts, a folder, '
          'then it leads to its index.mdx.',
          () async {
            expect(
              await leads(pageId, '../concepts', from: mooring, at: head),
              ('site/docs/06-concepts/index.mdx', null),
            );
          },
        );

        test(
          'when a link names ../reference/, a folder with no index, '
          'then it leads to its README.md.',
          () async {
            expect(
              await leads(pageId, '../reference/', from: mooring, at: head),
              ('site/docs/07-reference/README.md', null),
            );
          },
        );

        test(
          'when a link names /tides, a folder that holds a page of its own name, '
          'then it leads to that page.',
          () async {
            expect(await leads(pageId, '/tides', from: mooring, at: head), (
              'site/docs/09-tides/09-tides.md',
              null,
            ));
          },
        );

        test(
          'when a link names /knots/knots, whose file and folder have the same name but for their numbers, '
          'then it leads to that page, which isn\'t its folder\'s own.',
          () async {
            expect(
              await leads(pageId, '/knots/knots', from: mooring, at: head),
              ('site/docs/10-knots/01-knots.md', null),
            );
          },
        );

        test(
          'when a link names ../concepts/log, the address of both log.md and log.mdx, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, '../concepts/log', from: mooring, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names ../notes, a folder with no page of its own, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, '../notes', from: mooring, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names ../notes/launch, whose file has a date in front, '
          'then it leads nowhere, as a date is part of a name.',
          () async {
            expect(
              await leads(pageId, '../notes/launch', from: mooring, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names a file of another folder and a heading, its space written as %20, '
          'then it leads to that file and that heading.',
          () async {
            expect(
              await leads(
                pageId,
                '../06-concepts/02-models.md#tide%20times',
                from: mooring,
                at: head,
              ),
              ('site/docs/06-concepts/02-models.md', 'tide times'),
            );
          },
        );

        test(
          'when a link\'s heading holds a % that stands for itself, '
          'then it leads to the file, and the heading is as written.',
          () async {
            expect(
              await leads(pageId, 'lines.md#100%', from: mooring, at: head),
              ('$guides/lines.md', '100%'),
            );
          },
        );

        test(
          'when a link names a heading alone, '
          'then it leads to that heading of its own file.',
          () async {
            expect(await leads(pageId, '#mooring', from: mooring, at: head), (
              mooring,
              'mooring',
            ));
          },
        );

        test(
          'when a link to a file goes up past the repository\'s top, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(
                pageId,
                '../../../../docs/charts.md',
                from: mooring,
                at: head,
              ),
              isNull,
            );
          },
        );

        test(
          'when a link is an address on the web, the site\'s own, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(
                pageId,
                'https://harbor.example/concepts/models',
                from: mooring,
                at: head,
              ),
              isNull,
            );
          },
        );

        test(
          'when a link is asked at a branch\'s name, no commit\'s id, '
          'then it\'s refused as such.',
          () async {
            final refused = await refusalOf(
              leads(pageId, 'lines.md', from: mooring, at: 'moor'),
            );

            expect(refused?.kind, AgentErrorKind.invalid);
          },
        );
      },
    );

    group(
      'Given the review of a Docusaurus site at the repository\'s top, whose settings name one more folder of pages alone, fleet_docs, by a name of their own rather than a plain string,',
      () {
        const guide = 'docs/guide.md';
        late int pageId;
        late String head;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await commitChanges(
            repository,
            'docs: Lay the site out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'docusaurus.config.js': '''
const fleet = 'fleet_docs';

module.exports = {
  title: 'Harbor',
  plugins: [
    [
      '@docusaurus/plugin-content-docs',
      { id: 'fleet', path: fleet, routeBasePath: 'fleet' },
    ],
  ],
};
''',
              guide: '# Guide\n',
              'docs/01-concepts/index.md': '# Concepts\n',
              'docs/01-concepts/02-models.md': '# Models\n',
              'fleet_docs/dinghies.md': '# Dinghies\n',
            },
          );
          head = await commitChanges(
            repository,
            'docs: Say more',
            branch: 'guide',
            at: '2026-11-15T09:00:00Z',
            files: {guide: '# Guide\n\nMore.\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        test(
          'when a link names /docs/concepts/models, '
          'then it leads to the page of docs, where a site has it by itself.',
          () async {
            expect(
              await leads(
                pageId,
                '/docs/concepts/models',
                from: guide,
                at: head,
              ),
              ('docs/01-concepts/02-models.md', null),
            );
          },
        );

        test(
          'when a link in the index of 01-concepts names models, '
          'then it starts in the folder, whose address ends in a slash by itself.',
          () async {
            expect(
              await leads(
                pageId,
                'models',
                from: 'docs/01-concepts/index.md',
                at: head,
              ),
              ('docs/01-concepts/02-models.md', null),
            );
          },
        );

        test(
          'when a link names /fleet/dinghies, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, '/fleet/dinghies', from: guide, at: head),
              isNull,
            );
          },
        );
      },
    );

    test(
      'Given the review of a Docusaurus site whose settings put its docs in handbook, and which still holds a docs/guide.md of before, '
      'when a link names /docs/guide, '
      'then it leads to handbook/guide.md, the only page there.',
      () async {
        final world = await DecisionWorld.start(sessionBuilder);
        RuddrServices.decisions = world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final repository = await gitRepository(name: 'harbor');
        await commitChanges(
          repository,
          'docs: Lay the site out',
          branch: 'main',
          at: '2026-11-15T08:00:00Z',
          files: {
            'docusaurus.config.js': '''
module.exports = {
  title: 'Harbor',
  presets: [['classic', { docs: { path: 'handbook' } }]],
};
''',
            'docs/guide.md': '# Guide of before\n',
            'handbook/guide.md': '# Guide\n',
            'handbook/tides.md': '# Tides\n',
          },
        );
        final head = await commitChanges(
          repository,
          'docs: Say more',
          branch: 'tides',
          at: '2026-11-15T09:00:00Z',
          files: {'handbook/tides.md': '# Tides\n\nMore.\n'},
        );
        final chat = await world.coordinatorInRepository(repository);
        final pageId = (await world.reviews.openForChat(chat.chatId)).id!;

        final led = await leads(
          pageId,
          '/docs/guide',
          from: 'handbook/tides.md',
          at: head,
        );

        expect(led, ('handbook/guide.md', null));
      },
    );

    group(
      'Given the review of docs/guide.md in a repository with no site, which holds docs/02-models.md, releases/2/notes.md, docs/chart.png and archive/chart.png, '
      'and git\'s links docs/current to ../releases/2, docs/alias to ../archive/charts, docs/chart to alias/../chart.png, docs/away to ../../atlas, docs/system to /etc, and docs/bow and docs/stern to each other,',
      () {
        const guide = 'docs/guide.md';
        late int pageId;
        late String head;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await Directory('$repository/docs').create();
          for (final (name, to) in const [
            ('current', '../releases/2'),
            ('alias', '../archive/charts'),
            ('chart', 'alias/../chart.png'),
            ('away', '../../atlas'),
            ('system', '/etc'),
            ('bow', 'stern'),
            ('stern', 'bow'),
          ]) {
            await Link('$repository/docs/$name').create(to);
            await gitIn(repository, ['add', 'docs/$name']);
          }
          await commitChanges(
            repository,
            'docs: Lay the harbor out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              guide: '# Guide\n',
              'docs/02-models.md': '# Models\n',
              'docs/chart.png': 'the chart of docs',
              'archive/chart.png': 'the chart of the archive',
              'archive/charts/tides.png': 'tides',
              'releases/2/notes.md': '# Notes\n',
            },
          );
          head = await commitChanges(
            repository,
            'docs: Say more',
            branch: 'guide',
            at: '2026-11-15T09:00:00Z',
            files: {guide: '# Guide\n\nMore.\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        test(
          'when a link names a file through docs/current, '
          'then it leads to that file where it is.',
          () async {
            expect(
              await leads(pageId, 'current/notes.md', from: guide, at: head),
              ('releases/2/notes.md', null),
            );
          },
        );

        test(
          'when a link names docs/chart, which goes up from where docs/alias leads, '
          'then it leads to the archive\'s chart.png.',
          () async {
            expect(await leads(pageId, 'chart', from: guide, at: head), (
              'archive/chart.png',
              null,
            ));
          },
        );

        test(
          'when a link names a file through docs/away, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, 'away/README.md', from: guide, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names a file through docs/system, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, 'system/hosts', from: guide, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names docs/bow, '
          'then it leads nowhere.',
          () async {
            expect(await leads(pageId, 'bow', from: guide, at: head), isNull);
          },
        );

        test(
          'when a link names a page with no ending and no number, as a site would, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, 'models', from: guide, at: head),
              isNull,
            );
          },
        );
      },
    );

    group(
      'Given the review of a branch whose first commit moves docs/charts.md into docs/maps, and whose second adds docs/tides.md,',
      () {
        const guide = 'docs/guide.md';
        late int pageId;
        late String base;
        late String moved;
        late String head;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          base = await commitChanges(
            repository,
            'docs: Draw the charts',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {guide: '# Guide\n', 'docs/charts.md': '# Charts\n'},
          );
          moved = await commitChanges(
            repository,
            'docs: File the charts',
            branch: 'maps',
            at: '2026-11-15T09:00:00Z',
            moves: {'docs/charts.md': 'docs/maps/charts.md'},
          );
          head = await commitChanges(
            repository,
            'docs: Write the tides down',
            branch: 'maps',
            at: '2026-11-15T10:00:00Z',
            files: {'docs/tides.md': '# Tides\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        test(
          'when a link names charts.md at the base, '
          'then it leads to where it was.',
          () async {
            expect(await leads(pageId, 'charts.md', from: guide, at: base), (
              'docs/charts.md',
              null,
            ));
          },
        );

        test(
          'when a link names charts.md at the head, '
          'then it leads nowhere.',
          () async {
            expect(
              await leads(pageId, 'charts.md', from: guide, at: head),
              isNull,
            );
          },
        );

        test(
          'when a link names maps/charts.md at the head, '
          'then it leads to where it is.',
          () async {
            expect(
              await leads(pageId, 'maps/charts.md', from: guide, at: head),
              ('docs/maps/charts.md', null),
            );
          },
        );

        test(
          'when a link names tides.md at the first commit, '
          'then it leads nowhere, as the second adds it.',
          () async {
            expect(
              await leads(pageId, 'tides.md', from: guide, at: moved),
              isNull,
            );
          },
        );
      },
    );

    group(
      'Given the review of a branch whose first commit writes a link in docs/guide.md, and whose second renames the heading of docs/tides.md from "Slack water" to "Between the tides", docs/pier.png being binary,',
      () {
        const guide = 'docs/guide.md';
        late int pageId;
        late String written;

        /// The text that a link to [address] gives with where it leads from the
        /// guide, as it was at the first commit; null for none.
        Future<String?> textOf(String address) async =>
            (await endpoints.reviews.linked(
              asOwner(sessionBuilder),
              pageId,
              guide,
              written,
              address,
            ))?.text;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await commitChanges(
            repository,
            'docs: Start the guide',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              guide: '# Guide\n',
              'docs/tides.md': '# Tides\n\n## Slack water\n',
              'docs/pier.png': 'PNG\x00pier',
            },
          );
          written = await commitChanges(
            repository,
            'docs: Say when to moor',
            branch: 'moor',
            at: '2026-11-15T09:00:00Z',
            files: {guide: '# Guide\n\n[When](tides.md#slack-water)\n'},
          );
          await commitChanges(
            repository,
            'docs: Name it better',
            branch: 'moor',
            at: '2026-11-15T10:00:00Z',
            files: {'docs/tides.md': '# Tides\n\n## Between the tides\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        test(
          'when the link to tides.md#slack-water is followed at the first commit, '
          'then the text of tides.md as it was there comes with it.',
          () async {
            expect(
              await textOf('tides.md#slack-water'),
              '# Tides\n\n## Slack water\n',
            );
          },
        );

        test(
          'when a link to tides.md with no heading is followed, '
          'then no text comes with it.',
          () async {
            expect(await textOf('tides.md'), isNull);
          },
        );

        test(
          'when a link to pier.png#bow is followed, '
          'then no text comes with it.',
          () async {
            expect(await textOf('pier.png#bow'), isNull);
          },
        );
      },
    );

    test(
      'Given the review of a branch that changes docs/guide.md and leaves docs/handbook.pdf, of a byte more than 4 MB, git\'s calls noted, '
      'when a link to handbook.pdf#page=2 is followed, '
      'then it leads to the file and page=2 with no text, and git wrote the file out nowhere.',
      () async {
        final git = await HeldGit.make();
        final world = await DecisionWorld.start(
          sessionBuilder,
          git: git.git,
          gitEnvironment: git.environment,
        );
        RuddrServices.decisions = world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final (:pageId, :repository) = await branchReview(
          world,
          branch: 'guide',
          message: 'docs: Say more',
          base: {
            'docs/guide.md': '# Guide\n',
            'docs/handbook.pdf': 'h' * (4 * 1024 * 1024 + 1),
          },
          head: {'docs/guide.md': '# Guide\n\nMore.\n'},
        );
        final head = await gitIn(repository, ['rev-parse', 'guide']);
        final blob = await gitIn(repository, [
          'rev-parse',
          'guide:docs/handbook.pdf',
        ]);

        final linked = await endpoints.reviews.linked(
          asOwner(sessionBuilder),
          pageId,
          'docs/guide.md',
          head,
          'handbook.pdf#page=2',
        );
        final written = [
          for (final call in await git.calls())
            if (call.contains('cat-file blob') && call.contains(blob)) call,
        ];

        expect(
          [linked?.path, linked?.heading, linked?.text, written],
          ['docs/handbook.pdf', 'page=2', null, isEmpty],
        );
      },
    );

    test(
      'Given the review of a chat\'s work in app and in the folder app-docs beside it, '
      'when a link of app-docs\' guide names the file beside it, '
      'then it leads to that file by its path from app.',
      () async {
        final world = await DecisionWorld.start(sessionBuilder);
        RuddrServices.decisions = world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final repository = await gitRepository(name: 'app');
        final docs = '${Directory(repository).parent.path}/app-docs';
        await commitChanges(
          repository,
          'feat: Draw the picker',
          branch: 'picker',
          at: '2026-11-15T09:00:00Z',
          files: {'lib/picker.dart': 'first\n'},
        );
        await gitIn(repository, [
          'worktree',
          'add',
          '-q',
          '-b',
          'docs',
          docs,
          'main',
        ]);
        final head = await commitChanges(
          docs,
          'docs: Write the guide',
          branch: 'docs',
          at: '2026-11-15T09:30:00Z',
          files: {'docs/guide.md': '# Guide\n', 'docs/tides.md': '# Tides\n'},
        );
        final chat = await world.coordinatorInRepository(repository);
        await world.recordFor(chat, [
          claudeWrite(
            '$repository/lib/picker.dart',
            cwd: repository,
            at: DateTime.utc(2026, 11, 15, 8, 50),
          ),
          claudeWrite(
            '$docs/docs/guide.md',
            cwd: repository,
            at: DateTime.utc(2026, 11, 15, 9, 20),
          ),
        ], session: 'work-docs');
        await world.reviews.openFor(chat.token, null);
        final pageId = (await world.pageRowsOf(chat)).single.id!;

        final led = await leads(
          pageId,
          'tides.md',
          from: '../app-docs/docs/guide.md',
          at: head,
        );

        expect(led, ('../app-docs/docs/tides.md', null));
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
