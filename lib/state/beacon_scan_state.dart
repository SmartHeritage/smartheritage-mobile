import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../data/artifact_repository.dart';
import '../data/beacon_repository.dart';
import '../data/mock_data.dart';
import '../data/ticket_repository.dart';
import '../services/api_client.dart';
import '../services/ibeacon_scanner.dart';
import 'auth_state.dart';
import 'tour_progress_state.dart';

/// Trạng thái quét iBeacon dùng chung toàn app.
///
/// Trên iPhone/Android thật, tín hiệu đến từ Bluetooth ([IBeaconScanner]):
/// beacon nghe được → `POST /beacons/resolve` để biết beacon phục vụ hiện vật
/// nào → chọn beacon gần nhất → `POST /scans` để ghi lượt ghé, cập nhật mức
/// đông người và lịch sử tham quan.
///
/// Bộ quét giả vẫn còn cho simulator, cho `flutter test`, và khi build với
/// `--dart-define=BEACON_MOCK=true` để trình diễn không cần beacon.
///
/// Tách khỏi màn hình trang chủ để sidebar bật/tắt được cùng một trạng thái —
/// card trên trang chủ và công tắc trong sidebar luôn khớp nhau.
class BeaconScanController extends ChangeNotifier {
  BeaconScanController._();

  static final BeaconScanController instance = BeaconScanController._();

  /// Beacon bắt được khách sau vài giây kể từ lúc bật quét.
  static const Duration _firstSighting = Duration(seconds: 4);

  /// Beacon thật bắn tín hiệu đều đặn suốt thời gian khách còn đứng trong vùng
  /// sóng, nên mock cũng lặp — có vậy phần chống báo trùng mới được chạy thật.
  static const Duration _rangingInterval = Duration(seconds: 2);

  /// Đứt tín hiệu lâu hơn chừng này thì coi như khách đã rời khỏi hiện vật.
  /// Để rộng tay vì sóng BLE chập chờn: người vẫn đứng yên mà mất vài nhịp
  /// ranging là chuyện thường.
  static const Duration awayThreshold = Duration(seconds: 60);

  /// Còn đứng trong vùng beacon thì cứ chừng này lại báo backend một lần — đủ
  /// dày để máy không rơi khỏi cửa sổ "đang có mặt" 5 phút của mức đông người,
  /// mà không dội một request theo mỗi nhịp ranging 2 giây.
  static const Duration presenceInterval = Duration(seconds: 60);

  /// Rời đi rồi quay lại vẫn phải cách lần báo trước chừng này mới báo tiếp.
  /// Chặn khách đứng ngay ranh giới vùng sóng: tín hiệu vào/ra liên tục thì
  /// riêng [awayThreshold] không đủ để im.
  static const Duration repeatCooldown = Duration(minutes: 5);

  /// Khách chọn "Để sau" ở hộp thoại kích hoạt vé qua beacon cổng thì không hỏi
  /// lại trong 10 phút (mục 4.1 task FE-VE-01).
  static const Duration activationSnoozeDuration = Duration(minutes: 10);

  /// Kích hoạt qua beacon cổng lỗi (mất mạng, BEACON_INVALID…): chờ chừng này mới
  /// hỏi lại, để hộp thoại không bật lại ở mỗi nhịp quét ~1 giây.
  static const Duration activationRetryDelay = Duration(minutes: 1);

  /// Beacon phục vụ từ hai hiện vật trở lên thì khách tự chọn — app KHÔNG tự
  /// chọn hiện vật nào (mặc định từ 2026-12-02, theo [AppConfig.homeV2]). Chỉ
  /// bản V1 cũ (`--dart-define=HOME_V2=false`) còn tự chọn hiện vật có thuyết
  /// minh. Gán được trong test.
  @visibleForTesting
  static bool askToChoose = AppConfig.homeV2;

  /// Báo "cần mua vé" khi beacon gần nhất thuộc địa điểm bán vé mà tài khoản
  /// chưa có vé (2026-11-30) — mặc định bật cùng [AppConfig.homeV2]; V1 cũ giữ
  /// im như beacon lạ. Gán được trong test.
  @visibleForTesting
  static bool detectTicketRequired = AppConfig.homeV2;

  bool _isScanning = false;
  Artifact? _detected;

  /// Beacon backend giấu vì chưa có vé (`/beacons/lookup` 403, hoặc
  /// `POST /scans` 403 khi vé hết hạn/bị huỷ sau lần resolve đầu phiên), beacon
  /// đã báo trong phiên quét này, và cờ chờ màn hình mở sheet "cần mua vé".
  final Set<BeaconIdentity> _needsTicket = {};
  final Set<BeaconIdentity> _ticketAnnounced = {};
  bool _ticketRequired = false;
  String? _ticketArtifactId;
  List<Artifact> _detectedChoices = const [];

