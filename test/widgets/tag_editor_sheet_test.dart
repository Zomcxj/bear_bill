import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:bear_bill/pages/add_record/widgets/tag_editor_sheet.dart';
import 'package:bear_bill/theme/app_design_system.dart';
import 'package:bear_bill/theme/glass_materials.dart';

void main() {
  tearDown(() {
    GlassMaterials.setEnabled(false);
    DS.setDarkMode(false);
  });

  testWidgets(
      'dismissing the sheet cancels edits and late suggestions are ignored',
      (tester) async {
    final pending = Completer<List<String>>();
    final original = ['保留'];
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final result = showTagEditorSheet(
      context: tester.element(find.byType(SizedBox)),
      initialTags: original,
      loadSuggestions: () => pending.future,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    pending.complete(['延迟建议']);
    await tester.pump();
    expect(await result, isNull);
    expect(original, ['保留']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('suggestion loading failure does not prevent manual input',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TagEditorSheet(
      initialTags: const [],
      loadSuggestions: () async => throw Exception('unavailable'),
    ))));
    await tester.pump();
    await tester.enterText(
        find.byKey(const ValueKey('tag-editor-input')), '手动');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('#手动'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('overflow preserves draft and permits correction',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TagEditorSheet(
      initialTags: List.generate(9, (i) => 't$i'),
    ))));
    final input = find.byKey(const ValueKey('tag-editor-input'));
    await tester.enterText(input, '出差,报销');
    await tester.tap(find.byTooltip('添加标签'));
    await tester.pump();
    expect(tester.widget<TextField>(input).controller!.text, '出差,报销');
    expect(find.textContaining('还可添加 1'), findsOneWidget);
    await tester.enterText(input, '出差');
    await tester.tap(find.byTooltip('添加标签'));
    await tester.pump();
    expect(find.text('已选标签 10/10'), findsOneWidget);
    expect(find.text('最近使用'), findsNothing);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pump();
    expect(tester.widget<TextField>(input).enabled, isTrue);
  });

  testWidgets(
      'an individual tag over 40 characters is rejected without losing input',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: TagEditorSheet(initialTags: []))));
    final input = find.byKey(const ValueKey('tag-editor-input'));
    final text = List.filled(41, '长').join();
    await tester.enterText(input, text);
    await tester.tap(find.byTooltip('添加标签'));
    await tester.pump();
    expect(find.text('单个标签最多 40 个字符'), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, text);
    expect(find.text('已选标签 0/10'), findsOneWidget);
  });

  testWidgets('confirming a cleared selection returns an empty list',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final result = showTagEditorSheet(
      context: tester.element(find.byType(SizedBox)),
      initialTags: const ['旧标签'],
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(await result, isEmpty);
  });

  for (final width in [320.0, 360.0]) {
    for (final style in AppGlassStyle.values) {
      for (final dark in [false, true]) {
        testWidgets(
            'long tags fit $width $style dark=$dark with keyboard and large text',
            (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 720));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          GlassMaterials.setStyle(style);
          DS.setDarkMode(dark);
          await tester.pumpWidget(MaterialApp(
            theme: ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light),
            home: MediaQuery(
              data: MediaQueryData(
                  size: Size(width, 720),
                  textScaler: const TextScaler.linear(1.6),
                  viewInsets: const EdgeInsets.only(bottom: 240)),
              child: Scaffold(
                  body: TagEditorSheet(
                initialTags: [List.filled(40, '长').join()],
                suggestions: [List.filled(40, 'a').join()],
              )),
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pump();
          expect(find.byIcon(Icons.close_rounded), findsNothing);
        });
      }
    }
  }

  testWidgets('a draft remains editable after a suggestion fills the last slot',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TagEditorSheet(
      initialTags: List.generate(9, (i) => 't$i'),
      suggestions: const ['报销'],
    ))));
    final input = find.byKey(const ValueKey('tag-editor-input'));
    await tester.enterText(input, '草稿');
    await tester.tap(find.text('#报销'));
    await tester.pump();
    expect(tester.widget<TextField>(input).enabled, isTrue);
    await tester.enterText(input, '');
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
  });

  testWidgets('confirm commits pending draft and quick suggestion',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final result = showTagEditorSheet(
      context: tester.element(find.byType(SizedBox)),
      initialTags: const ['已有'],
      suggestions: const ['常用'],
    );
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('tag-editor-input')), '新标签');
    await tester.tap(find.text('#常用'));
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(await result, ['已有', '常用', '新标签']);
  });

  testWidgets('cancel discards draft without changing original tags',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final result = showTagEditorSheet(
      context: tester.element(find.byType(SizedBox)),
      initialTags: const ['保留'],
      suggestions: const [],
    );
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('tag-editor-input')), '草稿');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await result, isNull);
  });
}
