import 'package:flutter/foundation.dart';

import '../data/artifact_repository.dart';
import '../data/attraction.dart';
import '../data/navigation_models.dart';
import '../data/navigation_repository.dart';
import '../services/api_client.dart';

/// Trạng thái một phiên chỉ đường trong nhà tới MỘT hiện vật.
enum NavigationStatus {
  /// Chưa tải gì.
  idle,

  /// Đang tải sơ đồ (`/map`) và đồ thị (`/navigation`).
  loading,

  /// Có đồ thị, hiện vật đã được neo — chờ khách chọn điểm bắt đầu.
  graphAvailable,

  /// Điểm tham quan chưa có/không dùng được chỉ đường (404/503/409 đồ thị
  /// cũ, chưa có ảnh sơ đồ…).
  graphUnavailable,

  /// Đồ thị có nhưng hiện vật này chưa có điểm đích (chưa neo, khác điểm
  /// tham quan, không còn PUBLISHED).
  destinationUnavailable,

  /// Đang gọi `POST .../navigation/routes`.
  routeLoading,

  /// Có tuyến, vẽ được.
  routeAvailable,

  /// Không có lối đi nối điểm bắt đầu với hiện vật (409 `INDOOR_NO_ROUTE`).
  noRoute,

  /// Điểm bắt đầu không hợp lệ cho đồ thị này (lối vào/node lạ, beacon không
  /// phải mốc của điểm tham quan này…).
  invalidCheckpoint,

  /// 403 `SITE_PASS_REQUIRED` — phải có SitePass ACTIVE của khu.
  sitePassRequired,

  /// 401 — phiên đăng nhập hỏng.
  authRequired,

  /// `planKey`/điểm tham quan của tuyến, đồ thị và sơ đồ không khớp nhau —
  /// KHÔNG vẽ, mời tải lại.
  planMismatch,

  /// Mất mạng, timeout hoặc lỗi máy chủ 5xx khác — thử lại được.
  networkError,
}

/// Bộ tải sơ đồ điểm tham quan — mặc định `GET /attractions/:id/map`.
typedef AttractionMapLoader = Future<AttractionMap> Function(String id);

/// Điều phối một phiên chỉ đường: tải sơ đồ + đồ thị, tính tuyến theo điểm
/// bắt đầu khách chọn, dịch lỗi backend thành [NavigationStatus].
///
/// KHÔNG có tìm đường dự phòng ở app: tuyến duy nhất được vẽ là tuyến backend
/// trả về, và chỉ khi [canDrawRoute].
class NavigationController extends ChangeNotifier {
  NavigationController({
    required this.attractionId,
    required this.artifactId,
    String? tourismAreaId,
    NavigationRepository? repository,
    AttractionMapLoader? mapLoader,
  }) : _fallbackAreaId = tourismAreaId,
       _repo = repository ?? NavigationRepository.instance,
       _loadMap =
           mapLoader ?? ArtifactRepository.instance.fetchAttractionMap;

  final String attractionId;

  /// Đích luôn là hiện vật này.
  final String artifactId;

  final String? _fallbackAreaId;
  final NavigationRepository _repo;
  final AttractionMapLoader _loadMap;

  NavigationStatus _status = NavigationStatus.idle;
  AttractionMap? _map;
  NavigationGraph? _graph;
  NavigationRoute? _route;
  NavigationStart? _start;
  NavigationStart? _lastRequestedStart;
  String? _errorCode;
  bool _lastWasRoute = false;
  int _generation = 0;

  NavigationStatus get status => _status;
  AttractionMap? get map => _map;
  NavigationGraph? get graph => _graph;
  NavigationRoute? get route => _route;

  /// Điểm bắt đầu của [route] hiện tại.
  NavigationStart? get start => _start;

  /// `details[0].code` của lỗi gần nhất (hoặc mã nội bộ `APP_*`).
  String? get errorCode => _errorCode;

  bool get isBusy =>
      _status == NavigationStatus.loading ||
      _status == NavigationStatus.routeLoading;

  /// Khu du lịch để mua vé/gửi kèm route: ưu tiên dữ liệu backend (`/map`,
  /// rồi đồ thị), sau cùng mới tới danh mục trên máy.
  String? get tourismAreaId =>
      _map?.attraction.tourismAreaId ?? _graph?.tourismAreaId ?? _fallbackAreaId;