  /// Danh sách vé `NOT_ACTIVATED` của hôm nay kèm `entrance-beacons` của từng
  /// địa điểm để tự động mời kích hoạt khi khách đi qua cổng (FE-VE-01 mục 4.1).
  List<_EntranceActivationTarget> _entranceTargets = const [];
  bool _entranceWatchLoaded = false;
  Future<void>? _entranceWatchLoading;
  PendingTicketActivation? _pendingActivation;
  String? _activationPromptingPassId;
  final Map<String, DateTime> _activationSnoozedUntil = {};

  /// Nguồn của lượt quét gần nhất (`beacon`/`manual`) — lượt ghi lại khi khách
  /// chọn hiện vật phải cùng nguồn với lượt ghé.
  String _lastSource = 'beacon';
  Timer? _timer;

  /// Bộ quét Bluetooth đang chạy; `null` khi tắt hoặc đang dùng bộ quét giả.
  BeaconSource? _source;
  BeaconSource? _sourceOverride;

  /// Lỗi lần bật quét gần nhất (thiếu quyền, Bluetooth tắt…), để giao diện báo.
  String? _startError;

  /// Kết quả resolve của từng beacon đã nghe trong phiên quét — hỏi backend
  /// một lần cho mỗi beacon, không phải mỗi nhịp ranging (khoảng 1 giây).
  final Map<BeaconIdentity, BeaconCandidate> _resolved = {};
  final Set<BeaconIdentity> _resolving = {};

  /// Resolve hỏng (mất mạng) thì nghỉ một lúc mới hỏi lại, tránh dội backend
  /// mỗi giây.
  DateTime? _resolveRetryAt;
  static const Duration _resolveBackoff = Duration(seconds: 15);

  /// Lần gần nhất bắt được tín hiệu của từng hiện vật — dùng để biết khách còn
  /// đứng đó hay đã đi chỗ khác.
  final Map<String, DateTime> _lastSeenAt = {};

  /// Lần gần nhất đã bật sheet cho từng hiện vật.
  final Map<String, DateTime> _announcedAt = {};

  /// Lần gần nhất đã gửi `POST /scans` cho từng hiện vật.
  final Map<String, DateTime> _scannedAt = {};

  /// Tăng mỗi lần tắt quét — kết quả `POST /scans` về muộn của phiên quét cũ
  /// không được báo hiện vật hay khoá beacon sang phiên mới.
  int _epoch = 0;

  /// Beacon gần nhất bắt được tín hiệu (đã resolve qua backend) và lúc bắt.
  BeaconCandidate? _zone;
  DateTime? _zoneSeenAt;
  Timer? _zoneExpiryTimer;

  /// Kết quả resolve beacon của phiên quét hiện tại — hỏi backend một lần mỗi
  /// lần bật quét, không phải mỗi nhịp ranging.
  Future<_Sighting?>? _session;

  DateTime Function() _clock = DateTime.now;

  /// Nhịp quét thô cho tính năng khác đăng ký nghe (chỉ đường trong nhà).
  /// Chỉ phát khi có người nghe; không ảnh hưởng gì tới luồng báo hiện vật.
  final StreamController<BeaconSightingBatch> _sightings =
      StreamController<BeaconSightingBatch>.broadcast();

  /// Mọi nhịp quét Bluetooth thật (kể cả nhịp rỗng), kèm id beacon trong
  /// registry của những beacon đã resolve được trong phiên quét. Không có
  /// nhịp nào khi quét tắt, khi dùng bộ quét giả, hay khi Bluetooth/quyền
  /// bị từ chối — bên nghe phải luôn có đường chọn tay.
  Stream<BeaconSightingBatch> get sightings => _sightings.stream;

  bool get isScanning => _isScanning;

  /// Lỗi lần bật quét gần nhất, `null` nếu đang quét bình thường.
  String? get startError => _startError;

  /// Dùng Bluetooth thật trừ khi đang ở simulator/test hoặc bật BEACON_MOCK.
  bool get _useRealScanner =>
      _sourceOverride != null ||
      (!AppConfig.useMockBeacons && IBeaconScanner.isSupported);

  /// Hiện vật beacon vừa phát hiện, đang chờ màn hình mở sheet giới thiệu.
  /// Bên hiển thị phải gọi [consumeDetection] sau khi xử lý.
  Artifact? get detected => _detected;

  /// Các hiện vật của beacon vừa phát hiện khi beacon đó phục vụ từ hai hiện
  /// vật trở lên (chỉ bản V2) — khách chọn trước, app không tự phát. Rỗng thì
  /// cứ theo [detected] như cũ. Xoá cùng [consumeDetection].
  List<Artifact> get detectedChoices => _detectedChoices;

