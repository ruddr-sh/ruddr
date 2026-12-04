/// The effort of a model that takes none (S324; picker.md, *Effort*), as
/// Claude's Haiku 4.5: its agent lists no effort for it, so its pick takes
/// this one alone and types its model's command alone, its launch names no
/// effort, and what a chat runs on names its model alone ([runsOnWords]).
/// The wire's `RunsOn.effort` carries it as it is.
const noEffort = '';

/// What a chat runs on, [model] at [effort], as the server words it:
/// `Opus · high`, the two [between] apart, or [model] alone for one that
/// takes no effort ([noEffort]).
String runsOnWords(String model, String effort, {String between = ' · '}) =>
    effort == noEffort ? model : '$model$between$effort';
