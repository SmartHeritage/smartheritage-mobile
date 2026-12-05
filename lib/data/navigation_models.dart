/// Dữ liệu chỉ đường trong nhà của Visitor API (smartheritage-BE):
///
/// - `GET  /attractions/:id/navigation`        → [NavigationGraph]
/// - `POST /attractions/:id/navigation/routes` → [NavigationRoute]
///
/// Toạ độ node là tỉ lệ 0..1 trên ảnh sơ đồ của điểm tham quan (cùng hệ với
/// `mapX`/`mapY` của hiện vật), trong không gian `ATTRACTION_PLAN` nhận diện
/// bằng `planKey`. Trọng số cạnh/`totalCost` là đơn vị trừu tượng `COST`,
/// KHÔNG phải mét — app không được đổi ra quãng đường hay thời gian đi.
///
/// Parse chặt: thiếu trường, sai kiểu, toạ độ ngoài 0..1, cạnh trỏ tới node
/// lạ… đều ném [NavigationFormatException] thay vì đoán — vẽ sai tuyến còn
/// tệ hơn không vẽ.
library;

/// Dữ liệu chỉ đường backend trả về không đúng định dạng.
class NavigationFormatException implements Exception {
  const NavigationFormatException(this.field);

  /// Trường hỏng đầu tiên gặp phải (để log/test, không hiện cho khách).
  final String field;

  @override
  String toString() => 'NavigationFormatException($field)';
}

/// Một điểm của đồ thị đi bộ trên sơ đồ.
class NavNode {
  const NavNode({required this.id, required this.x, required this.y});

  final String id;

  /// Tỉ lệ 0..1 theo chiều ngang/dọc ảnh sơ đồ, gốc ở góc trên trái.
  final double x;
  final double y;

  static NavNode parse(Object? raw, String field) {
    final m = _map(raw, field);
    return NavNode(
      id: _string(m['id'], '$field.id'),
      x: _unit(m['x'], '$field.x'),
      y: _unit(m['y'], '$field.y'),
    );
  }
}

/// Một cạnh vô hướng giữa hai node, trọng số đơn vị `COST`.
class NavEdge {
  const NavEdge({
    required this.fromNodeId,
    required this.toNodeId,
    required this.weight,
  });

  final String fromNodeId;
  final String toNodeId;
  final double weight;
}

/// Đồ thị chỉ đường hiện hành của một điểm tham quan.
class NavigationGraph {
  const NavigationGraph({
    required this.graphId,
    required this.version,
    required this.tourismAreaId,
    required this.floorId,
    required this.attractionId,
    required this.planKey,
    required this.nodes,
    required this.edges,
    required this.entryNodeIds,
    required this.destinationByArtifactId,
    required this.checkpointByBeaconId,
  });

  factory NavigationGraph.fromJson(Object? raw) {
    final m = _map(raw, 'graph');
    if (m['weightUnit'] != 'COST') {
      throw const NavigationFormatException('weightUnit');
    }
    final nodes = _list(m['nodes'], 'nodes', min: 1)
        .indexed
        .map((e) => NavNode.parse(e.$2, 'nodes[${e.$1}]'))
        .toList(growable: false);
    final byId = <String, NavNode>{};
    for (final n in nodes) {
      if (byId.containsKey(n.id)) {
        throw NavigationFormatException('nodes duplicate ${n.id}');
      }
      byId[n.id] = n;
    }
    String known(Object? v, String field) {
      final id = _string(v, field);
      if (!byId.containsKey(id)) throw NavigationFormatException(field);
      return id;
    }

    final edges = <NavEdge>[];
    for (final (i, e) in _list(m['edges'], 'edges').indexed) {
      final em = _map(e, 'edges[$i]');
      final from = known(em['fromNodeId'], 'edges[$i].fromNodeId');
      final to = known(em['toNodeId'], 'edges[$i].toNodeId');
      final w = em['weight'];
      if (w is! num || !w.isFinite || w <= 0) {
        throw NavigationFormatException('edges[$i].weight');
      }
      edges.add(NavEdge(fromNodeId: from, toNodeId: to, weight: w.toDouble()));
    }

    final entries = [
      for (final (i, e) in _list(m['entryNodeIds'], 'entryNodeIds').indexed)
        known(e, 'entryNodeIds[$i]'),
    ];

    Map<String, String> anchors(String field) {
      final raw = m[field];
      final am = _map(raw, field);
      return {
        for (final e in am.entries)
          _string(e.key, field).toLowerCase(): known(e.value, '$field.${e.key}'),
      };
    }

    return NavigationGraph(
      graphId: _string(m['graphId'], 'graphId'),
      version: _string(m['version'], 'version'),
      tourismAreaId: _string(m['tourismAreaId'], 'tourismAreaId'),
      floorId: _string(m['floorId'], 'floorId'),
      attractionId: _string(m['attractionId'], 'attractionId'),
      planKey: _string(m['planKey'], 'planKey'),
      nodes: nodes,
      edges: List.unmodifiable(edges),
      entryNodeIds: List.unmodifiable(entries),
      destinationByArtifactId: Map.unmodifiable(
        anchors('destinationByArtifactId'),
      ),
      checkpointByBeaconId: Map.unmodifiable(anchors('checkpointByBeaconId')),
    );
  }

  final String graphId;
  final String version;
  final String tourismAreaId;
  final String floorId;
  final String attractionId;
  final String planKey;
  final List<NavNode> nodes;
  final List<NavEdge> edges;
  final List<String> entryNodeIds;

  /// Khoá là id hiện vật (chữ thường) — chỉ hiện vật PUBLISHED.
  final Map<String, String> destinationByArtifactId;