  /// Khách đang đứng cạnh beacon của địa điểm cần vé mà chưa có vé — màn
  /// hình mở sheet mời mua vé rồi gọi [consumeTicketRequired]. Mỗi beacon chỉ
  /// báo một lần mỗi phiên quét để khỏi làm phiền khi khách bấm "Để sau".
  bool get ticketRequired => _ticketRequired;

  /// Hiện vật của lần báo "cần vé" khi app biết nó — backend từ chối lượt ghé
  /// (`POST /scans` 403) của beacon đã resolve ra hiện vật — để mở đúng màn
  /// mua vé của địa điểm chứa hiện vật, như luồng quét QR. `null` khi beacon bị
  /// khoá ngay từ lúc resolve: backend không cho biết nó thuộc địa điểm nào.
  String? get ticketArtifactId => _ticketArtifactId;

  void consumeTicketRequired() {
    _ticketRequired = false;
    _ticketArtifactId = null;
  }

  /// Yêu cầu kích hoạt vé vừa bắt được từ beacon cổng, chờ màn hình mở hộp thoại.
  PendingTicketActivation? get pendingActivation => _pendingActivation;

  void consumePendingActivation() {
    _pendingActivation = null;
  }

  /// Khách bấm "Để sau" trên hộp thoại kích hoạt vé: tạm hoãn hỏi lại 10 phút.
  void snoozeActivation(String passId, [Duration? duration]) {
    _activationPromptingPassId = null;
    if (_pendingActivation?.pass.id == passId) _pendingActivation = null;
    _activationSnoozedUntil[passId] = _clock().add(
      duration ?? activationSnoozeDuration,
    );
  }

  /// Giải phóng cờ đang mở hộp thoại khi không kích hoạt được (khách chọn Để sau
  /// hoặc API lỗi). Luôn chờ ít nhất [activationRetryDelay] mới hỏi lại; không
  /// rút ngắn khoảng hoãn 10 phút của "Để sau".
  void releaseActivationPrompt(String passId) {
    if (_activationPromptingPassId == passId) {
      _activationPromptingPassId = null;
    }
    final retryAt = _clock().add(activationRetryDelay);
    final current = _activationSnoozedUntil[passId];
    if (current == null || current.isBefore(retryAt)) {
      _activationSnoozedUntil[passId] = retryAt;
    }
  }

  /// Vé [passId] vừa kích hoạt thành công (qua beacon hoặc nút trên app):
  /// bỏ theo dõi cổng cho vé này và mở khóa các beacon hiện vật ngay lập tức.
  void onPassActivated(String passId) {
    _entranceTargets = _entranceTargets
        .where((t) => t.pass.id != passId)
        .toList();
    _activationSnoozedUntil.remove(passId);
    if (_activationPromptingPassId == passId) {
      _activationPromptingPassId = null;
    }
    if (_pendingActivation?.pass.id == passId) {
      _pendingActivation = null;
    }
    forgetTicketBeacons();
  }

  /// Làm mới danh sách vé `NOT_ACTIVATED` hôm nay và `entrance-beacons` (ví dụ
  /// ngay sau khi khách vừa mua vé mới cho hôm nay).
  Future<void> refreshEntranceWatch() {
    _entranceWatchLoaded = false;
    _entranceWatchLoading = null;
    return _ensureEntranceWatchLoaded();
  }

  /// Vừa mua hoặc kích hoạt vé xong: quên các beacon bị khoá / chưa resolve để
  /// nhịp quét sau hỏi backend lại — giờ chúng resolve ra hiện vật ngay mà
  /// không cần khởi động lại app.
  void forgetTicketBeacons() {
    _resolved.removeWhere((_, candidate) => !candidate.resolved);
    for (final id in _needsTicket) {
      _resolved.remove(id);
    }
    _needsTicket.clear();
    _ticketAnnounced.clear();
    _ticketRequired = false;
    _ticketArtifactId = null;
  }

  /// Vùng beacon khách đang đứng — để bản đồ tô sáng "Bạn đang ở khu vực
  /// Beacon …". Backend không định vị người dùng, nên đây là toàn bộ những gì
  /// app biết về vị trí: tên beacon và các hiện vật nó phục vụ. Mất tín hiệu
  /// quá [awayThreshold] thì coi như đã rời vùng.
  BeaconCandidate? get currentZone {
    final zone = _zone, seenAt = _zoneSeenAt;
    if (zone == null || seenAt == null) return null;
    return _clock().difference(seenAt) < awayThreshold ? zone : null;
  }

