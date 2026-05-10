/// Google User Model
class GoogleUserModel {
  final String id;
  final String email;
  final String displayName;
  final String? photoUrl;
  final DateTime signInTime;

  const GoogleUserModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.photoUrl,
    required this.signInTime,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'photoUrl': photoUrl,
        'signInTime': signInTime.toIso8601String(),
      };

  factory GoogleUserModel.fromJson(Map<String, dynamic> json) => GoogleUserModel(
        id: json['id'] as String,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
        photoUrl: json['photoUrl'] as String?,
        signInTime: DateTime.parse(json['signInTime'] as String),
      );

  GoogleUserModel copyWith({
    String? id,
    String? email,
    String? displayName,
    String? photoUrl,
    DateTime? signInTime,
  }) =>
      GoogleUserModel(
        id: id ?? this.id,
        email: email ?? this.email,
        displayName: displayName ?? this.displayName,
        photoUrl: photoUrl ?? this.photoUrl,
        signInTime: signInTime ?? this.signInTime,
      );
}
