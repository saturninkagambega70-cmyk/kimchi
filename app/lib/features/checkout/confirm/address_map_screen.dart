import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/domain/delivery.dart';
import '../../../core/i18n/i18n.dart';
import '../../../core/map/kimchi_map.dart';
import '../../../app/navigation.dart';
import '../../account/domain/entities/address.dart';
import '../../account/presentation/bloc/account_bloc.dart';
import '../../account/presentation/bloc/account_event.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/kimchi_icons.dart';
import '../../../widgets/press_scale.dart';
import 'checkout_widgets.dart';
import 'tile_config.dart';

/// Page carte — plein écran + sheet repères (logique Quartier + Repère,
/// jamais d'adresse postale) : pin fixe au centre, la carte bouge ; bulle =
/// quartier courant ou repère saisi (jamais de rue détectée, pas de géocodage).
/// Pan/zoom libre, seul le centre au confirm est vérifié (bbox Ouaga).
/// Retour : `pop((ZonePoint, String))` ou null si abandon.
class AddressMapScreen extends StatefulWidget {
  const AddressMapScreen({super.key, required this.initialPin, this.landmark});

  final ZonePoint? initialPin;
  final String? landmark;

  @override
  State<AddressMapScreen> createState() => _AddressMapScreenState();
}

class _AddressMapScreenState extends State<AddressMapScreen> {
  final _mapController = MapController();
  late final TextEditingController _landmarkController;
  late LatLng _center;
  bool _gpsBusy = false;
  bool _gpsDenied = false;

  static final _defaultCenter = LatLng(
    (ouagaBounds.minLat + ouagaBounds.maxLat) / 2,
    (ouagaBounds.minLng + ouagaBounds.maxLng) / 2,
  );

  // Sheet : 42 % par défaut, 25 % replié, 85 % déplié.
  static const _sheetInitial = 0.42;
  static const _sheetMin = 0.25;
  static const _sheetMax = 0.85;

  @override
  void initState() {
    super.initState();
    final pin = widget.initialPin;
    _center = pin == null ? _defaultCenter : LatLng(pin.lat, pin.lng);
    _landmarkController = TextEditingController(text: widget.landmark ?? '');
  }

