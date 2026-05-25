class UserEntity {
  final String username;
  final int? id;
  final int? userId;
  final String? bio;
  final int works;
  final int bookmarks;
  final String? avatarUrl;

  const UserEntity({
    required this.username,
    this.id,
    this.userId,
    this.bio,
    this.works = 0,
    this.bookmarks = 0,
    this.avatarUrl,
  });
}
