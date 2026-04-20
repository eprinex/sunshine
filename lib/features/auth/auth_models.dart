class AppUser {
  final int id;
  final String email;
  final String? name;
  const AppUser({required this.id, required this.email, this.name});

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        email: j['email'] as String,
        name: j['name'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        if (name != null) 'name': name,
      };
}

class AuthResult {
  final AppUser user;
  final String token;
  const AuthResult(this.user, this.token);
}
