import '../../../../core/error/errors.dart';
import '../entities/catalog_entities.dart';

/// Contrats du catalogue. Aucune implémentation HTTP ici : les erreurs sont
/// toujours des `Failure` dans un `Result`, jamais des exceptions.
abstract class CatalogRepository {
  Future<Result<List<Zone>, Failure>> zones();

  /// Cache local (F9) — `null` si aucune entrée. Ne jamais faire échouer
  /// l'écran à cause du cache : les erreurs de lecture sont avalées dans
  /// l'implémentation.
  Future<RestaurantPage?> cachedRestaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  });

  /// `query` est le paramètre `q` de l'API (recherche par nom, côté serveur).
  /// La réponse est écrite dans le cache avant d'être renvoyée.
  Future<Result<RestaurantPage, Failure>> restaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  });

  /// Menu des restaurants d'une page — utilisé par les rails de découverte
  /// et par la recherche (l'API n'expose pas de recherche d'items globale).
  Future<Result<List<MenuItem>, Failure>> menuItems(List<String> restaurantIds);
}
