import 'package:cloud_firestore/cloud_firestore.dart';

enum DrawingType {
  twoDimensional,    // 2D çizim
  threeDimensional,  // 3D model
  scenario360        // 360° senaryo
}

class DrawingModel {
  final String id;
  final String projectId;
  final String name;
  final String? description;
  final String createdBy;
  final DrawingType type;
  final Map<String, dynamic> elements;
  final List<Layer> layers;
  final Map<String, dynamic> canvasSettings;
  final Map<String, dynamic> viewSettings;
  final List<String> layerIds;
  final Map<String, dynamic> metadata;
  final CameraSettings? cameraSettings;
  final bool isFrozen;
  final String? frozenBy; // Team_Captain ID
  final DateTime? frozenAt;
  final DateTime createdAt;
  final DateTime lastModified;
  final String lastModifiedBy;
  final int version;

  const DrawingModel({
    required this.id,
    required this.projectId,
    required this.name,
    this.description,
    required this.createdBy,
    required this.type,
    required this.elements,
    required this.layers,
    this.canvasSettings = const {},
    this.viewSettings = const {},
    this.layerIds = const [],
    this.metadata = const {},
    this.cameraSettings,
    this.isFrozen = false,
    this.frozenBy,
    this.frozenAt,
    required this.createdAt,
    required this.lastModified,
    required this.lastModifiedBy,
    this.version = 1,
  });

  factory DrawingModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DrawingModel(
      id: doc.id,
      projectId: data['projectId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'],
      createdBy: data['createdBy'] ?? '',
      type: DrawingType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => DrawingType.twoDimensional,
      ),
      elements: Map<String, dynamic>.from(data['elements'] ?? {}),
      layers: (data['layers'] as List<dynamic>?)
          ?.map((layer) => Layer.fromMap(layer))
          .toList() ?? [],
      canvasSettings: Map<String, dynamic>.from(data['canvasSettings'] ?? {}),
      viewSettings: Map<String, dynamic>.from(data['viewSettings'] ?? {}),
      layerIds: List<String>.from(data['layerIds'] ?? []),
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
      cameraSettings: data['cameraSettings'] != null
          ? CameraSettings.fromMap(data['cameraSettings'])
          : null,
      isFrozen: data['isFrozen'] ?? false,
      frozenBy: data['frozenBy'],
      frozenAt: data['frozenAt'] != null
          ? (data['frozenAt'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      lastModified: data['lastModified'] != null ? (data['lastModified'] as Timestamp).toDate() : DateTime.now(),
      lastModifiedBy: data['lastModifiedBy'] ?? '',
      version: data['version'] ?? 1,
    );
  }

