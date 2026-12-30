/// The line of a failing test named [difference], as dart test's reporters
/// write one, the [index]th. In a file of its own, as the units' tests take it
/// too, and nothing of a live run's (tool/live).
String failingLine((int index, String difference) each) =>
    '+0 -${each.$1 + 1}: ${each.$2} [E]';
