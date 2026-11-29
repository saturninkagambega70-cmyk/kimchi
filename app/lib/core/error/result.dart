import 'package:equatable/equatable.dart';

/// Résultat explicite d'une opération : succès avec valeur ou échec typé.
///
/// Aucune exception ne franchit la frontière `data/` → `domain/` : les
/// repository implémentations renvoient toujours un `Result`.
sealed class Result<T, F> extends Equatable {
  const Result();

  bool get isSuccess => this is Success<T, F>;
  bool get isFailure => this is FailureResult<T, F>;

  T? get valueOrNull => switch (this) {
    Success(:final value) => value,
    FailureResult() => null,
  };

  F? get failureOrNull => switch (this) {
    Success() => null,
    FailureResult(:final failure) => failure,
  };

  /// Consommation exhaustive : le compilateur impose les deux branches.
  R when<R>({
    required R Function(T value) success,
    required R Function(F failure) failure,
  }) => switch (this) {
    Success(:final value) => success(value),
    FailureResult(failure: final error) => failure(error),
  };

  /// Raccourci positionnel utile dans les tests et les view models.
  R fold<R>(R Function(F failure) onFailure, R Function(T value) onSuccess) =>
      when(success: onSuccess, failure: onFailure);
}

final class Success<T, F> extends Result<T, F> {
  const Success(this.value);

  final T value;

  @override
  List<Object?> get props => [value];

  @override
  String toString() => 'Success($value)';
}

final class FailureResult<T, F> extends Result<T, F> {
  const FailureResult(this.failure);

  final F failure;

  @override
  List<Object?> get props => [failure];

  @override
  String toString() => 'FailureResult($failure)';
}
