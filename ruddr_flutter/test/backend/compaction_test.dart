import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart' show backendOver;

void main() {
  test('Given Search listed, '
      'when you compact it, '
      "then the server is asked to compact its chat's agent.", () async {
    final api = FakeApi();

    await backendOver(api).compact(ChatState.search.id);

    expect(api.calls, [
      ['compact', 2],
    ]);
  });

  test('Given Search listed, '
      'when you turn its idle rule off, '
      "then the server is asked to turn its chat's idle rule off.", () async {
    final api = FakeApi();

    await backendOver(api).setAutoCompact(ChatState.search.id, on: false);

    expect(api.calls, [
      ['setAutoCompact', 2, false],
    ]);
  });
}
