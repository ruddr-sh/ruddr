import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ruddr_client/notices.dart' as notices;
import 'package:ruddr_client/notices.dart' show Notice;

import 'shell/carried_server.dart';
import 'shell/linux_web_kit.dart' show webKitNotices;

/// Adds to Flutter's [LicenseRegistry], beside the NOTICES each package's
/// LICENSE file makes, what those miss of what the app holds, on the
/// platform it runs on (S584):
///
/// - what elk's LICENSE only points at: the files of elk, the Eclipse Layout
///   Kernel's Dart port that mermaid lays its ELK diagrams with, that are
///   under the Eclipse Public License 2.0, where their source is, and the
///   EPL-2.0's text, which elk ships in `licenses/EPL-2.0.txt` (L479);
/// - what [gatheredNotices] names, and the fonts' and marks' own;
/// - on a desktop, the server's that the app run as [executable] carries, and
///   on Linux its WebKit's (A485).
///
/// The app calls it once, as it starts. Nothing is read until the registry
/// is.
void registerLicences({String? executable}) {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(elkEplAsset);
    yield _ElkLicence(LineSplitter.split(text).where((l) => l.isNotEmpty));
  });
  LicenseRegistry.addLicense(() async* {
    final platform = defaultTargetPlatform;
    final program = executable ?? Platform.resolvedExecutable;
    final carried = [
      ?carriedNotices(program, platform),
      if (platform == TargetPlatform.linux) ?webKitNotices(program),
    ];
    final entries = await compute(_unlisted, (
      listed: carried.isEmpty
          ? null
          : Uint8List.sublistView(await rootBundle.load('NOTICES.Z')),
      assets: [
        for (final asset in gatheredNotices(platform))
          await rootBundle.loadString(asset, cache: false),
      ],
      carried: carried,
    ));
    for (final Notice(:names, :text) in entries) {
      yield LicenseEntryWithLineBreaks(names.toList(), text);
    }
    for (final MapEntry(key: asset, value: name) in _ownNotices.entries) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(asset, cache: false));
    }
  });
}

/// The files of notices that `tool/gather_notices.dart` writes, of what an
/// app on [platform] holds besides its packages' LICENSEs.
List<String> gatheredNotices(TargetPlatform platform) => [
  for (final name in [
    'shiki',
    'iroh',
    'packages',
    if (platform != TargetPlatform.fuchsia) platform.name.toLowerCase(),
  ])
    'assets/licenses/$name.txt',
];

/// The notices that ship beside what they're of, which the app draws with.
const _ownNotices = {
  'assets/fonts/geist/OFL.txt': 'Geist',
  'assets/fonts/geist_mono/OFL.txt': 'Geist Mono',
  'assets/fonts/literata/OFL.txt': 'Literata',
  'assets/fonts/ruddr_signs/OFL.txt': 'JuliaMono',
  'assets/fonts/jetbrains_mono/OFL.txt': 'JetBrains Mono',
  'assets/fonts/seti/ThirdPartyNotices.txt': 'Seti UI',
  'assets/marks/serverpod/LICENSE.txt': 'Serverpod\'s mark and grammar',
};

/// The notices of [assets], then those of the files [carried] that neither
/// they nor [listed], the app's own NOTICES as Flutter packs them, hold: the
/// server and the app share packages, and each is listed once, whatever each
/// side says carries it.
List<Notice> _unlisted(
  ({Uint8List? listed, List<String> assets, List<String> carried}) from,
) {
  final entries = from.assets.expand(notices.read).toList();
  final (:listed, assets: _, :carried) = from;
  if (listed == null) return entries;
  final held = {
    for (final Notice(:names, :words) in [
      ...entries,
      ...notices.read(utf8.decode(gzip.decode(listed))),
    ])
      for (final name in names) (name, words),
  };
  return entries..addAll([
    for (final Notice(:names, :words, :text) in carried.expand(
      (file) => notices.read(File(file).readAsStringSync()),
    ))
      if (names.where((name) => !held.contains((name, words))).toList()
          case final unheld when unheld.isNotEmpty)
        Notice(unheld, text),
  ]);
}

/// The EPL-2.0's text as elk [elkVersion] ships it.
const elkEplAsset = 'assets/licenses/elk/EPL-2.0.txt';

/// The elk the app's lock holds, whose files [elkEplFiles] and
/// [elkDualFiles] name.
const elkVersion = '0.5.0';

/// elk's files under the EPL-2.0 alone, by their path in its package.
const elkEplFiles = [
  'lib/src/engine/core_layouts.dart',
  'lib/src/engine/node_micro_layout.dart',
  'lib/src/engine/provider_geometry.g.dart',
  'lib/src/engine/radial_phases.dart',
  'lib/src/engine/rectpacking.dart',
  'lib/src/engine/rectpacking.g.dart',
  'lib/src/engine/spore.dart',
  'lib/src/engine/tree_layouts.dart',
  'lib/src/engine/tree_layouts.g.dart',
  'lib/src/engine/vertiflex.dart',
  'lib/src/engine/vertiflex.g.dart',
  'lib/src/layered/generated/spline_ranking.dart',
  'lib/src/layered/graph_wrapping.dart',
  'lib/src/layered/hypernode_processor.dart',
  'lib/src/layered/multi_edge_wrapping.dart',
  'lib/src/layered/p5_spline_routing.dart',
  'lib/src/layered/spline_self_loop_router.dart',
  'lib/src/layered/weighted_model_order.dart',
];

