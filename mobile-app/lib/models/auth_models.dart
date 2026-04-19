/// Model for User Registration (POST /api/v1/auth/register)
class UserCreate {
  final String email;
  final String password;
  final String firstName;
  final String lastName;

  UserCreate({
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
  });

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'password': password,
      'first_name': firstName,
      'last_name': lastName,
    };
  }
}

/// Model for User Login (POST /api/v1/auth/login)
class UserLogin {
  final String email;
  final String password;

  UserLogin({required this.email, required this.password});

  Map<String, dynamic> toJson() {
    return {'email': email, 'password': password};
  }
}

/// Model for Token Response (Expected after Login/Refresh)
class TokenResponse {
  final String accessToken;
  final String refreshToken;
  final String tokenType;

  TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
  });

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      tokenType: json['token_type'] as String? ?? 'Bearer',
    );
  }
}

/// Model for User Profile Response (GET /api/v1/auth/me)
class UserResponse {
  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? role;

  UserResponse({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.avatarUrl,
    this.role,
  });

  factory UserResponse.fromJson(Map<String, dynamic> json) {
    return UserResponse(
      id: json['id'] as String,
      email: json['email'] as String,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      avatarUrl: json['avatar_url'] as String?,
      role: json['role'] as String?,
    );
  }
}

/// Model for User Statistics (GET /api/v1/auth/me/stats)
class UserStats {
  final int totalInvoices;
  final double totalExpenses;
  final int accountAgeDays;
  final DateTime? lastLogin;

  UserStats({
    required this.totalInvoices,
    required this.totalExpenses,
    required this.accountAgeDays,
    this.lastLogin,
  });

  factory UserStats.fromJson(Map<String, dynamic> json) {
    return UserStats(
      totalInvoices: json['total_invoices'] as int? ?? 0,
      totalExpenses: (json['total_expenses'] as num?)?.toDouble() ?? 0.0,
      accountAgeDays: json['account_age_days'] as int? ?? 0,
      lastLogin: json['last_login'] != null
          ? DateTime.parse(json['last_login'] as String)
          : null,
    );
  }
}

/// Model for Change Password Request (PUT /api/v1/auth/me/change-password)
class ChangePasswordRequest {
  final String currentPassword;
  final String newPassword;

  ChangePasswordRequest({
    required this.currentPassword,
    required this.newPassword,
  });

  Map<String, dynamic> toJson() {
    return {'current_password': currentPassword, 'new_password': newPassword};
  }
}

/// Model for Delete Account Request (DELETE /api/v1/auth/me)
class DeleteAccountRequest {
  final String password;

  DeleteAccountRequest({required this.password});

  Map<String, dynamic> toJson() {
    return {'password': password};
  }
}

/// Model for Update Profile Request (PUT /api/v1/auth/me)
class UpdateProfileRequest {
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? avatarBase64;

  UpdateProfileRequest({
    this.firstName,
    this.lastName,
    this.email,
    this.avatarBase64,
  });

  Map<String, dynamic> toJson() {
    return {
      if (firstName != null) 'first_name': firstName,
      if (lastName != null) 'last_name': lastName,
      if (email != null) 'email': email,
      if (avatarBase64 != null) 'avatar_base64': avatarBase64,
    };
  }
}
