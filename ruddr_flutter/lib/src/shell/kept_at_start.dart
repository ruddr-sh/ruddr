import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/misc.dart' show Override;

import 'bar_windows.dart';
import 'changes_state.dart';
import 'code_wrap.dart';
import 'dialog_folders.dart';
import 'handed_view.dart';
import 'kept_sends.dart';
import 'live_pages.dart';
import 'notifications_off.dart';
import 'page_edit.dart' show PageMode;
import 'page_edits_kept.dart';
import 'page_reads.dart';
import 'plan.dart'
    show PlanToldFile, planToldAtStartProvider, planToldFileProvider;
import 'rail_choices.dart';
import 'search_engine.dart';
import 'window_place.dart' show KeptWhole;
import 'write_count.dart';

/// What this device keeps that the app's providers start from, read as a
/// root of the app starts: each chat's live pages (live.md; L105), the
/// search engine (L119), whether code's long lines wrap (review-speed/p4
/// n3), how a review reads a Markdown file (A705), the list's filter and
/// grouping (L202), what your plan's toasts told (payments.md, *Your plan, in
/// the app*), the windows taken off the status bar (other-agents.md,
/// *Usage, read alike*), and what the build brought that the device hadn't
/// shown ([changes]; design page 13); what you sent
/// that waited for the server ([sends]; A515), once the Ruddr whose place this
/// one takes has ended, where there's one ([before]; A665); what it says of its
/// notifications being off ([notificationsOff]; A599); its count of what it
/// writes in your boxes ([counts]; S832), the launch's one over all its roots;
/// and, on a computer, where the window keeps its view ([handedView]; A490), which
/// `main` reads itself, with what a Reopen passed. Each file is
/// null where the device has no folder for it. The desktop reads them once,
/// as it starts; the phone again as each of its roots starts, so that one
/// made after the launch, a pairing's or a reset's, starts from each as it
/// stands then: what the launch kept in it, held outside the roots
/// ([KeptWhole.held]), or else what the file holds (A387). What the build
/// brought is the launch's, read at its first root alone: reading it keeps
/// the build as run, so a later read would find nothing new. What you did
/// with it, What's new closed among it, is the launch's too, held here
/// outside the roots, each root starting from it as it stands
/// ([changesHeldProvider]). A root takes the files with their values, to
/// write to as you change them, and the builds' file [builds], which keeps
/// What's new's; the demo's takes none ([keepsNothing]; A391).
final class KeptAtStart {
  KeptAtStart({
    this.livePages,
    this.searchEngine,
    this.codeWrap,
    this.reviewPages,
    this.railChoices,
    this.planTold,
    this.barWindows,
    this.builds,
    this.handedView,
    this.sends,
    this.dialogFolders,
    this.notificationsOff,
    this.pageEdits,
    this.counts,
    this.changes,
    this.before,
  });

  /// What this device keeps, a computer where [desktop], else a phone: the files
  /// `main` reads by itself or gives elsewhere too, as they're given, and the rest
  /// where each stands here.
  KeptAtStart.here({
    required bool desktop,
    this.livePages,
    this.searchEngine,
    this.codeWrap,
    this.reviewPages,
    this.railChoices,
    this.planTold,
    this.barWindows,
    this.builds,
    this.handedView,
    this.sends,
    this.changes,
    this.before,
  }) : dialogFolders = desktop ? DialogFoldersFile.here() : null,
       notificationsOff = OffKeptFile.here(),
       pageEdits = PageEditsFile.here(),
       counts = WriteCountFile.here();

  final LivePagesFile? livePages;
  final SearchEngineFile? searchEngine;
  final CodeWrapFile? codeWrap;
  final ReviewPagesFile? reviewPages;
  final RailChoicesFile? railChoices;
  final PlanToldFile? planTold;
  final BarWindowsFile? barWindows;
  final BuildsFile? builds;
  final HandedView? handedView;
  final KeptSendsFile? sends;

  /// Once the Ruddr whose place this one takes has ended; null with none.
  final Future<void>? before;

  /// Where each kind of the system's dialogs last took a file from, on a
  /// computer (L643), read as one opens.
  final DialogFoldersFile? dialogFolders;

  /// What this device says of its notifications being off (A599).
  final OffKeptFile? notificationsOff;

  /// Your changes to Markdown pages that wait for Save (A758).
  final PageEditsFile? pageEdits;

  /// This device's count of its writes of your boxes, as each launch goes on
  /// from the last's; the launch's alone where the device keeps none.
  final WriteCountFile? counts;
  Future<WriteCount>? _count;

