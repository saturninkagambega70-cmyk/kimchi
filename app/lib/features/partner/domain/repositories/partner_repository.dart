import '../../../../core/error/errors.dart';
import '../entities/partner_request.dart';

/// Contrat pur : une demande par compte, l'identité vient toujours du JWT.
abstract interface class PartnerRepository {
  Future<Result<PartnerRequest, Failure>> submit(PartnerRequestInput input);

  /// `null` lorsque le compte n'a encore rien soumis.
  Future<Result<PartnerRequest?, Failure>> mine();
}
