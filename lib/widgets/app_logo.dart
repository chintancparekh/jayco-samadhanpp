import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final Color? backgroundColor;
  final double borderRadius;
  final EdgeInsets padding;

  const AppLogo({
    super.key,
    this.size = 40,
    this.backgroundColor,
    this.borderRadius = 8,
    this.padding = const EdgeInsets.all(8),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppTheme.primaryOrange,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: _buildLogoContent(),
    );
  }

  Widget _buildLogoContent() {
    // Check if logo file exists, otherwise use fallback icon
    try {
      return Image.asset(
        'assets/images/jayco.png', // Update this path with your actual logo file name
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return _buildFallbackIcon();
        },
      );
    } catch (e) {
      return _buildFallbackIcon();
    }
  }

  Widget _buildFallbackIcon() {
    // Fallback to icon if logo file is not found
    return Icon(
      Icons.business_center,
      size: size * 0.6,
      color: Colors.white,
    );
  }
}

// Custom logo widget for different sizes
class AppLogoSmall extends StatelessWidget {
  final Color? backgroundColor;

  const AppLogoSmall({super.key, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return AppLogo(
      size: 20,
      backgroundColor: backgroundColor,
      padding: const EdgeInsets.all(6),
    );
  }
}

class AppLogoMedium extends StatelessWidget {
  final Color? backgroundColor;

  const AppLogoMedium({super.key, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return AppLogo(
      size: 24,
      backgroundColor: backgroundColor,
      padding: const EdgeInsets.all(8),
    );
  }
}

class AppLogoLarge extends StatelessWidget {
  final Color? backgroundColor;

  const AppLogoLarge({super.key, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return AppLogo(
      size: 40,
      backgroundColor: backgroundColor,
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
    );
  }
}
