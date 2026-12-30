import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import 'folder_path.dart';
import 'pc_press.dart';
import 'project_view.dart' show homeShortened;

// A project whose folder is gone (agents.md, *A project whose folder is gone
// says so*; design page 133, *A project whose folder you moved*): the card
// over its chats in its Overview, which offers the same repository where it
// stands now, or asks where it is.

/// Where you say a project's folder is, as its card has it: whether you asked
/// for [another] folder than the one found, the [path] you typed, how that
/// folder suits the project, [fit], null until the server read it; and
/// whether the project is on its way there, [going], or why it isn't,
/// [refusal].
@immutable
class ProjectPlace {
  const ProjectPlace({
    this.another = false,
    this.path = _none,
    this.fit,
    this.going = false,
    this.refusal,
  });

  /// Nothing typed: the folder is one that's there, never one to be made.
  static const _none = FolderPath(makes: false);

  final bool another;
  final FolderPath path;
  final FolderFit? fit;
  final bool going;
  final String? refusal;

  /// The folder typed, where the project can go to it.
  String? get takes =>
      (fit?.takes ?? false) ? FolderPath.trimmed(path.typed) : null;

  static const _same = Object();

  ProjectPlace copyWith({
    bool? another,
    FolderPath? path,
    Object? fit = _same,
    bool? going,
    Object? refusal = _same,
  }) => ProjectPlace(
    another: another ?? this.another,
    path: path ?? this.path,
    fit: identical(fit, _same) ? this.fit : fit as FolderFit?,
    going: going ?? this.going,
    refusal: identical(refusal, _same) ? this.refusal : refusal as String?,
  );
}

/// Each project's place as its card has it ([ProjectPlace]), while it shows.
final projectPlaceProvider = NotifierProvider.autoDispose
    .family<ProjectPlaces, ProjectPlace, ProjectId>(ProjectPlaces.new);

class ProjectPlaces extends Notifier<ProjectPlace> {
  ProjectPlaces(this.project);

  final ProjectId project;

  /// The reads of the path typed: what completes it, and how the folder it
  /// names suits the project (SPEC §12.5), the newest one, for the path still
  /// typed as it was asked.
  late final _path = FolderPathReads(
    backend: () => ref.read(backendProvider),
    path: () => ref.mounted ? state.path : null,
    takes: _takes,
  );
  late final _fits = KeyedReads<void>((_) => state.path.typed);

  @override
  ProjectPlace build() => const ProjectPlace();

  /// Another folder…: the card asks where it is.
  void ask() => state = const ProjectPlace(another: true);

  /// Escape in the field: back to the folder found.
  void back() {
    _path.drop();
    _fits.dropAll();
    state = const ProjectPlace();
  }

  /// Takes [written] as the path, and asks for the folders that complete it
  /// and how it suits the project.
  void type(String written) => _path.type(written);

  void _takes(FolderPath path) {
    if (path.typed == state.path.typed) {
      state = state.copyWith(path: path);
      return;
    }
    // The machine's own name for what was pasted from Windows is the same
    // folder, which suits the project as it did.
    final turned = path.fromWindows && !state.path.fromWindows;
    state = state.copyWith(
      path: path,
      fit: turned ? state.fit : null,
      refusal: null,
    );
    unawaited(_fit(path.typed));
  }

  void move(int by) => state = state.copyWith(path: state.path.movedBy(by));

  /// Tab ([FolderPath.completed]).
  void complete() {
    if (state.path.completed case final path?) type(path);
  }

  /// Enter: takes the folder highlighted into the field; with none, or the
  /// one typed whole already, the project goes to it, as Use it does.
  void enter() {
    final folder = state.path.entered?.folder;
    if (folder == null) return;
    if (folder == state.path.typed && state.takes != null) {
      unawaited(use(folder));
    } else {
      _choose(folder);
    }
  }

  /// Takes the row [at] under the path into the field whole.
  void chooseOffered(int at) {
    if (state.path.rowAt(at)?.folder case final folder?) _choose(folder);
  }

  void _choose(String folder) {
    type(folder);
    _path.drop();
    state = state.copyWith(path: state.path.completedBy(const []));
  }

  Future<void> _fit(String typed) async {
    final folder = FolderPath.trimmed(typed);
    final read = _fits.begin(null);
    if (folder == null) return;
    final FolderFit fit;
    try {
      fit = await ref.read(backendProvider).folderFits(project, folder);
    } catch (_) {
      // Not known: Use it waits.
      return;
    }
    if (!ref.mounted || !read.lands) return;
    state = state.copyWith(fit: fit);
  }