  /// Có thể chọn điểm bắt đầu (đồ thị dùng được và hiện vật đã được neo).
  /// Lỗi khi tính tuyến (mạng, cần vé, phiên hết hạn) vẫn giữ đồ thị nên
  /// vẫn chọn lại được; đồ thị hỏng/lệch sơ đồ/hiện vật chưa neo thì không.
  bool get canPickStart {
    final graph = _graph;
    if (graph == null || isBusy) return false;
    if (graph.destinationOf(artifactId) == null) return false;
    return switch (_status) {
      NavigationStatus.idle ||
      NavigationStatus.planMismatch ||
      NavigationStatus.graphUnavailable ||
      NavigationStatus.destinationUnavailable => false,
      _ => true,
    };
  }

  /// Tuyến hiện tại được phép vẽ lên sơ đồ hiện tại.
  bool get canDrawRoute =>
      _status == NavigationStatus.routeAvailable &&
      routeMatchesPlan(
        route: _route,
        graph: _graph,
        map: _map,
        attractionId: attractionId,
      );

  /// Tuyến chỉ được vẽ khi tuyến, đồ thị và sơ đồ cùng một điểm tham quan
  /// và cùng một `planKey` — lệch là ảnh sơ đồ đã đổi, toạ độ không còn khớp.
  static bool routeMatchesPlan({
    required NavigationRoute? route,
    required NavigationGraph? graph,
    required AttractionMap? map,
    required String attractionId,
  }) {
    if (route == null || graph == null || map == null) return false;
    final mapKey = map.planKey;
    if (mapKey == null) return false;
    final id = attractionId.toLowerCase();
    return route.attractionId.toLowerCase() == id &&
        graph.attractionId.toLowerCase() == id &&
        (map.attraction.id.isEmpty || map.attraction.id.toLowerCase() == id) &&
        route.planKey == graph.planKey &&
        graph.planKey == mapKey &&
        route.graphId == graph.graphId;
  }

  /// Tải (lại) sơ đồ và đồ thị. Xoá tuyến cũ.
  Future<void> load() async {
    final gen = ++_generation;
    _lastWasRoute = false;
    _map = null;
    _graph = null;
    _route = null;
    _start = null;
    _errorCode = null;
    _set(NavigationStatus.loading);

    final AttractionMap map;
    try {
      map = await _loadMap(attractionId);
    } on ApiException catch (e) {
      if (gen != _generation) return;
      _fail(e, routePhase: false);
      return;
    } on Object {
      // Body `/map` sai kiểu — không có sơ đồ đáng tin để vẽ.
      if (gen != _generation) return;
      _errorCode = 'APP_INVALID_MAP_DATA';
      _set(NavigationStatus.graphUnavailable);
      return;
    }
    if (gen != _generation) return;
    _map = map;
    if (map.attraction.floorPlanUrl == null || map.planKey == null) {
      _errorCode = 'APP_NO_PLAN';
      _set(NavigationStatus.graphUnavailable);
      return;
    }

    final NavigationGraph graph;
    try {
      graph = await _repo.fetchGraph(attractionId);
    } on ApiException catch (e) {
      if (gen != _generation) return;
      _graph = null;
      _fail(e, routePhase: false);
      return;
    }
    if (gen != _generation) return;
    _graph = graph;

    if (graph.attractionId.toLowerCase() != attractionId.toLowerCase()) {
      _errorCode = 'APP_ATTRACTION_MISMATCH';
      _set(NavigationStatus.planMismatch);
      return;
    }
    if (graph.planKey != map.planKey) {
      _errorCode = 'APP_PLAN_KEY_MISMATCH';
      _set(NavigationStatus.planMismatch);
      return;
    }
    if (graph.destinationOf(artifactId) == null) {
      _errorCode = 'APP_DESTINATION_NOT_ANCHORED';
      _set(NavigationStatus.destinationUnavailable);
      return;
    }
    _set(NavigationStatus.graphAvailable);
  }

  /// Kiểm tra cục bộ điểm bắt đầu theo đồ thị đang có. Beacon phải là mốc
  /// của CHÍNH đồ thị này — beacon của điểm tham quan khác bị loại ngay, không
  /// gửi lên backend.
  bool isValidStart(NavigationStart start) {
    final graph = _graph;
    if (graph == null) return false;
    return switch (start.type) {
      NavigationStartType.entrance => graph.entryNodeIds.contains(start.id),
      NavigationStartType.node => graph.node(start.id) != null,
      NavigationStartType.beacon => graph.checkpointOf(start.id) != null,
    };
  }

