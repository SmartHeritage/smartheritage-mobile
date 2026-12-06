import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/theme/app_theme.dart';

/// Lời chào đầu trang chủ V2 với một họ tên cho trước, màn rộng [width] pt.
/// Font của môi trường test rộng hơn font thật nhiều (mỗi chữ một ô vuông) nên
/// bề ngang chọn theo font test, không theo iPhone thật.
Future<Text> _greeting(
  WidgetTester tester,
  String fullName, {
  double width = 320,
}) async {
  tester.view.physicalSize = Size(width * 3, 700 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  AuthController.instance.setTestSession(fullName: fullName);
  addTearDown(AuthController.instance.resetForTest);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: HomeScreenV2()),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  expect(tester.takeException(), isNull);
  return tester.widget<Text>(find.textContaining('Xin chào, $fullName'));
}

void main() {
  testWidgets('tên ngắn giữ cỡ chữ 22 trên một dòng', (tester) async {
    final text = await _greeting(tester, 'Anh', width: 800);
    expect(text.style?.fontSize, 22);
    expect(text.maxLines, 1);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('tên dài thì chữ nhỏ lại cho vừa một dòng, không cắt "…"', (
    tester,
  ) async {
    final text = await _greeting(tester, 'Nguyễn Minh Khai', width: 700);
    expect(text.style!.fontSize!, lessThan(22));
    expect(text.style!.fontSize!, greaterThanOrEqualTo(15));
    expect(text.maxLines, 1);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('tên rất dài thì xuống dòng ở cỡ nhỏ nhất, vẫn hiện đủ', (
    tester,
  ) async {
    final text = await _greeting(
      tester,
      'Tôn Nữ Hoàng Thị Phương Thảo Nguyễn Phúc Bảo Ngọc Diễm',
    );
    expect(text.style?.fontSize, 15);
    expect(text.maxLines, isNull);
    expect(text.softWrap, isTrue);
  });
}
