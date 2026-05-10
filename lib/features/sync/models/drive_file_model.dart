/// Drive File Model
class DriveFileModel {
  final String id;
  final String name;
  final DateTime modifiedTime;
  final int size;
  final String mimeType;

  const DriveFileModel({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.size,
    required this.mimeType,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'modifiedTime': modifiedTime.toIso8601String(),
        'size': size,
        'mimeType': mimeType,
      };

  factory DriveFileModel.fromJson(Map<String, dynamic> json) => DriveFileModel(
        id: json['id'] as String,
        name: json['name'] as String,
        modifiedTime: DateTime.parse(json['modifiedTime'] as String),
        size: json['size'] as int,
        mimeType: json['mimeType'] as String,
      );
}