  /// Bật quét. Trả về thông báo lỗi để hiện cho khách (thiếu quyền, Bluetooth
  /// tắt…), hoặc `null` khi đã bắt đầu quét.
  Future<String?> startScan() async {
    if (_isScanning) return null;
    _isScanning = true;
    _startError = null;
    _session = null;
    _timer?.cancel();

    if (!_useRealScanner) {
      _timer = Timer(_firstSighting, () {
        _mockSighting();
        _timer = Timer.periodic(_rangingInterval, (_) => _mockSighting());
      });
      notifyListeners();
      return null;
    }

    notifyListeners();
    // Tải vé hôm nay + beacon cổng song song, KHÔNG chờ: mạng chậm hay mất
    // mạng không được chặn quét hiện vật. Tải xong thì nhịp quét sau mới mời
    // kích hoạt (_tryTriggerEntranceActivation đọc _entranceTargets).
    unawaited(_ensureEntranceWatchLoaded().catchError((Object _) {}));
    final source = _sourceOverride ?? IBeaconScanner();
    final error = await source.start(_onHeard);
    if (error != null) {
      _isScanning = false;
      _startError = error;
      notifyListeners();
      return error;
    }
    if (!_isScanning) {
      // Khách đã tắt trong lúc đang chờ cấp quyền.
      await source.stop();
      return null;
    }
    _source = source;
    return null;
  }

  /// Một nhịp quét Bluetooth: chọn beacon gần nhất đã biết hiện vật.
  ///
  /// Backend không chọn hộ khi nghe nhiều beacon cùng lúc — đó là việc của
  /// app. App lấy beacon gần nhất trong phạm vi [AppConfig.beaconMaxMeters];
  /// beacon phục vụ nhiều hiện vật thì ưu tiên hiện vật có thuyết minh.
  Future<void> _onHeard(List<HeardBeacon> heard) async {
    if (!_isScanning) return;
    _publishSightings(heard);
    if (_zone != null && currentZone == null) {
      _clearExpiredZone();
    }
    final near = heard
        .where((h) =>
            h.distanceMeters >= 0 &&
            h.distanceMeters <= AppConfig.beaconMaxMeters)
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    if (near.isEmpty) return;

    if (_tryTriggerEntranceActivation(near)) return;

    await _resolveUnknown(near.map((h) => h.identity));
    if (!_isScanning) return;

    final catalog = ArtifactRepository.instance;
    for (final h in near) {
      // Beacon bị khoá gần hơn mọi beacon mở → khách đang ở khu cần vé.
      if (_needsTicket.contains(h.identity)) {
        // V1 cũ không mời mua vé: bỏ qua như beacon lạ.
        if (!detectTicketRequired) continue;
        _announceTicketRequired(h.identity);
        return;
      }
      final candidate = _resolved[h.identity];
      if (candidate == null || !candidate.resolved) continue;
      final artifacts = [
        for (final id in candidate.artifactIds) ?catalog.tryById(id),
      ];
      if (artifacts.isEmpty) continue;
      final artifact = artifacts.firstWhere(
        (a) => a.hasAudio,
        orElse: () => artifacts.first,
      );
      onBeaconSeen(artifact, beacon: candidate, choices: artifacts);
      return;
    }
  }

  /// Phát nhịp quét thô cho bên nghe [sightings]. Chỉ đọc [_resolved], không
  /// gọi backend và không đổi trạng thái nào của bộ quét.
  void _publishSightings(List<HeardBeacon> heard) {
    if (!_sightings.hasListener) return;
    final ids = <BeaconIdentity, String>{
      for (final h in heard)
        if (_resolved[h.identity] case BeaconCandidate(
          resolved: true,
          beaconId: final String id,
        ))
          h.identity: id,
    };
    _sightings.add(BeaconSightingBatch(
      at: _clock(),
      heard: List.unmodifiable(heard),
      beaconIdOf: Map.unmodifiable(ids),
    ));
  }

  /// Hỏi backend những beacon chưa biết. Beacon backend không nhận ra cũng được
  /// ghi nhớ (`resolved: false`) để không hỏi lại.
  Future<void> _resolveUnknown(Iterable<BeaconIdentity> identities) async {
    final retryAt = _resolveRetryAt;
    if (retryAt != null && _clock().isBefore(retryAt)) return;
    final unknown = [
      for (final id in identities)
        if (!_resolved.containsKey(id) && !_resolving.contains(id)) id,
    ];
    if (unknown.isEmpty) return;
    _resolving.addAll(unknown);
    try {
      final candidates = await BeaconRepository.instance.resolve(unknown);
      // Backend trả đúng thứ tự gửi lên — ghép theo vị trí, không theo chuỗi
      // UUID (hai bên có thể khác hoa/thường).
      for (var i = 0; i < unknown.length && i < candidates.length; i++) {
        _resolved[unknown[i]] = candidates[i];
      }
      _resolveRetryAt = null;
      if (detectTicketRequired) {
        for (var i = 0; i < unknown.length && i < candidates.length; i++) {
          if (candidates[i].resolved) continue;
          // Hỏi một lần mỗi beacon (beacon lạ cũng nhớ trong _resolved).
          try {
            if (await BeaconRepository.instance.requiresTicket(unknown[i])) {
              _needsTicket.add(unknown[i]);
            }
          } on Exception {
            // Mất mạng giữa chừng: coi như beacon lạ, không chặn resolve.
          }
        }
      }
    } on Exception {
      _resolveRetryAt = _clock().add(_resolveBackoff);
    } finally {
      _resolving.removeAll(unknown);
    }
  }

