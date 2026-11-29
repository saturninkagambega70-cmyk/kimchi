import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/account/presentation/screens/account_screen.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_event.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_state.dart';
import 'package:kimchi_client/features/auth/presentation/widgets/phone_verification_observer.dart';
import 'package:kimchi_client/features/checkout/presentation/bloc/delivery_cubit.dart';

import '../../support/app_harness.dart';

AuthSession _session(String id) => AuthSession(
  user: AuthUser(
    id: id,
    email: '$id@example.com',
    name: id,
    role: AuthRole.customer,
  ),
  tokens: const AuthTokens(accessToken: 'access', refreshToken: 'refresh'),
);

Future<void> _pump(
  WidgetTester tester, {
  required AuthBloc auth,
  required DeliveryCubit delivery,
}) async {
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<DeliveryCubit>.value(value: delivery),
      ],
      child: const PhoneVerificationObserver(
        child: MaterialApp(home: Scaffold(body: SizedBox.expand())),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('profil sans téléphone n affiche pas « Numéro vérifié »', (
    tester,
  ) async {
    final userWithoutPhone = AuthUser(
      id: 'u_new',
      email: 'u_new@example.com',
      name: 'Nouveau',
      role: AuthRole.customer,
    );
    final harness = AppHarness(user: userWithoutPhone);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: AccountScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text(t('account.phoneUnverified')), findsOneWidget);
    expect(find.text(t('account.phoneLabel')), findsNothing);
    await harness.dispose();
  });

  testWidgets('OTP rattaché au compte : logout puis nouveau compte effacent', (
    tester,
  ) async {
    final auth = AuthBloc(authRepository: FakeAuthRepository(_session('u1')))
      ..emit(AuthState.authenticated(_session('u1')));
    final delivery = DeliveryCubit()
      ..setContactPhone('70123456', verified: true, verifiedUserId: 'u1');
    addTearDown(auth.close);
    await _pump(tester, auth: auth, delivery: delivery);

    expect(delivery.state.phoneVerifiedFor('u1'), isTrue);
    expect(delivery.state.contactPhone, '70123456');

    auth.emit(const AuthState.guest());
    await tester.pump();
    expect(delivery.state.contactPhone, isNull);
    expect(delivery.state.phoneVerified, isFalse);

    delivery.setContactPhone('70123456', verified: true, verifiedUserId: 'u1');
    auth.emit(AuthState.authenticated(_session('u2')));
    await tester.pump();
    expect(delivery.state.phoneVerifiedFor('u2'), isFalse);
    expect(delivery.state.phoneVerifiedFor('u1'), isFalse);
  });

  testWidgets('AuthSessionExpired efface la preuve OTP locale', (tester) async {
    final auth = AuthBloc(authRepository: FakeAuthRepository(_session('u1')))
      ..emit(AuthState.authenticated(_session('u1')));
    final delivery = DeliveryCubit()
      ..setContactPhone('70123456', verified: true, verifiedUserId: 'u1');
    addTearDown(auth.close);
    await _pump(tester, auth: auth, delivery: delivery);
    expect(delivery.state.phoneVerifiedFor('u1'), isTrue);

    auth.add(const AuthSessionExpired());
    await tester.pumpAndSettle();

    expect(auth.state.isGuest, isTrue);
    expect(delivery.state.contactPhone, isNull);
    expect(delivery.state.phoneVerified, isFalse);
  });

  test('changer de numéro annule la vérification', () {
    final cubit = DeliveryCubit()
      ..setContactPhone('70123456', verified: true, verifiedUserId: 'u1');
    expect(cubit.state.phoneVerifiedFor('u1'), isTrue);

    cubit.setContactPhone('70123457');
    expect(cubit.state.contactPhone, '70123457');
    expect(cubit.state.phoneVerified, isFalse);
    expect(cubit.state.verifiedUserId, isNull);
  });
}
