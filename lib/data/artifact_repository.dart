import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'attraction.dart';
import 'mock_data.dart' show Artifact;

/// Trạng thái tải danh mục hiện vật — màn hình dựa vào đây để hiện vòng chờ,
/// "chưa có hiện vật" hay "lỗi + thử lại".
enum ArtifactLoadStatus {
  /// Chưa gọi backend lần nào.
  idle,

  /// Đang gọi `GET /artifacts`.
  loading,

  /// Backend trả danh sách có hiện vật.
  success,

  /// Backend trả danh sách rỗng (chưa có hiện vật PUBLISHED).
  empty,

  /// Lần tải gần nhất hỏng (mất mạng, 4xx/5xx, dữ liệu sai). Dữ liệu THẬT của
  /// lần tải thành công trước (nếu có) vẫn giữ trong [ArtifactRepository.artifacts].
  error,
}

/// Nguồn hiện vật, điểm tham quan và khu du lịch cho toàn app.
///
/// Khởi đầu RỖNG — không còn dữ liệu mock (2026-12-02): hiện vật nào thấy
/// trên app cũng là hiện vật backend trả về. [refresh] hỏng thì giữ nguyên
/// danh sách thật đã tải trước đó (bộ nhớ đệm, không phải mock) và chuyển
/// [status] sang [ArtifactLoadStatus.error] để màn hình mời thử lại.
class ArtifactRepository extends ChangeNotifier {
  ArtifactRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static ArtifactRepository _instance = ArtifactRepository();

  static ArtifactRepository get instance => _instance;

  /// Thay kho dùng chung bằng bản chạy trên ApiClient giả cho widget test.
  @visibleForTesting
  static set instance(ArtifactRepository repository) => _instance = repository;

  final ApiClient _api;

  List<Artifact> _artifacts = const [];
  List<Attraction> _attractions = const [];
  List<TourismArea> _areas = const [];
  List<String> _availableLanguages = const [];
  bool _isLoading = false;
  bool _isOffline = false;
  bool _loadedOnce = false;
  ArtifactLoadStatus _status = ArtifactLoadStatus.idle;
  String? _lastError;

  /// Ngôn ngữ khách chọn, gửi kèm `?language=` để backend trả nội dung và
  /// thuyết minh đúng thứ tiếng. `null` thì backend tự dùng ngôn ngữ ưa thích
  /// của tài khoản (hoặc mặc định). Đổi xong phải [refresh].
  String? language;

  List<Artifact> get artifacts => _artifacts;

  /// Điểm tham quan từ `GET /attractions`.
  List<Attraction> get attractions => _attractions;

  /// Khu du lịch (`GET /tourism-areas`) — chọn ở thanh tiêu đề tab Bản đồ.
  List<TourismArea> get tourismAreas => _areas;

  /// Khu du lịch chứa điểm tham quan [attractionId], `null` nếu không rõ.
  String? areaIdOf(String? attractionId) {
    if (attractionId == null) return null;
    for (final a in _attractions) {
      if (a.id == attractionId) return a.tourismAreaId;
    }
    return null;
  }

  /// Hiện vật thuộc khu [areaId]. `null` = mọi hiện vật (chưa có dữ liệu khu,
  /// hoặc đang chạy mock).
  List<Artifact> artifactsInArea(String? areaId) => areaId == null
      ? _artifacts
      : _artifacts.where((a) => areaIdOf(a.attractionId) == areaId).toList();

  /// Các ngôn ngữ backend có nội dung, gộp từ `language.available` của từng
  /// hiện vật. Rỗng khi chưa tải được.
  List<String> get availableLanguages => _availableLanguages;

  bool get isLoading => _isLoading;

  /// Lần tải gần nhất hỏng vì không gọi được server (mất mạng, timeout).
  bool get isOffline => _isOffline;

  /// Trạng thái tải danh mục, xem [ArtifactLoadStatus].
  ArtifactLoadStatus get status => _status;

  /// Câu lỗi (đã dịch) của lần tải hỏng gần nhất, `null` khi không lỗi.
  String? get lastError => _lastError;

