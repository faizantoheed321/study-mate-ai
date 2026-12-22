import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymate_ai/main.dart';

void main() {
  testWidgets('StudyMateApp renders splash wordmark', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: StudyMateApp()));
    expect(find.text('studymate'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2200));
  });
}
