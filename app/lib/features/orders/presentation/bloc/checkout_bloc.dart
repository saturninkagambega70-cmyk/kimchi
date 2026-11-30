import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../../../core/utils/ids.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';

sealed class CheckoutEvent extends Equatable {
  const CheckoutEvent();

  @override
  List<Object?> get props => [];
}

/// Prépare le tunnel : le draft contient TOUTES les données saisies, mais
/// jamais de prix — le serveur recalcule systématiquement.
final class CheckoutStarted extends CheckoutEvent {
  const CheckoutStarted(this.draft);

  final CreateOrderInput draft;

  @override
  List<Object?> get props => [draft];
}

final class CheckoutDraftChanged extends CheckoutEvent {
  const CheckoutDraftChanged(this.draft);

  final CreateOrderInput draft;

  @override
  List<Object?> get props => [draft];
}

final class CheckoutSubmitted extends CheckoutEvent {
  const CheckoutSubmitted();
}

/// UN règlement, N commandes (une par restaurant). Chaque brouillon ne porte
/// que des ids + quantités : les prix sont recalculés par l'API.
final class CheckoutSubmittedAll extends CheckoutEvent {
  const CheckoutSubmittedAll(this.drafts);

  final List<CreateOrderInput> drafts;

  @override
  List<Object?> get props => [drafts];
}

/// Même tunnel, mais sans compte : chaque restaurant reçoit une commande
/// invitée et le bloc conserve le jeton opaque permettant de la suivre puis de
/// la récupérer lors de la création d'un compte.
final class CheckoutSubmittedAllAsGuest extends CheckoutEvent {
  const CheckoutSubmittedAllAsGuest(this.drafts);

  final List<CreateOrderInput> drafts;

  @override
  List<Object?> get props => [drafts];
}

enum CheckoutStatus { initial, submitting, success, failure }

final class CheckoutState extends Equatable {
  const CheckoutState({
    this.status = CheckoutStatus.initial,
    this.draft,
    this.orders = const <Order>[],
    this.guestTokens = const <String, String>{},
    this.failure,
  });

  final CheckoutStatus status;
  final CreateOrderInput? draft;
  final List<Order> orders;

  /// `orderId → jeton`, renseigné uniquement pour le parcours invité.
  final Map<String, String> guestTokens;
  final Failure? failure;

  FieldError? fieldError(String field) {
    final current = failure;
    return current is ServerFailure ? current.fieldError(field) : null;
  }

  bool get isSubmitting => status == CheckoutStatus.submitting;
  bool get isSuccess => status == CheckoutStatus.success;

  @override
  List<Object?> get props => [status, draft, orders, guestTokens, failure];
}

/// Checkout : une seule commande par restaurant, POST `/orders`.
///
/// Les erreurs 400/422 sont conservées avec le draft (aucune saisie perdue),
/// le succès expose les commandes créées ; le vidage du panier et la
/// redirection vers le suivi sont faits par l'UI qui écoute ce bloc.
class CheckoutBloc extends Bloc<CheckoutEvent, CheckoutState> {
  CheckoutBloc({required this.repository}) : super(const CheckoutState()) {
    on<CheckoutStarted>(_onStarted);
    on<CheckoutDraftChanged>(_onDraftChanged);
    on<CheckoutSubmitted>(_onSubmitted);
    on<CheckoutSubmittedAll>(_onSubmittedAll);
    on<CheckoutSubmittedAllAsGuest>(_onSubmittedAllAsGuest);
  }

  final OrdersRepository repository;

  void _onStarted(CheckoutStarted event, Emitter<CheckoutState> emit) {
    emit(CheckoutState(status: CheckoutStatus.initial, draft: event.draft));
  }

  void _onDraftChanged(
    CheckoutDraftChanged event,
    Emitter<CheckoutState> emit,
  ) {
    emit(CheckoutState(status: CheckoutStatus.initial, draft: event.draft));
  }

  Future<void> _onSubmitted(
    CheckoutSubmitted event,
    Emitter<CheckoutState> emit,
  ) async {
    final draft = state.draft;
    if (draft == null) {
      emit(
        CheckoutState(
          status: CheckoutStatus.failure,
          failure: const ServerFailure(
            'Panier vide',
            statusCode: 422,
            code: 'validation',
            fieldErrors: [FieldError('items', 'required')],
          ),
        ),
      );
      return;
    }
    final localError = _validate(draft);
    if (localError != null) {
      // Input conservé : l'utilisateur corrige sans ressaisir le reste.
      emit(
        CheckoutState(
          status: CheckoutStatus.failure,
          draft: draft,
          failure: localError,
        ),
      );
      return;
    }

    emit(CheckoutState(status: CheckoutStatus.submitting, draft: draft));
    final result = await repository.createOrder(draft);
    if (isClosed) return;
    result.when(
      success: (order) => emit(
        CheckoutState(
          status: CheckoutStatus.success,
          draft: draft,
          orders: [order],
        ),
      ),
      failure: (failure) => emit(
        CheckoutState(
          status: CheckoutStatus.failure,
          draft: draft,
          failure: failure,
        ),
      ),
    );
  }

