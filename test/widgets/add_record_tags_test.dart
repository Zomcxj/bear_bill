import 'package:bear_bill/models/models.dart';
import 'package:bear_bill/pages/add_record/add_record_page.dart';
import 'package:bear_bill/providers/app_provider.dart';
import 'package:bear_bill/providers/theme_provider.dart';
import 'package:bear_bill/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

class _App extends ChangeNotifier implements AppProvider {
  String book = 'A';
  @override
  String get currentBookId => book;
  void changeBook() {
    book = 'B';
    notifyListeners();
  }

  @override
  Future<List<AchievementModel>> onRecordAdded(
          {required String type, required double amount}) async =>
      [];
  @override
  Future<List<AchievementModel>> recordCheckIn() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Db {
  Map<String, Object?>? saved;
  String? operation;
  final queriedBooks = <Object?>[];
  Future<Object?> handle(MethodCall call) async {
    if (call.method == 'getDatabasesPath') return 'test-databases';
    if (call.method == 'openDatabase') return {'id': 1};
    if (call.method == 'query') {
      final sql = call.arguments['sql'] as String;
      if (sql.startsWith('SELECT tags ')) {
        queriedBooks.add((call.arguments['arguments'] as List).first);
        return [
          {'tags': '报销'}
        ];
      }
      return <Map<String, Object?>>[];
    }
    if (call.method == 'insert' || call.method == 'update') {
      final sql = call.arguments['sql'] as String;
      final args = call.arguments['arguments'] as List;
      final columns = call.method == 'insert'
          ? RegExp(r'\(([^)]+)\)').firstMatch(sql)!.group(1)!.split(',')
          : RegExp(r'SET (.+) WHERE')
              .firstMatch(sql)!
              .group(1)!
              .split(',')
              .map((entry) => entry.split('=')[0])
              .toList();
      final values = call.method == 'insert'
          ? RegExp(r'VALUES \(([^)]+)\)').firstMatch(sql)!.group(1)!.split(',')
          : RegExp(r'SET (.+) WHERE')
              .firstMatch(sql)!
              .group(1)!
              .split(',')
              .map((entry) => entry.split('=')[1])
              .toList();
      var index = 0;
      saved = {
        for (var i = 0; i < columns.length; i++)
          columns[i].trim(): values[i].trim() == '?' ? args[index++] : null
      };
      operation = call.method;
      return 1;
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Db db;
  setUp(() {
    db = _Db();
    databaseFactoryOrNull ??= databaseFactorySqflitePlugin;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tekartik.sqflite'), db.handle);
    DatabaseService.instance.resetConnection();
  });
  tearDown(() {
    DatabaseService.instance.resetConnection();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tekartik.sqflite'), null);
  });

  for (final editing in [false, true]) {
    testWidgets(
        '${editing ? 'edit' : 'new'} saves confirmed draft and pins the book across provider changes',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(440, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final app = _App();
      final record = RecordModel(
        id: 'old',
        bookId: 'original',
        type: 'expense',
        amount: 25,
        categoryId: 'food',
        categoryName: '餐饮',
        categoryIcon: '',
        date: '2026-12-15',
        month: '2026-12',
        dateTs: 1,
        tags: ['已有'],
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider<AppProvider>.value(value: app),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ],
          child: MaterialApp(
              home: Builder(
                  builder: (context) => Scaffold(
                        body: TextButton(
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => AddRecordPage(
                                      editRecord: editing ? record : null,
                                      prefillRecord: editing ? null : record),
                                )),
                            child: const Text('打开')),
                      )))));
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('标签'));
      await tester.tap(find.text('标签'));
      await tester.pumpAndSettle();
      app.changeBook();
      await tester.pump();
      await tester.enterText(
          find.byKey(const ValueKey('tag-editor-input')), '出差');
      await tester.tap(find.text('完成').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      expect(db.operation, editing ? 'update' : 'insert');
      expect(db.saved!['tags'], '已有,出差');
      expect(db.saved!['bookId'], editing ? 'original' : 'A');
      expect(db.queriedBooks, [editing ? 'original' : 'A']);
      expect(RecordModel.fromMap(db.saved!).tags, ['已有', '出差']);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
