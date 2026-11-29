import 'package:equatable/equatable.dart';

sealed class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => [];
}

final class SearchStarted extends SearchEvent {
  const SearchStarted({required this.zoneId});

  final String zoneId;

  @override
  List<Object?> get props => [zoneId];
}

/// Débouncé à 300 ms dans [SearchBloc] (voir `debounce.dart`).
final class SearchChanged extends SearchEvent {
  const SearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class SearchZoneSelected extends SearchEvent {
  const SearchZoneSelected(this.zoneId);

  final String zoneId;

  @override
  List<Object?> get props => [zoneId];
}

final class SearchRefreshed extends SearchEvent {
  const SearchRefreshed();
}
