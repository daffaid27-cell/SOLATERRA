/// Identitas akun pengguna terautentikasi pada SOLATERRA (berbasis Supabase Auth).
class AuthAccount {
  final String userId;
  final String email;
  final String fullName;
  final String username;

  const AuthAccount({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.username,
  });

  String get displayName =>
      fullName.trim().isNotEmpty ? fullName.trim() : email;

  String get handleLabel =>
      username.trim().isNotEmpty ? '@${username.trim()}' : email;
}
