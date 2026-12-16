import 'package:bear_bill/models/record_model.dart';
import 'package:bear_bill/pages/bill_list/bill_list_page.dart';
import 'package:bear_bill/pages/bill_list/widgets/bill_filter_mixin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Filter extends State<BillListPage> with BillFilterMixin {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  final record = RecordModel(
    id: '1',
    bookId: 'A',
    type: 'expense',
    amount: 25,
    categoryId: 'food',
    categoryName: '餐饮',
    categoryIcon: '',
    date: '2026-12-15',
    month: '2026-12',
    dateTs: 1,
    tags: ['出差', 'C#'],
    createdAt: DateTime(2026),
  );
  test('tag prefix search composes with existing type/category/amount filters',
      () {
    final filter = _Filter();
    for (final query in ['出差', '#出差', 'c#', '餐饮', '25']) {
      filter.keyword = query;
      expect(filter.matchesFilter(record), isTrue, reason: query);
    }
    filter.keyword = '#';
    expect(filter.matchesFilter(record), isFalse);
    filter.keyword = '#出差';
    filter.filterType = 'income';
    expect(filter.matchesFilter(record), isFalse);
    filter.filterType = 'expense';
    filter.minAmount = 30;
    expect(filter.matchesFilter(record), isFalse);
    filter.minAmount = 20;
    filter.filterCategories.add('food');
    expect(filter.matchesFilter(record), isTrue);
    filter.maxAmount = 24;
    expect(filter.matchesFilter(record), isFalse);
  });
}
