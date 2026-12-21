import 'json.dart';

/// POST /api/auth/login cevabı.
class StaffSession {
  StaffSession({
    required this.accessToken,
    required this.expiresAt,
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String accessToken;
  final DateTime? expiresAt;
  final int userId;
  final String fullName;
  final String email;

  /// MANAGER / BARISTA / WAITER
  final String role;

  /// Mobil uygulamaya yalnızca garson girer. Backend garson uç noktalarını
  /// MANAGER'a da açar ama yönetici ve barista web panelini kullanır.
  bool get canUseWaiterMode => role == 'WAITER';

  bool isExpired(DateTime nowUtc) =>
      expiresAt != null && !nowUtc.isBefore(expiresAt!);

  factory StaffSession.fromJson(Json j) => StaffSession(
        accessToken: j['accessToken'] as String? ?? '',
        expiresAt: toDate(j['expiresAt']),
        userId: toIntOrNull(j['userId']) ?? 0,
        fullName: j['fullName'] as String? ?? '',
        email: j['email'] as String? ?? '',
        role: j['role'] as String? ?? '',
      );

  Json toJson() => {
        'accessToken': accessToken,
        'expiresAt': expiresAt?.toIso8601String(),
        'userId': userId,
        'fullName': fullName,
        'email': email,
        'role': role,
      };
}
