import '../model/chat.dart';
import '../model/files.dart';
import '../model/project.dart';
import '../model/review.dart' show CodeSide;
import 'demo_world.dart';

/// What git says of a project's folder in the demo: its branch, the files
/// changed on it and not committed, and those git has never had.
typedef DemoGit = ({
  String branch,
  List<String> modified,
  List<String> untracked,
});

/// The demo's files (A651; phone.md, *A demo*): what each project's folder
/// holds, every line made up for it, which Files shows, `ls` lists, the
/// reviews read and the chats' words name, and what git says of it.
abstract final class DemoFiles {
  /// Each folder's files' texts, by the folder and their paths in it.
  static final texts = <String, Map<String, String>>{
    DemoWorld.atlas.folder: _atlas,
    DemoWorld.harbor.folder: _harbor,
    DemoWorld.tide.folder: _tide,
  };

  /// What git says of each folder as the demo opens. A folder with no row is
  /// on main, with nothing to commit.
  static final git = <String, DemoGit>{
    DemoWorld.atlas.folder: (
      branch: welcomeBranch,
      modified: const [cacheFile],
      untracked: const [
        DemoWorld.onboardingPageFile,
        signUpHintFile,
        samplesFile,
        samplesTestFile,
      ],
    ),
    DemoWorld.harbor.folder: (
      branch: DemoWorld.searchBranch,
      modified: const [],
      untracked: const [],
    ),
    DemoWorld.tide.folder: (
      branch: pricingBranch,
      modified: const [],
      untracked: const [cardsFile, tableFile],
    ),
  };

  static const welcomeBranch = 'welcome-flow';
  static const pricingBranch = 'pricing-layouts';

  /// Each project's one worktree, its folder, with the chats that work in it
  /// and the one that answers a note on its files.
  static final worktrees = <ProjectId, List<FilesWorktree>>{
    for (final (project, chats) in [
      (
        DemoWorld.atlas,
        const [
          DemoWorld.mapTilesId,
          DemoWorld.onboardingId,
          DemoWorld.implementerId,
          DemoWorld.reviewerId,
        ],
      ),
      (DemoWorld.harbor, const [DemoWorld.docsPassId, DemoWorld.searchId]),
      (
        DemoWorld.tide,
        const [DemoWorld.releaseNotesId, DemoWorld.pricingTableId],
      ),
    ])
      project.id: [
        FilesWorktree(
          path: project.folder,
          name: project.name,
          branch: git[project.folder]!.branch,
          main: true,
          chats: chats,
          answers: chats.first,
        ),
      ],
  };

  /// Who wrote a file last where it isn't the chat that answers for its
  /// worktree, by the worktree and the file's path.
  static final writers = <(String, String), ChatId>{
    (DemoWorld.atlas.folder, DemoWorld.onboardingPageFile):
        DemoWorld.onboardingId,
    (DemoWorld.atlas.folder, emptyMapHintFile): DemoWorld.implementerId,
    (DemoWorld.atlas.folder, samplesFile): DemoWorld.implementerId,
    (DemoWorld.atlas.folder, signUpHintFile): DemoWorld.implementerId,
    (DemoWorld.harbor.folder, DemoWorld.matchFile): DemoWorld.searchId,
    (DemoWorld.harbor.folder, DemoWorld.wordsFile): DemoWorld.searchId,
    (DemoWorld.harbor.folder, DemoWorld.matchTestFile): DemoWorld.searchId,
    (DemoWorld.tide.folder, cardsFile): DemoWorld.pricingTableId,
    (DemoWorld.tide.folder, tableFile): DemoWorld.pricingTableId,
  };

  /// Every file, as Files reads it.
  static final all = <FilesFile>[
    for (final MapEntry(key: folder, value: files) in texts.entries)
      for (final MapEntry(key: path, value: text) in files.entries)
        fileOf(folder, path, text),
  ];

  /// The file at [path] in [folder], holding [text], as Files reads it.
  static FilesFile fileOf(String folder, String path, String text) => FilesFile(
    worktree: folder,
    path: path,
    full: '$folder/$path',
    size: text.length,
    text: text,
    hash: '${text.length}-${text.hashCode.toRadixString(16)}',
  );