  /// Khoá là id beacon trong registry (UUID, chữ thường) — chỉ beacon đang
  /// hoạt động, đã VERIFIED, thuộc đúng điểm tham quan này.
  final Map<String, String> checkpointByBeaconId;

  NavNode? node(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Node đích của hiện vật [artifactId], `null` nếu hiện vật chưa được neo.
  String? destinationOf(String artifactId) =>
      destinationByArtifactId[artifactId.toLowerCase()];

  /// Node mốc của beacon [beaconId], `null` nếu beacon không phải mốc của
  /// ĐỒ THỊ NÀY (vd. beacon của điểm tham quan khác).
  String? checkpointOf(String beaconId) =>
      checkpointByBeaconId[beaconId.toLowerCase()];
}

/// Kiểu điểm bắt đầu gửi lên `POST .../navigation/routes`.
enum NavigationStartType {
  entrance('ENTRANCE'),
  node('NODE'),
  beacon('BEACON');

  const NavigationStartType(this.wire);
  final String wire;
}

/// Điểm bắt đầu của một lần tính tuyến. Với [NavigationStartType.beacon],
/// [id] là UUID beacon trong registry (không phải proximity UUID).
class NavigationStart {
  const NavigationStart._(this.type, this.id);

  const NavigationStart.entrance(String nodeId)
    : this._(NavigationStartType.entrance, nodeId);
  const NavigationStart.node(String nodeId)
    : this._(NavigationStartType.node, nodeId);
  const NavigationStart.beacon(String beaconId)
    : this._(NavigationStartType.beacon, beaconId);

  final NavigationStartType type;
  final String id;

  Map<String, dynamic> toJson() => {'type': type.wire, 'id': id};

  @override
  bool operator ==(Object other) =>
      other is NavigationStart && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);
}

/// Một beacon mốc nằm trên tuyến.
class NavCheckpoint {
  const NavCheckpoint({required this.beaconId, required this.nodeId});

  final String beaconId;
  final String nodeId;
}

/// Tuyến ngắn nhất backend tính tới một hiện vật.
class NavigationRoute {
  const NavigationRoute({
    required this.destinationArtifactId,
    required this.graphId,
    required this.graphVersion,
    required this.tourismAreaId,
    required this.floorId,
    required this.attractionId,
    required this.planKey,
    required this.nodes,
    required this.checkpoints,
    required this.totalCost,
    required this.costUnit,
  });

  factory NavigationRoute.fromJson(Object? raw) {
    final m = _map(raw, 'route');
    final space = _map(m['coordinateSpace'], 'coordinateSpace');
    if (space['type'] != 'ATTRACTION_PLAN') {
      throw const NavigationFormatException('coordinateSpace.type');
    }
    final nodes = [
      for (final (i, n) in _list(m['nodes'], 'nodes', min: 1).indexed)
        NavNode.parse(n, 'nodes[$i]'),
    ];
    final ids = {for (final n in nodes) n.id};
    final checkpoints = <NavCheckpoint>[];
    for (final (i, c) in _list(m['checkpoints'], 'checkpoints').indexed) {
      final cm = _map(c, 'checkpoints[$i]');
      final nodeId = _string(cm['nodeId'], 'checkpoints[$i].nodeId');
      if (!ids.contains(nodeId)) {
        throw NavigationFormatException('checkpoints[$i].nodeId');
      }
      checkpoints.add(NavCheckpoint(
        beaconId: _string(cm['beaconId'], 'checkpoints[$i].beaconId')
            .toLowerCase(),
        nodeId: nodeId,
      ));
    }
    final cost = m['totalCost'];
    if (cost is! num || !cost.isFinite || cost < 0) {
      throw const NavigationFormatException('totalCost');
    }
    return NavigationRoute(
      destinationArtifactId: _string(
        m['destinationArtifactId'],
        'destinationArtifactId',
      ),
      graphId: _string(m['graphId'], 'graphId'),
      graphVersion: _string(m['graphVersion'], 'graphVersion'),
      tourismAreaId: _string(m['tourismAreaId'], 'tourismAreaId'),
      floorId: _string(m['floorId'], 'floorId'),
      attractionId: _string(m['attractionId'], 'attractionId'),
      planKey: _string(space['planKey'], 'coordinateSpace.planKey'),
      nodes: List.unmodifiable(nodes),
      checkpoints: List.unmodifiable(checkpoints),
      totalCost: cost.toDouble(),
      costUnit: _string(m['costUnit'], 'costUnit'),
    );
  }

  final String destinationArtifactId;
  final String graphId;
  final String graphVersion;
  final String tourismAreaId;
  final String floorId;
  final String attractionId;

  /// `coordinateSpace.planKey` — phải trùng planKey của sơ đồ đang vẽ.
  final String planKey;

  /// Các node theo đúng thứ tự đi, từ điểm bắt đầu tới node đích.
  final List<NavNode> nodes;
  final List<NavCheckpoint> checkpoints;

  /// Tổng trọng số trừu tượng — không phải mét.
  final double totalCost;
  final String costUnit;
}

Map<String, dynamic> _map(Object? raw, String field) {
  if (raw is! Map) throw NavigationFormatException(field);
  return raw.map((k, v) {
    if (k is! String) throw NavigationFormatException(field);
    return MapEntry(k, v);
  });
}

List<Object?> _list(Object? raw, String field, {int min = 0}) {
  if (raw is! List || raw.length < min) throw NavigationFormatException(field);
  return raw;
}

String _string(Object? raw, String field) {
  if (raw is! String || raw.trim().isEmpty) {
    throw NavigationFormatException(field);
  }
  return raw;
}

double _unit(Object? raw, String field) {
  if (raw is! num || !raw.isFinite || raw < 0 || raw > 1) {
    throw NavigationFormatException(field);
  }
  return raw.toDouble();
}
