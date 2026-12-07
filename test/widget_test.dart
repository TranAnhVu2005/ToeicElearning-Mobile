import 'package:flutter_test/flutter_test.dart';
import 'package:toeicl_elearning_mobile/app.dart';

void main() {
  testWidgets('TOEIC Learning opens with bottom navigation', (tester) async {
    await tester.pumpWidget(const ToeicLearningApp());
    await tester.pumpAndSettle();

    expect(find.text('Trang chủ'), findsWidgets);
    expect(find.text('Đề thi'), findsOneWidget);
    expect(find.text('Lớp học'), findsOneWidget);
    expect(find.text('Thông báo'), findsOneWidget);
    expect(find.text('Cá nhân'), findsOneWidget);
  });
}
