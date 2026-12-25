// اختبار دخان بسيط: التأكد أن مكتبات الواجهة تعمل.
// اختبارات الحسابات والمزامنة والإكسيل في الملفات المجاورة.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('واجهة أساسية تتبني بدون أخطاء', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('دورتمون'))),
    );
    expect(find.text('دورتمون'), findsOneWidget);
  });
}
