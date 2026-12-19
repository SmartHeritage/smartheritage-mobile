import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api_client.dart';
import 'tiptap.dart';

/// Mô hình hiện vật — dùng chung cho cả dữ liệu mẫu và dữ liệu thật từ API.
class Artifact {
  const Artifact({
    required this.id,
    required this.name,
    required this.era,
    required this.zone,
    required this.shortIntro,
    required this.description,
    required this.icon,
    required this.gradient,
    required this.rating,
    required this.reviewCount,
    required this.audioDuration,
    required this.videoDuration,
    this.imageUrl,
    this.audioUrl,
    this.videoUrl,
    this.imageAsset,
    this.detailImageAsset,
    this.imageAlignment = Alignment.center,
    this.detailImageAlignment = Alignment.center,
    this.mapX = 0.5,
    this.mapY = 0.5,
    this.lat = MockData.siteLat,
    this.lng = MockData.siteLng,
    this.attractionId,
    this.unavailableLanguage,
    this.isHighlight = false,
  });

  /// Dựng từ JSON của `GET /artifacts` (smartheritage-BE).
  ///
  /// Backend chỉ giữ phần nội dung. Những thứ thuần trình bày — icon, gradient,
  /// ảnh đóng gói trong app, cách căn khung, toạ độ GPS — không có trong
  /// contract, nên lấy từ bản mock cùng tên; hiện vật lạ thì rơi về mặc định.
  /// Ghép theo `name` vì id của backend là UUID, không trùng id mock 'a1'..'a5'.
  ///
  /// Backend đã bỏ Zone: hiện vật thuộc về một Attraction qua `attractionId`.
  /// [attractionNames] (id → tên, từ `GET /attractions`) cho phép hiển thị tên
  /// điểm tham quan ở đúng chỗ trước đây hiện tên khu trưng bày.
  /// Mô tả để `RichTextContent` dựng. Backend làm phẳng tài liệu DETAIL thành
  /// chữ thuần ở `description` (mất in đậm/nghiêng/danh sách soạn ở admin);
  /// từ 2026-10-21 nó trả thêm nguyên Tiptap JSON ở `descriptionJson` → đổi sang
  /// HTML để giữ định dạng. Backend cũ (không có trường mới) thì dùng chữ thuần.
  ///
  /// Chữ thuần rỗng nghĩa là không có bản cho ngôn ngữ này — giữ rỗng, đừng để
  /// một `<p></p>` trống làm màn chi tiết tưởng là có nội dung.
  static String _descriptionFrom(Map<String, dynamic> json) {
    final plain = (json['description'] as String?) ?? '';
    final doc = json['descriptionJson'];
    if (doc is! Map || plain.trim().isEmpty) return plain;
    final html = tiptapToHtml(doc);
    return html.isEmpty ? plain : html;
  }

