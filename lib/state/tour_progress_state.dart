import 'dart:async';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/artifact_repository.dart';
import '../data/ticket_repository.dart' show formatVietnamYmd;
import '../data/tour_progress_repository.dart';
import '../services/api_client.dart';
import '../services/token_store.dart';
import 'auth_state.dart';
import 'language_state.dart';

/// Quản lý tiến độ tham quan điểm nổi bật (M1), tập `seenToday` cho luồng
/// quét lần đầu / quét lại (M3) và công tắc "Tự phát thuyết minh" (M4).
///
/// Theo hợp đồng THAM-QUAN-API v1 (BR-TOUR-01 → BR-TOUR-08):
/// - `seenToday` = `visitedArtifactIds` từ server ∪ các hiện vật app đã báo
///   trong ngày, lưu cục bộ gắn với ngày giờ VN (`Asia/Ho_Chi_Minh`) và
///   `userId`, tự xóa khi sang ngày mới, đổi tài khoản hoặc đăng xuất.
/// - Gộp các lần gọi lại `GET /visits/progress` trong cửa sổ [coalesceWindow]
///   (3 giây) thành một request.
/// - Tự gọi lại khi app trở lại foreground (`AppLifecycleState.resumed`).
class TourProgressController extends ChangeNotifier
    with WidgetsBindingObserver {
  TourProgressController._();

  static final TourProgressController instance = TourProgressController._();

  /// Cửa sổ gộp các lần gọi lại `GET /visits/progress` (M1: 3 giây).
  static const Duration coalesceWindow = Duration(seconds: 3);

  static const String _seenDateKey = 'tour.seen_today.date_v1';
  static const String _seenUserKey = 'tour.seen_today.user_v1';
  static const String _seenIdsKey = 'tour.seen_today.ids_v1';
  static const String _autoplayKey = 'tour.autoplay_audio_v1';

  TourProgressRepository? _repositoryOverride;
  DateTime Function() _clock = DateTime.now;

  TourProgress? _progress;
  final Set<String> _serverVisitedIds = <String>{};
  final Set<String> _localSeenIds = <String>{};

  /// Bản đọc từ SharedPreferences khi app mới mở mà phiên đăng nhập chưa kịp
  /// khôi phục xong; khớp đúng `userId` + ngày VN thì nạp lại, lệch thì xóa.
  String? _pendingStoredDate;
  String? _pendingStoredUserId;
  Set<String> _pendingStoredIds = const <String>{};

  String? _activeUserId;
  String? _activeDate;
  String? _lastLanguage;
  bool _autoplayEnabled = true;
  bool _loaded = false;
  bool _observerAttached = false;
  bool _languageAttached = false;
  AuthController? _observedAuth;

  DateTime? _lastFetchAt;
  bool _microtaskScheduled = false;
  Timer? _coalesceTimer;
  int _fetchEpoch = 0;

  TourProgressRepository get _repo =>
      _repositoryOverride ?? TourProgressRepository.instance;

  /// Kết quả `GET /visits/progress` gần nhất của tài khoản hiện tại trong ngày.
  TourProgress? get progress {
    _syncScope(notify: false);
    return _progress;
  }

  /// Công tắc "Tự phát thuyết minh" (M4), mặc định bật (`true`).
  bool get autoplayEnabled => _autoplayEnabled;

  /// Tập hợp nhất `visitedArtifactIds` từ server ∪ hiện vật đã báo cục bộ hôm nay (M3).
  Set<String> get seenToday {
    _syncScope(notify: false);
    return Set<String>.unmodifiable(<String>{
      ..._serverVisitedIds,
      ..._localSeenIds,
    });
  }

  /// Kiểm tra hiện vật [artifactId] đã nằm trong `seenToday` chưa (M3).
  bool hasSeenToday(String artifactId) {
    _syncScope(notify: false);
    return _serverVisitedIds.contains(artifactId) ||
        _localSeenIds.contains(artifactId);
  }

  /// Nạp dữ liệu cục bộ (`autoplayEnabled` và `seenToday`) lúc khởi động app.
  Future<void> load() async {
    _attachLifecycleAndAuth();
    final prefs = await _tryGetPrefs();
    if (prefs == null) {
      _loaded = true;
      return;
    }
    _autoplayEnabled = prefs.getBool(_autoplayKey) ?? true;

    final storedDate = prefs.getString(_seenDateKey);
    final storedUser = prefs.getString(_seenUserKey);
    final storedIds = prefs.getStringList(_seenIdsKey) ?? const <String>[];
    final todayVn = formatVietnamYmd(_clock());
    final currentUserId = _currentUserId();

    _loaded = true;

    if (storedDate != null && storedDate != todayVn) {
      // Đã sang ngày mới theo giờ VN → xóa dữ liệu ngày cũ.
      _clearPendingStored();
      _localSeenIds.clear();
      _activeDate = todayVn;
      _activeUserId = currentUserId;
      await _removePersistedSeen(prefs);
      notifyListeners();
      return;
    }

    if (currentUserId != null) {
      _activeDate = todayVn;
      _activeUserId = currentUserId;
      _clearPendingStored();
      if (storedDate == todayVn && storedUser == currentUserId) {
        _localSeenIds
          ..clear()
          ..addAll(storedIds);
      } else {
        _localSeenIds.clear();
        if (storedDate != null || storedUser != null || storedIds.isNotEmpty) {
          await _removePersistedSeen(prefs);
        }
      }
      notifyListeners();
      return;
    }

    // Chưa có phiên đăng nhập tại thời điểm load(): giữ tạm bản lưu nếu đúng
    // hôm nay để trường hợp restoreSession() chạy ngay sau đó vẫn khôi phục
    // được chế độ quét lại (T7). Nếu sau đó đăng nhập tài khoản khác thì xóa.
    _activeDate = todayVn;
    _activeUserId = null;
    if (storedDate == todayVn &&
        storedUser != null &&
        storedUser.isNotEmpty &&
        storedIds.isNotEmpty) {
      _pendingStoredDate = storedDate;
      _pendingStoredUserId = storedUser;
      _pendingStoredIds = Set<String>.of(storedIds);
    } else {
      _clearPendingStored();
    }
    notifyListeners();
  }

  /// Bật/tắt công tắc "Tự phát thuyết minh" (M4) và lưu cục bộ.
  Future<void> setAutoplayEnabled(bool enabled) async {
    if (_autoplayEnabled == enabled) return;
    _autoplayEnabled = enabled;
    notifyListeners();
    final prefs = await _tryGetPrefs();
    await prefs?.setBool(_autoplayKey, enabled);
  }

  /// Đánh dấu [artifactId] đã được báo/xem trong ngày hôm nay (M3).
  Future<void> markSeenToday(String artifactId) async {
    if (artifactId.isEmpty) return;
    _syncScope();
    final added = _localSeenIds.add(artifactId);
    if (added) {
      notifyListeners();
    }
    final userId = _currentUserId();
    if (userId != null) {
      final todayVn = formatVietnamYmd(_clock());
      await _persistSeen(date: todayVn, userId: userId, ids: _localSeenIds);
    }
  }

  /// Ghi nhận vừa quét thành công hiện vật [artifactId] (`POST /scans` hoặc
  /// `POST /scans/qr` có `artifactId`) → gọi lại `GET /visits/progress` (gộp 3s).
  /// Lưu ý: không tự thêm vào `seenToday` trước khi màn hình kiểm tra lần đầu
  /// hay quét lại ở `_onScanChanged`.
  void onScanSucceeded({String? artifactId}) {
    if (artifactId == null || artifactId.isEmpty) return;
    requestRefresh();
  }

  /// Khi khách xóa lịch sử tham quan (`DELETE /visits`), tiến độ hôm nay về 0.
  Future<void> onHistoryCleared() async {
    _syncScope();
    _serverVisitedIds.clear();
    _localSeenIds.clear();
    _clearPendingStored();
    final current = _progress;
    if (current != null && current.tourismAreaId != null) {
      _progress = TourProgress(
        tourismAreaId: current.tourismAreaId,
        tourismAreaName: current.tourismAreaName,
        date: current.date,
        highlightTotal: current.highlightTotal,
        highlightVisited: 0,
        highlights: [
          for (final h in current.highlights)
            TourHighlightItem(
              artifactId: h.artifactId,
              name: h.name,
              imageUrl: h.imageUrl,
              attractionId: h.attractionId,
              attractionName: h.attractionName,
              floorId: h.floorId,
              visited: false,
              visitedAt: null,
            ),
        ],
        visitedArtifactIds: const [],
      );
    }
    notifyListeners();
    await _clearPersistedSeenAsync();
    requestRefresh();
  }

  /// `GET /visits/progress` yêu cầu JWT (`@Authorized()`). Trong widget test
  /// gọi `AuthController.setTestSession()` (không cấp token và không gắn
  /// repository giả), không bắn request không token ra HttpClient thật.
  bool get _canFetchProgress =>
      AuthController.instance.isLoggedIn &&
      (_repositoryOverride != null ||
          TourProgressRepository.hasCustomInstance ||
          TokenStore.instance.hasSession);

  /// Yêu cầu tải lại `GET /visits/progress` với cơ chế gộp các lần gọi trong
  /// vòng [coalesceWindow] (3 giây) thành một request.
  void requestRefresh() {
    _attachLifecycleAndAuth();
    _syncScope();
    if (!_canFetchProgress) return;
    if (_microtaskScheduled || _coalesceTimer != null) return;

    final now = _clock();
    final last = _lastFetchAt;
    if (last == null || now.difference(last) >= coalesceWindow) {
      _microtaskScheduled = true;
      scheduleMicrotask(() {
        _microtaskScheduled = false;
        if (!_canFetchProgress) return;
        unawaited(_executeFetch());
      });
      return;
    }

    final elapsed = now.difference(last);
    final remaining = coalesceWindow - elapsed;
    _coalesceTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () {
        _coalesceTimer = null;
        if (!_canFetchProgress) return;
        unawaited(_executeFetch());
      },
    );
  }

  /// Gọi ngay `GET /visits/progress` (bỏ qua hẹn giờ đang chờ).
  Future<void> refreshNow() {
    _attachLifecycleAndAuth();
    _syncScope();
    _cancelTimers();
    if (!_canFetchProgress) return Future.value();
    return _executeFetch();
  }

  Future<void> _executeFetch() async {
    _syncScope();
    final userId = _currentUserId();
    if (userId == null) return;
    final todayVn = formatVietnamYmd(_clock());
    _lastFetchAt = _clock();
    final epoch = ++_fetchEpoch;
    final language =
        ArtifactRepository.instance.language ?? LanguageController.instance.code;
    _lastLanguage = language;

    try {
      final result = await _repo.fetchProgress(language: language);
      // Phiên đăng nhập hoặc ngày đã đổi trong lúc chờ mạng → bỏ kết quả cũ.
      if (epoch != _fetchEpoch) return;
      if (_currentUserId() != userId) return;
      if (formatVietnamYmd(_clock()) != todayVn) return;

      _progress = result;
      _serverVisitedIds
        ..clear()
        ..addAll(result.visitedArtifactIds);
      notifyListeners();
    } on ApiException {
      // Giữ nguyên trạng thái hiện có; không chặn trải nghiệm của khách.
    } catch (_) {
      // Lỗi mạng/ngoại lệ tạm thời: giữ nguyên.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncScope();
      if (AuthController.instance.isLoggedIn) {
        requestRefresh();
      }
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    final hadListeners = hasListeners;
    super.removeListener(listener);
    // Khi màn hình cuối cùng đang nghe bị hủy (vd. kết thúc widget test),
    // dọn timer gộp để không giữ timer treo ngoài vòng đời giao diện.
    if (hadListeners && !hasListeners) {
      _coalesceTimer?.cancel();
      _coalesceTimer = null;
    }
  }

  void _attachLifecycleAndAuth() {
    if (!_observerAttached) {
      try {
        WidgetsBinding.instance.addObserver(this);
        _observerAttached = true;
      } catch (_) {
        // Pure Dart test chưa khởi tạo WidgetsBinding.
      }
    }
    if (!_languageAttached) {
      LanguageController.instance.addListener(_onLanguageChanged);
      _languageAttached = true;
    }
    final currentAuth = AuthController.instance;
    if (!identical(_observedAuth, currentAuth)) {
      _observedAuth?.removeListener(_onAuthChanged);
      _observedAuth = currentAuth..addListener(_onAuthChanged);
    }
  }

  void _onLanguageChanged() {
    final code = LanguageController.instance.code;
    if (code == _lastLanguage) return;
    _lastLanguage = code;
    if (AuthController.instance.isLoggedIn) {
      requestRefresh();
    }
  }

  void _onAuthChanged() {
    final changed = _syncScope();
    if (AuthController.instance.isLoggedIn && changed) {
      requestRefresh();
    }
  }

  /// Đồng bộ phạm vi `(userId, ngày giờ VN)`. Trả `true` nếu tài khoản hoặc
  /// ngày vừa thay đổi.
  bool _syncScope({bool notify = true}) {
    _attachLifecycleAndAuth();
    final todayVn = formatVietnamYmd(_clock());
    final currentUserId = _currentUserId();
    var changed = false;

    // 1. Kiểm tra sang ngày mới (theo Asia/Ho_Chi_Minh).
    if (_activeDate != null && _activeDate != todayVn) {
      _fetchEpoch++;
      _cancelTimers();
      _lastFetchAt = null;
      _progress = null;
      _serverVisitedIds.clear();
      _localSeenIds.clear();
      _clearPendingStored();
      _activeDate = todayVn;
      _activeUserId = currentUserId;
      unawaited(_clearPersistedSeenAsync());
      changed = true;
    }

    // 2. Kiểm tra đăng xuất / đổi tài khoản / mới đăng nhập.
    if (currentUserId == null) {
      if (_activeUserId != null) {
        // Vừa đăng xuất → xóa tiến độ và seenToday.
        _fetchEpoch++;
        _cancelTimers();
        _lastFetchAt = null;
        _progress = null;
        _serverVisitedIds.clear();
        _localSeenIds.clear();
        _clearPendingStored();
        _activeUserId = null;
        _activeDate = todayVn;
        unawaited(_clearPersistedSeenAsync());
        changed = true;
      }
      _activeDate ??= todayVn;
    } else if (_activeUserId != currentUserId) {
      final wasAnotherUser = _activeUserId != null;
      _fetchEpoch++;
      _cancelTimers();
      _lastFetchAt = null;
      _progress = null;
      _serverVisitedIds.clear();
      _localSeenIds.clear();
      _activeUserId = currentUserId;
      _activeDate = todayVn;

      if (!wasAnotherUser &&
          _pendingStoredDate == todayVn &&
          _pendingStoredUserId == currentUserId) {
        _localSeenIds.addAll(_pendingStoredIds);
        _clearPendingStored();
      } else {
        _clearPendingStored();
        if (wasAnotherUser || _loaded) {
          unawaited(_clearPersistedSeenAsync());
        }
      }
      changed = true;
    }

    if (changed && notify) {
      notifyListeners();
    }
    return changed;
  }

  String? _currentUserId() {
    final auth = AuthController.instance;
    if (!auth.isLoggedIn) return null;
    final id = auth.user?.id;
    return id == null || id.isEmpty ? null : id;
  }

  void _clearPendingStored() {
    _pendingStoredDate = null;
    _pendingStoredUserId = null;
    _pendingStoredIds = const <String>{};
  }

  void _cancelTimers() {
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _microtaskScheduled = false;
  }

  Future<SharedPreferences?> _tryGetPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _persistSeen({
    required String date,
    required String userId,
    required Set<String> ids,
  }) async {
    final prefs = await _tryGetPrefs();
    if (prefs == null) return;
    await prefs.setString(_seenDateKey, date);
    await prefs.setString(_seenUserKey, userId);
    await prefs.setStringList(_seenIdsKey, ids.toList());
  }

  Future<void> _clearPersistedSeenAsync() async {
    final prefs = await _tryGetPrefs();
    if (prefs == null) return;
    await _removePersistedSeen(prefs);
  }

  Future<void> _removePersistedSeen(SharedPreferences prefs) async {
    await prefs.remove(_seenDateKey);
    await prefs.remove(_seenUserKey);
    await prefs.remove(_seenIdsKey);
  }

  @visibleForTesting
  set repositoryForTest(TourProgressRepository? repository) =>
      _repositoryOverride = repository;

  @visibleForTesting
  set clockForTest(DateTime Function() clock) => _clock = clock;

  @visibleForTesting
  void resetClockForTest() => _clock = DateTime.now;

  /// Đặt sẵn tiến độ trong widget test mà không cần đợi vòng mạng.
  @visibleForTesting
  void setProgressForTest(TourProgress? progress) {
    _syncScope();
    _progress = progress;
    _serverVisitedIds
      ..clear()
      ..addAll(progress?.visitedArtifactIds ?? const <String>[]);
    notifyListeners();
  }

  /// Đưa controller về trạng thái sạch giữa các test.
  @visibleForTesting
  void resetForTest() {
    _fetchEpoch++;
    _cancelTimers();
    _observedAuth?.removeListener(_onAuthChanged);
    _observedAuth = null;
    _lastFetchAt = null;
    _repositoryOverride = null;
    _clock = DateTime.now;
    _progress = null;
    _serverVisitedIds.clear();
    _localSeenIds.clear();
    _clearPendingStored();
    _activeUserId = null;
    _activeDate = null;
    _lastLanguage = null;
    _autoplayEnabled = true;
    _loaded = false;
  }
}
