import 'package:ruddr_flutter/src/model/page_selector.dart';
import 'package:flutter_test/flutter_test.dart';

// The selectors a question on a page names its element by, as a browser reads them
// (docs.md, *You type into the page*; A756).

/// A page of the harbor: a title with its name, two paragraphs, the first with a
/// link in it, and a list of three berths, the last of which is done; each by what
/// it is.
SelectedElement<String> _harbor() {
  final page = SelectedElement('main', 'page', attributes: {'class': 'md'});
  SelectedElement(
    'h1',
    'title',
    attributes: {'id': '2026-tides'},
    around: page,
  );
  final first = SelectedElement('p', 'first', around: page);
  SelectedElement(
    'a',
    'link',
    attributes: {'href': 'https://tides.example/chart'},
    around: first,
  );
  SelectedElement('p', 'second', around: page);
  final list = SelectedElement(
    'ul',
    'list',
    attributes: {'class': 'contains-task-list berths'},
    around: page,
  );
  SelectedElement('li', 'berth 1', around: list);
  SelectedElement('li', 'berth 2', around: list);
  final last = SelectedElement('li', 'berth 3', around: list);
  SelectedElement('input', 'done', attributes: {'checked': ''}, around: last);
  return page;
}

void main() {
  group('Given a page of a title, two paragraphs and three berths,', () {
    late SelectedElement<String> harbor;

    setUp(() => harbor = _harbor());

    test('when the last paragraph is named by its tag, '
        'then it is the second.', () {
      expect(harbor.select('p:last-of-type')?.of, 'second');
    });

    test('when the last of the berths is named, '
        'then it is the third.', () {
      expect(harbor.select('li:last-child')?.of, 'berth 3');
    });

    test('when the berth before the last is named, '
        'then it is the second.', () {
      expect(harbor.select('li:nth-last-child(2)')?.of, 'berth 2');
    });

    test('when an even berth is named, '
        'then it is the second.', () {
      expect(harbor.select('li:nth-child(even)')?.of, 'berth 2');
    });

    test('when a berth is named by a formula that starts at the third, '
        'then it is the third.', () {
      expect(harbor.select('li:nth-child(2n + 3)')?.of, 'berth 3');
    });

    test('when the title is named by its name, which starts with a number, '
        'then it is found.', () {
      expect(harbor.select(r'#\32 026-tides')?.of, 'title');
    });

    test('when the list is named by one of its classes, '
        'then it is found.', () {
      expect(harbor.select('ul.berths')?.of, 'list');
    });

    test('when a link is named by where it leads, '
        'then it is found.', () {
      expect(harbor.select('a[href^="https://tides."]')?.of, 'link');
    });

    test('when the paragraph right after the title is named, '
        'then it is the first.', () {
      expect(harbor.select('h1 + p')?.of, 'first');
    });

    test('when a paragraph after another is named, '
        'then it is the second.', () {
      expect(harbor.select('p ~ p')?.of, 'second');
    });

    test('when a paragraph with no link is named, '
        'then it is the second.', () {
      expect(harbor.select('p:not(:has(> a))')?.of, 'second');
    });

    test('when the berth that is done is named by what it holds, '
        'then it is the third.', () {
      expect(harbor.select('li:has(input:checked)')?.of, 'berth 3');
    });

    test('when a paragraph is named by a list it would hold, '
        'then nothing is found.', () {
      expect(harbor.select('p:has(> ul li)'), isNull);
    });

    test('when a table or the list is named, and the page has no table, '
        'then the list is found.', () {
      expect(harbor.select('table, main > ul')?.of, 'list');
    });

    test('when a berth right in the page is named, which stands in a list, '
        'then nothing is found.', () {
      expect(harbor.select('main > li'), isNull);
    });

    test('when what is named is cut short, as no browser reads it, '
        'then nothing is found.', () {
      expect(harbor.select('li:nth-child('), isNull);
    });
  });
}
