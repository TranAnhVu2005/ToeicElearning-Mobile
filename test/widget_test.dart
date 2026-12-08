import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:toeicl_elearning_mobile/app.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('vi_VN');
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://10.0.2.2:8080/api');
  });

  testWidgets('TOEIC Learning opens with 4-tab mobile navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const ToeicLearningApp());
    await tester.pumpAndSettle();

    expect(find.text('Đề thi'), findsOneWidget);
    expect(find.text('Lớp học'), findsOneWidget);
    expect(find.text('Thông báo'), findsOneWidget);
    expect(find.text('Cá nhân'), findsOneWidget);
    expect(find.text('Trang chủ'), findsNothing);
  });
}
