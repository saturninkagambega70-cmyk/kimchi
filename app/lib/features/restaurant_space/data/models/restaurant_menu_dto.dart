import '../../../../core/network/api_error_mapper.dart';
import '../../domain/entities/restaurant_menu.dart';

/// Frontière JSON ↔ entités du menu restaurateur. Aucun Dio ici : la source
/// de données renvoie des maps issues d'`ApiClient` et lève des `Failure`.
abstract final class RestaurantMenuDto {
  static MenuCategory categoryFromJson(Object? value) {
    final json = asStringKeyedMap(value) ?? const <String, dynamic>{};
    final active = json['active'];
    return MenuCategory(
      id: _text(json['_id'] ?? json['id']),
      name: _text(json['name']),
      sortOrder: _int(json['sortOrder']),
      active: active is bool ? active : true,
    );
  }

  static MenuItem itemFromJson(Object? value) {
    final json = asStringKeyedMap(value) ?? const <String, dynamic>{};
    final available = json['available'];
    return MenuItem(
      id: _text(json['_id'] ?? json['id']),
      categoryId: _text(json['categoryId']),
      name: _text(json['name']),
      priceXof: _int(json['priceXof']),
      description: _optionalText(json['description']),
      photo: _optionalText(json['photo']),
      available: available is bool ? available : true,
    );
  }

  /// Liste API `{ "data": [...] }` — un document invalide est ignoré plutôt
  /// que de propager un `TypeError` dans l'UI.
  static List<T> list<T>(Object? value, T Function(Object? json) mapper) {
    if (value is! List) return const <Never>[];
    final result = <T>[];
    for (final entry in value) {
      try {
        result.add(mapper(entry));
      } on Object {
        // Document incomplet : on l'ignore, le reste du menu reste lisible.
      }
    }
    return List<T>.unmodifiable(result);
  }

  static Map<String, dynamic> categoryBody(String name) => <String, dynamic>{
    'name': name.trim(),
  };

  static Map<String, dynamic> itemPatch({
    String? name,
    int? priceXof,
    String? description,
    String? photo,
    bool? available,
    String? categoryId,
  }) {
    final trimmedName = name?.trim();
    final trimmedDescription = description?.trim();
    final trimmedPhoto = photo?.trim();
    final nameValue = trimmedName == null || trimmedName.isEmpty
        ? null
        : trimmedName;
    final descriptionValue =
        trimmedDescription == null || trimmedDescription.isEmpty
        ? null
        : trimmedDescription;
    final photoValue = trimmedPhoto == null || trimmedPhoto.isEmpty
        ? null
        : trimmedPhoto;
    final categoryValue = categoryId == null || categoryId.isEmpty
        ? null
        : categoryId;
    return <String, dynamic>{
      'name': ?nameValue,
      'priceXof': ?priceXof,
      'description': ?descriptionValue,
      'photo': ?photoValue,
      'available': ?available,
      'categoryId': ?categoryValue,
    };
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static String? _optionalText(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static int _int(Object? value, {int fallback = 0}) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    final String v => int.tryParse(v) ?? fallback,
    _ => fallback,
  };
}
