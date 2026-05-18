class UserAdminModel {
  final String id;
  final String email;
  final String username;
  final String? displayName;
  final bool isActive;
  final String createdAt;

  UserAdminModel({
    required this.id,
    required this.email,
    required this.username,
    this.displayName,
    required this.isActive,
    required this.createdAt,
  });

  factory UserAdminModel.fromJson(Map<String, dynamic> json) {
    return UserAdminModel(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      username: json['username'] ?? '',
      displayName: json['display_name'],
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] ?? '',
    );
  }
}
