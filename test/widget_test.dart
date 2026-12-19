import 'package:flutter_test/flutter_test.dart';
import 'package:tsscadmin/main.dart';

void main() {
  testWidgets('Admin login screen renders smoke test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const TsscAdminApp());
    await tester.pump();

    expect(find.text('TSSC13TH 胡台校意見箱管理後台'), findsOneWidget);
    expect(find.text('管理者身分驗證'), findsOneWidget);
    expect(find.text('使用 Google 帳號登入'), findsOneWidget);
  });
}