  @override
  void dispose() {
    _mapController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  bool get _inZone =>
      inOuaga(ZonePoint(lat: _center.latitude, lng: _center.longitude));

  Future<void> _goToGps() async {
    if (_gpsBusy) return;
    setState(() {
      _gpsBusy = true;
      _gpsDenied = false;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _gpsDenied = true);
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      _mapController.move(LatLng(pos.latitude, pos.longitude), 15);
      if (mounted) {
        setState(() => _center = LatLng(pos.latitude, pos.longitude));
      }
    } catch (_) {
      if (mounted) setState(() => _gpsDenied = true);
    } finally {
      if (mounted) setState(() => _gpsBusy = false);
    }
  }

  ZonePoint get _pin =>
      ZonePoint(lat: _center.latitude, lng: _center.longitude);

  /// Confirme : sauvegarde le repère (si renseigné et nouveau) puis pop.
  void _confirm() {
    if (!_inZone) return;
    final account = context.read<AccountBloc>();
    final mark = _landmarkController.text.trim();
    final lat = _center.latitude;
    final lng = _center.longitude;
    final zoneId = currentZoneId();
    final duplicate = account.state.addresses.any(
      (a) => a.line == mark && a.lat == lat && a.lng == lng,
    );
    if (mark.isNotEmpty && !duplicate) {
      account.add(
        AddressAdded(
          AddressInput(
            label: t('client.zones.$zoneId'),
            line: mark,
            zoneId: zoneId,
            lat: lat,
            lng: lng,
          ),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop((_pin, mark));
  }

  /// Sélection d'un repère enregistré : pop immédiat avec ses valeurs.
  void _selectSaved(Address address) {
    final lat = address.lat;
    final lng = address.lng;
    if (lat == null || lng == null) return;
    Navigator.of(context).pop((ZonePoint(lat: lat, lng: lng), address.line));
  }

  Future<void> _editSaved(Address address, String current) async {
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KimchiColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        ),
        title: Text(
          t('client.address.editLandmark'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 280,
          style: const TextStyle(fontSize: 14, color: KimchiColors.ink),
          decoration: InputDecoration(
            filled: true,
            fillColor: KimchiColors.sand,
            contentPadding: const EdgeInsets.all(12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(KimchiRadius.lg),
              borderSide: const BorderSide(color: KimchiColors.sandStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(KimchiRadius.lg),
              borderSide: const BorderSide(color: KimchiColors.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              t('client.address.cancel'),
              style: const TextStyle(color: KimchiColors.inkSoft),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(
              t('client.address.save'),
              style: const TextStyle(
                color: KimchiColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty && mounted) {
      context.read<AccountBloc>().add(
        AddressUpdated(
          Address(
            id: address.id,
            label: address.label,
            line: result,
            zoneId: address.zoneId,
            lat: address.lat,
            lng: address.lng,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inZone = _inZone;
    final zoneName = t('client.zones.${currentZoneId()}');
    final mark = _landmarkController.text.trim();
    final bubble = mark.isNotEmpty ? mark : zoneName;
    final media = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // 1. Carte plein écran.
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 14,
              onPositionChanged: (pos, _) {
                final c = pos.center;
                if (c != _center) setState(() => _center = c);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: TileConfig.tileUrlTemplate,
                userAgentPackageName: TileConfig.userAgentPackageName,
              ),
            ],
          ),

          // 2. Pin central fixe + bulle (quartier ou repère, jamais de rue).
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: KimchiColors.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      bubble,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: KimchiColors.surface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Icon(
                    LucideIcons.mapPin,
                    size: 40,
                    color: KimchiColors.primary,
                  ),
                ],
              ),
            ),
          ),

          // 3. Fermer (haut-gauche).
          Positioned(
            top: media.padding.top + 12,
            left: 16,
            child: PressScale(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: KimchiColors.surface,
                  shape: BoxShape.circle,
                  boxShadow: KimchiShadows.card,
                ),
                child: const Icon(
                  LucideIcons.x,
                  size: 20,
                  color: KimchiColors.ink,
                ),
              ),
            ),
          ),

          // 4. Attribution OSM (haut-droite, toujours visible).
          Positioned(
            top: media.padding.top + 20,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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

          // 5. Bannière hors-zone (sous la barre de statut).
          if (!inZone)
            Positioned(
              top: media.padding.top + 64,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KimchiColors.surface,
                  borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                  border: Border.all(color: KimchiColors.primary),
                  boxShadow: KimchiShadows.card,
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.alertTriangle,
                      size: 18,
                      color: KimchiColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t('client.location.outOfZone'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: KimchiColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 6. Recentrage GPS (au-dessus du sheet).
          Positioned(
            right: 16,
            bottom: media.size.height * _sheetInitial + 12,
            child: PressScale(
              onTap: _gpsDenied ? () {} : _goToGps,
              child: Opacity(
                opacity: _gpsDenied ? 0.4 : 1,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: KimchiColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: KimchiShadows.card,
                  ),
                  child: _gpsBusy
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          LucideIcons.locateFixed,
                          color: KimchiColors.primary,
                        ),
                ),
              ),
            ),
          ),

          // 7. Sheet repères.
          DraggableScrollableSheet(
            initialChildSize: _sheetInitial,
            minChildSize: _sheetMin,
            maxChildSize: _sheetMax,
            builder: (context, scrollController) {
              final saved = context.watch<AccountBloc>().state.addresses;
              return Container(
                decoration: BoxDecoration(
                  color: KimchiColors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  boxShadow: KimchiShadows.card,
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: KimchiColors.sandStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t('client.address.where_to_deliver'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: KimchiColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t('client.address.burkina_delivery_points', {
                        'zone': zoneName,
                      }),
                      style: const TextStyle(
                        fontSize: 13,
                        color: KimchiColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (saved.isEmpty)
                      Text(
                        t('client.location.noSavedAddress'),
                        style: KimchiTheme.caption,
                      )
                    else
                      for (var i = 0; i < saved.length; i++)
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: i == saved.length - 1 ? 0 : 12,
                          ),
                          child: _SavedAddressRow(
                            address: saved[i],
                            onTap: () => _selectSaved(saved[i]),
                            onEdit: () => _editSaved(saved[i], saved[i].line),
                          ),
                        ),
                    const SizedBox(height: 16),
                    if (_gpsDenied)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          t('client.location.gpsDenied'),
                          style: KimchiTheme.caption,
                        ),
                      ),
                    KimchiConfirmField(
                      controller: _landmarkController,
                      hint: t('client.address.add_landmark'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    PressScale(
                      onTap: inZone ? _confirm : () {},
                      child: Opacity(
                        opacity: inZone ? 1 : 0.4,
                        child: Container(
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: KimchiColors.primary,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: KimchiShadows.card,
                          ),
                          child: Text(
                            t('client.address.confirm_position'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: KimchiColors.ivory,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Ligne repère enregistré — pastille `sand` + quartier + repère + crayon.
class _SavedAddressRow extends StatelessWidget {
  const _SavedAddressRow({
    required this.address,
    required this.onTap,
    required this.onEdit,
  });

  final Address address;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                LucideIcons.mapPin,
                size: 20,
                color: KimchiColors.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('client.zones.${address.zoneId ?? currentZoneId()}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: KimchiColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    address.line,
                    style: const TextStyle(
                      fontSize: 13,
                      color: KimchiColors.inkSoft,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            PressScale(
              onTap: onEdit,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: KimchiColors.sand,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  LucideIcons.pencil,
                  size: 18,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
