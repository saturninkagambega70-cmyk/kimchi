import 'package:equatable/equatable.dart';

/// Domaine pur : demande « devenir restaurateur ». Aucun Flutter, aucun Dio.
enum PartnerRequestStatus { pending, approved, rejected }

PartnerRequestStatus partnerStatusFrom(String value) => switch (value) {
  'approved' => PartnerRequestStatus.approved,
  'rejected' => PartnerRequestStatus.rejected,
  _ => PartnerRequestStatus.pending,
};

final class PartnerRequestInput extends Equatable {
  const PartnerRequestInput({
    required this.orgName,
    required this.restaurantName,
    required this.adminName,
    required this.email,
    this.phone,
  });

  final String orgName;
  final String restaurantName;
  final String adminName;
  final String email;
  final String? phone;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'orgName': orgName,
    'restaurantName': restaurantName,
    'adminName': adminName,
    'email': email,
    'phone': ?phone,
  };

  @override
  List<Object?> get props => [orgName, restaurantName, adminName, email, phone];
}

final class PartnerRequest extends Equatable {
  const PartnerRequest({
    required this.id,
    required this.orgName,
    required this.restaurantName,
    required this.adminName,
    required this.email,
    required this.zoneId,
    required this.status,
    this.phone,
  });

  final String id;
  final String orgName;
  final String restaurantName;
  final String adminName;
  final String email;
  final String zoneId;
  final PartnerRequestStatus status;
  final String? phone;

  @override
  List<Object?> get props => [
    id,
    orgName,
    restaurantName,
    adminName,
    email,
    zoneId,
    status,
    phone,
  ];
}
