import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/press_scale.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/address.dart';
import '../bloc/account_bloc.dart';
import '../bloc/account_event.dart';
import '../bloc/account_state.dart';

/// CRUD des adresses de livraison. Le formulaire est volontairement sobre :
/// libellé, repère et zone — jamais de GPS simulé (FR-08).
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

enum _FormMode { none, add, edit }

enum _PendingAction { add, update, remove }

class _AddressesScreenState extends State<AddressesScreen> {
  final _label = TextEditingController();
  final _line = TextEditingController();
  final _zone = TextEditingController();

  _FormMode _form = _FormMode.none;
  Address? _editing;
  _PendingAction? _pending;
  String? _flash;
  String? _validationError;

  late final AccountBloc _bloc;
  StreamSubscription<AccountState>? _subscription;

  @override
  void initState() {
    super.initState();
    _bloc = context.read<AccountBloc>();
    _subscription = _bloc.stream.listen(_onAccountState);
    if (_bloc.state.status == AccountStatus.initial) {
      AuthUser? user;
      try {
        user = context.read<AuthBloc>().state.user;
      } on Object {
        // Widget isolé sans AuthBloc : rester en mode invité.
      }
      _bloc.add(AccountStarted(user: user));
    }
  }

  void _onAccountState(AccountState state) {
    if (!mounted || _pending == null) return;
    if (state.status == AccountStatus.content) {
      setState(() {
        _flash = switch (_pending!) {
          _PendingAction.add => t('account.addressesSaved'),
          _PendingAction.update => t('account.addressesUpdated'),
          _PendingAction.remove => t('account.addressesRemoved'),
        };
        _pending = null;
        _form = _FormMode.none;
        _editing = null;
        _validationError = null;
        _label.clear();
        _line.clear();
        _zone.clear();
      });
    } else if (state.status == AccountStatus.failure) {
      setState(() => _pending = null);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _label.dispose();
    _line.dispose();
    _zone.dispose();
    super.dispose();
  }

  void _startAdd() {
    setState(() {
      _form = _FormMode.add;
      _editing = null;
      _validationError = null;
      _label.clear();
      _line.clear();
      _zone.clear();
    });
  }

  void _startEdit(Address address) {
    setState(() {
      _form = _FormMode.edit;
      _editing = address;
      _validationError = null;
      _label.text = address.label;
      _line.text = address.line;
      _zone.text = address.zoneId ?? '';
    });
  }

  void _cancelForm() {
    setState(() {
      _form = _FormMode.none;
      _editing = null;
      _validationError = null;
    });
  }

  void _save() {
    final label = _label.text.trim();
    final line = _line.text.trim();
    final zone = _zone.text.trim();
    if (label.isEmpty || line.length < 3) {
      setState(() => _validationError = t('account.addressesError'));
      return;
    }
    final zoneId = zone.isEmpty ? null : zone;
    if (_form == _FormMode.edit && _editing != null) {
      _pending = _PendingAction.update;
      _bloc.add(
        AddressUpdated(
          _editing!.copyWith(label: label, line: line, zoneId: zoneId),
        ),
      );
      return;
    }
    _pending = _PendingAction.add;
    _bloc.add(
      AddressAdded(AddressInput(label: label, line: line, zoneId: zoneId)),
    );
  }

  void _remove(Address address) {
    final id = address.id;
    if (id == null) return;
    _pending = _PendingAction.remove;
    _bloc.add(AddressRemoved(id));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccountBloc>().state;
    final addresses = state.addresses;
    final showLoading =
        state.status == AccountStatus.loading && addresses.isEmpty;
    final showError =
        state.status == AccountStatus.failure && addresses.isEmpty;

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      body: SafeArea(
        top: true,
        bottom: false,
        child: SingleChildScrollView(
          padding: KimchiLayout.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PressScale(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: KimchiColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: KimchiColors.sandStrong),
                        boxShadow: KimchiShadows.card,
                      ),
                      child: const Icon(
                        LucideIcons.arrowLeft,
                        size: 20,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t('account.addresses'),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (showLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: KimchiColors.primary,
                    ),
                  ),
                )
              else if (showError)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Text(
                        t('account.addressesError'),
                        style: KimchiTheme.caption,
                      ),
                      const SizedBox(height: 12),
                      PressScale(
                        onTap: () => _bloc.retry(),
                        child: Text(
                          t('auth.retry'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: KimchiColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                if (_flash != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _flash!,
                      style: KimchiTheme.caption.copyWith(
                        color: KimchiColors.primary,
                      ),
                    ),
                  ),
                if (_form != _FormMode.none) _buildForm(),
                if (addresses.isEmpty && _form == _FormMode.none)
                  EmptyState(
                    icon: LucideIcons.mapPin,
                    title: t('account.emptyAddresses'),
                    hint: t('account.emptyAddressesHint'),
                    action: _primaryButton(
                      label: t('account.addressesAdd'),
                      onTap: _startAdd,
                    ),
                  )
                else ...[
                  if (addresses.isNotEmpty && _form == _FormMode.none)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _primaryButton(
                        label: t('account.addressesAdd'),
                        onTap: _startAdd,
                      ),
                    ),
                  for (final address in addresses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AddressCard(
                        address: address,
                        onEdit: () => _startEdit(address),
                        onRemove: () => _remove(address),
                      ),
                    ),
                ],
                if (state.status == AccountStatus.failure)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      t('account.addressesError'),
                      style: KimchiTheme.caption,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
          Text(
            _form == _FormMode.edit
                ? t('account.addressesEdit')
                : t('account.addressesAdd'),
            style: KimchiTheme.h3,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _label,
            style: KimchiTheme.body,
            decoration: InputDecoration(
              labelText: t('account.addressesLabel'),
              filled: true,
              fillColor: KimchiColors.sand.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _line,
            style: KimchiTheme.body,
            decoration: InputDecoration(
              labelText: t('account.addressesLine'),
              filled: true,
              fillColor: KimchiColors.sand.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _zone,
            style: KimchiTheme.body,
            decoration: InputDecoration(
              labelText: t('account.addressesZone'),
              filled: true,
              fillColor: KimchiColors.sand.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
            ),
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 8),
            Text(
              _validationError!,
              style: KimchiTheme.caption.copyWith(color: KimchiColors.inkSoft),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _secondaryButton(
                  label: t('account.addressesCancel'),
                  onTap: _cancelForm,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _primaryButton(
                  label: t('account.addressesSave'),
                  onTap: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _primaryButton({required String label, required VoidCallback onTap}) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KimchiColors.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: KimchiShadows.card,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: KimchiColors.ivory,
          ),
        ),
      ),
    );
  }

  Widget _secondaryButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: KimchiColors.ink,
          ),
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.onEdit,
    required this.onRemove,
  });

  final Address address;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KimchiColors.sand,
              borderRadius: BorderRadius.circular(KimchiRadius.lg),
            ),
            child: const Icon(
              LucideIcons.mapPin,
              size: 18,
              color: KimchiColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  address.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
                Text(
                  address.line,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KimchiTheme.caption,
                ),
                if (address.zoneId != null)
                  Text(
                    '${t('account.addressesZone')} · ${address.zoneId}',
                    style: KimchiTheme.caption,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PressScale(
            onTap: onEdit,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                LucideIcons.pencil,
                size: 18,
                color: KimchiColors.inkSoft,
              ),
            ),
          ),
          PressScale(
            onTap: onRemove,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                LucideIcons.trash2,
                size: 18,
                color: KimchiColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
