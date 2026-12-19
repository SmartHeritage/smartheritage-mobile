import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'mock_data.dart' show Artifact;

/// Một điểm nổi bật trong phản hồi `GET /visits/progress` (THAM-QUAN-API v1 mục 4.2).
class TourHighlightItem {
  const TourHighlightItem({
    required this.artifactId,
    required this.name,
    this.imageUrl,
    required this.attractionId,
    required this.attractionName,
    this.floorId,
    required this.visited,
    this.visitedAt,
  });

  factory TourHighlightItem.fromJson(Map<String, dynamic> json) {
    final rawVisitedAt = json['visitedAt'];
    return TourHighlightItem(
      artifactId: requireJsonField<String>(json, 'artifactId'),
      name: (json['name'] as String?) ?? '',
      imageUrl: Artifact.resolveMediaUrl(json['imageUrl'] as String?),
      attractionId: (json['attractionId'] as String?) ?? '',
      attractionName: (json['attractionName'] as String?) ?? '',
      floorId: json['floorId'] as String?,
      visited: json['visited'] == true,
      visitedAt: rawVisitedAt is String && rawVisitedAt.isNotEmpty
          ? DateTime.tryParse(rawVisitedAt)
          : null,
    );
  }

  final String artifactId;
  final String name;
  final String? imageUrl;
  final String attractionId;
  final String attractionName;
  final String? floorId;
  final bool visited;
  final DateTime? visitedAt;
}

/// Tiến độ tham quan điểm nổi bật trong ngày của khách (`GET /visits/progress`).
class TourProgress {
  const TourProgress({
    required this.tourismAreaId,
    required this.tourismAreaName,
    required this.date,
    required this.highlightTotal,
    required this.highlightVisited,
    required this.highlights,
    required this.visitedArtifactIds,
  });

  factory TourProgress.fromJson(Map<String, dynamic> json) {
    final rawAreaId = json['tourismAreaId'];
    final tourismAreaId =
        rawAreaId is String && rawAreaId.isNotEmpty ? rawAreaId : null;
    final rawAreaName = json['tourismAreaName'];
    final tourismAreaName =
        rawAreaName is String && rawAreaName.isNotEmpty ? rawAreaName : null;
    final date = (json['date'] as String?) ?? '';
    final highlightTotal = (json['highlightTotal'] as num?)?.toInt() ?? 0;
    final highlightVisited = (json['highlightVisited'] as num?)?.toInt() ?? 0;

    final rawHighlights = json['highlights'];
    if (rawHighlights != null && rawHighlights is! List) {
      throw ApiException(appStrings.invalidServerData);
    }
    final highlights = rawHighlights is List
        ? rawHighlights
              .whereType<Map<String, dynamic>>()
              .map(TourHighlightItem.fromJson)
              .toList()
        : const <TourHighlightItem>[];

    final rawVisitedIds = json['visitedArtifactIds'];
    if (rawVisitedIds != null && rawVisitedIds is! List) {
      throw ApiException(appStrings.invalidServerData);
    }
    final visitedArtifactIds = rawVisitedIds is List
        ? rawVisitedIds.whereType<String>().toList()
        : const <String>[];

    if (tourismAreaId == null) {
      return TourProgress(
        tourismAreaId: null,
        tourismAreaName: null,
        date: date,
        highlightTotal: 0,
        highlightVisited: 0,
        highlights: const [],
        visitedArtifactIds: const [],
      );
    }

    return TourProgress(
      tourismAreaId: tourismAreaId,
      tourismAreaName: tourismAreaName,
      date: date,
      highlightTotal: highlightTotal,
      highlightVisited: highlightVisited,
      highlights: List.unmodifiable(highlights),
      visitedArtifactIds: List.unmodifiable(visitedArtifactIds),
    );
  }

  final String? tourismAreaId;
  final String? tourismAreaName;
  final String date;
  final int highlightTotal;
  final int highlightVisited;
  final List<TourHighlightItem> highlights;
  final List<String> visitedArtifactIds;

  /// M1: Hiện thẻ khi `tourismAreaId != null` và `highlightTotal > 0`.
  bool get isVisible => tourismAreaId != null && highlightTotal > 0;

  /// Đã xem hết mọi điểm nổi bật của địa điểm.
  bool get isCompleted => isVisible && highlightVisited >= highlightTotal;

  /// Tỷ lệ 0.0..1.0 cho thanh tiến độ.
  double get ratio => highlightTotal <= 0
      ? 0
      : (highlightVisited / highlightTotal).clamp(0.0, 1.0);
}

/// Repository gọi `GET /visits/progress` (THAM-QUAN-API v1 mục 4.2).
class TourProgressRepository {
  TourProgressRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static final TourProgressRepository _defaultInstance =
      TourProgressRepository();

  static TourProgressRepository _instance = _defaultInstance;

  static TourProgressRepository get instance => _instance;

  /// `true` khi test đã gán một [TourProgressRepository] giả vào [instance].
  static bool get hasCustomInstance => !identical(_instance, _defaultInstance);

  @visibleForTesting
  static set instance(TourProgressRepository repository) =>
      _instance = repository;

  @visibleForTesting
  static void resetInstanceForTest() => _instance = _defaultInstance;

  final ApiClient _api;

  Future<TourProgress> fetchProgress({
    String? tourismAreaId,
    String? date,
    String? language,
  }) async {
    final query = <String, String>{
      if (tourismAreaId != null && tourismAreaId.isNotEmpty)
        'tourismAreaId': tourismAreaId,
      if (date != null && date.isNotEmpty) 'date': date,
      if (language != null && language.isNotEmpty) 'language': language,
    };
    final data = await _api.get(
      '/visits/progress',
      query: query.isEmpty ? null : query,
    );
    return TourProgress.fromJson(asJsonMap(data));
  }
}
