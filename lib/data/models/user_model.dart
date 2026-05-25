class UserModel {
  final String username;
  final int? id;
  final int? userId;
  final String? bio;
  final int works;
  final int bookmarks;
  final String? avatarUrl;

  UserModel({
    required this.username,
    this.id,
    this.userId,
    this.bio,
    this.works = 0,
    this.bookmarks = 0,
    this.avatarUrl,
  });

  Map<String, dynamic> toJson() => {
        'username': username,
        'id': id,
        'userId': userId,
        'bio': bio,
        'works': works,
        'bookmarks': bookmarks,
        'avatarUrl': avatarUrl,
      };

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        username: json['username'] as String,
        id: json['id'] as int?,
        userId: json['userId'] as int?,
        bio: json['bio'] as String?,
        works: json['works'] as int? ?? 0,
        bookmarks: json['bookmarks'] as int? ?? 0,
        avatarUrl: json['avatarUrl'] as String?,
      );

  UserModel copyWith({
    String? username,
    int? id,
    int? userId,
    String? bio,
    int? works,
    int? bookmarks,
    String? avatarUrl,
  }) =>
      UserModel(
        username: username ?? this.username,
        id: id ?? this.id,
        userId: userId ?? this.userId,
        bio: bio ?? this.bio,
        works: works ?? this.works,
        bookmarks: bookmarks ?? this.bookmarks,
        avatarUrl: avatarUrl ?? this.avatarUrl,
      );
}
