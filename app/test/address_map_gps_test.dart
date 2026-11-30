import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/location/location_service.dart';
import 'package:kimchi_client/core/map/kimchi_map.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/address_map_screen.dart';

import 'support/app_harness.dart';

class FakeLocationService implements LocationService {
  FakeLocationService({
    this.position = const GeoCoordinates(lat: 12.3612, lng: -1.5244),
    this.enabled = true,
    this.permission = LocationAccess.granted,
    this.requestedPermission = LocationAccess.granted,
  });

  final GeoCoordinates position;
  final bool enabled;
  final LocationAccess permission;
  final LocationAccess requestedPermission;

  int permissionCalls = 0;
  int requestCalls = 0;
  int positionCalls = 0;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<LocationAccess> checkPermission() async {
    permissionCalls++;
    return permission;
  }

  @override
  Future<LocationAccess> requestPermission() async {
    requestCalls++;
    return requestedPermission;
  }

  @override
  Future<GeoCoordinates> currentPosition() async {
    positionCalls++;
    return position;
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  test('couverture carte : Ouaga + Koudougou, hors zone ailleurs', () {
    expect(inCoveredZone(const ZonePoint(lat: 12.3651, lng: -1.5419)), isTrue);
    // Position relevée à Koudougou dans le ticket.
    expect(
      inCoveredZone(const ZonePoint(lat: 12.25486, lng: -2.38956)),
      isTrue,
    );
    expect(
      coveredZoneId(
        const ZonePoint(lat: 12.25486, lng: -2.38956),
        'ouaga-2000',
      ),
      koudougouZoneId,
    );
    // Bobo-Dioulasso reste hors zone : on n'étend pas la couverture en bbox
    // gigantesque entre les deux villes.
    expect(inCoveredZone(const ZonePoint(lat: 11.1777, lng: -4.2907)), isFalse);
  });

  Future<AppHarness> pumpMap(
    WidgetTester tester, {
    required LocationService location,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final harness = AppHarness();
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(
        MaterialApp(
          home: AddressMapScreen(
            initialPin: const ZonePoint(lat: 12.35, lng: -1.51),
            locationService: location,
          ),
        ),
        featureFixtures: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {}
    return harness;
  }

  testWidgets('ouverture : point GPS visible sans tap, repère intact', (
    tester,
  ) async {
    final location = FakeLocationService();
    final harness = await pumpMap(tester, location: location);

    // Lecture automatique, mais aucun message d'erreur ni déplacement du
    // repère : le GPS est informatif, le choix de livraison reste explicite.
    expect(location.positionCalls, 1);
    expect(find.text(t('client.location.gpsDenied')), findsNothing);
    final layer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(layer.markers, hasLength(2));
    expect(layer.markers.first.point, const LatLng(12.35, -1.51));
    expect(layer.markers.last.point, const LatLng(12.3612, -1.5244));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      isEmpty,
    );
    while (tester.takeException() != null) {}
    await harness.dispose();
  });

  testWidgets('« Ma position » : service mocké, marqueur et repère déplacés', (
    tester,
  ) async {
    final location = FakeLocationService();
    final harness = await pumpMap(tester, location: location);

    final initial = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(initial.markers, hasLength(2));
    expect(initial.markers.first.point, const LatLng(12.35, -1.51));

    await tester.tap(find.text(t('client.location.myPosition')));
    await tester.pumpAndSettle();

    expect(location.permissionCalls, 2);
    expect(location.positionCalls, 2);
    final updated = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    // Repère de livraison rouge + point GPS bleu, tous deux sur la position.
    expect(updated.markers, hasLength(2));
    expect(updated.markers.map((m) => m.point).toSet(), <LatLng>{
      const LatLng(12.3612, -1.5244),
    });
    // Le repère est pré-rempli : le champ texte porte les coordonnées réelles.
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      t('client.location.coordinates', {'lat': '12.36120', 'lng': '-1.52440'}),
    );
    while (tester.takeException() != null) {}
    await harness.dispose();
  });

  testWidgets(
    'permission refusée : SnackBar clair, aucun crash ni déplacement',
    (tester) async {
      final location = FakeLocationService(
        permission: LocationAccess.denied,
        requestedPermission: LocationAccess.denied,
      );
      final harness = await pumpMap(tester, location: location);

      // La lecture automatique à l'ouverture reste silencieuse.
      expect(location.requestCalls, 1);
      expect(find.text(t('client.location.gpsDenied')), findsNothing);

      await tester.tap(find.text(t('client.location.myPosition')));
      await tester.pumpAndSettle();

      expect(location.requestCalls, 2);
      expect(location.positionCalls, 0);
      expect(find.text(t('client.location.gpsDenied')), findsOneWidget);
      final layer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(layer.markers.single.point, const LatLng(12.35, -1.51));
      while (tester.takeException() != null) {}
      await harness.dispose();
    },
  );

  testWidgets('GPS désactivé : message explicite, position jamais demandée', (
    tester,
  ) async {
    final location = FakeLocationService(enabled: false);
    final harness = await pumpMap(tester, location: location);

    await tester.tap(find.text(t('client.location.myPosition')));
    await tester.pumpAndSettle();

    expect(location.positionCalls, 0);
    expect(find.text(t('client.location.gpsDisabled')), findsOneWidget);
    while (tester.takeException() != null) {}
    await harness.dispose();
  });

  testWidgets(
    'Koudougou : « Ma position » active la confirmation et ramène les coordonnées',
    (tester) async {
      const gps = GeoCoordinates(lat: 12.25486, lng: -2.38956);
      final location = FakeLocationService(position: gps);
      _MapResult? popped;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final harness = AppHarness();
      harness.registerGlobals();
      await tester.pumpWidget(
        harness.wrap(
          MaterialApp(
            home: _MapResultHost(
              onResult: (result) => popped = result,
              child: AddressMapScreen(
                initialPin: const ZonePoint(lat: 12.35, lng: -1.51),
                locationService: location,
              ),
            ),
          ),
          featureFixtures: false,
        ),
      );
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}

      await tester.tap(find.text(t('client.location.myPosition')));
      await tester.pumpAndSettle();

      expect(location.positionCalls, 2);
      // Bannière hors-zone absente, bouton de confirmation pleinement actif.
      expect(find.text(t('client.location.outOfZone')), findsNothing);
      final confirm = find.text(t('client.address.confirm_position'));
      expect(confirm, findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: confirm, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1.0);

      final label = t('client.location.coordinates', {
        'lat': '12.25486',
        'lng': '-2.38956',
      });
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        label,
      );

      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      // Le formulaire de confirmation reçoit bien (ZonePoint, repère).
      expect(popped, isNotNull);
      expect(popped!.$1.lat, closeTo(gps.lat, 1e-6));
      expect(popped!.$1.lng, closeTo(gps.lng, 1e-6));
      expect(popped!.$2, label);
      while (tester.takeException() != null) {}
      await harness.dispose();
    },
  );
}

typedef _MapResult = (ZonePoint, String)?;

/// Hôte de test qui récupère le résultat du `pop()` de la carte.
class _MapResultHost extends StatefulWidget {
  const _MapResultHost({required this.child, required this.onResult});

  final Widget child;
  final ValueChanged<_MapResult> onResult;

  @override
  State<_MapResultHost> createState() => _MapResultHostState();
}

class _MapResultHostState extends State<_MapResultHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final result = await Navigator.of(context).push<_MapResult>(
        MaterialPageRoute<_MapResult>(builder: (_) => widget.child),
      );
      if (mounted) widget.onResult(result);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
