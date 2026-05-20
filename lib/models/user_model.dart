class AppUser {
  final String userId;
  final String username;
  final String fullName;

  AppUser({
    required this.userId,
    required this.username,
    required this.fullName,
  });

  // Convert to Map for database or JSON storage
  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'username': username,
    'full_name': fullName,
  };

  // Create AppUser from Map (useful when retrieving from local storage)
  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    userId: json['user_id'],
    username: json['username'],
    fullName: json['full_name'],
  );
}
