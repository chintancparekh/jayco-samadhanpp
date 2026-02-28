import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.grey[50];
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.grey[800];
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0.5,
        shadowColor: Colors.black.withOpacity(0.1),
        title: Text(
          'Privacy Policy',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.primaryOrange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.privacy_tip,
                      color: AppTheme.primaryOrange, size: 40),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jayco Safety Products Pvt. Ltd.',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Last updated: January 2026',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            _buildSection(
              'Introduction',
              'Jayco Safety Products Pvt. Ltd. ("we," "our," or "us") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our mobile application.',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Information We Collect',
              '''We may collect the following types of information:

• Personal Information: Name, email address, phone number, and business details provided during registration.

• Business Documents: GST certificates, PAN cards, business licenses, and other documents you upload to our platform.

• Device Information: Device type, operating system, and unique device identifiers.

• Usage Data: Information about how you use our application, including access times and pages viewed.

• Camera and Storage Access: With your permission, we access your device camera and storage to enable document uploads.''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'How We Use Your Information',
              '''We use the collected information for:

• Providing and maintaining our services
• Processing and managing your business documents
• Communicating with you about updates and support
• Improving our application and user experience
• Ensuring security and preventing fraud
• Complying with legal obligations''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Data Security',
              '''We implement industry-standard security measures to protect your data:

• All data is encrypted in transit using SSL/TLS protocols
• Documents are stored securely in cloud storage with encryption at rest
• Access to personal data is restricted to authorized personnel only
• Regular security audits and updates are performed''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Data Sharing',
              '''We do not sell your personal information. We may share your data with:

• Service providers who assist in operating our application
• Legal authorities when required by law
• Business partners with your explicit consent''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Your Rights',
              '''You have the right to:

• Access your personal data
• Correct inaccurate information
• Delete your account and associated data
• Withdraw consent for data processing
• Export your data in a portable format''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Contact Us',
              '''For privacy-related inquiries, please contact us:

Jayco Safety Products Pvt. Ltd.
Survey no. 189/1 & 189/2, Ayesha Compound
Kaman Road, Vasai East
Palghar – 401208, Maharashtra, India

Email: info@jaycosafety.com
Phone: +91 951 042 1330''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content,
      {Color? textColor, Color? subtitleColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: subtitleColor,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