  factory Artifact.fromJson(
    Map<String, dynamic> json, {
    Map<String, String> attractionNames = const {},
  }) {
    final name = (json['name'] as String?) ?? '';
    final decor = MockData.decorFor(name);
    final lat = _toDouble(json['latitude']);
    final lng = _toDouble(json['longitude']);
    final hasCoords = lat != null && lng != null;
    return Artifact(
      // Thiếu/sai kiểu id → ApiException (màn hình bắt được), không TypeError.
      id: requireJsonField<String>(json, 'id'),
      name: name,
      era: (json['era'] as String?) ?? '',
      zone: attractionNames[json['attractionId']] ??
          (json['zone'] as String?) ??
          '',
      shortIntro: (json['shortIntro'] as String?) ?? '',
      description: _descriptionFrom(json),
      icon: decor?.icon ?? Icons.museum_outlined,
      gradient: decor?.gradient ??
          const [Color(0xFF8C2B21), Color(0xFFC1613C)],
      rating: _toDouble(json['rating']) ?? 0,
      reviewCount: _toInt(json['reviewCount']) ?? 0,
      audioDuration: (json['audioDuration'] as String?) ?? '--:--',
      videoDuration: (json['videoDuration'] as String?) ?? '--:--',
      imageUrl: resolveMediaUrl(json['imageUrl'] as String?),
      audioUrl: resolveMediaUrl(json['audioUrl'] as String?),
      videoUrl: resolveMediaUrl(json['videoUrl'] as String?),
      imageAsset: decor?.imageAsset,
      detailImageAsset: decor?.detailImageAsset,
      imageAlignment: decor?.imageAlignment ?? Alignment.center,
      detailImageAlignment: decor?.detailImageAlignment ?? Alignment.center,
      mapX: _toDouble(json['mapX']) ?? 0.5,
      mapY: _toDouble(json['mapY']) ?? 0.5,
      // Hiện vật PUBLISHED luôn có toạ độ thật; bản mock chỉ còn là đường lui.
      lat: hasCoords ? lat : (decor?.lat ?? MockData.siteLat),
      lng: hasCoords ? lng : (decor?.lng ?? MockData.siteLng),
      attractionId: json['attractionId'] as String?,
      isHighlight: json['isHighlight'] == true,
      // Khách chọn một ngôn ngữ mà hiện vật chưa có (backend trả `resolved: null`,
      // chữ và thuyết minh rỗng, không thay bằng thứ tiếng khác).
      unavailableLanguage: switch (json['language']) {
        {'requested': final String requested, 'resolved': null} => requested,
        _ => null,
      },
    );
  }

  /// TypeORM trả cột `numeric` của Postgres dưới dạng chuỗi, cột `real` dưới
  /// dạng số — nhận cả hai để đổi kiểu cột phía BE không làm vỡ app.
  static double? _toDouble(Object? v) => switch (v) {
        num n => n.toDouble(),
        String s => double.tryParse(s),
        _ => null,
      };

  static int? _toInt(Object? v) => switch (v) {
        num n => n.toInt(),
        String s => int.tryParse(s),
        _ => null,
      };

  /// Media do backend phục vụ trả về đường dẫn tương đối (`/uploads/...`).
  /// Ghép với origin của API — bỏ đuôi `/api/v1` — để Image.network dùng được.
  ///
  /// Một số route (`/artifacts/:id/media`, `floorPlanUrl`) lại trả URL tuyệt
  /// đối theo `PUBLIC_BASE_URL` của backend, mặc định `http://localhost:3000`.
  /// Trên Android emulator hay máy thật, `localhost` là chính cái máy đó — nên
  /// URL trỏ về localhost được đổi sang đúng host mà app đang gọi API.
  static String? resolveMediaUrl(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final base = Uri.parse(AppConfig.apiBaseUrl);
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      final uri = Uri.tryParse(raw);
      const loopback = {'localhost', '127.0.0.1'};
      if (uri == null ||
          !loopback.contains(uri.host) ||
          uri.host == base.host) {
        return raw;
      }
      return uri
          .replace(
            scheme: base.scheme,
            host: base.host,
            port: base.hasPort ? base.port : null,
          )
          .toString();
    }
    return Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: raw.startsWith('/') ? raw : '/$raw',
    ).toString();
  }

  final String id;
  final String name;
  final String era;
  final String zone;
  final String shortIntro;
  final String description;
  final IconData icon;
  final List<Color> gradient;
  final double rating;
  final int reviewCount;
  final String audioDuration;
  final String videoDuration;

  /// Ảnh đại diện admin tải lên (`imageUrl` của backend). Hiện trước mọi ảnh khác;
  /// null hoặc tải lỗi → ảnh đóng gói, rồi placeholder.
  final String? imageUrl;

  /// File thuyết minh do admin tải lên. `null` nghĩa là hiện vật này chưa có
  /// bản thu — màn hình phải nói rõ chứ đừng hiện thanh phát chạy giả.
  final String? audioUrl;

  final String? videoUrl;

  bool get hasAudio => audioUrl != null && audioUrl!.isNotEmpty;

  /// Ảnh đóng gói sẵn trong app (đường dẫn asset), ghép theo tên. Chỉ là dự phòng:
  /// [imageUrl] admin tải lên được ưu tiên (xem `artifactPicture`).
  /// Dùng cho thumbnail và ảnh thường.
  final String? imageAsset;

  /// Ảnh khổ lớn dùng riêng cho phần hero ở trang chi tiết.
  /// Nếu null → dùng tạm [imageAsset].
  final String? detailImageAsset;

  /// Căn khung riêng cho ảnh hero trang chi tiết. y = -1 lấy phần trên.
  final Alignment detailImageAlignment;

  /// Căn khung khi cắt ảnh (BoxFit.cover). y = -1 lấy phần trên, +1 lấy phần dưới.
  final Alignment imageAlignment;

  /// Vị trí tương đối trên bản đồ minh hoạ (0..1). (giữ lại cho tương thích cũ)
  final double mapX;
  final double mapY;

  /// Toạ độ địa lý thật của hiện vật (dùng cho bản đồ OpenStreetMap) — lấy từ
  /// `latitude`/`longitude` của backend.
  final double lat;
  final double lng;

  /// Điểm tham quan chứa hiện vật (backend). `null` với dữ liệu mock.
  final String? attractionId;

  /// Mã ngôn ngữ khách đang chọn mà hiện vật CHƯA có bản (vd. `ja`) — admin chỉ bắt
  /// buộc tiếng Việt và tiếng Anh, thứ tiếng khác có thể chưa soạn. `null` = có đủ
  /// (hoặc dữ liệu mock). Khi khác `null` thì giới thiệu, mô tả, thuyết minh đều rỗng.
  final String? unavailableLanguage;

  /// Điểm nổi bật của địa điểm (`isHighlight` từ backend, hợp đồng THAM-QUAN-API v1).
  final bool isHighlight;
}

