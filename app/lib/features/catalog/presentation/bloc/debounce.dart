import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

/// Transformer délibéré (M3) : une frappe n'émet qu'après 300 ms sans nouvelle
/// frappe. Les événements intermédiaires sont annulés — une seule requête
/// réseau par pause de saisie.
EventTransformer<T> debounce<T>(Duration duration) {
  return (events, mapper) {
    final output = StreamController<T>();
    Timer? timer;
    StreamSubscription<T>? mapperSubscription;

    final eventSubscription = events.listen(
      (event) {
        timer?.cancel();
        timer = Timer(duration, () {
          if (output.isClosed) return;
          // Une nouvelle frappe annule le handler précédent : pas de multiples
          // requêtes concurrentes.
          mapperSubscription?.cancel();
          mapperSubscription = mapper(
            event,
          ).listen(output.add, onError: output.addError);
        });
      },
      onError: output.addError,
      onDone: () {
        timer?.cancel();
        // Le bloc ferme la source après avoir attendu ses handlers : aucun
        // événement en attente ne doit survivre à la fermeture (et aucun Timer
        // ne doit rester pendant les tests).
        if (!output.isClosed) output.close();
      },
    );

    output.onCancel = () {
      eventSubscription.cancel();
      mapperSubscription?.cancel();
      timer?.cancel();
    };
    return output.stream;
  };
}
