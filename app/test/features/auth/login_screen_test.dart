import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/domain/repositories/auth_repository.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/auth/presentation/screens/login_screen.dart';
import 'package:kimchi_client/features/auth/presentation/widgets/auth_actions.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('validation client : aucun appel réseau avec un email invalide', (
    tester,
  ) async {
    final repository = MockAuthRepository();
    final bloc = AuthBloc(authRepository: repository);
    addTearDown(bloc.close);

    await tester.pumpWidget(MaterialApp(home: LoginScreen(authBloc: bloc)));

    await tester.enterText(find.byType(TextField).at(0), 'pas-un-email');
    await tester.enterText(find.byType(TextField).at(1), 'x');
    await tester.ensureVisible(find.byType(AuthSubmitButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pumpAndSettle();

    expect(find.text(t('auth.errors.invalidEmail')), findsOneWidget);
    verifyNever(
      () => repository.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );

    const session = AuthSession(
      user: AuthUser(id: 'u1', email: 'awa@example.com', name: 'Awa'),
      tokens: AuthTokens(accessToken: 'a', refreshToken: 'r'),
    );
    when(
      () => repository.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Success<AuthSession, Failure>(session));

    await tester.enterText(find.byType(TextField).at(0), 'awa@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.ensureVisible(find.byType(AuthSubmitButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pumpAndSettle();

    verify(
      () => repository.login(email: 'awa@example.com', password: 'secret123'),
    ).called(1);
  });
}