class VisitRecord {
  const VisitRecord({
    required this.artifact,
    required this.dateLabel,
    required this.timeLabel,
  });

  final Artifact artifact;
  final String dateLabel;
  final String timeLabel;
}

/// Loại thông báo — quyết định icon và màu hiển thị.
enum AppNotificationKind { beacon, artifact, event, feedback }

/// Một thông báo trong danh sách chuông (dữ liệu mẫu, chưa gắn FCM thật).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.timeLabel,
    this.artifactId,
  });

  final String id;
  final AppNotificationKind kind;
  final String title;
  final String body;
  final String timeLabel;

  /// Có giá trị thì bấm vào thông báo sẽ mở trang chi tiết hiện vật đó.
  final String? artifactId;
}

class MockData {
  MockData._();

  /// Tâm khu di tích (ví dụ: Hoàng thành Thăng Long, Hà Nội).
  /// Đổi 2 giá trị này sang toạ độ khu di tích thật của bạn khi có.
  static const double siteLat = 21.0354;
  static const double siteLng = 105.8402;

  static const artifacts = <Artifact>[
    Artifact(
      id: 'a1',
      name: 'Trống đồng Đông Sơn',
      era: 'Văn hoá Đông Sơn · TK VII TCN',
      zone: 'Khu trưng bày A',
      shortIntro: 'Biểu tượng rực rỡ của nền văn minh Việt cổ.',
      description:
          'Trống đồng Đông Sơn là hiện vật tiêu biểu nhất của văn hoá Đông Sơn, '
          'phản ánh trình độ đúc đồng điêu luyện của cư dân Việt cổ. Mặt trống '
          'trang trí hoa văn hình mặt trời, chim lạc, thuyền và các sinh hoạt '
          'cộng đồng, thể hiện đời sống tinh thần phong phú và tín ngưỡng thờ '
          'mặt trời của người Việt cổ cách đây hơn 2.000 năm.',
      icon: Icons.album_outlined,
      gradient: [Color(0xFF8C2B21), Color(0xFFC1613C)],
      imageAsset: 'assets/images/trong_dong_dong_son.jpg',
      rating: 4.8,
      reviewCount: 236,
      audioDuration: '03:45',
      videoDuration: '02:10',
      mapX: 0.26,
      mapY: 0.30,
      lat: 21.03565,
      lng: 105.83980,
    ),
    Artifact(
      id: 'a2',
      name: 'Ấn vàng triều Nguyễn',
      era: 'Triều Nguyễn · 1823',
      zone: 'Khu trưng bày B',
      shortIntro: 'Bảo vật tượng trưng cho quyền lực hoàng gia.',
      description:
          'Chiếc ấn vàng được đúc dưới thời vua Minh Mạng, là biểu tượng quyền '
          'lực tối cao của triều đình nhà Nguyễn. Ấn được đúc bằng vàng ròng, '
          'núm hình rồng cuộn tinh xảo, thể hiện đỉnh cao nghệ thuật kim hoàn '
          'cung đình Huế thế kỷ XIX.',
      icon: Icons.workspace_premium_outlined,
      gradient: [Color(0xFFB24435), Color(0xFFE7C08A)],
      imageAsset: 'assets/images/an_vang_trieu_nguyen.jpg',
      // Xích khung lên trên để thấy con rồng (phần trên ảnh) nhiều hơn.
      imageAlignment: Alignment(0, -0.6),
      rating: 4.7,
      reviewCount: 189,
      audioDuration: '04:20',
      videoDuration: '03:05',
      mapX: 0.62,
      mapY: 0.22,
      lat: 21.03595,
      lng: 105.84045,
    ),
    Artifact(
      id: 'a3',
      name: 'Tượng Phật A Di Đà',
      era: 'Thời Lý · TK XI',
      zone: 'Khu trưng bày A',
      shortIntro: 'Kiệt tác điêu khắc đá thời Lý.',
      description:
          'Pho tượng Phật A Di Đà chùa Phật Tích là kiệt tác điêu khắc đá thời '
          'Lý, thể hiện sự kết hợp hài hoà giữa nghệ thuật Phật giáo và bản sắc '
          'dân tộc. Đường nét mềm mại, cân đối của pho tượng đạt đến trình độ '
          'thẩm mỹ mẫu mực trong lịch sử mỹ thuật Việt Nam.',
      icon: Icons.self_improvement_outlined,
      gradient: [Color(0xFF5E1A13), Color(0xFFB24435)],
      imageAsset: 'assets/images/tuong_phat_a_di_da.jpg',
      // Xích nhẹ lên trên để thấy tượng Phật (phần trên) rõ hơn.
      imageAlignment: Alignment(0, -0.3),
      rating: 4.9,
      reviewCount: 312,
      audioDuration: '05:10',
      videoDuration: '04:00',
      mapX: 0.35,
      mapY: 0.62,
      lat: 21.03510,
      lng: 105.83955,
    ),
    Artifact(
      id: 'a4',
      name: 'Gốm hoa nâu thời Trần',
      era: 'Thời Trần · TK XIII',
      zone: 'Khu trưng bày C',
      shortIntro: 'Dòng gốm đặc sắc thuần Việt.',
      description:
          'Gốm hoa nâu là dòng gốm đặc trưng của thời Trần với kỹ thuật khắc '
          'chìm tô nâu độc đáo. Hoa văn trang trí thường là hoa sen, hoa cúc và '
          'các đề tài dân gian gần gũi, phản ánh tinh thần phóng khoáng, khoẻ '
          'khoắn của nghệ thuật Đại Việt.',
      icon: Icons.emoji_food_beverage_outlined,
      gradient: [Color(0xFFA8481F), Color(0xFFD99A4E)],
      imageAsset: 'assets/images/gom_hoa_nau.jpg',
      rating: 4.5,
      reviewCount: 98,
      audioDuration: '02:55',
      videoDuration: '01:45',
      mapX: 0.74,
      mapY: 0.55,
      lat: 21.03540,
      lng: 105.84075,
    ),
    Artifact(
      id: 'a5',
      name: 'Súng thần công',
      era: 'Triều Nguyễn · TK XIX',
      zone: 'Sân ngoài trời',
      shortIntro: 'Chứng tích một thời binh lửa.',
      description:
          'Khẩu súng thần công bằng đồng được đúc dưới triều Nguyễn, từng được '
          'bố trí phòng thủ tại kinh thành. Thân súng chạm khắc hoa văn và minh '
          'văn ghi rõ niên đại, trọng lượng, là tư liệu quý về kỹ thuật quân sự '
          'và nghệ thuật đúc đồng thế kỷ XIX.',
      icon: Icons.security_outlined,
      gradient: [Color(0xFF8C2B21), Color(0xFFD98E5A)],
      imageAsset: 'assets/images/sung_than_cong.jpg',
      // Xích nhẹ xuống để tập trung vào khẩu súng, bớt phần trần/mô hình phía trên.
      imageAlignment: Alignment(0, 0.2),
      rating: 4.3,
      reviewCount: 74,
      audioDuration: '03:15',
      videoDuration: '02:30',
      mapX: 0.52,
      mapY: 0.80,
      lat: 21.03470,
      lng: 105.84010,
    ),
  ];