  /// What `ls` lists in [folder], or in its folder [within]: each file and
  /// folder there once, by name; none for a folder the demo has none of.
  static List<String>? listedIn(String folder, [String within = '']) {
    final files = texts[folder];
    if (files == null) return null;
    final from = within.isEmpty ? '' : '$within/';
    final names = {
      for (final path in files.keys)
        if (path.startsWith(from)) path.substring(from.length).split('/').first,
    };
    return names.isEmpty ? null : (names.toList()..sort());
  }

  // atlas's files the demo's chats name.

  static const cacheFile = 'src/tiles/cache.ts';
  static const emptyMapHintFile = 'src/app/empty-map-hint.tsx';
  static const signUpHintFile = 'src/app/sign-up-hint.tsx';
  static const samplesFile = 'src/layers/samples.ts';
  static const samplesTestFile = 'test/layers/samples.test.ts';

  // tide's.

  static const changelogFile = 'CHANGELOG.md';
  static const cardsFile = 'src/pricing/cards.tsx';
  static const tableFile = 'src/pricing/table.tsx';

  /// What README.md says in every project, a new chat's agent's first look.
  static const readme = '$readmeLine\n';
  static const readmeLine = '# A made-up project, for the demo';

  /// How the tile cache's key was made before Map tiles' change, and since:
  /// the line of the zoom, and the line of the key.
  static const cacheKeyWas = [
    '  const level = Math.round(zoom);',
    r"  return level + '/' + row + '/' + column;",
  ];
  static const cacheKeyNow = [
    '  const level = zoom.toFixed(2);',
    "  return [level, row, column].join('/');",
  ];

  static final _atlas = <String, String>{
    'README.md': readme,
    'docs/getting-started.md': '''
# Getting started

1. Make a map: pick a place and a zoom.
2. Bring in a layer.
3. Share the map by its link.
''',
    DemoWorld.onboardingPageFile: DemoWorld.welcomeHtml,
    'package.json': _package('atlas'),
    'src/app/start.tsx': '''
import { EmptyMapHint } from './empty-map-hint';
import { MapView } from './map-view';
import { SearchField } from './search-field';

/** What someone new to atlas sees first: an empty map, and a search. */
export function Start() {
  return (
    <MapView>
      <SearchField />
      <EmptyMapHint />
    </MapView>
  );
}
''',
    emptyMapHintFile: '''
import { useLayers } from '../layers/use-layers';

/** Shows once on an empty map, and goes as the first layer comes in. */
export function EmptyMapHint() {
  const layers = useLayers();
  if (layers.length > 0) return null;
  return <p className="hint">Bring in a layer to start your map.</p>;
}
''',
    signUpHintFile: '''
import { useAccount } from './use-account';

/** Offers an account once the map holds something to keep. */
export function SignUpHint({ layers }: { layers: number }) {
  const account = useAccount();
  if (account || layers === 0) return null;
  return <p className="hint">Sign up to keep this map.</p>;
}
''',
    samplesFile: '''
import type { Layer } from './layer';

const roads: Layer = { name: 'Roads', kind: 'lines' };
const rivers: Layer = { name: 'Rivers', kind: 'lines' };
const towns: Layer = { name: 'Towns', kind: 'points' };

/** Three small layers, offered on the empty map. */
export const samples = [roads, rivers, towns];
''',
    cacheFile:
        '''
import { readTile, type Tile } from './tile';

/** How long a drawn tile stays: a day. */
const keptFor = 24 * 60 * 60 * 1000;

const tileCache = new Map<string, { tile: Tile; at: number }>();

/** A tile's key: its zoom, its row and its column. */
export function cacheKey(zoom: number, row: number, column: number) {
${cacheKeyNow.join('\n')}
}

export async function tileAt(zoom: number, row: number, column: number) {
  const key = cacheKey(zoom, row, column);
  const kept = tileCache.get(key);
  if (kept && Date.now() - kept.at < keptFor) return kept.tile;
  const tile = await readTile(zoom, row, column);
  tileCache.set(key, { tile, at: Date.now() });
  return tile;
}
''',
    samplesTestFile: '''
import { samples } from '../../src/layers/samples';

test('offers three layers', () => {
  expect(samples).toHaveLength(3);
});
''',
    'test/tiles/cache.test.ts': '''
import { cacheKey } from '../../src/tiles/cache';

test('keeps a key for each zoom between two whole ones', () => {
  expect(cacheKey(14.5, 3, 8)).not.toBe(cacheKey(14, 3, 8));
});
''',
  };

