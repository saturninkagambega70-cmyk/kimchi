import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/review_cubit.dart';

/// `ReviewCubit` : avis locaux (API = notation de commande, pas de restaurant).
/// La soumission est synchrone : succès = émission d'un état, refus (invité) =
/// aucun état, sans erreur inventée (BR-10).
void main() {
  test('état initial : aucun avis, moyenne indéfinie', () {
    final cubit = ReviewCubit();
    addTearDown(cubit.close);

    expect(cubit.state.reviewsByRestaurant, isEmpty);
    expect(cubit.state.reviewsOf('rest_chez_awa'), isEmpty);
    expect(cubit.state.averageStars('rest_chez_awa'), isNull);
  });

  blocTest<ReviewCubit, ReviewState>(
    'soumission réussie : chaque dépôt émet un état intermédiaire',
    build: ReviewCubit.new,
    act: (cubit) {
      cubit.rate(
        'rest_chez_awa',
        accountKey: 'user-awa',
        stars: 5,
        comment: 'Très bon',
      );
      cubit.rate(
        'rest_chez_awa',
        accountKey: 'user-ami',
        stars: 3,
        comment: 'Correct',
      );
    },
    expect: () => [
      isA<ReviewState>()
          .having(
            (s) => s.reviewsOf('rest_chez_awa'),
            'premier avis',
            hasLength(1),
          )
          .having((s) => s.averageStars('rest_chez_awa'), 'moyenne', 5.0),
      isA<ReviewState>()
          .having(
            (s) => s.reviewsOf('rest_chez_awa'),
            'deuxième avis',
            hasLength(2),
          )
          .having((s) => s.averageStars('rest_chez_awa'), 'moyenne', 4.0),
    ],
    verify: (cubit) {
      final reviews = cubit.state.reviewsOf('rest_chez_awa');
      expect(reviews.map((r) => r.accountPhone), ['user-awa', 'user-ami']);
      expect(reviews.first.stars, 5);
      expect(reviews.first.comment, 'Très bon');
    },
  );

  blocTest<ReviewCubit, ReviewState>(
    'réécriture : un seul avis par compte, moyenne recalculée',
    build: ReviewCubit.new,
    act: (cubit) {
      cubit.rate('r1', accountKey: 'user-awa', stars: 1, comment: 'Froid');
      cubit.rate('r1', accountKey: 'user-awa', stars: 4, comment: 'Meilleur');
    },
    expect: () => [
      isA<ReviewState>()
          .having((s) => s.reviewsOf('r1'), 'avis initial', hasLength(1))
          .having((s) => s.averageStars('r1'), 'moyenne', 1.0),
      isA<ReviewState>()
          .having((s) => s.reviewsOf('r1'), 'avis remplacé', hasLength(1))
          .having((s) => s.averageStars('r1'), 'moyenne', 4.0)
          .having(
            (s) => s.reviewsOf('r1').single.comment,
            'commentaire',
            'Meilleur',
          ),
    ],
  );

  blocTest<ReviewCubit, ReviewState>(
    'soumission refusée : clé de compte vide ou blanche ne note pas',
    build: ReviewCubit.new,
    act: (cubit) {
      cubit.rate('r1', accountKey: '', stars: 5, comment: 'Invité');
      cubit.rate('r1', accountKey: '   ', stars: 5, comment: 'Invité');
    },
    expect: () => <ReviewState>[],
    verify: (cubit) {
      expect(cubit.state.reviewsOf('r1'), isEmpty);
      expect(cubit.state.averageStars('r1'), isNull);
    },
  );

  blocTest<ReviewCubit, ReviewState>(
    'bornes et commentaire : 1-5, trim, 280 caractères, restaurants isolés',
    build: ReviewCubit.new,
    act: (cubit) {
      cubit.rate(
        'r1',
        accountKey: 'user-awa',
        stars: 9,
        comment: '  ${'x' * 400}  ',
      );
      cubit.rate('r2', accountKey: 'user-awa', stars: -3);
    },
    expect: () => [
      isA<ReviewState>().having(
        (s) => s.reviewsOf('r1').single.stars,
        'note plafonnée',
        5,
      ),
      isA<ReviewState>().having(
        (s) => s.reviewsOf('r2').single.stars,
        'note plancher',
        1,
      ),
    ],
    verify: (cubit) {
      final review = cubit.state.reviewsOf('r1').single;
      expect(review.comment, hasLength(280));
      expect(review.comment, startsWith('x'));
      expect(review.comment, endsWith('x'));
      expect(cubit.state.reviewsOf('r2').single.comment, isEmpty);
      expect(cubit.state.reviewsOf('inconnu'), isEmpty);
    },
  );
}