  Future<void> _ensureEntranceWatchLoaded() async {
    if (_entranceWatchLoaded) return;
    if (!AuthController.instance.isLoggedIn) {
      _entranceTargets = const [];
      _entranceWatchLoaded = true;
      return;
    }
    await (_entranceWatchLoading ??= _loadEntranceWatch());
  }

  Future<void> _loadEntranceWatch() async {
    final epoch = _epoch;
    try {
      final repo = TicketRepository.instance;
      final now = _clock();
      final passes = await repo.passes();
      final todayUnactivated = passes
          .where((p) => p.isUnactivatedForToday(now))
          .toList();
      if (todayUnactivated.isEmpty) {
        if (_epoch == epoch) {
          _entranceTargets = const [];
          _entranceWatchLoaded = true;
        }
        return;
      }
      final targets = <_EntranceActivationTarget>[];
      final areaIds = {for (final p in todayUnactivated) p.tourismAreaId};
      final beaconsByArea = <String, EntranceBeaconsResult>{};
      final warningByArea = <String, int>{};

      await Future.wait([
        for (final areaId in areaIds)
          () async {
            try {
              beaconsByArea[areaId] = await repo.getEntranceBeacons(areaId);
            } on Exception {
              // Không tải được beacon cổng thì không chặn luồng quét hiện vật.
            }
            try {
              final dates = await repo.getVisitDates(areaId);
              warningByArea[areaId] = dates.closingWarningMinutes;
            } on Exception {
              warningByArea[areaId] = 30;
            }
          }(),
      ]);

      for (final pass in todayUnactivated) {
        final entrance = beaconsByArea[pass.tourismAreaId];
        if (entrance != null && entrance.beacons.isNotEmpty) {
          targets.add(
            _EntranceActivationTarget(
              pass: pass,
              entrance: entrance,
              closingWarningMinutes: warningByArea[pass.tourismAreaId] ?? 30,
            ),
          );
        }
      }
      if (_epoch == epoch) {
        _entranceTargets = targets;
        _entranceWatchLoaded = true;
      }
    } on Exception {
      if (_epoch == epoch) {
        _entranceTargets = const [];
        _entranceWatchLoaded = true;
      }
    } finally {
      if (_epoch == epoch) _entranceWatchLoading = null;
    }
  }