  /// Use it: points the project at [folder], and is your yes to what the card
  /// asks of one you typed. The card stays until the project's own word that
  /// its folder is there, or says why it can't.
  Future<void> use(String folder) async {
    final press = ref.read(pcPressProvider);
    if (state.going || !press.reaches()) return;
    final typed = folder == state.takes;
    final yes = typed ? state.fit?.holds : null;
    state = state.copyWith(going: true, refusal: null);
    String? why;
    try {
      await ref.read(backendProvider).pointProjectAt(project, folder, yes: yes);
    } on Refused catch (refused) {
      why = refused.reason;
    } catch (error, stack) {
      press.failed(error, stack, 'while pointing a project at its folder');
    }
    // What a folder holds can change after the card asked: refused, one you
    // typed is read again, and what it asks now is the question, not a
    // refusal.
    if (why != null && typed && ref.mounted) await _fit(state.path.typed);
    if (!ref.mounted) return;
    state = state.copyWith(
      going: false,
      refusal: why == state.fit?.asks ? null : why,
    );
  }
}

/// The card over a project's chats while its folder is gone (`.gone`): that
/// it is, and where the same repository stands, with Use it and Another
/// folder…; or, with none found or another one meant, where it was, and the
/// field that asks where it is now, New project's own ([FolderPathField]),
/// Use it waiting for a folder that's there. A folder that isn't the
/// project's repository is said to be what it is, once, and Use it is the yes
/// ([FolderFit.asks]). What a press leaves at the old place is said before it.
/// Where the card has little room, as on the phone, its field and its buttons
/// stand under its words.
class ProjectGoneCard extends ConsumerWidget {
  const ProjectGoneCard({super.key, required this.project, required this.gone});

  final Project project;
  final FolderGone gone;

  /// How wide its field is beside its words, as drawn, and the least room the
  /// two take side by side.
  static const _field = 236.0;
  static const _beside = 620.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final place = ref.watch(projectPlaceProvider(project.id));
    final places = ref.read(projectPlaceProvider(project.id).notifier);
    final found = place.another ? null : gone.foundAt;
    final link = gone.leavesLink ? 'A link stays at the old place.' : null;
    final asks = place.takes == null ? null : place.fit?.asks;
    final path = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: FontSizes.xs,
      color: palette.ink2,
    );
    final refusal =
        place.refusal ?? (found == null ? place.fit?.refusal : null);
    final Widget says;
    if (refusal != null) {
      says = Text(
        refusal,
        key: ValueKey(refusal),
        style: TextStyle(color: palette.negative),
      );
    } else if (found != null) {
      says = Text.rich(
        key: ValueKey(found),
        TextSpan(
          children: [
            const TextSpan(text: 'The same repository is at '),
            TextSpan(text: homeShortened(found), style: path),
            TextSpan(text: link == null ? '.' : '. $link'),
          ],
        ),
      );
    } else if (place.takes != null && (link != null || asks != null)) {
      final words = [?asks, ?link].join(' ');
      says = Text(words, key: ValueKey(words));
    } else {
      says = Text.rich(
        key: const ValueKey('where'),
        TextSpan(
          children: [
            const TextSpan(text: 'Nothing is at '),
            TextSpan(text: homeShortened(project.folder), style: path),
            const TextSpan(text: ' any more. Where is it now?'),
          ],
        ),
      );
    }
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 1,
      children: [
        Text(
          'Its folder is gone',
          style: TextStyle(
            fontSize: FontSizes.m,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        DefaultTextStyle.merge(
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          child: GlideSize(
            child: CrossFade(alignment: Alignment.topLeft, child: says),
          ),
        ),
      ],
    );
    final target = found ?? place.takes;
    final use = Button(
      label: 'Use it',
      look: ButtonLook.ink,
      tall: phone,
      onPressed: target == null || place.going
          ? null
          : () => unawaited(places.use(target)),
    );
    final field = FolderPathField(
      path: place.path,
      onType: places.type,
      onMove: places.move,
      onTab: places.complete,
      onEnter: places.enter,
      onChosen: places.chooseOffered,
      onEscape: place.another && gone.foundAt != null ? places.back : null,
      takesKeys: place.another,
    );
    final another = Button(
      label: 'Another folder…',
      look: ButtonLook.ghost,
      tall: phone,
      onPressed: place.going ? null : places.ask,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 13, 12),
            child: LayoutBuilder(
              builder: (context, room) {
                final glyph = Glyph(
                  Glyphs.folder,
                  size: 16,
                  color: palette.ink2,
                );
                if (room.maxWidth >= _beside) {
                  return Row(
                    children: [
                      glyph,
                      const SizedBox(width: 13),
                      Expanded(child: words),
                      const SizedBox(width: 13),
                      if (found != null)
                        another
                      else
                        SizedBox(width: _field, child: field),
                      const SizedBox(width: 8),
                      use,
                    ],
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        glyph,
                        const SizedBox(width: 13),
                        Expanded(child: words),
                      ],
                    ),
                    if (found == null) field,
                    FootButtons(children: [if (found != null) another, use]),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