  /// Tính tuyến từ [start] tới hiện vật.
  Future<void> requestRoute(NavigationStart start) async {
    final graph = _graph;
    // Chỉ khi đồ thị dùng được và hiện vật đã neo (xem [canPickStart]).
    if (graph == null || !canPickStart) return;
    final gen = ++_generation;
    _lastWasRoute = true;
    _lastRequestedStart = start;
    _errorCode = null;
    if (!isValidStart(start)) {
      _route = null;
      _errorCode = 'APP_START_NOT_IN_GRAPH';
      _set(NavigationStatus.invalidCheckpoint);
      return;
    }
    final areaId = tourismAreaId;
    if (areaId == null) {
      _errorCode = 'APP_AREA_UNKNOWN';
      _set(NavigationStatus.graphUnavailable);
      return;
    }
    _route = null;
    _set(NavigationStatus.routeLoading);

    final NavigationRoute route;
    try {
      route = await _repo.fetchRoute(
        attractionId,
        tourismAreaId: areaId,
        destinationArtifactId: artifactId,
        start: start.type == NavigationStartType.beacon
            ? NavigationStart.beacon(start.id.toLowerCase())
            : start,
      );
    } on ApiException catch (e) {
      if (gen != _generation) return;
      _fail(e, routePhase: true);
      return;
    }
    if (gen != _generation) return;

    if (route.destinationArtifactId.toLowerCase() != artifactId.toLowerCase()) {
      _errorCode = 'APP_DESTINATION_MISMATCH';
      _set(NavigationStatus.planMismatch);
      return;
    }
    _route = route;
    _start = start;
    if (!routeMatchesPlan(
      route: route,
      graph: graph,
      map: _map,
      attractionId: attractionId,
    )) {
      _errorCode = 'APP_PLAN_KEY_MISMATCH';
      _set(NavigationStatus.planMismatch);
      return;
    }
    _set(NavigationStatus.routeAvailable);
  }

  /// Thử lại thao tác vừa hỏng: tính lại tuyến nếu đồ thị vẫn dùng được,
  /// không thì tải lại từ đầu.
  Future<void> retry() {
    final start = _lastRequestedStart;
    final reloadAll = switch (_status) {
      NavigationStatus.planMismatch ||
      NavigationStatus.graphUnavailable ||
      NavigationStatus.destinationUnavailable => true,
      _ => false,
    };
    if (_lastWasRoute && start != null && _graph != null && !reloadAll) {
      return requestRoute(start);
    }
    return load();
  }

  void _fail(ApiException e, {required bool routePhase}) {
    _errorCode = e.detailCode ?? e.code;
    if (routePhase) _route = null;
    _set(statusForError(e, routePhase: routePhase));
  }

  /// Dịch lỗi backend (`details[0].code`) thành trạng thái.
  @visibleForTesting
  static NavigationStatus statusForError(
    ApiException e, {
    required bool routePhase,
  }) {
    if (e.isNetwork) return NavigationStatus.networkError;
    final code = e.detailCode;
    switch (e.statusCode) {
      case 401:
        return NavigationStatus.authRequired;
      case 403:
        if (code == 'SITE_PASS_REQUIRED') {
          return NavigationStatus.sitePassRequired;
        }
        if (code == 'INDOOR_AREA_MISMATCH' && routePhase) {
          return NavigationStatus.destinationUnavailable;
        }
        return NavigationStatus.graphUnavailable;
      case 400:
        return code == 'INDOOR_INVALID_START'
            ? NavigationStatus.invalidCheckpoint
            : NavigationStatus.graphUnavailable;
      case 404:
        return switch (code) {
          'INDOOR_DESTINATION_UNAVAILABLE' =>
            NavigationStatus.destinationUnavailable,
          'INDOOR_CHECKPOINT_UNAVAILABLE' ||
          'INDOOR_INVALID_START' => NavigationStatus.invalidCheckpoint,
          _ => NavigationStatus.graphUnavailable,
        };
      case 409:
        return switch (code) {
          'INDOOR_NO_ROUTE' => NavigationStatus.noRoute,
          'INDOOR_DESTINATION_ANCHOR_MISSING' ||
          'INDOOR_CROSS_ATTRACTION_UNSUPPORTED' =>
            NavigationStatus.destinationUnavailable,
          'INDOOR_GRAPH_STALE' || 'INDOOR_PLAN_VERSION_MISMATCH' =>
            routePhase
                ? NavigationStatus.planMismatch
                : NavigationStatus.graphUnavailable,
          _ => NavigationStatus.graphUnavailable,
        };
      case 503:
        return NavigationStatus.graphUnavailable;
    }
    final status = e.statusCode;
    if (status != null && status >= 500) return NavigationStatus.networkError;
    return NavigationStatus.graphUnavailable;
  }

  void _set(NavigationStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