  /// What a root that keeps nothing takes, the demo's (A382's map, §4;
  /// A391): no file to write to, each said so, so that one the device's
  /// overrides held as well would be refused as the root starts. Its
  /// values start at their defaults.
  static final keepsNothing = _files();

  /// The providers of [livePages] to [pageEdits], each the file given, or
  /// none.
  static List<Override> _files({
    LivePagesFile? livePages,
    SearchEngineFile? searchEngine,
    CodeWrapFile? codeWrap,
    ReviewPagesFile? reviewPages,
    RailChoicesFile? railChoices,
    PlanToldFile? planTold,
    BarWindowsFile? barWindows,
    BuildsFile? builds,
    HandedView? handedView,
    KeptSendsFile? sends,
    DialogFoldersFile? dialogFolders,
    OffKeptFile? notificationsOff,
    PageEditsFile? pageEdits,
  }) => [
    livePagesFileProvider.overrideWithValue(livePages),
    searchEngineFileProvider.overrideWithValue(searchEngine),
    codeWrapFileProvider.overrideWithValue(codeWrap),
    reviewPagesFileProvider.overrideWithValue(reviewPages),
    railChoicesFileProvider.overrideWithValue(railChoices),
    planToldFileProvider.overrideWithValue(planTold),
    barWindowsFileProvider.overrideWithValue(barWindows),
    buildsFileProvider.overrideWithValue(builds),
    handedViewProvider.overrideWithValue(handedView),
    keptSendsFileProvider.overrideWithValue(sends),
    dialogFoldersFileProvider.overrideWithValue(dialogFolders),
    offKeptFileProvider.overrideWithValue(notificationsOff),
    pageEditsFileProvider.overrideWithValue(pageEdits),
  ];

  /// What the build brought that the device hadn't shown, as What's new
  /// reads it from the builds it keeps, and keeps this build among them;
  /// none when not given.
  final Future<KnownChanges> Function()? changes;

  /// What [changes] read at the first root, for every root of the launch.
  Future<KnownChanges>? _known;

  /// What the launch knows of its changes now, as its roots left it.
  ValueNotifier<KnownChanges>? _held;

  /// Each file, and what each holds now, as the providers a root starts
  /// from.
  Future<List<Override>> read() async {
    Future<T?> now<T extends Object>(KeptWhole<T>? file) async =>
        file == null ? null : file.held ?? await file.read();

    final pages = await now(livePages) ?? const LivePages();
    final engine = await now(searchEngine);
    final wraps = await now(codeWrap);
    final pagesRead = await now(reviewPages);
    final choices = await now(railChoices);
    final told = await now(planTold);
    final hidden = await now(barWindows);
    Future<KeptSends> waits() async => await now(sends) ?? KeptSends.none;
    final unsent = switch (before) {
      final before? => keptSendsOnce(before, waits),
      null => keptSendsAtStartProvider.overrideWithValue(await waits()),
    };
    final off = await now(notificationsOff);
    final edits = await now(pageEdits);
    final count = await (_count ??= switch (counts) {
      final file? => file.read().then(
        (kept) => WriteCount.after(kept, file.write),
      ),
      null => Future.value(WriteCount.alone()),
    });
    final known = await (_known ??=
        changes?.call() ?? Future.value(KnownChanges.none));
    final held = _held ??= ValueNotifier(known.started());
    return [
      ..._files(
        livePages: livePages,
        searchEngine: searchEngine,
        codeWrap: codeWrap,
        reviewPages: reviewPages,
        railChoices: railChoices,
        planTold: planTold,
        barWindows: barWindows,
        builds: builds,
        handedView: handedView,
        sends: sends,
        dialogFolders: dialogFolders,
        notificationsOff: notificationsOff,
        pageEdits: pageEdits,
      ),
      changesAtStartProvider.overrideWithValue(known),
      changesHeldProvider.overrideWithValue(held),
      livePagesAtStartProvider.overrideWithValue(pages),
      searchEngineAtStartProvider.overrideWithValue(engine),
      codeWrapsAtStartProvider.overrideWithValue(wraps ?? true),
      reviewPagesAtStartProvider.overrideWithValue(pagesRead ?? PageMode.read),
      railChoicesAtStartProvider.overrideWithValue(
        choices ?? const RailChoices(),
      ),
      planToldAtStartProvider.overrideWithValue(
        told ?? PlanToldFile.nothingTold,
      ),
      barWindowsHiddenAtStartProvider.overrideWithValue(hidden ?? const {}),
      unsent,
      offKeptAtStartProvider.overrideWithValue(off ?? const OffKept()),
      pageEditsAtStartProvider.overrideWithValue(edits ?? const {}),
      writeCountProvider.overrideWithValue(count),
    ];
  }
}
