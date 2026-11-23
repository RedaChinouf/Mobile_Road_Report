import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadalert/widgets/brand.dart';
import 'package:roadalert/widgets/common_widgets.dart';

void main() {
  testWidgets('Wordmark renders RoadAlert', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BrandWordmark())));
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('StatusChip shows French label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatusChip('in_progress'))));
    expect(find.text('En cours'), findsOneWidget);
  });
}