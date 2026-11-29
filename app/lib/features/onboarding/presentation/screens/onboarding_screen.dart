import 'dart:async';
import 'package:flutter/material.dart';

class OnboardingStep {
  final String title;
  final String description;
  final String imagePath;
  final Color backgroundColor;
  final Color accentColor;

  const OnboardingStep({
    required this.title,
    required this.description,
    required this.imagePath,
    required this.backgroundColor,
    required this.accentColor,
  });
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onGuest, this.onSignup});

  final VoidCallback? onGuest;
  final VoidCallback? onSignup;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _autoScrollTimer;

  // 3 Étapes avec leurs postures de mascotte uniques et couleurs accessibles (Rouge, Jaune, Vert)
  final List<OnboardingStep> _steps = const [
    OnboardingStep(
      title: "La bonne cuisine de Ouaga, livrée chez vous.",
      description:
          "Commandez auprès des restaurants de votre quartier et payez facilement via Orange Money ou Moov Money.",
      imagePath:
          'assets/images/mascot_cooking.png', // Chef cuisinier qui prépare la marmite
      backgroundColor: Color(0xFFD94F3D), // Rouge Terrakotta
      accentColor: Color(0xFFD94F3D),
    ),
    OnboardingStep(
      title: "Vos plats préférés à portée de main.",
      description:
          "Riz gras, grillades, pâtisseries... Découvrez une sélection variée pour satisfaire toutes vos envies.",
      imagePath:
          'assets/images/mascot_holding_bag.png', // Mascotte présentant le sac de repas
      backgroundColor: Color(0xFFE8A238), // Jaune Miel
      accentColor: Color(0xFFE8A238),
    ),
    OnboardingStep(
      title: "Livraison rapide & sans tracas.",
      description:
          "Suivez votre commande étape par étape et faites-vous livrer en toute sécurité à domicile ou au bureau.",
      imagePath:
          'assets/images/mascot_delivering.png', // Mascotte en pleine course de livraison
      backgroundColor: Color(0xFF439274), // Vert Sauge
      accentColor: Color(0xFF439274),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  void _startAutoScroll() {
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) return;
      if (_currentPage < _steps.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic, // Transition très douce
        );
      }
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = _steps[_currentPage];

    return Scaffold(
      // Animation fluide de la couleur de fond
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
        color: currentStep.backgroundColor,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // --- HEADER DISCRET ---
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1018),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.restaurant_menu,
                            color: Colors.white,
                            size: 16,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Kimchi',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onGuest,
                      child: const Text(
                        'Passer',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // --- ZONE 1: CARROUSEL MASCOTTE ---
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemCount: _steps.length,
                  itemBuilder: (context, index) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 8.0,
                        ),
                        child: Image.asset(
                          _steps[index].imagePath,
                          fit: BoxFit.contain,
                        ),
                      ),
                    );
                  },
                ),
              ),

              // --- ZONE 2: BLOC BLANC INFÉRIEUR ---
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(32),
                    topRight: Radius.circular(32),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 20,
                      offset: Offset(0, -5),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 32.0),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- TUBES DE PAGINATION DYNAMIQUES ---
                      Row(
                        children: List.generate(
                          _steps.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 350),
                            margin: const EdgeInsets.only(right: 6),
                            height: 6,
                            width: _currentPage == index ? 32 : 8,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? currentStep.accentColor
                                  : const Color(0xFFE5DED8),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Titre avec transition douce
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        switchInCurve: Curves.easeIn,
                        switchOutCurve: Curves.easeOut,
                        child: SizedBox(
                          key: ValueKey<int>(_currentPage),
                          width: double.infinity,
                          child: Text(
                            currentStep.title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E1018),
                              height: 1.25,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Description avec transition douce
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: SizedBox(
                          key: ValueKey<String>(currentStep.description),
                          width: double.infinity,
                          child: Text(
                            currentStep.description,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF756A63),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // --- BOUTONS CTA ---
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: widget.onGuest,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E1018),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Découvrir Kimchi',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton(
                          onPressed: widget.onSignup,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Color(0xFFE5DED8),
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          child: const Text(
                            'Créer un compte',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E1018),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
