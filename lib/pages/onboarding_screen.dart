import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import '../theme/app_theme.dart';
import 'login_page.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback? onCompleted;

  const OnboardingScreen({
    super.key,
    this.onCompleted,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingData> _onboardingData = [
    OnboardingData(
      title: "Welcome to Jayco Safety",
      subtitle: "Industrial Safety Solutions",
      description:
          "Your trusted partner for comprehensive safety products across chemical, pharmaceutical, cement, construction, and fertilizer industries.",
      animationAsset: "assets/animations/welcome_safety.json",
      fallbackIcon: Icons.security,
    ),
    OnboardingData(
      title: "Multi-Industry Expertise",
      subtitle: "Serving diverse industrial sectors",
      description:
          "From chemical plants to construction sites, we provide specialized safety solutions tailored to your industry's unique requirements.",
      animationAsset: "assets/animations/industries.json",
      fallbackIcon: Icons.engineering,
    ),
    OnboardingData(
      title: "Professional Management",
      subtitle: "Streamline your safety operations",
      description:
          "Manage your business operations, client relationships, and safety documentation all in one secure, professional platform.",
      animationAsset: "assets/animations/management.json",
      fallbackIcon: Icons.business_center,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLargeScreen = size.width > 600;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _navigateToLogin(),
                    child: Text(
                      'Skip',
                      style: GoogleFonts.inter(
                        color: Colors.grey[600],
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // PageView
            Expanded(
              flex: 6,
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemCount: _onboardingData.length,
                itemBuilder: (context, index) {
                  return _buildOnboardingPage(
                      _onboardingData[index], isLargeScreen);
                },
              ),
            ),

            // Page indicators and navigation
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  // Page indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _onboardingData.length,
                      (index) => _buildPageIndicator(index),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Navigation buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Row(
                      children: [
                        // Previous button
                        if (_currentPage > 0)
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                _pageController.previousPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                    color: AppTheme.primaryOrange),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                              child: Text(
                                'Previous',
                                style: GoogleFonts.inter(
                                  color: AppTheme.primaryOrange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),

                        if (_currentPage > 0) const SizedBox(width: 16),

                        // Next/Get Started button
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (_currentPage == _onboardingData.length - 1) {
                                _navigateToLogin();
                              } else {
                                _pageController.nextPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryOrange,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: Text(
                              _currentPage == _onboardingData.length - 1
                                  ? 'Get Started'
                                  : 'Next',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnboardingPage(OnboardingData data, bool isLargeScreen) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animation or fallback icon
          SizedBox(
            height: isLargeScreen ? 220 : 180,
            width: isLargeScreen ? 220 : 180,
            child: _buildAnimationWidget(data),
          ),
          const SizedBox(height: 48),

          // Title
          Text(
            data.title,
            style: GoogleFonts.inter(
              fontSize: isLargeScreen ? 32 : 28,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),

          // Subtitle
          Text(
            data.subtitle,
            style: GoogleFonts.inter(
              fontSize: isLargeScreen ? 20 : 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryOrange,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          // Description
          Text(
            data.description,
            style: GoogleFonts.inter(
              fontSize: 16,
              height: 1.5,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildAnimationWidget(OnboardingData data) {
    return FutureBuilder(
      future: _checkAssetExists(data.animationAsset),
      builder: (context, snapshot) {
        if (snapshot.data == true) {
          // If animation file exists, show Lottie animation
          return Lottie.asset(
            data.animationAsset,
            fit: BoxFit.contain,
            repeat: true,
            animate: true,
          );
        } else {
          // If animation file doesn't exist, show fallback icon with orange theme
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.primaryOrange.withOpacity(0.1),
                  AppTheme.secondaryOrange.withOpacity(0.1),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              data.fallbackIcon,
              size: 80,
              color: AppTheme.primaryOrange,
            ),
          );
        }
      },
    );
  }

  Future<bool> _checkAssetExists(String assetPath) async {
    try {
      await DefaultAssetBundle.of(context).load(assetPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  Widget _buildPageIndicator(int index) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.symmetric(horizontal: 4.0),
      height: 8,
      width: _currentPage == index ? 24 : 8,
      decoration: BoxDecoration(
        color:
            _currentPage == index ? AppTheme.primaryOrange : Colors.grey[300],
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  void _navigateToLogin() {
    // Mark onboarding as completed
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    }

    // Navigate to login
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }
}

class OnboardingData {
  final String title;
  final String subtitle;
  final String description;
  final String animationAsset;
  final IconData fallbackIcon;

  OnboardingData({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.animationAsset,
    required this.fallbackIcon,
  });
}
