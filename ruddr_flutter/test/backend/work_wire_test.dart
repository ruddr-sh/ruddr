import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/work.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// A project's work on the wire (A115; S130's `reviews.work`): its
// snapshot's rows, each as Code draws it, then a row that changes, one that
// goes, and a kind of row the app doesn't know yet.

/// herdr's id on the server.
const herdr = 3;

/// [rows] as Code reads them: each row's key, kind, chat, page, faces,
/// folders, units, files and lines, and group.
List<String> rowsOf(List<WorkRow> rows) => [
  for (final row in rows)
    [
      row.key,
      row.kind.name,
      'chat ${row.chat.value}',
      'page ${row.page?.value}',
      'faces ${[for (final face in row.faces) face.value].join(' ')}',
      for (final folder in row.folders)
        '${folder.name} ${folder.branch}${folder.uncommitted ? ' uncommitted' : ''}',
      ...row.units,
      '${row.files} +${row.added} -${row.removed}',
      row.group.name,
    ].join(', '),
];

void main() {
  group("Given the server watching herdr's work,", () {
    late FakeApi api;
    late Heard<List<WorkRow>> work;

    setUp(() async {
      api = FakeApi();
      work = Heard(backendOver(api).watchWork(const ProjectId(herdr)));
      await pumpEventQueue();
    });

    test('when its snapshot comes, '
        'then the app has each row as Code draws it.', () async {
      api.workStreams[herdr]!.last.add(
        wire.WorkEvent(
          kind: wire.WorkEventKind.snapshot,
          rows: [
            wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              pageId: 41,
              faces: [31],
              folders: [
                wire.WorkFolder(
                  name: 'herdr-optimizer',
                  branch: 'measure-tokens',
                  uncommitted: false,
                ),
                wire.WorkFolder(
                  name: 'herdr',
                  branch: 'projects',
                  uncommitted: true,
                ),
              ],
              units: [],
              files: 4,
              added: 219,
              removed: 1,
              group: wire.ReviewGroup.waitingOnYou,
            ),
            wire.WorkRow(
              key: 'team:3',
              kind: wire.WorkRowKind.team,
              chatId: 3,
              faces: [3, 32],
              folders: [
                wire.WorkFolder(
                  name: 'herdr',
                  branch: 'projects',
                  uncommitted: false,
                ),
              ],
              units: ['A110', 'S125'],
              files: 61,
              added: 3100,
              removed: 240,
              group: wire.ReviewGroup.toReview,
            ),
          ],
        ),
      );
      final rows = await work.next;

      expect(rowsOf(rows), [
        'chat:31, chat, chat 31, page 41, faces 31, herdr-optimizer measure-tokens, herdr projects uncommitted, 4 +219 -1, waitingOnYou',
        'team:3, team, chat 3, page null, faces 3 32, herdr projects, A110, S125, 61 +3100 -240, toReview',
      ]);
    });

    test('when a row changes after its snapshot, '
        'then the app has it in its place, as it is now.', () async {
      api.workStreams[herdr]!.last
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'chat:31',
                kind: wire.WorkRowKind.chat,
                chatId: 31,
                pageId: 41,
                faces: [31],
                folders: [
                  wire.WorkFolder(
                    name: 'herdr-optimizer',
                    branch: 'measure-tokens',
                    uncommitted: false,
                  ),
                  wire.WorkFolder(
                    name: 'herdr',
                    branch: 'projects',
                    uncommitted: true,
                  ),
                ],
                units: [],
                files: 4,
                added: 219,
                removed: 1,
                group: wire.ReviewGroup.waitingOnYou,
              ),
              wire.WorkRow(
                key: 'team:3',
                kind: wire.WorkRowKind.team,
                chatId: 3,
                faces: [3, 32],
                folders: [
                  wire.WorkFolder(
                    name: 'herdr',
                    branch: 'projects',
                    uncommitted: false,
                  ),
                ],
                units: ['A110', 'S125'],
                files: 61,
                added: 3100,
                removed: 240,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        )
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.changed,
            row: wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              pageId: 41,
              faces: [31],
              folders: [
                wire.WorkFolder(
                  name: 'herdr-optimizer',
                  branch: 'measure-tokens',
                  uncommitted: false,
                ),
                wire.WorkFolder(
                  name: 'herdr',
                  branch: 'projects',
                  uncommitted: true,
                ),
              ],
              units: [],
              files: 5,
              added: 230,
              removed: 1,
              group: wire.ReviewGroup.reviewed,
            ),
          ),
        );
      await work.next;
      final rows = await work.next;

      expect(rowsOf(rows), [
        'chat:31, chat, chat 31, page 41, faces 31, herdr-optimizer measure-tokens, herdr projects uncommitted, 5 +230 -1, reviewed',
        'team:3, team, chat 3, page null, faces 3 32, herdr projects, A110, S125, 61 +3100 -240, toReview',
      ]);
    });

    test('when a row goes after its snapshot, '
        'then the app has the others alone.', () async {
      api.workStreams[herdr]!.last
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'chat:31',
                kind: wire.WorkRowKind.chat,
                chatId: 31,
                faces: [31],
                folders: [],
                units: [],
                files: 4,
                added: 219,
                removed: 1,
                group: wire.ReviewGroup.waitingOnYou,
              ),
              wire.WorkRow(
                key: 'team:3',
                kind: wire.WorkRowKind.team,
                chatId: 3,
                faces: [3],
                folders: [],
                units: [],
                files: 61,
                added: 3100,
                removed: 240,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        )
        ..add(wire.WorkEvent(kind: wire.WorkEventKind.removed, key: 'chat:31'));
      await work.next;
      final rows = await work.next;

      expect([for (final row in rows) row.key], ['team:3']);
    });

    test('when its snapshot holds a row of a kind the app doesn\'t know yet, '
        'then the app has the others alone.', () async {
      api.workStreams[herdr]!.last.add(
        wire.WorkEvent(
          kind: wire.WorkEventKind.snapshot,
          rows: [
            wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              faces: [31],
              folders: [],
              units: [],
              files: 4,
              added: 219,
              removed: 1,
              group: wire.ReviewGroup.waitingOnYou,
            ),
            wire.WorkRow(
              key: 'later:1',
              kind: wire.WorkRowKind.unknown,
              chatId: 3,
              faces: [3],
              folders: [],
              units: [],
              files: 0,
              added: 0,
              removed: 0,
              group: wire.ReviewGroup.toReview,
            ),
          ],
        ),
      );
      final rows = await work.next;

      expect([for (final row in rows) row.key], ['chat:31']);
    });
  });
}