  static Artifact byId(String id) =>
      artifacts.firstWhere((a) => a.id == id, orElse: () => artifacts.first);

  /// Bản mock cùng tên, dùng làm nguồn cho phần trình bày khi dựng hiện vật
  /// từ API. Trả `null` nếu backend có hiện vật mà app chưa có ảnh/icon riêng.
  static Artifact? decorFor(String name) {
    final key = name.trim().toLowerCase();
    for (final a in artifacts) {
      if (a.name.trim().toLowerCase() == key) return a;
    }
    return null;
  }

  static final visitHistory = <VisitRecord>[
    VisitRecord(
      artifact: artifacts[0],
      dateLabel: 'Hôm nay',
      timeLabel: '09:45',
    ),
    VisitRecord(
      artifact: artifacts[2],
      dateLabel: 'Hôm nay',
      timeLabel: '09:20',
    ),
    VisitRecord(
      artifact: artifacts[1],
      dateLabel: '15/07/2026',
      timeLabel: '15:30',
    ),
    VisitRecord(
      artifact: artifacts[3],
      dateLabel: '15/07/2026',
      timeLabel: '14:50',
    ),
    VisitRecord(
      artifact: artifacts[4],
      dateLabel: '02/07/2026',
      timeLabel: '10:05',
    ),
  ];

