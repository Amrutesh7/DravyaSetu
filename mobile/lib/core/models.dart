typedef Json = Map<String, dynamic>;

class User {
  const User({
    required this.id,
    required this.email,
    required this.role,
    required this.verified,
    required this.createdAt,
  });
  final int id;
  final String email, role, createdAt;
  final bool verified;
  factory User.fromJson(Json j) => User(
    id: j['id'] as int? ?? 0,
    email: j['email'] as String? ?? '',
    role: j['role'] as String? ?? 'USER',
    verified: j['email_verified'] as bool? ?? false,
    createdAt: j['created_at'] as String? ?? '',
  );
}

class Plant {
  const Plant({
    required this.id,
    required this.identifier,
    required this.commonName,
    required this.scientificName,
    required this.regionalNames,
  });
  final String id, identifier, commonName, scientificName;
  final List<String> regionalNames;
  factory Plant.fromJson(Json j) => Plant(
    id: j['plant_id'] as String? ?? '',
    identifier: j['plant_identifier'] as String? ?? '',
    commonName: j['common_name'] as String? ?? '',
    scientificName: j['scientific_name'] as String? ?? '',
    regionalNames: ((j['ayurvedic_regional_names'] as List?) ?? const [])
        .whereType<String>()
        .toList(),
  );
}

class PlantImage {
  const PlantImage({
    required this.sequence,
    this.url,
    this.heatmaps = const [],
    this.part,
  });
  final int sequence;
  final String? url, part;
  final List<String> heatmaps;
  factory PlantImage.fromJson(Json j) => PlantImage(
    sequence: j['sequence_number'] as int? ?? 0,
    url: (j['image_url'] ?? j['image_reference']) as String?,
    part: j['plant_part'] as String?,
    heatmaps: ((j['heatmap_urls'] as List?) ?? const [])
        .whereType<String>()
        .toList(),
  );
}

class Identification {
  const Identification({
    required this.requestId,
    required this.status,
    this.plantId,
    this.confidence,
    this.modelVersion,
    this.createdAt,
    this.warnings = const [],
    this.images = const [],
    this.alternatives = const [],
    this.similarSpecies = const [],
    this.heatmap,
  });
  final String requestId, status;
  final String? plantId, modelVersion, createdAt, heatmap;
  final double? confidence;
  final List<String> warnings;
  final List<PlantImage> images;
  final List<Json> alternatives;
  final List<Json> similarSpecies;
  factory Identification.fromJson(Json j) => Identification(
    requestId: j['request_id'] as String? ?? '',
    status: j['status'] as String? ?? 'UNKNOWN',
    plantId: j['plant_id'] as String?,
    confidence: (j['confidence'] as num?)?.toDouble(),
    modelVersion: j['model_version'] as String?,
    createdAt: j['created_at'] as String?,
    warnings: ((j['warnings'] as List?) ?? const [])
        .whereType<String>()
        .toList(),
    images: ((j['images'] as List?) ?? const [])
        .whereType<Map>()
        .map((x) => PlantImage.fromJson(Map<String, dynamic>.from(x)))
        .toList(),
    alternatives: ((j['alternatives'] as List?) ?? const [])
        .whereType<Map>()
        .map((x) => Map<String, dynamic>.from(x))
        .toList(),
    similarSpecies: ((j['similar_species'] as List?) ?? const [])
        .whereType<Map>()
        .map((x) => Map<String, dynamic>.from(x))
        .toList(),
    heatmap: (j['explanation'] as Map?)?['heatmap_url'] as String?,
  );
}

class SourceRef {
  const SourceRef(this.title, this.reference);
  final String title, reference;
  factory SourceRef.fromJson(Json j) =>
      SourceRef(j['title'] as String? ?? '', j['reference'] as String? ?? '');
}

class ChatTurn {
  const ChatTurn({
    required this.role,
    required this.content,
    this.sources = const [],
    this.audioUrl,
    this.createdAt,
  });
  final String role, content;
  final List<SourceRef> sources;
  final String? audioUrl, createdAt;
}
