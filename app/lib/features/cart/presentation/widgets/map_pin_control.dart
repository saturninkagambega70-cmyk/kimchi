import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/domain/delivery.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../checkout/presentation/widgets/tile_config.dart';

/// Capture du pin sur fond de carte OSM (phase test : tuiles en ligne,
/// voir [TileConfig]).
///
/// Meme API et meme interaction que l'ancien controle schematique :
/// tap/drag pour positionner le pin, borne a la bbox Ouaga. La carte est
/// volontairement non pannable/zoomable pour preserver ce geste ; seul
/// [TileConfig] connait l'URL du serveur de tuiles (jamais hardcodee ici).
class MapPinControl extends StatefulWidget {
  const MapPinControl({super.key, required this.pin, required this.onPin});

  final ZonePoint? pin;
  final ValueChanged<ZonePoint> onPin;

  // Miroir de [kimchi_map.ouagaBounds] — gardé en littéraux car un accès
  // de champ de record n'est pas une expression const (source unique : kimchi_map).
  static const bounds = (
    minLat: 12.25,
    maxLat: 12.45,
    minLng: -1.62,
    maxLng: -1.42,
  );

  @override
  State<MapPinControl> createState() => _MapPinControlState();
}

class _MapPinControlState extends State<MapPinControl> {
  final _mapController = MapController();

  static LatLngBounds get _bounds => LatLngBounds(
    LatLng(MapPinControl.bounds.minLat, MapPinControl.bounds.minLng),
    LatLng(MapPinControl.bounds.maxLat, MapPinControl.bounds.maxLng),
  );

  void _place(Offset local) {
    final latLng = _mapController.camera.screenOffsetToLatLng(local);
    final b = MapPinControl.bounds;
    widget.onPin(
      ZonePoint(
        lng: latLng.longitude.clamp(b.minLng, b.maxLng),
        lat: latLng.latitude.clamp(b.minLat, b.maxLat),
      ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pin = widget.pin;
    final b = MapPinControl.bounds;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = 224.0;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => _place(d.localPosition),
          onPanUpdate: (d) => _place(d.localPosition),
          child: Container(
            width: constraints.maxWidth,
            height: height,
            decoration: BoxDecoration(
              color: const Color(0xFFF7EFE6),
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              border: Border.all(color: KimchiColors.sandStrong),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(
                      (b.minLat + b.maxLat) / 2,
                      (b.minLng + b.maxLng) / 2,
                    ),
                    initialZoom: 13,
                    // Le geste tap/drag appartient au placement du pin :
                    // la carte ne se deplace pas sous le doigt.
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    cameraConstraint: CameraConstraint.contain(bounds: _bounds),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: TileConfig.tileUrlTemplate,
                      userAgentPackageName: TileConfig.userAgentPackageName,
                    ),
                    if (pin != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(pin.lat, pin.lng),
                            width: 32,
                            height: 32,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              LucideIcons.mapPin,
                              size: 32,
                              color: KimchiColors.primary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (pin == null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        t('client.location.pinHint'),
                        textAlign: TextAlign.center,
                        style: KimchiTheme.caption,
                      ),
                    ),
                  ),
                // Attribution legale obligatoire (ODbL), quel que soit le
                // serveur de tuiles utilise.
                Positioned(
                  right: 6,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: KimchiColors.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      TileConfig.attribution,
                      style: const TextStyle(
                        fontSize: 10,
                        color: KimchiColors.inkSoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
