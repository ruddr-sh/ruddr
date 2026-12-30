import 'package:ruddr_flutter/src/model/page_work.dart';

/// How many of each a page goes through, beside the row you type in, while [during]
/// runs (A790).
Future<Map<PageWork, int>> workOf(Future<void> Function() during) async {
  final gone = {for (final what in PageWork.values) what: 0};
  onPageWork = (what, count) => gone[what] = gone[what]! + count;
  try {
    await during();
  } finally {
    onPageWork = null;
  }
  return gone;
}
