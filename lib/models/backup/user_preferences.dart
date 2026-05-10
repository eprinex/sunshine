class UserPreferences {
  final String userId;
  final String language;
  final String theme;
  final bool notificationsEnabled;
  final Map<String, dynamic> customSettings;

  const UserPreferences({
    required this.userId,
    required this.language,
    required this.theme,
    required this.notificationsEnabled,
    required this.customSettings,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'language': language,
        'theme': theme,
        'notificationsEnabled': notificationsEnabled,
        'customSettings': customSettings,
      };

  factory UserPreferences.fromJson(Map<String, dynamic> json) => UserPreferences(
        userId: json['userId'] as String,
        language: json['language'] as String,
        theme: json['theme'] as String,
        notificationsEnabled: json['notificationsEnabled'] as bool,
        customSettings: json['customSettings'] as Map<String, dynamic>,
      );
}
