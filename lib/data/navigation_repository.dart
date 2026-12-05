import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'navigation_models.dart';

/// Gọi hai endpoint chỉ đường trong nhà của Visitor API (cần đăng nhập
/// `USER` và SitePass ACTIVE của khu du lịch — backend tự kiểm).
///
/// Lỗi HTTP đi ra nguyên dạng [ApiException] (kèm `detailCode` từ
/// `details[0].code`) để [NavigationController] dịch thành trạng thái. Dữ liệu
/// 200 sai định dạng thì ném [ApiException] với `detailCode`
/// [invalidDataCode] — không bao giờ trả về một đồ thị/tuyến đoán mò.
class NavigationRepository {
  NavigationRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static NavigationRepository instance = NavigationRepository();

  /// Mã nội bộ của app khi backend trả 200 nhưng body không parse được.
  static const String invalidDataCode = 'APP_INVALID_NAVIGATION_DATA';

  final ApiClient _api;

  Future<NavigationGraph> fetchGraph(String attractionId) async {
    final data = await _api.get(
      '/attractions/${Uri.encodeComponent(attractionId)}/navigation',
    );
    try {
      return NavigationGraph.fromJson(data);
    } on NavigationFormatException {
      throw ApiException(
        appStrings.invalidServerData,
        detailCode: invalidDataCode,
      );
    }
  }

  Future<NavigationRoute> fetchRoute(
    String attractionId, {
    required String tourismAreaId,
    required String destinationArtifactId,
    required NavigationStart start,
  }) async {
    final data = await _api.post(
      '/attractions/${Uri.encodeComponent(attractionId)}/navigation/routes',
      body: {
        'tourismAreaId': tourismAreaId,
        'destinationArtifactId': destinationArtifactId,
        'start': start.toJson(),
      },
    );
    try {
      return NavigationRoute.fromJson(data);
    } on NavigationFormatException {
      throw ApiException(
        appStrings.invalidServerData,
        detailCode: invalidDataCode,
      );
    }
  }
}
