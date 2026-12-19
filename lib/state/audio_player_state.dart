import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../data/artifact_repository.dart';
import '../data/mock_data.dart';
import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'auth_state.dart';

/// Trạng thái phát thuyết minh dùng chung toàn app.
///
/// Phát file thật do admin tải lên (`artifact.audioUrl`). Trước đây đây là một
/// [Timer] chỉ đẩy thanh tiến trình chạy — nhìn như đang phát nhưng không có
/// tiếng nào, nên audio tải lên từ web admin không bao giờ nghe được.
///
/// Giữ nguyên giao diện cũ (`progress` 0..1, `isPlaying`, `seek`…) để mini
/// player và màn hình thuyết minh không phải viết lại.
class AudioPlayerController extends ChangeNotifier {
  AudioPlayerController({AudioPlayer? player})
      // Không qua proxy HTTP cục bộ (mặc định của just_audio khi có header):
      // ExoPlayer/AVPlayer tự gửi `Authorization` cho media được bảo vệ —
      // token không đi qua cổng localhost cleartext, bản release không cần
      // mở cleartext.
      : _player = player ?? AudioPlayer(useProxyForRequestHeaders: false) {
    _catalog.addListener(_syncCatalog);
    _sub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        // Đang nghe theo danh sách thì sang bài kế như app nhạc; hết danh sách
        // (hoặc nghe lẻ một hiện vật) thì quay về đầu và dừng như cũ.
        if (hasNext) {
          next();
        } else {
          _player.pause();
          _player.seek(Duration.zero);
        }
      }
      notifyListeners();
    });
    _posSub = _player.positionStream.listen((_) => notifyListeners());
    _durSub = _player.durationStream.listen((_) => notifyListeners());
  }

  static AudioPlayerController? _instance;

  /// Tạo trễ: dựng [AudioPlayer] là đụng platform channel, mà widget test nạp
  /// class này trước khi binding sẵn sàng thì nổ ngay lúc load file.
  static AudioPlayerController get instance =>
      _instance ??= AudioPlayerController();

  /// Cắm player giả cho test — không có seam này thì mọi test chạm tới màn
  /// thuyết minh đều phải có thiết bị thật.
  @visibleForTesting
  static set instance(AudioPlayerController controller) =>
      _instance = controller;

  final _catalog = ArtifactRepository.instance;
  final AudioPlayer _player;
  StreamSubscription<PlayerState>? _sub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;

  Artifact? artifact;

  /// Danh sách đang nghe lần lượt (tab Danh sách nghe). Rỗng = nghe lẻ một
  /// hiện vật, hết bài thì dừng.
  List<Artifact> queue = const [];

  int get _queueIndex =>
      queue.indexWhere((a) => a.id == artifact?.id);

  bool get hasNext {
    final i = _queueIndex;
    return i >= 0 && i < queue.length - 1;
  }

  bool get hasPrevious => _queueIndex > 0;

  /// Đang tải file về trước khi phát được.
  bool isLoading = false;

  /// Lời báo lỗi khi không mở được file (mất mạng, file hỏng, ATS chặn).
  String? error;

  bool get isPlaying => _player.playing;

  /// Độ dài thật của bản thu hoặc độ dài backend gửi trước khi nạp xong.
  Duration get duration => _player.duration ?? _fallbackDuration;

  Duration _fallbackDuration = Duration.zero;
  bool _isIntroduction = false;
  bool get isIntroduction => _isIntroduction;

  Duration get position => _player.position;

  double get progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// Khách tắt tiếng — audio vẫn chạy tiến trình, chỉ không phát ra loa.
  /// Giữ qua các lần phát nên tắt một lần là các hiện vật sau cũng im.
  bool isMuted = false;

  void toggleMute() {
    isMuted = !isMuted;
    _player.setVolume(isMuted ? 0 : 1);
    notifyListeners();
  }

  static const speedOptions = <double>[0.75, 1.0, 1.25, 1.5];

  double speed = 1.0;

  /// Bấm nút tốc độ là nhảy sang mức kế tiếp rồi quay vòng.
  void cycleSpeed() {
    final next = (speedOptions.indexOf(speed) + 1) % speedOptions.length;
    speed = speedOptions[next];
    _player.setSpeed(speed);
    notifyListeners();
  }

  /// Nghe lần lượt [items] bắt đầu từ bài thứ [index]. Bỏ sẵn các hiện vật
  /// chưa có bản thu để tự chuyển bài không vấp vào bài câm.
  Future<void> playQueue(List<Artifact> items, int index) {
    final start = items[index];
    queue = [
      for (final a in items)
        if (a.hasAudio) a,
    ];
    return play(start);
  }

  Future<void> next() async {
    final i = _queueIndex;
    if (i < 0 || i >= queue.length - 1) return;
    await play(queue[i + 1]);
  }

  /// Giống nút lùi của app nhạc: đã nghe quá vài giây thì về đầu bài, mới
  /// bắt đầu thì lùi hẳn về bài trước.
  Future<void> previous() async {
    final i = _queueIndex;
    if (i <= 0 || position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      notifyListeners();
      return;
    }
    await play(queue[i - 1]);
  }

  /// URL của file đang nạp trong player — để biết bản thu của hiện vật đã đổi.
  String? _loadedUrl;
  int _playRequest = 0;

  /// Mở bản thu của [next] rồi phát. Cùng hiện vật **và cùng file** thì phát
  /// tiếp chứ không tải lại từ đầu.
  Future<void> play(Artifact next) => _play(
        next,
        next.audioUrl,
        parseDuration(next.audioDuration),
      );

  Future<void> playIntroduction(
    Artifact next,
    String url, {
    Duration? duration,
  }) => _play(next, url, duration ?? Duration.zero, introduction: true);

  Future<void> _play(
    Artifact next,
    String? url,
    Duration duration, {
    bool introduction = false,
  }) async {
    // Mở một hiện vật ngoài danh sách (trang chi tiết, beacon) = thôi nghe
    // theo danh sách, khỏi hết bài lại nhảy sang bài của danh sách cũ.
    if (introduction || !queue.any((a) => a.id == next.id)) queue = const [];
    // So cả URL: admin thay bản thu (vd. tạo bằng giọng máy) rồi khách kéo
    // xuống làm mới thì id giữ nguyên mà file đã khác — trước đây player cứ
    // phát lại file cũ (đã bị xoá) hoặc giữ lỗi cũ và im lặng tới khi kill app.
    // Lần trước lỗi thì cũng nạp lại, để lần bấm sau là một lần thử mới.
    if (artifact?.id == next.id &&
        _isIntroduction == introduction &&
        _player.audioSource != null &&
        _loadedUrl == url &&
        url != null &&
        error == null) {
      artifact = next;
      await _player.play();
      notifyListeners();
      return;
    }

    final request = ++_playRequest;
    artifact = next;
    _isIntroduction = introduction;
    _fallbackDuration = duration;
    error = null;
    _loadedUrl = null;

    if (url == null || url.isEmpty) {
      // Không có file thì dừng hẳn — thà nói "chưa có thuyết minh" còn hơn
      // chạy một thanh tiến trình rỗng như bản demo cũ.
      error = appStrings.audioNoRecording;
      isLoading = false;
      await _player.stop();
      if (request != _playRequest) return;
      notifyListeners();
      unawaited(_explainMissingAudio(next, request));
      return;
    }

    isLoading = true;
    notifyListeners();
    try {
      await _load(url, request);
    } catch (_) {
      if (request != _playRequest) return;
      // RELEASE-BE-02: audio được bảo vệ — hỏi backend vì sao. Token cũ (backend
      // vẫn cho 200/206) thì nạp lại một lần với token mới.
      final status = await _explainFailure(url);
      if (request != _playRequest) return;
      if (status == 200 || status == 206) {
        try {
          await _load(url, request);
          return;
        } catch (_) {}
      }
      if (request != _playRequest) return;
      isLoading = false;
      error = switch (status) {
        401 => appStrings.error401,
        403 => appStrings.error403,
        _ => appStrings.audioPlayFailed,
      };
      notifyListeners();
    }
  }

  /// FE-R01-M4: backend ẩn `audioUrl` khi khách chưa có SitePass — nói "cần vé"
  /// thay vì "chưa có bản thuyết minh". Chỉ hỏi khi đã đăng nhập (khách chưa
  /// đăng nhập vốn được mời đăng nhập để nghe).
  Future<void> _explainMissingAudio(Artifact next, int request) async {
    if (!AuthController.instance.isLoggedIn) return;
    final locked = await ArtifactRepository.instance.isContentLocked(next.id);
    if (!locked || request != _playRequest) return;
    error = appStrings.audioSitePassRequired;
    notifyListeners();
  }

  Future<void> _load(String url, int request) async {
    final headers = await ApiClient.instance.mediaHeaders(url);
    if (request != _playRequest) return;
    await _player.setUrl(
      url,
      headers: headers.isEmpty ? null : headers,
    );
    if (request != _playRequest) return;
    await _player.setSpeed(speed);
    await _player.setVolume(isMuted ? 0 : 1);
    if (request != _playRequest) return;
    _loadedUrl = url;
    isLoading = false;
    notifyListeners();
    await _player.play();
  }

  /// Mã HTTP backend trả cho [url] (chỉ media được bảo vệ và đang có phiên);
  /// `null` khi không hỏi được.
  Future<int?> _explainFailure(String url) async {
    final api = ApiClient.instance;
    if (!api.isProtectedMediaUrl(url)) return null;
    return api.probeMedia(url);
  }

  void togglePlay() {
    if (artifact == null || error != null) return;
    if (_player.playing) {
      _player.pause();
    } else {
      _player.play();
    }
    notifyListeners();
  }

  /// [value] là tỉ lệ 0..1 để khớp với thanh trượt của màn hình.
  void seek(double value) {
    final total = duration;
    if (total <= Duration.zero) return;
    final clamped = value.clamp(0.0, 1.0);
    unawaited(_seekTo(total * clamped));
    notifyListeners();
  }

  /// Tua tới [target]. Audio được bảo vệ mà access token sắp hết hạn (15 phút)
  /// thì nạp lại nguồn với token mới ngay tại vị trí đó — header gắn lúc nạp,
  /// request Range của lần tua dùng token cũ sẽ bị 401.
  Future<void> _seekTo(Duration target) async {
    final url = _loadedUrl;
    final api = ApiClient.instance;
    if (url == null ||
        !api.isProtectedMediaUrl(url) ||
        !api.accessTokenExpiresSoon) {
      await _player.seek(target);
      return;
    }
    final wasPlaying = _player.playing;
    final request = _playRequest;
    try {
      final headers = await api.mediaHeaders(url);
      if (request != _playRequest) return;
      await _player.setUrl(
        url,
        headers: headers.isEmpty ? null : headers,
        initialPosition: target,
      );
      if (request == _playRequest && wasPlaying) await _player.play();
    } catch (_) {
      if (request != _playRequest) return;
      error = appStrings.audioPlayFailed;
    }
    notifyListeners();
  }

  // Chỉ đồng bộ từ danh mục đã tải xong. Lỗi mạng không phải là gỡ hiện vật.
  void _syncCatalog() {
    final current = artifact;
    if (current == null ||
        (_catalog.status != ArtifactLoadStatus.success &&
            _catalog.status != ArtifactLoadStatus.empty)) {
      return;
    }
    final latest = _catalog.tryById(current.id);
    if (latest == null || (!_isIntroduction && current.audioUrl != latest.audioUrl)) {
      close();
      return;
    }
    artifact = latest;
    if (queue.isNotEmpty) {
      final byId = {for (final item in _catalog.artifacts) item.id: item};
      queue = [
        for (final old in queue)
          if (byId[old.id] case final item? when item.hasAudio) item,
      ];
    }
    notifyListeners();
  }

  /// Đăng xuất / hết phiên: audio của tài khoản cũ không được phát tiếp cho
  /// người sau (RELEASE-BE-02). Không dựng player nếu chưa từng dùng.
  static void stopForSessionChange() => _instance?.close();

  void close() {
    _playRequest++;
    _player.stop();
    _loadedUrl = null;
    _isIntroduction = false;
    _fallbackDuration = Duration.zero;
    artifact = null;
    queue = const [];
    error = null;
    isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _catalog.removeListener(_syncCatalog);
    _sub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}

/// Đổi chuỗi "mm:ss" (hoặc "hh:mm:ss") của backend thành [Duration].
Duration parseDuration(String value) {
  final parts = value.split(':');
  if (parts.length < 2) return Duration.zero;
  final numbers = parts.map((p) => int.tryParse(p.trim()) ?? 0).toList();
  if (numbers.length == 2) {
    return Duration(minutes: numbers[0], seconds: numbers[1]);
  }
  return Duration(
    hours: numbers[0],
    minutes: numbers[1],
    seconds: numbers[2],
  );
}
