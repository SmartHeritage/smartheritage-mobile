import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/screens/navigation/directions_screen.dart';
import 'package:smartheritage/theme/app_theme.dart';

Artifact _artifact(String id, String name, {String? attractionId, String zone = 'Khu cũ'}) {
  final base = MockData.artifacts.first;
  return Artifact(
    id: id,
    name: name,
    era: base.era,
    zone: zone,
    shortIntro: '',
    description: '',
    icon: base.icon,
    gradient: base.gradient,
    rating: 0,
    reviewCount: 0,
    audioDuration: base.audioDuration,
    videoDuration: base.videoDuration,
    attractionId: attractionId,
  );
}

const _fpt = TourismArea(id: 'fpt', name: 'Trường Đại học FPT');
const _museum = TourismArea(id: 'museum', name: 'Bảo tàng Demo');
const _hall = Attraction(id: 'att-hall', name: 'Sảnh Trống Đồng', tourismAreaId: 'fpt', floorId: 'g');
const _yard = Attraction(id: 'att-yard', name: 'Sân Trường', tourismAreaId: 'fpt');
const _room = Attraction(id: 'att-room', name: 'Phòng Gốm', tourismAreaId: 'museum', floorId: 'm1');

Widget _host({
  required List<Artifact> artifacts,
  void Function(BuildContext, Artifact)? onPick,
}) => MaterialApp(
  theme: AppTheme.light,
  home: DirectionsScreen(
    artifacts: artifacts,
    attractions: const [_hall, _yard, _room],
    areas: const [_museum, _fpt],
    loadFloors: (areaId) async => switch (areaId) {
      'fpt' => const [Floor(id: 'g', name: 'G')],
      'museum' => const [Floor(id: 'm1', name: 'Tầng 1')],
      _ => const <Floor>[],
    },
    onPick: onPick,
  ),
);

void main() {
  group('Tính năng Chỉ đường riêng (Project Owner 05/12/2026)', () {
    testWidgets('liệt kê hiện vật có vị trí, theo địa điểm, kèm khu vực và tầng', (tester) async {
      await tester.pumpWidget(_host(artifacts: [
        _artifact('a1', 'Trống Đồng Đại học FPT', attractionId: 'ATT-HALL'),
        _artifact('a2', 'Bình gốm men lam', attractionId: 'att-room'),
        _artifact('a3', 'Cây đa', attractionId: 'att-yard'),
        _artifact('a4', 'Hiện vật chưa gắn khu vực'),
      ]));
      await tester.pumpAndSettle();

      expect(find.text('Hiện vật ở khu vực Sảnh Trống Đồng · Tầng G'), findsOneWidget);
      expect(find.text('Hiện vật ở khu vực Phòng Gốm · Tầng 1'), findsOneWidget);
      // Khu vực ngoài trời không thuộc tầng nào: chỉ ghi khu vực.
      expect(find.text('Hiện vật ở khu vực Sân Trường'), findsOneWidget);
      // Không có điểm tham quan thì không chỉ đường được nên không liệt kê.
      expect(find.text('Hiện vật chưa gắn khu vực'), findsNothing);
      // Nhóm theo thứ tự danh sách địa điểm.
      final museumY = tester.getTopLeft(find.text('Bảo tàng Demo')).dy;
      final fptY = tester.getTopLeft(find.text('Trường Đại học FPT')).dy;
      expect(museumY, lessThan(fptY));
    });

    testWidgets('tìm theo tên hiện vật hoặc khu vực, không thấy thì báo', (tester) async {
      await tester.pumpWidget(_host(artifacts: [
        _artifact('a1', 'Trống Đồng Đại học FPT', attractionId: 'att-hall'),
        _artifact('a2', 'Bình gốm men lam', attractionId: 'att-room'),
      ]));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'phòng gốm');
      await tester.pumpAndSettle();
      expect(find.text('Bình gốm men lam'), findsOneWidget);
      expect(find.text('Trống Đồng Đại học FPT'), findsNothing);

      await tester.enterText(find.byType(TextField), 'không có');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy hiện vật phù hợp.'), findsOneWidget);
    });

    testWidgets('chọn hiện vật thì mở chỉ đường tới đúng hiện vật', (tester) async {
      Artifact? picked;
      await tester.pumpWidget(_host(
        artifacts: [_artifact('a1', 'Trống Đồng Đại học FPT', attractionId: 'att-hall')],
        onPick: (_, artifact) => picked = artifact,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trống Đồng Đại học FPT'));
      expect(picked?.id, 'a1');
    });

    testWidgets('chưa có hiện vật nào có vị trí thì báo rõ', (tester) async {
      await tester.pumpWidget(_host(artifacts: [_artifact('a4', 'Hiện vật chưa gắn khu vực')]));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có hiện vật nào có vị trí để chỉ đường.'), findsOneWidget);
    });

    testWidgets('thẻ trên Trang chủ mở màn Chỉ đường', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: DirectionsEntryCard()),
      ));
      expect(find.text('Chỉ đường tới hiện vật'), findsOneWidget);
      expect(find.text('Chọn hiện vật để xem khu vực, tầng và đường đi'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('directions-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DirectionsScreen), findsOneWidget);
    });
  });
}
