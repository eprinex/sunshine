import 'annotation_model.dart';
import 'package:sunshine_life_hub/core/units/units.dart';

class ProjectModel {
  final String id;
  final String name;
  final String imagePath;
  final List<Annotation> annotations;
  final double? unitsPerPixel;
  final UnitType unit;
  final String? folderPath; // e.g. "is/toplanti1"
  final DateTime createdAt;
  final DateTime updatedAt;

  const ProjectModel({
    required this.id,
    required this.name,
    required this.imagePath,
    required this.annotations,
    required this.unitsPerPixel,
    required this.unit,
    this.folderPath,
    required this.createdAt,
    required this.updatedAt,
  });

  ProjectModel copyWith({
    String? id,
    String? name,
    String? imagePath,
    List<Annotation>? annotations,
    double? unitsPerPixel,
    UnitType? unit,
    String? folderPath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => ProjectModel(
        id: id ?? this.id,
        name: name ?? this.name,
        imagePath: imagePath ?? this.imagePath,
        annotations: annotations ?? this.annotations,
        unitsPerPixel: unitsPerPixel ?? this.unitsPerPixel,
        unit: unit ?? this.unit,
        folderPath: folderPath ?? this.folderPath,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'annotations': annotations.map((e) => e.toJson()).toList(),
        'unitsPerPixel': unitsPerPixel,
        'unit': unit.label,
        'folderPath': folderPath,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  static ProjectModel fromJson(Map<String, dynamic> m) => ProjectModel(
        id: m['id'] as String,
        name: m['name'] as String,
        imagePath: m['imagePath'] as String,
        annotations: ((m['annotations'] as List?) ?? [])
            .map((e) => Annotation.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        unitsPerPixel: (m['unitsPerPixel'] as num?)?.toDouble(),
        unit: UnitTypeX.fromLabel(m['unit'] as String? ?? 'cm'),
        folderPath: m['folderPath'] as String?,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(m['updatedAt'] as String? ?? '') ?? DateTime.now(),
      );
}
