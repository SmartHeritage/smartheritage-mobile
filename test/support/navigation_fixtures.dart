import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartheritage/services/api_client.dart';

/// Dữ liệu mẫu cho test chỉ đường trong nhà — đúng hình dạng Visitor API
/// (`navigation.service.ts`), chỉ dùng trong test.
const navBase = 'http://test.local/api/v1';
const navAttr = '0b6a1d6e-1111-4c2e-9a01-0000000000a1';
const navOtherAttr = '0b6a1d6e-1111-4c2e-9a01-0000000000a2';
const navArea = '0b6a1d6e-2222-4c2e-9a01-0000000000b1';
const navFloor = '0b6a1d6e-3333-4c2e-9a01-0000000000c1';
const navGraphId = '0b6a1d6e-4444-4c2e-9a01-0000000000d1';
const navArtifact = '0b6a1d6e-5555-4c2e-9a01-0000000000e1';
const navUnanchoredArtifact = '0b6a1d6e-5555-4c2e-9a01-0000000000e2';
const navBeacon = '0b6a1d6e-6666-4c2e-9a01-0000000000f1';
const navForeignBeacon = '0b6a1d6e-6666-4c2e-9a01-0000000000f9';
const navPlanKey = 'plan-v1.png';

http.Response navJson(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

http.Response navError(int status, String code, [String message = 'x']) =>
    navJson({
      'status': status,
      'message': message,
      'details': [
        {'code': code},
      ],
    }, status);

Map<String, dynamic> navGraphJson({
  String planKey = navPlanKey,
  String attractionId = navAttr,
}) => {
  'graphId': navGraphId,
  'version': 'v3',
  'tourismAreaId': navArea,
  'floorId': navFloor,
  'attractionId': attractionId,
  'planKey': planKey,
  'weightUnit': 'COST',
  'nodes': [
    {'id': 'n-entry', 'x': 0.1, 'y': 0.9},
    {'id': 'n-mid', 'x': 0.5, 'y': 0.5},
    {'id': 'n-dest', 'x': 0.9, 'y': 0.1},
    {'id': 'n-far', 'x': 0.9, 'y': 0.9},
  ],
  'edges': [
    {'fromNodeId': 'n-entry', 'toNodeId': 'n-mid', 'weight': 1},
    {'fromNodeId': 'n-mid', 'toNodeId': 'n-dest', 'weight': 2},
  ],
  'entryNodeIds': ['n-entry'],
  'destinationByArtifactId': {navArtifact: 'n-dest'},
  'checkpointByBeaconId': {navBeacon: 'n-mid'},
};

Map<String, dynamic> navRouteJson({
  String planKey = navPlanKey,
  String attractionId = navAttr,
  List<String> nodeIds = const ['n-entry', 'n-mid', 'n-dest'],
}) {
  const coords = {
    'n-entry': (0.1, 0.9),
    'n-mid': (0.5, 0.5),
    'n-dest': (0.9, 0.1),
    'n-far': (0.9, 0.9),
  };
  return {
    'destinationArtifactId': navArtifact,
    'graphId': navGraphId,
    'graphVersion': 'v3',
    'tourismAreaId': navArea,
    'floorId': navFloor,
    'attractionId': attractionId,
    'coordinateSpace': {'type': 'ATTRACTION_PLAN', 'planKey': planKey},
    'nodes': [
      for (final id in nodeIds)
        {'id': id, 'x': coords[id]!.$1, 'y': coords[id]!.$2},
    ],
    'checkpoints': [
      if (nodeIds.contains('n-mid')) {'beaconId': navBeacon, 'nodeId': 'n-mid'},
    ],
    'totalCost': 3,
    'costUnit': 'COST',
  };
}

Map<String, dynamic> navMapJson({
  String? planKey = navPlanKey,
  String? floorPlanUrl = 'http://test.local/uploads/floorplans/plan-v1.png',
}) => {
  'attraction': {
    'id': navAttr,
    'name': 'Điện Kính Thiên',
    'tourismAreaId': navArea,
    'mapType': 'INDOOR',
    'floorPlanUrl': floorPlanUrl,
  },
  'beacons': [
    {'id': navBeacon, 'name': 'Mốc sảnh', 'attractionId': navAttr,
     'mapX': 0.5, 'mapY': 0.5},
  ],
  'artifacts': [
    {'id': navArtifact, 'name': 'Ấn vàng', 'attractionId': navAttr,
     'mapX': 0.92, 'mapY': 0.08},
  ],
  'planKey': planKey,
};

/// Backend giả: [handler] trả lời từng request; mọi request được ghi lại.
class NavBackend {
  NavBackend(this.handler);

  http.Response Function(http.Request req) handler;
  final requests = <http.Request>[];

  ApiClient api() => ApiClient(
    baseUrl: navBase,
    httpClient: MockClient((req) async {
      requests.add(req);
      return handler(req);
    }),
  );

  List<http.Request> routeCalls() =>
      requests.where((r) => r.url.path.endsWith('/navigation/routes')).toList();

  List<http.Request> graphCalls() =>
      requests.where((r) => r.url.path.endsWith('/navigation')).toList();
}

/// Bộ xử lý mặc định: map + graph + route đều 200.
http.Response Function(http.Request) navHappy({
  Map<String, dynamic>? map,
  Map<String, dynamic>? graph,
  http.Response Function()? route,
}) => (req) {
  final path = req.url.path;
  if (path.endsWith('/$navAttr/map')) return navJson(map ?? navMapJson());
  if (path.endsWith('/$navAttr/navigation')) {
    return navJson(graph ?? navGraphJson());
  }
  if (path.endsWith('/$navAttr/navigation/routes')) {
    return route?.call() ?? navJson(navRouteJson());
  }
  return navJson(const []);
};
