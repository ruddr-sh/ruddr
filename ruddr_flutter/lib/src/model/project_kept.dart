import 'package:flutter/foundation.dart';

import 'chat_model.dart';
import 'decision.dart';
import 'links.dart';
import 'page.dart';

/// What the server keeps of a project for its Pages, the fold of its
/// others under a chat's Pages and Projects' Pages count (S171, S173's
/// projects.watchArtifacts): its chats' artifacts, each naming its chat,
/// the newest first; every page of its chats that its agent hasn't
/// dropped, an archived chat's too, as a chat's model holds it; and the
/// questions asked on them, as a chat's model holds them.
@immutable
class ProjectKept {
  const ProjectKept({
    this.artifacts = const [],
    this.pages = const {},
    this.questions = const {},
  });

  final List<ArtifactLink> artifacts;

  /// Its pages, by id, in the order they were opened.
  final Map<PageId, ChatPageState> pages;

  /// The questions asked on its pages, by id.
  final Map<DecisionId, ChatDecision> questions;
}
