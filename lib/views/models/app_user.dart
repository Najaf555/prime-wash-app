class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String country;
  final String userType;

  AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.country,
    required this.userType,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'country': country,
      'userType': userType,
    };
  }
}
