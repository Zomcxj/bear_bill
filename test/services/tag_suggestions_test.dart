import 'package:bear_bill/services/database_record_mixin.dart';
import 'package:bear_bill/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

class _Database extends Fake implements Database {
  final calls = <String>[];

  @override
  Future<List<Map<String, Object?>>> query(String table,
      {bool? distinct,
      List<String>? columns,
      String? where,
      List<Object?>? whereArgs,
      String? groupBy,
      String? having,
      String? orderBy,
      int? limit,
      int? offset}) async {
    expect(table, 'records');
    expect(where, contains('bookId = ?'));
    expect(where, contains('tags IS NOT NULL'));
    expect(where, contains("TRIM(tags) != ''"));
    expect(orderBy, 'dateTs DESC, id DESC');
    expect(limit, 50);
    calls.add(whereArgs!.single as String);
    return [
      {'tags': whereArgs.single == 'A' ? '客户招待' : '旅行'}
    ];
  }
}

class _Service extends DatabaseServiceCore with DatabaseRecordMixin {
  final _Database db = _Database();
  @override
  Future<Database> get database async => db;
}

void main() {
  test('suggestion queries are scoped and never use an empty book', () async {
    final service = _Service();
    expect(await service.getAllTags(bookId: 'A'), ['客户招待']);
    expect(await service.getAllTags(bookId: 'B'), ['旅行']);
    expect(await service.getAllTags(bookId: ''), isEmpty);
    expect(service.db.calls, ['A', 'B']);
  });
}
