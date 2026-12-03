class AppUser {
  final String id;
  final String username;
  final String role;

  const AppUser({required this.id, required this.username, required this.role});

  bool get isAdmin => role == 'admin';

  factory AppUser.fromMap(Map<String, Object?> map) => AppUser(
        id: map['id']! as String,
        username: map['username']! as String,
        role: map['role']! as String,
      );
}
