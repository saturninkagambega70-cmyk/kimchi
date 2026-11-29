/// Configuration du serveur de tuiles cartographiques.
///
/// ⚠️ TODO (dette technique, phase test uniquement) : l'URL ci-dessous pointe
/// vers le serveur public OpenStreetMap, dont la tile usage policy INTERDIT
/// l'usage en production (pas de bulk downloading, pas de trafic applicatif
/// soutenu). Avant le lancement, remplacer par un fournisseur avec quota
/// dedie (ex. MapTiler ou Stadia Maps, plan gratuit) — voir
/// `docs/decisions/006-osm-public-tiles-test-only.md`.
/// Ne jamais hardcoder cette URL dans un widget : passer par [TileConfig].
abstract final class TileConfig {
  /// Template d'URL des tuiles `{z}/{x}/{y}` — TEST UNIQUEMENT, cf. TODO.
  static const tileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Nom du package applicatif envoye en User-Agent (exige par la policy OSM).
  static const userAgentPackageName = 'kimchi_client';

  /// Attribution legale obligatoire, quel que soit le serveur de tuiles.
  static const attribution = '© OpenStreetMap contributors';
}
