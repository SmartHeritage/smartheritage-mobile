import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/opening_hours_repository.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/artifact_location_line.dart';
import 'package:smartheritage/widgets/opening_hours_note.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Column(children: [child])),
);

void main() {
  group('Giờ mở cửa (Project Owner 05/12/2026)', () {
    test('đọc giờ, ngày và trường hợp chưa đặt giờ', () {
      final hours = OpeningHours.fromJson({
        'tourismAreaId': 'a',
        'hours': {'openMinute': 480, 'closeMinute': 1020, 'weekdays': [7, 2, 3]},
        'openNow': true,
        'nextOpensAt': '2026-12-05T01:00:00.000Z',
        'nextClosesAt': '2026-12-05T10:00:00.000Z',
      })!;
      expect(hours.timeRange, '08:00–17:00');
      expect(hours.days('mọi ngày'), 'T3, T4, CN');
      expect(hours.openNow, isTrue);
      expect(hours.nextClosesAt, DateTime.utc(2026, 12, 5, 10).toLocal());
      expect(OpeningHours.clock(1440), '24:00');
      expect(
        OpeningHours.fromJson({'tourismAreaId': 'a', 'hours': null}),
        isNull,
      );
    });

    testWidgets('ghi chú dưới gói nêu giờ mở cửa và hạn gói', (tester) async {
      await tester.pumpWidget(_host(OpeningHoursNote(
        tourismAreaId: 'area',
        load: (_) async => const OpeningHours(
          openMinute: 480,
          closeMinute: 1020,
          weekdays: [1, 2, 3, 4, 5, 6, 7],
        ),
      )));
      await tester.pumpAndSettle();
      expect(find.textContaining('Giờ mở cửa: 08:00–17:00 (mọi ngày)'), findsOneWidget);
      expect(find.textContaining('Gói có hiệu lực đến giờ đóng cửa'), findsOneWidget);
    });

    testWidgets('không hiện gì khi chưa đặt giờ hoặc lỗi mạng', (tester) async {
      await tester.pumpWidget(_host(Column(children: [
        OpeningHoursNote(tourismAreaId: 'a', load: (_) async => null),
        OpeningHoursNote(tourismAreaId: 'b', load: (_) => Future.error(Exception('offline'))),
      ])));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('opening-hours-note')), findsNothing);
    });

    test('vé chỉ mở khóa hiện vật khi đã ACTIVATED và còn trong giờ đóng cửa', () {
      final validFrom = DateTime.parse('2026-12-06T08:00:00+07:00');
      final validUntil = DateTime.parse('2026-12-06T17:00:00+07:00');
      final unactivated = SitePass(
        id: 'p1',
        paymentOrderId: 'ord-1',
        tourismAreaId: 'a',
        tourismAreaName: 'Bảo tàng A',
        packageName: 'Vé tham quan',
        amountVnd: 50000,
        channel: PaymentChannel.visitorSelfService,
        visitDate: '2026-12-06',
        validFrom: validFrom,
        validUntil: validUntil,
        status: TicketStatus.notActivated,
      );
      expect(
        unactivated.isActiveAt(DateTime.parse('2026-12-06T09:00:00+07:00')),
        isFalse,
      );

      final activated = SitePass(
        id: 'p2',
        paymentOrderId: 'ord-2',
        tourismAreaId: 'a',
        tourismAreaName: 'Bảo tàng A',
        packageName: 'Vé tham quan',
        amountVnd: 50000,
        channel: PaymentChannel.visitorSelfService,
        visitDate: '2026-12-06',
        validFrom: validFrom,
        validUntil: validUntil,
        status: TicketStatus.activated,
        activatedAt: DateTime.parse('2026-12-06T08:30:00+07:00'),
      );
      expect(
        activated.isActiveAt(DateTime.parse('2026-12-06T09:00:00+07:00')),
        isTrue,
      );
      expect(
        activated.isActiveAt(DateTime.parse('2026-12-06T17:00:00+07:00')),
        isFalse,
      );
    });
  });

  group('Dòng vị trí hiện vật khi chỉ đường', () {
    const hall = Attraction(id: 'att-1', name: 'Sảnh Trống Đồng', tourismAreaId: 'area', floorId: 'f-1');

    testWidgets('ghi khu vực và tầng', (tester) async {
      await tester.pumpWidget(_host(ArtifactLocationLine(
        attractionId: 'ATT-1',
        attractions: const [hall],
        loadFloors: (_) async => const [
          Floor(id: 'f-0', name: 'Tầng trệt'),
          Floor(id: 'f-1', name: 'Tầng 1'),
        ],
      )));
      await tester.pumpAndSettle();
      expect(find.text('Hiện vật ở khu vực Sảnh Trống Đồng · Tầng 1'), findsOneWidget);
    });

    testWidgets('tên tầng không có chữ "Tầng" thì thêm vào; không rõ tầng thì chỉ ghi khu vực', (tester) async {
      await tester.pumpWidget(_host(ArtifactLocationLine(
        attractionId: 'att-1',
        attractions: const [hall],
        loadFloors: (_) async => const [Floor(id: 'f-1', name: 'G')],
      )));
      await tester.pumpAndSettle();
      expect(find.text('Hiện vật ở khu vực Sảnh Trống Đồng · Tầng G'), findsOneWidget);

      await tester.pumpWidget(_host(const ArtifactLocationLine(
        attractionId: 'unknown',
        attractions: [hall],
        fallbackZone: 'Khu trưng bày A',
      )));
      await tester.pumpAndSettle();
      expect(find.text('Hiện vật ở khu vực Khu trưng bày A'), findsOneWidget);
    });
  });
}
