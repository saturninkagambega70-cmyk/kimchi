import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/press_scale.dart';
import '../../../restaurant_space/presentation/widgets/restaurant_operation_controls.dart';
import '../bloc/admin_bloc.dart';

/// Espace admin : compteurs réels de `GET /admin/overview` et réglages d'un
/// restaurant via `PATCH /admin/restaurants/:id`.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final TextEditingController _restaurantIdController = TextEditingController();
  final TextEditingController _minOrderController = TextEditingController();
  bool _acceptingOrders = true;
  String? _formError;

  @override
  void initState() {
    super.initState();
    final bloc = BlocProvider.of<AdminBloc>(context);
    if (bloc.state.status == AdminStatus.initial) {
      bloc.add(const AdminStarted());
    }
  }

  @override
  void dispose() {
    _restaurantIdController.dispose();
    _minOrderController.dispose();
    super.dispose();
  }

  void _patchMinOrder(AdminBloc bloc, int valueXof) {
    final id = _restaurantIdController.text.trim();
    if (id.isEmpty) {
      setState(() => _formError = t('admin.provision.errors.missingFields'));
      return;
    }
    setState(() => _formError = null);
    bloc.add(AdminRestaurantPatched(id, minOrderXof: valueXof));
  }

  void _patchRestaurant(AdminBloc bloc) {
    final id = _restaurantIdController.text.trim();
    if (id.isEmpty) {
      setState(() => _formError = t('admin.provision.errors.missingFields'));
      return;
    }
    final rawMin = _minOrderController.text.trim();
    final min = rawMin.isEmpty ? null : int.tryParse(rawMin);
    if (rawMin.isNotEmpty && (min == null || min < 0)) {
      setState(() => _formError = t('restaurant.profile.errors.invalidNumber'));
      return;
    }
    setState(() => _formError = null);
    bloc.add(
      AdminRestaurantPatched(
        id,
        acceptingOrders: _acceptingOrders,
        minOrderXof: min,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = BlocProvider.of<AdminBloc>(context);
    final state = context.watch<AdminBloc>().state;

    return Scaffold(
      backgroundColor: KimchiColors.backgroundWarm,
      body: SafeArea(
        top: true,
        bottom: false,
        child: KimchiContentFrame(
          backgroundColor: KimchiColors.backgroundWarm,
          child: SingleChildScrollView(
            padding: KimchiLayout.pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('admin.overview.title'),
                        style: KimchiTheme.h2,
                      ),
                    ),
                    PressScale(
                      onTap: () => bloc.add(const AdminRefreshed()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.history,
                              size: 16,
                              color: KimchiColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              t('admin.overview.refresh'),
                              style: KimchiTheme.caption.copyWith(
                                color: KimchiColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _body(bloc, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AdminBloc bloc, AdminState state) {
    if (state.status == AdminStatus.initial ||
        (state.status == AdminStatus.loading && state.overview == null)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            children: [
              const CircularProgressIndicator(color: KimchiColors.primary),
              const SizedBox(height: 12),
              Text(t('admin.overview.loading'), style: KimchiTheme.caption),
            ],
          ),
        ),
      );
    }

    if (state.status == AdminStatus.failure && state.overview == null) {
      return _errorRetry(() => bloc.add(const AdminRefreshed()));
    }

    final overview = state.overview;
    if (overview == null) {
      return _errorRetry(() => bloc.add(const AdminRefreshed()));
    }

    final children = <Widget>[];
    if (state.failure != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _errorRetry(() => bloc.add(const AdminRefreshed())),
        ),
      );
    }

    children.add(
      LayoutBuilder(
        builder: (context, constraints) {
          final tileWidth = constraints.maxWidth < 200
              ? constraints.maxWidth
              : (constraints.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: tileWidth,
                child: _StatTile(
                  label: t('admin.overview.restaurants'),
                  value: '${overview.restaurants}',
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: _StatTile(
                  label: t('admin.overview.menuItems'),
                  value: '${overview.menuItems}',
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: _StatTile(
                  label: t('admin.overview.users'),
                  value: '${overview.users}',
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: _StatTile(
                  label: t('admin.overview.deliveredRevenue'),
                  value: formatXof(overview.deliveredRevenueXof),
                ),
              ),
            ],
          );
        },
      ),
    );
    children.add(const SizedBox(height: 20));
    children.add(
      Text(t('admin.overview.ordersByStatus'), style: KimchiTheme.h3),
    );
    children.add(const SizedBox(height: 8));
    children.add(_statusList(overview.ordersByStatus));
    children.add(const SizedBox(height: 20));
    children.add(_patchCard(bloc, state));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _statusList(Map<String, int> ordersByStatus) {
    final statuses = ordersByStatus.keys.toList()
      ..sort((a, b) => _statusOrderIndex(a).compareTo(_statusOrderIndex(b)));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        children: [
          for (final (index, status) in statuses.indexed)
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(_statusLabelKey(status)),
                        style: KimchiTheme.body,
                      ),
                    ),
                    Text(
                      '${ordersByStatus[status] ?? 0}',
                      style: KimchiTheme.cardTitle,
                    ),
                  ],
                ),
                if (index < statuses.length - 1)
                  const Divider(color: KimchiColors.sandStrong),
              ],
            ),
        ],
      ),
    );
  }

  Widget _patchCard(AdminBloc bloc, AdminState state) {
    final patched = state.operation;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.slidersHorizontal,
                size: 18,
                color: KimchiColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('admin.overview.restaurants'),
                  style: KimchiTheme.h3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _restaurantIdController,
            enabled: !state.pending,
            decoration: InputDecoration(
              labelText: t('admin.overview.restaurants'),
              errorText: _formError,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.md),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
            ),
            style: KimchiTheme.body,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: AcceptingOrdersPill(
              value: _acceptingOrders,
              busy: state.pending,
              onToggle: () =>
                  setState(() => _acceptingOrders = !_acceptingOrders),
            ),
          ),
          const SizedBox(height: 12),
          MinOrderField(
            initialXof: patched?.minOrderXof ?? 0,
            busy: state.pending,
            onSave: (value) => _patchMinOrder(bloc, value),
          ),
          const SizedBox(height: 12),
          if (patched != null && !state.pending && state.failure == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${t('admin.overview.restaurantUpdated')} ${patched.name}',
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.success,
                ),
              ),
            ),
          PressScale(
            onTap: state.pending ? () {} : () => _patchRestaurant(bloc),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: KimchiColors.primary,
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
              ),
              child: Center(
                child: Text(
                  state.pending
                      ? t('restaurant.orders.actions.saving')
                      : t('restaurant.profile.save'),
                  style: KimchiTheme.caption.copyWith(
                    color: KimchiColors.ivory,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorRetry(VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KimchiColors.closedChipBg,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('admin.overview.error'),
            style: KimchiTheme.body.copyWith(color: KimchiColors.closedChipFg),
          ),
          const SizedBox(height: 8),
          PressScale(
            onTap: onRetry,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t('auth.retry'),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.closedChipFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: KimchiTheme.caption),
          const SizedBox(height: 6),
          Text(value, style: KimchiTheme.h3),
        ],
      ),
    );
  }
}

/// Libellés des statuts présents dans l'enveloppe API — clés i18n existantes.
const Map<String, String> _statusLabelKeys = {
  'placed': 'client.orders.status.held',
  'accepted': 'client.orders.status.accepted',
  'preparing': 'client.orders.status.preparing',
  'ready': 'client.orders.status.ready',
  'picked_up': 'client.orders.status.picked_up',
  'delivered': 'client.orders.status.delivered',
  'cancelled': 'client.orders.status.cancelled',
  'rejected': 'client.orders.status.rejected',
  'refused': 'client.orders.status.refused',
};

const Map<String, int> _statusOrder = {
  'placed': 0,
  'accepted': 1,
  'preparing': 2,
  'ready': 3,
  'picked_up': 4,
  'delivered': 5,
  'cancelled': 6,
};

String _statusLabelKey(String status) =>
    _statusLabelKeys[status] ?? 'restaurant.orders.status.$status';
int _statusOrderIndex(String status) => _statusOrder[status] ?? 99;