  /// Nếu một trong các beacon đang nghe gần là beacon cổng của địa điểm mà khách
  /// có vé `NOT_ACTIVATED` hôm nay (và đang trong giờ mở cửa), bật hộp thoại
  /// kích hoạt vé thay vì báo thiếu vé.
  bool _tryTriggerEntranceActivation(List<HeardBeacon> near) {
    if (_entranceTargets.isEmpty) return false;
    final now = _clock();
    for (final h in near) {
      for (final target in _entranceTargets) {
        final pass = target.pass;
        if (!pass.isUnactivatedForToday(now)) continue;
        if (!pass.isWithinOpeningHoursAt(now)) continue;
        if (!target.entrance.matches(h.identity)) continue;

        final snoozedUntil = _activationSnoozedUntil[pass.id];
        if (snoozedUntil != null && now.isBefore(snoozedUntil)) {
          // Đang trong 10 phút "Để sau": không hỏi lại và không báo thiếu vé.
          return true;
        }
        if (_activationPromptingPassId != null || _pendingActivation != null) {
          return true;
        }
        _activationPromptingPassId = pass.id;
        _pendingActivation = PendingTicketActivation(
          pass: pass,
          beacon: h.identity,
          closingWarningMinutes: target.closingWarningMinutes,
        );
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  void _announceTicketRequired(BeaconIdentity id, {String? artifactId}) {
    if (!_ticketAnnounced.add(id)) return;
    _ticketRequired = true;
    _ticketArtifactId = artifactId;
    notifyListeners();
  }

  Future<void> _mockSighting() async {
    if (!_isScanning) return;
    final sighting = await (_session ??= _resolveDemoBeacons());
    if (!_isScanning) return;
    if (sighting != null) {
      onBeaconSeen(sighting.artifact,
          beacon: sighting.beacon,
          source: 'manual',
          choices: sighting.choices);
      return;
    }
    final artifact = _pickArtifact();
    if (artifact == null) return;
    onBeaconSeen(artifact);
  }

  /// Bộ quét giả "nghe" các beacon demo rồi hỏi backend chúng phục vụ hiện vật
  /// nào. Trả `null` khi không gọi được backend hoặc không beacon nào trỏ tới
  /// hiện vật có trong danh mục — bên gọi rơi về cách chọn cũ.
  Future<_Sighting?> _resolveDemoBeacons() async {
    final heard = [
      for (final minor in AppConfig.demoMinors)
        BeaconIdentity(
          proximityUuid: AppConfig.demoProximityUuid,
          major: AppConfig.demoMajor,
          minor: minor,
        ),
    ];
    try {
      final candidates = await BeaconRepository.instance.resolve(heard);
      final catalog = ArtifactRepository.instance;
      final sightings = <_Sighting>[];
      for (final c in candidates.where((c) => c.resolved)) {
        final artifacts = [for (final id in c.artifactIds) ?catalog.tryById(id)];
        for (final artifact in artifacts) {
          sightings.add(_Sighting(artifact, c, artifacts));
        }
      }
      if (sightings.isEmpty) return null;
      // Cùng ưu tiên với bản cũ: hiện vật có thuyết minh trước.
      return sightings.firstWhere(
        (s) => s.artifact.hasAudio,
        orElse: () => sightings.first,
      );
    } on Exception {
      return null;
    }
  }

  /// Một nhịp tín hiệu beacon của [artifact]. Đây là cửa vào duy nhất cho dữ
  /// liệu beacon — bộ quét thật ([_onHeard]) và bộ quét giả đều gọi nó.
  ///
  /// Chỉ đẩy [detected] ở nhịp ĐẦU của một lần ghé: khách đứng nguyên đó thì
  /// mọi nhịp sau đều im, không thì bấm "Để sau" xong hai giây sheet lại bật
  /// lên. Báo lại chỉ khi vừa mất tín hiệu đủ lâu ([awayThreshold] — tức là
  /// khách đã đi khỏi rồi quay lại) vừa cách lần báo trước [repeatCooldown].
  ///
  /// [beacon] là beacon đã phát tín hiệu (đã resolve qua backend) — có thì
  /// lượt ghé được gửi lên backend (`POST /scans`), kèm [artifact] làm hiện
  /// vật được chọn, và vùng beacon đó thành [currentZone]. Như quét QR, hiện
  /// vật chỉ được báo SAU KHI backend nhận lượt ghé mở đầu: backend kiểm vé ở
  /// đây, 403 thì mời mua vé thay vì báo hiện vật ([_reportScan]).
  ///
  /// [choices] là mọi hiện vật beacon đó phục vụ (có trong danh mục). Từ hai
  /// trở lên thì ở V2 [artifact] chỉ làm khoá chống báo trùng: khách tự chọn
  /// qua [detectedChoices], lượt ghé gửi lên chưa kèm hiện vật (backend vẫn
  /// đếm mức đông) và [reportChoice] gửi bổ sung khi khách chọn.
  void onBeaconSeen(
    Artifact artifact, {
    BeaconCandidate? beacon,
    String source = 'beacon',
    List<Artifact> choices = const [],
  }) {
    if (!_isScanning) return;
    // Backend đã từ chối beacon này vì thiếu vé — im tới khi mua vé xong.
    if (beacon != null && _needsTicket.contains(beacon.identity)) return;
    final now = _clock();
    final lastSeen = _lastSeenAt[artifact.id];
    _lastSeenAt[artifact.id] = now;

    final ask = askToChoose && choices.length > 1;
    final announcedAt = _announcedAt[artifact.id];
    final announce =
        announcedAt == null ||
        ((lastSeen == null || now.difference(lastSeen) >= awayThreshold) &&
            now.difference(announcedAt) >= repeatCooldown);

    if (beacon != null) {
      _lastSource = source;
      final zoneChanged = currentZone?.beaconId != beacon.beaconId;
      _zone = beacon;
      _zoneSeenAt = now;
      _scheduleZoneExpiry();
      if (zoneChanged) notifyListeners();
    }
    if (!announce) {
      if (beacon != null) {
        unawaited(
          _reportScan(
            artifact,
            beacon.identity,
            source,
            now,
            withArtifact: !ask,
          ).then((sent) {
            if (sent && !ask) {
              TourProgressController.instance.onScanSucceeded(
                artifactId: artifact.id,
              );
            }
          }),
        );
      }
      return;
    }

    _announcedAt[artifact.id] = now;
    final detectedChoices =
        ask ? List<Artifact>.unmodifiable(choices) : const <Artifact>[];
    if (beacon == null) {
      _setDetected(artifact, detectedChoices);
      return;
    }
    final epoch = _epoch;
    _reportScan(artifact, beacon.identity, source, now,
            withArtifact: !ask, force: true)
        .then((allowed) {
      if (allowed && _isScanning && _epoch == epoch) {
        _setDetected(artifact, detectedChoices);
        if (!ask) {
          TourProgressController.instance.onScanSucceeded(
            artifactId: artifact.id,
          );
        }
      }
    });
  }

  void _setDetected(Artifact artifact, List<Artifact> choices) {
    _detected = artifact;
    _detectedChoices = choices;
    notifyListeners();
  }

  /// Gửi lượt ghé (`POST /scans`). Backend kiểm vé ngay ở route này (như
  /// `POST /scans/qr`): 403 = địa điểm cần vé mà tài khoản chưa có — vé hết hạn
  /// hay bị huỷ sau lần resolve đầu phiên — thì khoá beacon, mời mua vé và trả
  /// `false`. Lỗi khác (mất mạng, 5xx) chỉ mất một dòng thống kê, trả `true`:
  /// lượt resolve đầu phiên đã là lời cho phép của backend, khách vẫn phải
  /// thấy sheet giới thiệu. [force] bỏ qua nhịp giãn [presenceInterval] — lượt
  /// mở đầu một lần ghé luôn phải hỏi backend.
  Future<bool> _reportScan(
    Artifact artifact,
    BeaconIdentity beacon,
    String source,
    DateTime now, {
    bool withArtifact = true,
    bool force = false,
  }) async {
    final last = _scannedAt[artifact.id];
    if (!force && last != null && now.difference(last) < presenceInterval) {
      return true;
    }
    _scannedAt[artifact.id] = now;
    final epoch = _epoch;
    try {
      await BeaconRepository.instance.recordScan(beacon,
          artifactId: withArtifact ? artifact.id : null, source: source);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode != 403) return true;
      if (_isScanning && _epoch == epoch) _lockForTicket(beacon, artifact);
      return false;
    } catch (_) {
      return true;
    }
  }

  /// Backend từ chối lượt ghé vì thiếu vé: không báo hiện vật (không tự phát
  /// thuyết minh), coi beacon như bị khoá tới khi mua vé xong
  /// ([forgetTicketBeacons]) và mời mua vé đúng địa điểm của [artifact].
  void _lockForTicket(BeaconIdentity beacon, Artifact artifact) {
    _needsTicket.add(beacon);
    // Mua vé xong thì hiện vật được báo lại từ đầu, không phải chờ cooldown.
    _announcedAt.remove(artifact.id);
    // V1 cũ không mời mua vé — beacon chỉ im như beacon lạ.
    if (detectTicketRequired) {
      _announceTicketRequired(beacon, artifactId: artifact.id);
    }
  }

  /// Khách vừa chọn [artifact] trong danh sách hiện vật của beacon: gửi một
  /// lượt ghé kèm hiện vật để backend ghi đúng lịch sử tham quan (lượt tự
  /// động lúc phát hiện chưa biết khách xem hiện vật nào).
  void reportChoice(Artifact artifact) {
    final zone = _zone;
    if (!_isScanning || zone == null) return;
    if (!zone.artifactIds.contains(artifact.id)) return;
    BeaconRepository.instance
        .recordScan(zone.identity, artifactId: artifact.id, source: _lastSource)
        .then((_) {
          TourProgressController.instance.onScanSucceeded(
            artifactId: artifact.id,
          );
        })
        .catchError((Object _) {});
  }

  void _scheduleZoneExpiry() {
    _zoneExpiryTimer?.cancel();
    _zoneExpiryTimer = Timer(awayThreshold, _onZoneExpiryTick);
  }

  void _onZoneExpiryTick() {
    _zoneExpiryTimer = null;
    if (!_isScanning || _zone == null || _zoneSeenAt == null) return;
    final elapsed = _clock().difference(_zoneSeenAt!);
    if (elapsed >= awayThreshold) {
      _clearExpiredZone();
    } else {
      _zoneExpiryTimer = Timer(awayThreshold - elapsed, _onZoneExpiryTick);
    }
  }

  void _clearExpiredZone() {
    _zoneExpiryTimer?.cancel();
    _zoneExpiryTimer = null;
    if (_zone == null) return;
    _zone = null;
    _zoneSeenAt = null;
    notifyListeners();
  }

  /// Hiện vật mà beacon mock "phát hiện".
  ///
  /// Ưu tiên hiện vật đã có bản thuyết minh: đây là đường duy nhất trong app
  /// tự động phát audio, nên rơi vào hiện vật chưa có bản thu thì không thử
  /// được luồng đó. Chưa hiện vật nào có audio thì giữ hành vi demo cũ — lấy
  /// hiện vật thứ hai.
  Artifact? _pickArtifact() {
    final all = ArtifactRepository.instance.artifacts;
    if (all.isEmpty) return null;
    for (final artifact in all) {
      if (artifact.hasAudio) return artifact;
    }
    return all.length > 1 ? all[1] : all.first;
  }

  /// Tắt quét là chủ ý của khách nên coi như xong một phiên: bật lại thì hiện
  /// vật ngay cạnh được báo lại từ đầu, không phải chờ hết cooldown.
  void stopScan() {
    _epoch++;
    _timer?.cancel();
    _source?.stop();
    _source = null;
    _resolved.clear();
    _resolving.clear();
    _resolveRetryAt = null;
    _needsTicket.clear();
    _ticketAnnounced.clear();
    _ticketRequired = false;
    _ticketArtifactId = null;
    _entranceTargets = const [];
    _entranceWatchLoaded = false;
    _entranceWatchLoading = null;
    _pendingActivation = null;
    _activationPromptingPassId = null;
    _activationSnoozedUntil.clear();
    _isScanning = false;
    _detected = null;
    _detectedChoices = const [];
    _lastSeenAt.clear();
    _announcedAt.clear();
    _scannedAt.clear();
    _session = null;
    _zoneExpiryTimer?.cancel();
    _zoneExpiryTimer = null;
    _zone = null;
    _zoneSeenAt = null;
    notifyListeners();
  }

  /// Bật/tắt quét. Trả về thông báo lỗi khi bật không được.
  Future<String?> toggle() async {
    if (_isScanning) {
      stopScan();
      return null;
    }
    return startScan();
  }

  /// Xoá hiện vật đã phát hiện mà không notify — tránh vòng lặp rebuild khi
  /// bên gọi đang ở trong chính callback của listener.
  void consumeDetection() {
    _detected = null;
    _detectedChoices = const [];
  }

  /// Đồng hồ giả cho test: mô phỏng "đi khỏi rồi vài phút sau quay lại" mà
  /// không phải chờ thật. `tester.pump` chỉ đẩy thời gian của framework chứ
  /// không đụng tới [DateTime.now].
  @visibleForTesting
  set clockForTest(DateTime Function() clock) => _clock = clock;

  @visibleForTesting
  void resetClockForTest() => _clock = DateTime.now;

  /// Thay Bluetooth bằng nguồn tín hiệu giả trong test; `null` để bỏ.
  @visibleForTesting
  set sourceForTest(BeaconSource? source) => _sourceOverride = source;
}

/// Một nhịp quét Bluetooth thô (xem [BeaconScanController.sightings]).
class BeaconSightingBatch {
  const BeaconSightingBatch({
    required this.at,
    required this.heard,
    required this.beaconIdOf,
  });

  final DateTime at;

  /// Mọi beacon nghe được trong nhịp, chưa lọc khoảng cách.
  final List<HeardBeacon> heard;

  /// Id beacon (registry UUID) của các beacon trong [heard] đã resolve được.
  /// Beacon chưa resolve (lạ, chưa có vé, chưa hỏi xong) không có mặt.
  final Map<BeaconIdentity, String> beaconIdOf;

  /// RSSI theo id beacon — chỉ beacon đã resolve; RSSI có thể `null`.
  Map<String, int?> get rssiByBeaconId => {
    for (final h in heard) ?beaconIdOf[h.identity]: h.rssi,
  };
}

class _Sighting {
  const _Sighting(this.artifact, this.beacon, this.choices);

  final Artifact artifact;
  final BeaconCandidate beacon;

  /// Mọi hiện vật [beacon] phục vụ, gồm cả [artifact].
  final List<Artifact> choices;
}

/// Thông tin yêu cầu kích hoạt vé khi bắt được beacon cổng (FE-VE-01 mục 4.1).
class PendingTicketActivation {
  const PendingTicketActivation({
    required this.pass,
    required this.beacon,
    this.closingWarningMinutes = 30,
  });

  final SitePass pass;
  final BeaconIdentity beacon;
  final int closingWarningMinutes;
}

class _EntranceActivationTarget {
  const _EntranceActivationTarget({
    required this.pass,
    required this.entrance,
    required this.closingWarningMinutes,
  });

  final SitePass pass;
  final EntranceBeaconsResult entrance;
  final int closingWarningMinutes;
}