  /// Tra theo id, `null` nếu không có.
  ///
  /// Không có hàm nào "lấy đại hiện vật đầu danh sách" nữa: id lạ (hiện vật đã
  /// gỡ, id của lần chạy trước, danh mục chưa tải) thì bên gọi phải báo không
  /// tìm thấy chứ đừng hiển thị nhầm hiện vật khác.
  Artifact? tryById(String id) {
    for (final a in _artifacts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Dựng [Artifact] từ JSON hiện vật backend trả ở route khác `GET
  /// /artifacts` (vd. `POST /scans/qr`), kèm tên điểm tham quan đã biết.
  Artifact artifactFromJson(Map<String, dynamic> json) => Artifact.fromJson(
    json,
    attractionNames: {
      for (final a in _attractions)
        if (a.name.isNotEmpty) a.id: a.name,
    },
  );

  /// Khu du lịch chứa hiện vật [artifactId] (qua điểm tham quan), `null` nếu
  /// không rõ — vd. để mở đúng màn mua vé khi backend báo cần vé.
  TourismArea? areaOfArtifact(String artifactId) {
    final areaId = areaIdOf(tryById(artifactId)?.attractionId);
    if (areaId == null) return null;
    for (final area in _areas) {
      if (area.id == areaId) return area;
    }
    return null;
  }

  /// Nạp sẵn danh sách cho widget test, không đụng mạng.
  @visibleForTesting
  void setArtifactsForTest(
    List<Artifact> artifacts, {
    List<Attraction>? attractions,
    List<TourismArea>? areas,
  }) {
    _artifacts = artifacts;
    if (attractions != null) _attractions = attractions;
    if (areas != null) _areas = areas;
    _loadedOnce = true;
    _status = artifacts.isEmpty
        ? ArtifactLoadStatus.empty
        : ArtifactLoadStatus.success;
    _lastError = null;
    notifyListeners();
  }

  /// Trả về trạng thái rỗng ban đầu sau mỗi test.
  @visibleForTesting
  void resetForTest() {
    _artifacts = const [];
    _attractions = const [];
    _areas = const [];
    _loadedOnce = false;
    _isOffline = false;
    _status = ArtifactLoadStatus.idle;
    _lastError = null;
  }

  /// Tải lần đầu; gọi lại nhiều lần không tốn thêm request.
  Future<void> ensureLoaded() async {
    if (_loadedOnce || _isLoading) return;
    await refresh();
  }

  Future<void> refresh() async {
    _isLoading = true;
    _status = ArtifactLoadStatus.loading;
    notifyListeners();
    try {
      // Backend đã bỏ Zone (`GET /zones` giờ là 404); nhóm hiện vật bây giờ là
      // Attraction → TourismArea. Các request chạy song song, nhưng
      // /attractions và /tourism-areas là phụ — hỏng thì nuốt lỗi, không được
      // kéo cả danh sách hiện vật đổ theo.
      final artifactsFuture = _fetchArtifacts();
      final attractionsFuture = _optional('/attractions');
      final areasFuture = _optional('/tourism-areas');

      final rawArtifacts = await artifactsFuture;
      final rawAttractions = await attractionsFuture;
      final rawAreas = await areasFuture;

      if (rawAttractions is List) {
        _attractions = rawAttractions
            .whereType<Map<String, dynamic>>()
            .where((a) => a['id'] is String)
            .map(Attraction.fromJson)
            .toList();
      }
      final attractionNames = {
        for (final a in _attractions)
          if (a.name.isNotEmpty) a.id: a.name,
      };

      if (rawAreas is List) {
        _areas = rawAreas
            .whereType<Map<String, dynamic>>()
            .map(TourismArea.fromJson)
            .where((a) => a.id.isNotEmpty)
            .toList();
      }

      if (rawArtifacts is! List) {
        throw ApiException(appStrings.invalidServerData);
      }
      {
        final maps = rawArtifacts.whereType<Map<String, dynamic>>().toList();
        _artifacts = maps
            .map((j) => Artifact.fromJson(j, attractionNames: attractionNames))
            .toList();
        _availableLanguages = {
          for (final j in maps)
            if (j['language'] case {'available': final List codes})
              ...codes.whereType<String>(),
        }.toList();
      }

      _isOffline = false;
      _loadedOnce = true;
      _lastError = null;
      _status = _artifacts.isEmpty
          ? ArtifactLoadStatus.empty
          : ArtifactLoadStatus.success;
    } on ApiException catch (e) {
      // Lỗi mạng hay 4xx/5xx: giữ nguyên dữ liệu THẬT đang có (nếu từng tải
      // được) — không xoá trắng màn hình vì một lần gọi hỏng, nhưng cũng
      // không bao giờ rơi về dữ liệu mock.
      _isOffline = e.isNetwork;
      _lastError = e.message;
      _status = ArtifactLoadStatus.error;
    } finally {
      _isLoading = false;
      notifyListeners();
      if (_reloadAfterLoad) {
        _reloadAfterLoad = false;
        await refresh();
      }
    }
  }

  /// Phiên vừa đổi trong lúc đang tải → tải lại ngay khi xong.
  bool _reloadAfterLoad = false;

  /// RELEASE-BE-02: chi tiết, audio, video của hiện vật trả theo quyền của tài
  /// khoản (khách/không vé chỉ có teaser). Đăng nhập, khôi phục phiên, đăng
  /// xuất hay hết phiên đều phải tải lại danh sách, để người vừa đăng nhập
  /// nghe được ngay và người sau không thấy nội dung của tài khoản cũ.
  Future<void> reloadForSession() async {
    if (_isLoading) {
      _reloadAfterLoad = true;
      return;
    }
    if (_loadedOnce) await refresh();
  }

  /// Sơ đồ của một điểm tham quan: beacon và hiện vật kèm vị trí trên sơ đồ
  /// tầng. Hiện vật lấy bản đầy đủ trong danh mục nếu có.
  Future<AttractionMap> fetchAttractionMap(String attractionId) async {
    final lang = language;
    final data = await _api.get(
      '/attractions/$attractionId/map',
      query: lang == null ? null : {'language': lang},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException(appStrings.invalidServerData);
    }
    return AttractionMap.fromJson(data, lookup: tryById);
  }

  /// Tầng của khu du lịch, theo thứ tự admin xếp. Khu du lịch mock (không có
  /// trên backend) hay mất mạng thì ném lỗi — bên gọi hiện danh sách khu vực
  /// như cũ.
  Future<List<Floor>> fetchFloors(String tourismAreaId) async {
    final data = await _api.get('/tourism-areas/$tourismAreaId/floors');
    if (data is! List) {
      throw ApiException(appStrings.invalidServerData);
    }
    return data.whereType<Map<String, dynamic>>().map(Floor.fromJson).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  /// Ảnh của hiện vật (`GET /artifacts/:id/media`, loại IMAGE và
  /// GALLERY_IMAGE), theo đúng thứ tự backend sắp. Hiện vật mock (id không phải
  /// UUID) thì không có gì để hỏi.
  Future<List<GalleryImage>> fetchImages(String artifactId) async {
    return [
      for (final m in await _fetchMedia(artifactId))
        if ((m['type'] == 'IMAGE' || m['type'] == 'GALLERY_IMAGE') &&
            Artifact.resolveMediaUrl(m['url'] as String?) != null)
          GalleryImage(
            url: Artifact.resolveMediaUrl(m['url'] as String?)!,
            caption: m['caption'] as String?,
          ),
    ];
  }

  Future<({String url, Duration? duration})?> fetchIntroductionAudio(
    String artifactId,
  ) async {
    ({String url, Duration? duration})? first;
    for (final media in await _fetchMedia(artifactId)) {
      if (media['type'] != 'INTRO_AUDIO') continue;
      final url = Artifact.resolveMediaUrl(media['url'] as String?);
      if (url == null) continue;
      final seconds = media['durationSeconds'] as int?;
      final track = (
        url: url,
        duration: seconds == null ? null : Duration(seconds: seconds),
      );
      if (media['isPrimary'] == true) return track;
      first ??= track;
    }
    return first;
  }

  Future<Iterable<Map<String, dynamic>>> _fetchMedia(String artifactId) async {
    if (!_uuid.hasMatch(artifactId)) return const [];
    final lang = language;
    final data = await _api.get(
      '/artifacts/$artifactId/media',
      query: lang == null ? null : {'language': lang},
    );
    return data is List ? data.whereType<Map<String, dynamic>>() : const [];
  }

  Future<Artifact?> fetchDetails(String artifactId) async {
    if (!_uuid.hasMatch(artifactId)) return null;
    final lang = language;
    final data = await _api.get(
      '/artifacts/$artifactId',
      query: lang == null ? null : {'language': lang},
    );
    return data is Map<String, dynamic> ? artifactFromJson(data) : null;
  }

  /// Hiện vật không có `audioUrl` vì chưa có bản thu, hay vì tài khoản chưa có
  /// quyền (FE-R01-M4)? Catalog chỉ xoá `audioUrl`/mô tả, không gửi cờ riêng;
  /// `GET /artifacts/:id` dùng cùng kiểm tra quyền và trả 403 khi thiếu SitePass
  /// → hỏi lại route có sẵn đó thay vì tự đoán ở app. `false` khi đọc được hoặc
  /// không xác định (mất mạng, hiện vật mock…) — giữ thông báo cũ.
  Future<bool> isContentLocked(String artifactId) async {
    if (!_uuid.hasMatch(artifactId)) return false;
    try {
      await _api.get('/artifacts/$artifactId');
      return false;
    } on ApiException catch (e) {
      return e.statusCode == 403;
    } on Exception {
      return false;
    }
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// `GET /artifacts` theo [language]. Backend trả 400 khi mã ngôn ngữ không
  /// có trong Language Registry — khi đó lấy theo mặc định còn hơn trắng màn.
  Future<dynamic> _fetchArtifacts() async {
    final lang = language;
    if (lang == null) return _api.get('/artifacts');
    try {
      return await _api.get('/artifacts', query: {'language': lang});
    } on ApiException catch (e) {
      if (e.statusCode != 400) rethrow;
      return _api.get('/artifacts');
    }
  }

  /// Dữ liệu phụ (điểm tham quan, khu du lịch): hỏng thì bỏ qua, không được
  /// kéo danh sách hiện vật đổ theo.
  Future<dynamic> _optional(String path) =>
      _api.get(path).then<dynamic>((v) => v, onError: (_) => null);
}

/// Một ảnh trong thư viện ảnh của hiện vật.
class GalleryImage {
  const GalleryImage({required this.url, this.caption});

  final String url;
  final String? caption;
}
