import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/delivery.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/location/location_picker.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/map/kimchi_map.dart';
import '../../../../app/navigation.dart';
import '../../../account/domain/entities/address.dart';
import '../../../account/presentation/bloc/account_bloc.dart';
import '../../../account/presentation/bloc/account_event.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../widgets/press_scale.dart';
import '../widgets/checkout_widgets.dart';
import '../widgets/tile_config.dart';

/// Page carte — plein écran + sheet repères (logique Quartier + Repère,
/// jamais d'adresse postale). Le repère rouge est ancré à des coordonnées :
/// la carte se déplace librement sous lui, un tap pose le repère où l'on
/// touche, et le point GPS bleu (quand il est connu) reste distinct.
/// Bulle = quartier courant ou repère saisi (jamais de rue ni géocodage).
/// Pan/zoom libres (boutons +, -, pincement, molette), seul le repère au
/// confirm est vérifié (bboxes Ouaga + Koudougou).
/// Retour : `pop((ZonePoint, String))`.
class AddressMapScreen extends StatefulWidget {
  const AddressMapScreen({
    super.key,
    required this.initialPin,
    this.landmark,
    this.locationService,
  });

  final ZonePoint? initialPin;
  final String? landmark;

  /// Injectable pour les tests widget : aucun plugin natif, aucune permission
  /// réelle demandée pendant `flutter test`.
  final LocationService? locationService;

  @override
  State<AddressMapScreen> createState() => _AddressMapScreenState();
}

