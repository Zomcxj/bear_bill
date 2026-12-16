import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bear_bill/pages/add_record/widgets/tag_chip.dart';

void main() {
  testWidgets('long tag stays within a narrow screen and keeps remove action',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var removed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Wrap(
              children: [
                TagChip(
                  tag: '超长标签超长标签超长标签超长标签abc12345678901234567890',
                  onRemove: () => removed = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byType(OverflowBox), findsNothing);
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(removed, isTrue);
  });
}
