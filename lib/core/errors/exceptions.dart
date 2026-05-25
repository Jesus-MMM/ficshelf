class AppException implements Exception {
  final String message;
  final String? code;
  final StackTrace? stackTrace;

  AppException(this.message, {this.code, this.stackTrace});

  @override
  String toString() => 'AppException: $message (code: $code)';
}

class NetworkException extends AppException {
  NetworkException(super.message, {super.code, super.stackTrace});
}

class AuthException extends AppException {
  AuthException(super.message, {super.code, super.stackTrace});
}

class DatabaseException extends AppException {
  DatabaseException(super.message, {super.code, super.stackTrace});
}

class CacheException extends AppException {
  CacheException(super.message, {super.code, super.stackTrace});
}

class DownloadException extends AppException {
  DownloadException(super.message, {super.code, super.stackTrace});
}

class NotFoundException extends AppException {
  NotFoundException(super.message, {super.code, super.stackTrace});
}

class RateLimitException extends AppException {
  RateLimitException(super.message, {super.code, super.stackTrace});
}

class ParsingException extends AppException {
  ParsingException(super.message, {super.code, super.stackTrace});
}

class StorageException extends AppException {
  StorageException(super.message, {super.code, super.stackTrace});
}
