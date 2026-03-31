import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class TermsOfServicePage extends StatelessWidget {
  const TermsOfServicePage({super.key});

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
          'Terms of Service',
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
                  const Icon(Icons.description,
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
                          'Effective Date: January 2026',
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
              'Acceptance of Terms',
              'By accessing or using the Jayco Safety mobile application ("App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use our App.',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Description of Service',
              '''Jayco Safety Products Pvt. Ltd. provides a mobile application for:

• Managing and storing business documents securely
• Uploading and organizing GST certificates, PAN cards, business licenses, and other documents
• Facilitating communication between businesses and our support team
• Providing access to safety product information and services''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'User Accounts',
              '''To use our App, you must:

• Provide accurate and complete registration information
• Maintain the security of your account credentials
• Notify us immediately of any unauthorized access
• Be at least 18 years old or have legal authority to represent your business

You are responsible for all activities under your account.''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'User Responsibilities',
              '''When using our App, you agree to:

• Upload only authentic and legally obtained documents
• Not use the App for any unlawful purpose
• Not attempt to gain unauthorized access to our systems
• Not transmit viruses or malicious code
• Respect the intellectual property rights of others
• Provide accurate business information''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Intellectual Property',
              'The App, including its content, features, and functionality, is owned by Jayco Safety Products Pvt. Ltd. and is protected by copyright, trademark, and other intellectual property laws. You may not copy, modify, distribute, or create derivative works without our express written consent.',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Document Storage',
              '''Regarding documents uploaded to our App:

• You retain ownership of all documents you upload
• You grant us a license to store and process your documents for service provision
• We implement security measures but cannot guarantee absolute security
• You are responsible for maintaining backup copies of important documents''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Limitation of Liability',
              '''To the maximum extent permitted by law:

• We provide the App "as is" without warranties of any kind
• We are not liable for indirect, incidental, or consequential damages
• Our total liability shall not exceed the amount paid for our services
• We are not responsible for third-party services or content''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Termination',
              '''We may terminate or suspend your account if you:

• Violate these Terms of Service
• Engage in fraudulent or illegal activities
• Provide false information
• Fail to pay applicable fees

Upon termination, your right to use the App ceases immediately.''',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Governing Law',
              'These Terms shall be governed by and construed in accordance with the laws of India. Any disputes shall be subject to the exclusive jurisdiction of the courts in Palghar, Maharashtra.',
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),

            _buildSection(
              'Contact Information',
              '''For questions about these Terms, please contact us:

Jayco Safety Products Pvt. Ltd.
Survey no. 189/1 & 189/2, Ayesha Compound
Kaman Road, Vasai East
Palghar – 401208, Maharashtra, India

Email: info@jaycosafety.com
Phone: +91 951 042 1330
Website: www.jaycosafety.com''',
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