  static const notifications = <AppNotification>[
    AppNotification(
      id: 'n1',
      kind: AppNotificationKind.beacon,
      title: 'Bạn đang ở gần Ấn vàng triều Nguyễn',
      body: 'iBeacon phát hiện bạn ở Khu trưng bày B. Mở thuyết minh để nghe '
          'giới thiệu về bảo vật này.',
      timeLabel: '5 phút trước',
      artifactId: 'a2',
    ),
    AppNotification(
      id: 'n2',
      kind: AppNotificationKind.artifact,
      title: 'Hiện vật mới được bổ sung',
      body: 'Trống đồng Đông Sơn vừa có thêm bản thuyết minh tiếng Anh và '
          '6 ảnh chi tiết mới.',
      timeLabel: '2 giờ trước',
      artifactId: 'a1',
    ),
    AppNotification(
      id: 'n3',
      kind: AppNotificationKind.event,
      title: 'Triển lãm chuyên đề cuối tuần',
      body: '"Gốm Việt qua các triều đại" mở tại Khu trưng bày C, 8h–17h thứ '
          'Bảy và Chủ nhật này.',
      timeLabel: 'Hôm qua',
    ),
    AppNotification(
      id: 'n4',
      kind: AppNotificationKind.feedback,
      title: 'Cảm ơn phản hồi của bạn',
      body: 'Ban quản lý đã tiếp nhận góp ý về chất lượng âm thanh và đang '
          'cải thiện.',
      timeLabel: '15/07/2026',
    ),
    AppNotification(
      id: 'n5',
      kind: AppNotificationKind.event,
      title: 'Giờ mở cửa dịp lễ',
      body: 'Khu di tích mở cửa tới 21h trong ba ngày lễ, có tour đêm kèm '
          'thuyết minh trực tiếp.',
      timeLabel: '12/07/2026',
    ),
  ];
}