/// elk's files under the EPL-2.0 or the GPL-3.0-or-later, which the app
/// takes under the EPL-2.0, by their path in its package.
const elkDualFiles = [
  'lib/src/engine/box.dart',
  'lib/src/engine/disco.dart',
  'lib/src/engine/disco.g.dart',
  'lib/src/engine/force_stress.dart',
  'lib/src/engine/force_stress.g.dart',
  'lib/src/engine/mrtree_graph.dart',
  'lib/src/engine/mrtree_phases.dart',
  'lib/src/engine/topdownpacking.dart',
  'lib/src/engine/topdownpacking.g.dart',
  'lib/src/layered/alternating_layer_unzipper.dart',
  'lib/src/layered/barycenter_calculation.g.dart',
  'lib/src/layered/comment_processors.dart',
  'lib/src/layered/direction_congruency.dart',
  'lib/src/layered/generated/binary_indexed_tree.dart',
  'lib/src/layered/generated/bk_node_placer.dart',
  'lib/src/layered/generated/component_packing.dart',
  'lib/src/layered/generated/crossing_count.dart',
  'lib/src/layered/generated/edge_labels.dart',
  'lib/src/layered/generated/forster_constraint_resolver.dart',
  'lib/src/layered/generated/greedy_cycle_breaker.dart',
  'lib/src/layered/generated/greedy_switch.dart',
  'lib/src/layered/generated/hierarchy_port_routing.dart',
  'lib/src/layered/generated/hierarchy_ports.dart',
  'lib/src/layered/generated/hyperedge_crossings.dart',
  'lib/src/layered/generated/long_edges.dart',
  'lib/src/layered/generated/model_order_sort.dart',
  'lib/src/layered/generated/network_simplex.dart',
  'lib/src/layered/generated/network_simplex_layerer.dart',
  'lib/src/layered/generated/north_south_crossings.dart',
  'lib/src/layered/generated/north_south_ports.dart',
  'lib/src/layered/generated/ordered_cycle_breakers.dart',
  'lib/src/layered/generated/orthogonal_router.dart',
  'lib/src/layered/generated/other_node_placers.dart',
  'lib/src/layered/generated/port_ranks.dart',
  'lib/src/layered/generated/routing_cycles.dart',
  'lib/src/layered/generated/self_loops.dart',
  'lib/src/layered/generated/sort_by_input.dart',
  'lib/src/layered/generated/sweep_copy.dart',
  'lib/src/layered/generated/sweep_driver.dart',
  'lib/src/layered/generated/sweep_hierarchy.dart',
  'lib/src/layered/high_degree_layering.dart',
  'lib/src/layered/horizontal_graph_compactor.dart',
  'lib/src/layered/interactive_crossing_minimizer.dart',
  'lib/src/layered/longest_path_layerer.dart',
  'lib/src/layered/model_order_cycle_breakers.dart',
  'lib/src/layered/model_order_groups.dart',
  'lib/src/layered/model_order_sort.dart',
  'lib/src/layered/node_promotion.dart',
  'lib/src/layered/ordered_layerers.dart',
  'lib/src/layered/p5_polyline_routing.dart',
  'lib/src/layered/partition_processors.dart',
  'lib/src/layered/polyline_self_loop_router.dart',
  'lib/src/layered/port_distribution.g.dart',
  'lib/src/layered/width_layerers.dart',
];

class _ElkLicence extends LicenseEntry {
  _ElkLicence(this._epl);

  final Iterable<String> _epl;

  @override
  Iterable<String> get packages => const ['elk'];

  @override
  Iterable<LicenseParagraph> get paragraphs => [
    const LicenseParagraph(
      'Portions of elk $elkVersion, a Dart port of the Eclipse Layout '
      'Kernel, are Copyright (c) Kiel University and others, and are '
      'made available under the Eclipse Public License 2.0.',
      0,
    ),
    const LicenseParagraph(
      'Their source: the Eclipse Layout Kernel, '
      'https://github.com/eclipse-elk/elk, and its Dart port and '
      'generators, at the version held here, '
      'https://pub.dev/api/archives/elk-$elkVersion.tar.gz and '
      'https://github.com/orestesgaolin/mermaid/tree/elk-v$elkVersion.',
      0,
    ),
    const LicenseParagraph('Under the EPL-2.0 alone:', 0),
    for (final path in elkEplFiles) LicenseParagraph(path, 1),
    const LicenseParagraph(
      'Under the EPL-2.0 or the GPL-3.0-or-later, taken here under the '
      'EPL-2.0:',
      0,
    ),
    for (final path in elkDualFiles) LicenseParagraph(path, 1),
    for (final line in _epl) LicenseParagraph(line, 0),
  ];
}
