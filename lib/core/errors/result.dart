sealed class Result<T> {
  const Result();

  R when<R>(R Function(T data) success, R Function(AppFailure error) failure) {
    if (this is Success<T>) return success((this as Success<T>).data);
    if (this is Failure<T>) return failure((this as Failure<T>).error);
    throw StateError('Unexpected Result type: $runtimeType');
  }
}

final class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

final class Failure<T> extends Result<T> {
  final AppFailure error;
  const Failure(this.error);
}

class AppFailure {
  final String message;
  final String? code;

  const AppFailure(this.message, {this.code});

  @override
  String toString() => 'AppFailure: $message (code: $code)';
}
