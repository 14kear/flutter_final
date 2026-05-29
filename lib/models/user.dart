enum UserRole {
  admin('Администратор'),
  worker('Сотрудник'),
  viewer('Наблюдатель');

  final String label;

  const UserRole(this.label);
}

extension UserRoleX on UserRole {
  bool get canCreateProducts => this == UserRole.admin;

  bool get canUseScanner => this == UserRole.admin || this == UserRole.worker;

  static UserRole fromValue(String value) {
    for (final role in UserRole.values) {
      if (role.name == value) {
        return role;
      }
    }
    return UserRole.worker;
  }
}

class User {
  final int id;
  final String name;
  final String email;
  final UserRole role;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  Map<String, Object?> toMap() {
    return {'id': id, 'name': name, 'email': email, 'role': role.name};
  }

  factory User.fromMap(Map<String, Object?> map) {
    return User(
      id: map['id'] as int,
      name: map['name'] as String,
      email: map['email'] as String,
      role: UserRoleX.fromValue(map['role'] as String? ?? ''),
    );
  }
}
