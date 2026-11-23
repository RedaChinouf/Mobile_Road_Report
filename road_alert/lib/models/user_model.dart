import 'package:supabase_flutter/supabase_flutter.dart' as sb;

class UserModel {
  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String role; // 'citizen' | 'employee'
  final DateTime createdAt;

  bool get isEmployee => role == 'employee';

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
        id: j['id'] as String,
        fullName: (j['full_name'] ?? '') as String,
        email: (j['email'] ?? '') as String,
        role: (j['role'] ?? 'citizen') as String,
        createdAt: DateTime.tryParse((j['created_at'] ?? '') as String)?.toLocal() ??
            DateTime.now(),
      );

  /// Fallback when the profile row cannot be read. Always a citizen:
  /// real permissions are enforced server-side by RLS anyway.
  factory UserModel.fromAuthUser(sb.User u) => UserModel(
        id: u.id,
        fullName: (u.userMetadata?['full_name'] ?? '') as String,
        email: u.email ?? '',
        role: 'citizen',
        createdAt: DateTime.tryParse(u.createdAt)?.toLocal() ?? DateTime.now(),
      );
}