  static final _harbor = <String, String>{
    'README.md': readme,
    'docs/changes.md': '''
# Changes

- Search shows its results as you type.
- A ship's page has its last three calls.
''',
    'docs/faq.md': '''
# Questions

**Where is the index kept?** In `.harbor/index`, beside the project.

**How large can it grow?** About 40 MB for a harbor of a thousand ships.
''',
    setupFile: _setup,
    'docs/usage.md': '''
# Usage

Type a ship's name in the search, or a berth's number.
''',
    'package.json': _package('harbor'),
    DemoWorld.matchFile: _linesOf(
      DemoWorld.reviewFiles[(
        DemoWorld.searchReviewId,
        DemoWorld.matchFile,
        CodeSide.head,
      )]!,
    ),
    'src/search/normalize.ts': '''
/** A text as search compares it: small letters, with no accents. */
export function normalize(text: string) {
  return text.normalize('NFD').replace(/\\p{M}/gu, '').toLowerCase();
}
''',
    DemoWorld.wordsFile: _linesOf(
      DemoWorld.reviewFiles[(
        DemoWorld.searchReviewId,
        DemoWorld.wordsFile,
        CodeSide.head,
      )]!,
    ),
    DemoWorld.matchTestFile: _linesOf(
      DemoWorld.reviewFiles[(
        DemoWorld.searchReviewId,
        DemoWorld.matchTestFile,
        CodeSide.head,
      )]!,
    ),
  };

  /// harbor's setup guide, which Docs pass reads, and mends once you write
  /// to it.
  static const setupFile = 'docs/setup.md';
  static const _setup = '''
# Setup

1. Install the packages with `npm install`.
2. Start harbor with `npm start`.
3. Open the address it prints.
''';

  static final _tide = <String, String>{
    changelogFile: '''
# Changelog

## 2.3

- A map's share link can end on a day you pick.
- Prices show in your own currency.
''',
    'README.md': readme,
    'package.json': _package('tide'),
    cardsFile: '''
import { plans } from './plans';

/** The plans as cards, stacked, which read best on a phone. */
export function PricingCards() {
  return plans.map(({ plan, price }) => (
    <section key={plan} className="card">
      <h2>{plan}</h2>
      <p>{price}</p>
    </section>
  ));
}
''',
    'src/pricing/plans.ts': '''
export const plans = [
  { plan: 'Free', price: '0' },
  { plan: 'Team', price: '12' },
  { plan: 'Studio', price: '30' },
];
''',
    tableFile: '''
import { plans } from './plans';

/** The plans as one table, which scrolls sideways where it must. */
export function PricingTable() {
  return (
    <table className="scrolls">
      <tr>{plans.map(({ plan }) => <th key={plan}>{plan}</th>)}</tr>
      <tr>{plans.map(({ plan, price }) => <td key={plan}>{price}</td>)}</tr>
    </table>
  );
}
''',
    'test/pricing/plans.test.ts': '''
import { plans } from '../../src/pricing/plans';

test('has three plans', () => {
  expect(plans.map(({ plan }) => plan)).toEqual(['Free', 'Team', 'Studio']);
});
''',
  };

  static String _linesOf(List<String> lines) => '${lines.join('\n')}\n';

  static String _package(String name) =>
      '''
{
  "name": "$name",
  "private": true,
  "scripts": {
    "bench": "node bench",
    "captures": "node captures",
    "dev": "vite",
    "docs:check": "node docs/check",
    "lint": "eslint",
    "test": "vitest run"
  }
}
''';
}
