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

  UserResponse({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
  });

  factory UserResponse.fromJson(Map<String, dynamic> json) {
    return UserResponse(
      id: json['id'] as String,
      email: json['email'] as String,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
    );
  }
}
