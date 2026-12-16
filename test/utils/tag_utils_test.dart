import 'package:flutter_test/flutter_test.dart';
import 'package:bear_bill/utils/tag_utils.dart';

void main() {
  group('normalizeTags', () {
    test('a single tag', () {
      expect(normalizeTags('出差'), ['出差']);
    });

    test('splits on ASCII comma', () {
      expect(normalizeTags('出差,报销'), ['出差', '报销']);
    });

    test('splits on the Chinese comma', () {
      expect(normalizeTags('出差，报销'), ['出差', '报销']);
    });

    test('splits on the ideographic comma', () {
      expect(normalizeTags('出差、报销'), ['出差', '报销']);
    });

    test('splits on semicolons', () {
      expect(normalizeTags('出差;报销；周末'), ['出差', '报销', '周末']);
    });

    test('splits on whitespace', () {
      expect(normalizeTags('  出差   报销  '), ['出差', '报销']);
    });

    test('trims each part', () {
      expect(normalizeTags(' 出差 , 报销 '), ['出差', '报销']);
    });

    test('drops duplicates within the input', () {
      expect(normalizeTags('出差,出差,报销'), ['出差', '报销']);
    });

    test('drops duplicates against existing tags', () {
      expect(
        normalizeTags('出差,报销', existing: const ['出差']),
        ['出差', '报销'],
      );
    });

    test('keeps existing tags and appends new ones', () {
      expect(
        normalizeTags('周末', existing: const ['出差']),
        ['出差', '周末'],
      );
    });

    test('empty input leaves the existing list unchanged', () {
      expect(normalizeTags('', existing: const ['出差']), ['出差']);
      expect(normalizeTags('   ,,  ', existing: const ['出差']), ['出差']);
      expect(normalizeTags('', existing: const []), isEmpty);
    });

    test('caps the result at the maximum', () {
      final raw = List.generate(20, (i) => 't$i').join(',');
      final tags = normalizeTags(raw);
      expect(tags.length, kMaxTagsPerRecord);
      expect(tags.first, 't0');
      expect(tags.last, 't9');
    });

    test('respects a custom maximum', () {
      expect(normalizeTags('a,b,c', max: 2), ['a', 'b']);
    });

    test('does not mutate the existing list', () {
      final existing = ['出差'];
      normalizeTags('报销', existing: existing);
      expect(existing, ['出差']);
    });

    test('merges a pending draft when saving without submitting it', () {
      expect(
        mergeTagDraft(const ['报销'], '出差'),
        ['报销', '出差'],
      );
    });

    test('chooses the edited record book before the current book', () {
      expect(resolveTagBookId('edited-book', 'current-book'), 'edited-book');
      expect(resolveTagBookId(null, 'current-book'), 'current-book');
      expect(resolveTagBookId(null, ''), isNull);
    });

    test(
        'collects recent tags from rows while skipping empty and duplicate values',
        () {
      expect(
        collectRecentTags([
          {'tags': '出差,报销'},
          {'tags': ''},
          {'tags': '报销,周末'},
          {'tags': null},
        ], maxResults: 3),
        ['出差', '报销', '周末'],
      );
    });

    test('fetches another page when recent records only repeat existing tags',
        () async {
      final offsets = <int>[];
      final tags = await fetchRecentTags(
        batchSize: 2,
        maxResults: 2,
        fetchPage: (offset, limit) async {
          offsets.add(offset);
          if (offset == 0) {
            return [
              {'tags': '重复'},
              {'tags': '重复'},
            ];
          }
          return [
            {'tags': '较早'},
            {'tags': '更早'},
          ];
        },
      );
      expect(tags, ['重复', '较早']);
      expect(offsets, [0, 2]);
    });

    test('stops fetching when enough distinct tags are collected', () async {
      var pageCount = 0;
      final tags = await fetchRecentTags(
        batchSize: 2,
        maxResults: 2,
        fetchPage: (offset, limit) async {
          pageCount++;
          return [
            {'tags': 'a'},
            {'tags': 'b'},
          ];
        },
      );
      expect(tags, ['a', 'b']);
      expect(pageCount, 1);
    });

    test('adds a suggested tag without changing the pending draft', () {
      expect(addTagSuggestion(const ['工作'], '报销'), ['工作', '报销']);
    });

    test('removes leading hash but preserves an internal hash', () {
      expect(normalizeTags('#出差，出差、C#'), ['出差', 'C#']);
    });

    test('ignores a tag made only of hashes', () {
      expect(normalizeTags('###'), isEmpty);
    });

    test('reports input that exceeds the remaining capacity', () {
      expect(
        hasTagCapacityOverflow(const ['a', 'b'], 'c,d,e', max: 4),
        isTrue,
      );
      expect(
        hasTagCapacityOverflow(const ['a'], 'b,c', max: 4),
        isFalse,
      );
    });

    test('searches tags with or without a leading hash', () {
      expect(tagMatchesSearch('出差', '#出差'), isTrue);
      expect(tagMatchesSearch('#出差', '出差'), isTrue);
      expect(tagMatchesSearch('旅行', '#'), isFalse);
      expect(tagMatchesSearch('C#', 'c#'), isTrue);
    });

    test('a historical suggestion remains one whole tag at the last slot', () {
      final existing = List.generate(9, (i) => 't$i');
      expect(addTagSuggestion(existing, '上海 出差；报销').last, '上海 出差；报销');
    });

    test('old prefixed tags do not duplicate new input or suggestions', () {
      expect(normalizeTags('出差', existing: ['#出差']), ['#出差']);
      expect(addTagSuggestion(['#出差'], '出差'), ['#出差']);
    });
  });
}