  factory DrawingModel.fromFirestoreMap(String id, Map<String, dynamic> data) {
    return DrawingModel(
      id: id,
      projectId: data['projectId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'],
      createdBy: data['createdBy'] ?? '',
      type: DrawingType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => DrawingType.twoDimensional,
      ),
      elements: Map<String, dynamic>.from(data['elements'] ?? {}),
      layers: (data['layers'] as List<dynamic>?)
          ?.map((layer) => Layer.fromMap(layer))
          .toList() ?? [],
      canvasSettings: Map<String, dynamic>.from(data['canvasSettings'] ?? {}),
      viewSettings: Map<String, dynamic>.from(data['viewSettings'] ?? {}),
      layerIds: List<String>.from(data['layerIds'] ?? []),
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
      cameraSettings: data['cameraSettings'] != null
          ? CameraSettings.fromMap(data['cameraSettings'])
          : null,
      isFrozen: data['isFrozen'] ?? false,
      frozenBy: data['frozenBy'],
      frozenAt: data['frozenAt'] != null
          ? (data['frozenAt'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      lastModified: data['lastModified'] != null ? (data['lastModified'] as Timestamp).toDate() : DateTime.now(),
      lastModifiedBy: data['lastModifiedBy'] ?? '',
      version: data['version'] ?? 1,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'projectId': projectId,
      'name': name,
      'description': description,
      'createdBy': createdBy,
      'type': type.name,
      'elements': elements,
      'layers': layers.map((layer) => layer.toMap()).toList(),
      'canvasSettings': canvasSettings,
      'viewSettings': viewSettings,
      'layerIds': layerIds,
      'metadata': metadata,
      'cameraSettings': cameraSettings?.toMap(),
      'isFrozen': isFrozen,
      'frozenBy': frozenBy,
      'frozenAt': frozenAt != null ? Timestamp.fromDate(frozenAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastModified': Timestamp.fromDate(lastModified),
      'lastModifiedBy': lastModifiedBy,
      'version': version,
    };
  }

  DrawingModel copyWith({
    String? id,
    String? projectId,
    String? name,
    String? description,
    String? createdBy,
    DrawingType? type,
    Map<String, dynamic>? elements,
    List<Layer>? layers,
    Map<String, dynamic>? canvasSettings,
    Map<String, dynamic>? viewSettings,
    List<String>? layerIds,
    Map<String, dynamic>? metadata,
    CameraSettings? cameraSettings,
    bool? isFrozen,
    String? frozenBy,
    DateTime? frozenAt,
    DateTime? createdAt,
    DateTime? lastModified,
    String? lastModifiedBy,
    int? version,
  }) {
    return DrawingModel(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      description: description ?? this.description,
      createdBy: createdBy ?? this.createdBy,
      type: type ?? this.type,
      elements: elements ?? this.elements,
      layers: layers ?? this.layers,
      canvasSettings: canvasSettings ?? this.canvasSettings,
      viewSettings: viewSettings ?? this.viewSettings,
      layerIds: layerIds ?? this.layerIds,
      metadata: metadata ?? this.metadata,
      cameraSettings: cameraSettings ?? this.cameraSettings,
      isFrozen: isFrozen ?? this.isFrozen,
      frozenBy: frozenBy ?? this.frozenBy,
      frozenAt: frozenAt ?? this.frozenAt,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
      lastModifiedBy: lastModifiedBy ?? this.lastModifiedBy,
      version: version ?? this.version,
    );
  }
}

class Layer {
  final String id;
  final String name;
  final bool visible;
  final bool locked;
  final double opacity;

  const Layer({
    required this.id,
    required this.name,
    this.visible = true,
    this.locked = false,
    this.opacity = 1.0,
  });

  factory Layer.fromMap(Map<String, dynamic> map) {
    return Layer(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      visible: map['visible'] ?? true,
      locked: map['locked'] ?? false,
      opacity: (map['opacity'] ?? 1.0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'visible': visible,
      'locked': locked,
      'opacity': opacity,
    };
  }
}

class CameraSettings {
  final double x;
  final double y;
  final double z;
  final double rotationX;
  final double rotationY;
  final double rotationZ;
  final double zoom;

  const CameraSettings({
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    this.rotationX = 0.0,
    this.rotationY = 0.0,
    this.rotationZ = 0.0,
    this.zoom = 1.0,
  });

  factory CameraSettings.fromMap(Map<String, dynamic> map) {
    return CameraSettings(
      x: (map['x'] ?? 0.0).toDouble(),
      y: (map['y'] ?? 0.0).toDouble(),
      z: (map['z'] ?? 0.0).toDouble(),
      rotationX: (map['rotationX'] ?? 0.0).toDouble(),
      rotationY: (map['rotationY'] ?? 0.0).toDouble(),
      rotationZ: (map['rotationZ'] ?? 0.0).toDouble(),
      zoom: (map['zoom'] ?? 1.0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'x': x,
      'y': y,
      'z': z,
      'rotationX': rotationX,
      'rotationY': rotationY,
      'rotationZ': rotationZ,
      'zoom': zoom,
    };
  }
}

class DrawingChange {
  final String id;
  final String drawingId;
  final String userId;
  final ChangeType type;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final String? parentChangeId; // Undo history için

  const DrawingChange({
    required this.id,
    required this.drawingId,
    required this.userId,
    required this.type,
    required this.data,
    required this.timestamp,
    this.parentChangeId,
  });

  factory DrawingChange.fromMap(Map<String, dynamic> map) {
    return DrawingChange(
      id: map['id'] ?? '',
      drawingId: map['drawingId'] ?? '',
      userId: map['userId'] ?? '',
      type: ChangeType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => ChangeType.update,
      ),
      data: map['data'] ?? {},
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      parentChangeId: map['parentChangeId'],
    );
  }

  /// JSON'dan oluştur (fromMap ile aynı)
  factory DrawingChange.fromJson(Map<String, dynamic> json) {
    return DrawingChange.fromMap(json);
  }

  /// Firebase Realtime Database'den oluştur
  factory DrawingChange.fromRealtimeDb(String id, Map<dynamic, dynamic> data) {
    return DrawingChange(
      id: id,
      drawingId: data['drawingId']?.toString() ?? '',
      userId: data['userId']?.toString() ?? '',
      type: ChangeType.values.firstWhere(
        (e) => e.name == data['type']?.toString(),
        orElse: () => ChangeType.update,
      ),
      data: data['data'] != null 
          ? Map<String, dynamic>.from(data['data'])
          : {},
      timestamp: data['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['timestamp'])
          : DateTime.now(),
      parentChangeId: data['parentChangeId']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'drawingId': drawingId,
      'userId': userId,
      'type': type.name,
      'data': data,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'parentChangeId': parentChangeId,
    };
  }

  /// Firebase Realtime Database'e dönüştür
  Map<String, dynamic> toRealtimeDb() {
    return {
      'drawingId': drawingId,
      'userId': userId,
      'type': type.name,
      'data': data,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'parentChangeId': parentChangeId,
    };
  }
}

enum ChangeType {
  add,
  update,
  delete,
  freeze,
  unfreeze,
}