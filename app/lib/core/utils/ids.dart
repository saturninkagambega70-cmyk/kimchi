/// Identifiants Mongo échangés avec l'API : ObjectId 24 hexadécimal.
///
/// Le catalogue legacy du prototype (`rest_chez_awa`, `item_awa_riz_gras`)
/// n'est pas accepté par les schémas Zod `.strict()` de l'API. Cette frontière
/// unique évite d'envoyer un id de démo au serveur et de transformer une 422
/// en échec muet.
final RegExp objectIdPattern = RegExp(r'^[0-9a-fA-F]{24}$');

bool isApiObjectId(String id) => objectIdPattern.hasMatch(id.trim());

/// Référence courte affichable (#7D14), dérivée du numéro serveur quand il
/// existe, sinon de la fin de l'ObjectId. Aucune valeur n'est inventée.
String shortOrderReference(String id, {String? orderNumber}) {
  final number = orderNumber?.trim();
  final source = number != null && number.isNotEmpty
      ? number.replaceAll(RegExp(r'[^0-9A-Za-z]'), '')
      : id.trim();
  final tail = source.length > 4 ? source.substring(source.length - 4) : source;
  return '#${tail.toUpperCase()}';
}
