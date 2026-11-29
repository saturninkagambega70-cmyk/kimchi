import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../widgets/press_scale.dart';

/// Pilule d'ouverture du restaurant — PressScale, aucun ripple Material.
class AcceptingOrdersPill extends StatelessWidget {
  const AcceptingOrdersPill({
    super.key,
    required this.value,
    required this.busy,
    required this.onToggle,
  });

  final bool value;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final background = value
        ? KimchiColors.openChipBg
        : KimchiColors.closedChipBg;
    final foreground = value
        ? KimchiColors.openChipFg
        : KimchiColors.closedChipFg;
    return PressScale(
      onTap: busy ? () {} : onToggle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              value ? LucideIcons.check : LucideIcons.x,
              size: 16,
              color: foreground,
            ),
            const SizedBox(width: 6),
            Text(
              busy
                  ? t('restaurant.orders.actions.saving')
                  : t(
                      value
                          ? 'restaurant.space.acceptingOrders'
                          : 'restaurant.space.acceptingOrdersOff',
                    ),
              style: KimchiTheme.caption.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Champ de commande minimale (XOF entier) partagé par les espaces
/// restaurant et admin. Le sauvegarde est un PressScale, pas un bouton
/// Material à ripple.
class MinOrderField extends StatefulWidget {
  const MinOrderField({
    super.key,
    required this.initialXof,
    required this.busy,
    required this.onSave,
  });

  final int initialXof;
  final bool busy;
  final ValueChanged<int> onSave;

  @override
  State<MinOrderField> createState() => _MinOrderFieldState();
}

class _MinOrderFieldState extends State<MinOrderField> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.initialXof}',
  );
  String? _error;

  @override
  void didUpdateWidget(MinOrderField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialXof != oldWidget.initialXof) {
      _controller.text = '${widget.initialXof}';
      _error = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 0) {
      setState(() => _error = t('restaurant.profile.errors.invalidNumber'));
      return;
    }
    setState(() => _error = null);
    widget.onSave(value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          enabled: !widget.busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: t('restaurant.profile.minOrderXof'),
            errorText: _error,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(KimchiRadius.md),
              borderSide: const BorderSide(color: KimchiColors.sandStrong),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(KimchiRadius.md),
              borderSide: const BorderSide(color: KimchiColors.sandStrong),
            ),
          ),
          style: KimchiTheme.body,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: PressScale(
            onTap: widget.busy ? () {} : _save,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
              ),
              child: Text(
                widget.busy
                    ? t('restaurant.orders.actions.saving')
                    : t('restaurant.profile.save'),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
