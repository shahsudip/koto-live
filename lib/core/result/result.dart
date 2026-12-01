/// Typed result and failure primitives for recoverable I/O and API calls.
sealed class Result<T, F extends AppFailure> {
  const Result();
}

/// Successful result carrying [value].
final class Ok<T, F extends AppFailure> extends Result<T, F> {
  const Ok(this.value);

  /// The returned value.
  final T value;
}

/// Failed result carrying a typed [failure].
final class Err<T, F extends AppFailure> extends Result<T, F> {
  const Err(this.failure);

  /// The structured failure describing what went wrong.
  final F failure;
}

/// Base class for all recoverable application failures.
sealed class AppFailure {
  const AppFailure({required this.code, required this.message});

  /// Stable machine-readable error code.
  final String code;

  /// Human-readable summary suitable for display.
  final String message;
}

/// Failure returned when the translation API cannot complete a request.
final class TranslationFailure extends AppFailure {
  const TranslationFailure({required super.code, required super.message});
}

/// Failure returned when microphone or audio capture cannot start or read.
final class AudioCaptureFailure extends AppFailure {
  const AudioCaptureFailure({required super.code, required super.message});
}

/// Failure returned when local persistence read/write fails.
final class StorageFailure extends AppFailure {
  const StorageFailure({required super.code, required super.message});
}
