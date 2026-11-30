import 'package:flutter/material.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../orders/domain/entities/order.dart';

/// Snapshot du client et du panier enregistré par l'API à la commande.
/// Le restaurateur sait ainsi qui a commandé, où livrer et quoi préparer,
/// sans deviner ni inventer de coordonnées (FR-08).
class OrderCustomerInfo extends StatelessWidget {
  const OrderCustomerInfo({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final contact = <String>[
      if (order.contactName != null && order.contactName!.trim().isNotEmpty)
        order.contactName!.trim(),
      if (order.contactPhone != null && order.contactPhone!.trim().isNotEmpty)
        order.contactPhone!.trim(),
    ];
    if (contact.isNotEmpty) {
      children.add(
        Row(
          children: [
            const Icon(LucideIcons.user, size: 16, color: KimchiColors.inkSoft),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                contact.join(' · '),
                style: KimchiTheme.caption.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final landmark = order.address?.trim();
    if (landmark != null && landmark.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.mapPin,
                size: 16,
                color: KimchiColors.inkSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${t('restaurant.orders.landmark')} : $landmark',
                  style: KimchiTheme.caption,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (order.items.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(t('restaurant.orders.food'), style: KimchiTheme.caption),
        ),
      );
      for (final item in order.items) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                Expanded(child: Text(item.name, style: KimchiTheme.caption)),
                Text(
                  t('restaurant.orders.quantity', {'qty': '${item.qty}'}),
                  style: KimchiTheme.caption,
                ),
              ],
            ),
          ),
        );
      }
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
