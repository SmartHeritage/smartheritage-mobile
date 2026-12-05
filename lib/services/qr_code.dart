/// Đọc id hiện vật từ nội dung mã QR.
///
/// Mã QR CRM in ra là `smartheritage://artifact/<id>` (backend
/// `ARTIFACT_QR_PREFIX`, `src/services/artifact-qr.service.ts`). App vẫn nhận
/// thêm các dạng hợp lý khác chứa id hiện vật:
/// - id trần (`3f2a…-…`);
/// - link có đoạn `/artifact/<id>` hoặc `/artifacts/<id>` (vd. link trang hiện
///   vật, deep link `smartheritage://artifact/<id>` hay
///   `smartheritage://artifacts/<id>`);
/// - link có query `artifactId=<id>` hoặc `id=<id>`.
///
/// Trả các ứng viên theo thứ tự ưu tiên; màn quét tra lần lượt trong danh mục
/// hiện vật, nên chuỗi lạ chỉ đơn giản là không khớp gì.
List<String> artifactIdCandidates(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const [];
  final candidates = <String>[];
  void add(String? id) {
    final value = id?.trim();
    if (value != null && value.isNotEmpty && !candidates.contains(value)) {
      candidates.add(value);
    }
  }

  final uri = Uri.tryParse(text);
  if (uri != null && (uri.hasScheme || text.contains('/'))) {
    // `smartheritage://artifact/<id>`: "artifact" là host chứ không nằm
    // trong path. Nhận cả số ít (mã CRM in) lẫn số nhiều (link REST).
    final segments = [if (uri.host.isNotEmpty) uri.host, ...uri.pathSegments];
    for (final name in const ['artifact', 'artifacts']) {
      final i = segments.indexWhere((s) => s.toLowerCase() == name);
      if (i >= 0 && i + 1 < segments.length) add(segments[i + 1]);
    }
    add(uri.queryParameters['artifactId']);
    add(uri.queryParameters['id']);
    for (final m in _uuid.allMatches(text)) {
      add(m.group(0));
    }
  }
  add(text);
  return candidates;
}

/// Id hiện vật để gửi `POST /scans/qr`, `null` khi mã không chứa id hợp lệ.
///
/// Backend chỉ nhận UUID (`RecordQrScanDto.artifactId` là `@IsUUID()`), nên
/// ứng viên không phải UUID coi như mã lạ — không gửi đi để ăn 400.
String? artifactIdFromQr(String raw) {
  for (final id in artifactIdCandidates(raw)) {
    if (_uuidExact.hasMatch(id)) return id.toLowerCase();
  }
  return null;
}

final _uuidExact = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

final _uuid = RegExp(
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
);