class _AddressMapScreenState extends State<AddressMapScreen>
    with TickerProviderStateMixin {
  final _mapController = MapController();
  late final TextEditingController _landmarkController;
  late final LocationService _location;
  late final AnimationController _flyController;
  late LatLng _center;
  late LatLng _pin;
  LatLng? _myPosition;
  double _zoom = 14;
  bool _locating = false;
  Animation<Offset>? _flight;
  double _flightZoom = 14;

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
    _pin = _center;
    _location = widget.locationService ?? defaultLocationService();
    _flyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _landmarkController = TextEditingController(text: widget.landmark ?? '');
    // Le point GPS est une information, pas le repère de livraison : on le
    // relève dès l'ouverture (silencieusement en cas d'échec) pour qu'il
    // soit visible sans attendre un tap sur « Ma position ».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showMyPositionOnOpen();
    });
  }

  @override
  void dispose() {
    _flyController
      ..removeListener(_onFlightTick)
      ..dispose();
    _mapController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  ZonePoint get _pinPoint => ZonePoint(lat: _pin.latitude, lng: _pin.longitude);

  bool get _inZone => inCoveredZone(_pinPoint);

  /// Zone du repère (Koudougou si le pin y est, sinon zone active) : elle
  /// suit les coordonnées confirmées, pas le choix d'onboarding périmé.
  String get _zoneId => coveredZoneId(_pinPoint, currentZoneId());

  /// Vol animé court : le marqueur est posé immédiatement, la caméra le rejoint
  /// sans déplacement brutal (450 ms), puis reste libre (pan/pincement/molette).
  void _flyTo(LatLng target, {required double zoom}) {
    final begin = _center;
    _flightZoom = zoom;
    _flight =
        Tween<Offset>(
          begin: Offset(begin.latitude, begin.longitude),
          end: Offset(target.latitude, target.longitude),
        ).animate(
          CurvedAnimation(parent: _flyController, curve: Curves.easeOutCubic),
        );
    _flyController
      ..removeListener(_onFlightTick)
      ..addListener(_onFlightTick)
      ..forward(from: 0);
  }

  void _onFlightTick() {
    final flight = _flight;
    if (flight == null || !mounted) return;
    final value = flight.value;
    _mapController.move(LatLng(value.dx, value.dy), _flightZoom);
  }

  void _changeZoom(double delta) {
    _flyTo(_center, zoom: (_zoom + delta).clamp(2.0, 19.0).toDouble());
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    final position = await pickCurrentLocation(context, service: _location);
    if (!mounted) return;
    setState(() => _locating = false);
    if (position == null) return;
    final target = LatLng(position.lat, position.lng);
    setState(() {
      _pin = target;
      _center = target;
      _myPosition = target;
      // Pré-remplissage honnête : l'utilisateur peut remplacer ce repère par
      // un point plus précis (portail, mosquée…) avant de confirmer.
      if (_landmarkController.text.trim().isEmpty) {
        _landmarkController.text = _coordinatesLabelFor(position);
      }
    });
    _flyTo(target, zoom: 15);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(t('client.location.positionFound')),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  /// Affiche la position réelle dès l'ouverture. Le repère rouge et le libellé
  /// ne bougent pas : seul le point bleu est ajouté, puis la caméra cadre les
  /// deux points pour que le GPS soit visible même si la carte était centrée
  /// ailleurs (ex. position à Koudougou, pin en Ouaga).
  Future<void> _showMyPositionOnOpen() async {
    final position = await pickCurrentLocation(
      context,
      service: _location,
      notifyOnFailure: false,
    );
    if (!mounted || position == null) return;
    final target = LatLng(position.lat, position.lng);
    setState(() => _myPosition = target);
    if (_pin.latitude == target.latitude &&
        _pin.longitude == target.longitude) {
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: [_pin, target],
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 96),
        maxZoom: 15,
      ),
    );
  }

  String _coordinatesLabelFor(GeoCoordinates position) =>
      t('client.location.coordinates', {
        'lat': position.lat.toStringAsFixed(5),
        'lng': position.lng.toStringAsFixed(5),
      });

  /// Confirme : sauvegarde le repère (si renseigné et nouveau) puis pop.
  void _confirm() {
    if (!_inZone) return;
    final account = context.read<AccountBloc>();
    final mark = _landmarkController.text.trim();
    final lat = _pin.latitude;
    final lng = _pin.longitude;
    final zoneId = _zoneId;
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
    if (mounted) {
      Navigator.of(
        context,
      ).pop((ZonePoint(lat: _pin.latitude, lng: _pin.longitude), mark));
    }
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
    final zoneName = t('client.zones.$_zoneId');
    final mark = _landmarkController.text.trim();
    final bubble = mark.isNotEmpty ? mark : zoneName;
    final media = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // 1. Carte plein écran : pan libre, pincement/molette, tap = pin.
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: _zoom,
              onTap: (_, point) {
                if (!mounted) return;
                setState(() => _pin = point);
              },
              onPositionChanged: (pos, _) {
                if (pos.center != _center || pos.zoom != _zoom) {
                  setState(() {
                    _center = pos.center;
                    _zoom = pos.zoom;
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: TileConfig.tileUrlTemplate,
                userAgentPackageName: TileConfig.userAgentPackageName,
              ),
              // Marqueur rouge Kimchi ancré aux coordonnées : il ne suit pas
              // la caméra, on peut déplacer la carte sous lui librement.
              MarkerLayer(
                markers: [
                  Marker(
                    point: _pin,
                    // Assez de place pour l'étiquette « GPS : lat, lng » même
                    // avec la hauteur de ligne héritée du thème : sinon le
                    // Column déborde de quelques pixels (bande jaune/noire).
                    width: 220,
                    height: 96,
                    alignment: Alignment.bottomCenter,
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
                  // Point GPS bleu : position réelle distincte du repère
                  // rouge que l'utilisateur choisit pour la livraison.
                  if (_myPosition != null)
                    Marker(
                      point: _myPosition!,
                      width: 18,
                      height: 18,
                      child: Container(
                        decoration: BoxDecoration(
                          color: KimchiColors.gps,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: KimchiColors.surface,
                            width: 2,
                          ),
                          boxShadow: KimchiShadows.card,
                        ),
                      ),
                    ),
                ],
              ),
            ],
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

          // 6. Zoom explicite (+/-), en plus du pincement et de la molette.
          Positioned(
            right: 16,
            bottom: media.size.height * _sheetInitial + 68,
            child: Column(
              children: [
                Tooltip(
                  message: t('client.location.zoomIn'),
                  child: PressScale(
                    onTap: () => _changeZoom(1),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: KimchiColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: KimchiShadows.card,
                      ),
                      child: const Icon(
                        LucideIcons.plus,
                        size: 18,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Tooltip(
                  message: t('client.location.zoomOut'),
                  child: PressScale(
                    onTap: () => _changeZoom(-1),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: KimchiColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: KimchiShadows.card,
                      ),
                      child: const Icon(
                        LucideIcons.minus,
                        size: 18,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 7. « Ma position » — libellé visible, icône GPS, permission et
          // position réelles demandées via le service injectable.
          Positioned(
            right: 16,
            bottom: media.size.height * _sheetInitial + 12,
            child: PressScale(
              onTap: _locating ? () {} : _locateMe,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: KimchiColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: KimchiShadows.card,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _locating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            LucideIcons.locateFixed,
                            size: 18,
                            color: KimchiColors.primary,
                          ),
                    const SizedBox(width: 8),
                    Text(
                      t('client.location.myPosition'),
                      style: KimchiTheme.body.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 8. Sheet repères.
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
