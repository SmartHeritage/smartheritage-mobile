import 'package:flutter_test/flutter_test.dart';

import 'package:smartheritage/services/qr_code.dart';

void main() {
  const id = '3f2a9c1e-5b7d-4e8f-9a0b-1c2d3e4f5a6b';

  test('id trần', () {
    expect(artifactIdCandidates(' $id ').first, id);
  });

  test('link có /artifacts/<id>', () {
    expect(
      artifactIdCandidates('https://smartheritage.vn/artifacts/$id').first,
      id,
    );
  });

  test('deep link smartheritage://artifacts/<id>', () {
    expect(artifactIdCandidates('smartheritage://artifacts/$id').first, id);
  });

  test('query artifactId / id', () {
    expect(artifactIdCandidates('https://x.vn/visit?artifactId=$id').first, id);
    expect(artifactIdCandidates('https://x.vn/a?id=$id').first, id);
  });

  test('chuỗi rỗng thì không có ứng viên', () {
    expect(artifactIdCandidates('   '), isEmpty);
  });

  // Mã CRM in: backend ARTIFACT_QR_PREFIX = 'smartheritage://artifact/'.
  test('deep link số ít smartheritage://artifact/<id> (mã backend in)', () {
    expect(artifactIdCandidates('smartheritage://artifact/$id').first, id);
    expect(artifactIdFromQr('smartheritage://artifact/$id'), id);
  });

  group('artifactIdFromQr', () {
    test('số ít, số nhiều, link web và id trần đều ra cùng id', () {
      for (final raw in [
        'smartheritage://artifact/$id',
        'smartheritage://artifacts/$id',
        'https://smartheritage.vn/artifact/$id',
        'https://smartheritage.vn/artifacts/$id?x=1',
        '  $id  ',
      ]) {
        expect(artifactIdFromQr(raw), id, reason: raw);
      }
    });

    test('id viết hoa được chuẩn hoá về chữ thường', () {
      expect(
        artifactIdFromQr('smartheritage://artifact/${id.toUpperCase()}'),
        id,
      );
    });

    test('không phải UUID thì coi là mã lạ (backend chỉ nhận UUID)', () {
      expect(artifactIdFromQr('smartheritage://artifact/a1'), isNull);
      expect(artifactIdFromQr('https://example.com/promo'), isNull);
      expect(artifactIdFromQr('WIFI:S:museum;T:WPA;P:secret;;'), isNull);
      expect(artifactIdFromQr(''), isNull);
      // UUID thiếu một ký tự.
      expect(artifactIdFromQr(id.substring(1)), isNull);
    });
  });
}