  Future<void> _onSubmittedAll(
    CheckoutSubmittedAll event,
    Emitter<CheckoutState> emit,
  ) async {
    final drafts = event.drafts;
    if (drafts.isEmpty) {
      emit(
        const CheckoutState(
          status: CheckoutStatus.failure,
          failure: ServerFailure(
            'Panier vide',
            statusCode: 422,
            code: 'validation',
            fieldErrors: [FieldError('items', 'required')],
          ),
        ),
      );
      return;
    }
    for (final draft in drafts) {
      final localError = _validate(draft);
      if (localError != null) {
        emit(
          CheckoutState(
            status: CheckoutStatus.failure,
            draft: draft,
            failure: localError,
          ),
        );
        return;
      }
    }

    emit(
      CheckoutState(
        status: CheckoutStatus.submitting,
        draft: drafts.first,
        orders: state.orders,
      ),
    );
    final created = <Order>[];
    for (final draft in drafts) {
      final result = await repository.createOrder(draft);
      if (isClosed) return;
      final failure = result.failureOrNull;
      if (failure != null) {
        emit(
          CheckoutState(
            status: CheckoutStatus.failure,
            draft: draft,
            orders: List.unmodifiable(created),
            failure: failure,
          ),
        );
        return;
      }
      created.add(result.valueOrNull!);
    }
    emit(
      CheckoutState(
        status: CheckoutStatus.success,
        draft: drafts.first,
        orders: List.unmodifiable(created),
      ),
    );
  }

  Future<void> _onSubmittedAllAsGuest(
    CheckoutSubmittedAllAsGuest event,
    Emitter<CheckoutState> emit,
  ) async {
    final drafts = event.drafts;
    if (drafts.isEmpty) {
      emit(
        const CheckoutState(
          status: CheckoutStatus.failure,
          failure: ServerFailure(
            'Panier vide',
            statusCode: 422,
            code: 'validation',
            fieldErrors: [FieldError('items', 'required')],
          ),
        ),
      );
      return;
    }
    for (final draft in drafts) {
      final localError = _validate(draft);
      if (localError != null) {
        emit(
          CheckoutState(
            status: CheckoutStatus.failure,
            draft: draft,
            failure: localError,
          ),
        );
        return;
      }
      // Le contact est obligatoire côté API pour une commande invitée.
      if ((draft.contactName?.trim().isEmpty ?? true) ||
          (draft.contactPhone?.trim().isEmpty ?? true)) {
        emit(
          CheckoutState(
            status: CheckoutStatus.failure,
            draft: draft,
            failure: ServerFailure(
              'validation_error',
              statusCode: 422,
              code: 'validation',
              fieldErrors: [
                if (draft.contactName?.trim().isEmpty ?? true)
                  const FieldError('contactName', 'required'),
                if (draft.contactPhone?.trim().isEmpty ?? true)
                  const FieldError('contactPhone', 'required'),
              ],
            ),
          ),
        );
        return;
      }
    }

    emit(
      CheckoutState(
        status: CheckoutStatus.submitting,
        draft: drafts.first,
      ),
    );
    final created = <Order>[];
    final tokens = <String, String>{};
    for (final draft in drafts) {
      final result = await repository.createGuestOrder(draft);
      if (isClosed) return;
      final failure = result.failureOrNull;
      if (failure != null) {
        emit(
          CheckoutState(
            status: CheckoutStatus.failure,
            draft: draft,
            orders: List.unmodifiable(created),
            guestTokens: Map.unmodifiable(tokens),
            failure: failure,
          ),
        );
        return;
      }
      final guest = result.valueOrNull!;
      created.add(guest.order);
      tokens[guest.order.id] = guest.accessToken;
    }
    emit(
      CheckoutState(
        status: CheckoutStatus.success,
        draft: drafts.first,
        orders: List.unmodifiable(created),
        guestTokens: Map.unmodifiable(tokens),
      ),
    );
  }

  /// Validation client miroir de la Zod API — messages sous forme de codes,
  /// traduits par la couche présentation (jamais de chaîne littérale ici).
  ServerFailure? _validate(CreateOrderInput draft) {
    final fields = <FieldError>[];
    if (draft.restaurantId.trim().isEmpty) {
      fields.add(const FieldError('restaurantId', 'required'));
    } else if (!isApiObjectId(draft.restaurantId)) {
      fields.add(const FieldError('restaurantId', 'invalid_object_id'));
    }
    if (draft.items.isEmpty) {
      fields.add(const FieldError('items', 'required'));
    }
    for (final item in draft.items) {
      if (!isApiObjectId(item.menuItemId)) {
        fields.add(
          FieldError(
            'items.${item.menuItemId}.menuItemId',
            'invalid_object_id',
          ),
        );
      }
      if (item.qty < 1 || item.qty > 50) {
        fields.add(FieldError('items.${item.menuItemId}.qty', 'out_of_range'));
      }
    }
    if (draft.fulfillmentMode == FulfillmentMode.delivery &&
        (draft.address?.trim().isEmpty ?? true)) {
      fields.add(const FieldError('address', 'required'));
    }
    if (fields.isEmpty) return null;
    return ServerFailure(
      'validation_error',
      statusCode: 422,
      code: 'validation',
      fieldErrors: List.unmodifiable(fields),
    );
  }
}
