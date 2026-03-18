import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/support_service.dart';
import '../theme/app_theme.dart';

class SupportCenterPage extends StatefulWidget {
  const SupportCenterPage({super.key});

  @override
  State<SupportCenterPage> createState() => _SupportCenterPageState();
}

class _SupportCenterPageState extends State<SupportCenterPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // FAQ data
  final List<Map<String, String>> _faqs = [
    {
      'question': 'How do I upload business documents?',
      'answer':
          'Go to Profile > Documents tab and click "Upload Document". You can upload PDF, JPG, JPEG, or PNG files. Select the document type and upload your file. You can also organize documents into folders.',
    },
    {
      'question': 'What types of documents can I upload?',
      'answer':
          'You can upload GST Certificate, PAN Card, Business License, Address Proof, and other business-related documents. We support PDF, JPG, JPEG, and PNG formats.',
    },
    {
      'question': 'Can I organize my documents into folders?',
      'answer':
          'Yes! In the Documents tab, you can create folders to organize your documents by category, date, or any other system that works for you. This makes it easier to find specific documents.',
    },
    {
      'question': 'How do I update my business information?',
      'answer':
          'You can update your business information in your Profile. Go to Settings > Profile to edit your company name, email, and other details. Some information may require re-verification.',
    },
    {
      'question': 'Is my data secure?',
      'answer':
          'Yes, we use industry-standard encryption and secure cloud storage to protect your data. All documents are stored securely and are only accessible to authorized personnel. Your data is encrypted both in transit and at rest.',
    },
    {
      'question': 'How do I reset my password?',
      'answer':
          'On the login page, click "Forgot password?" and enter your email address. You will receive a password reset link via email. Click the link and create a new password.',
    },
    {
      'question': 'How do I create an account?',
      'answer':
          'Click "Sign Up" on the login page. Enter your email, password, business name, and other required information. Verify your email address and you\'re ready to start using the app.',
    },
    {
      'question': 'Can I have multiple accounts or switch between accounts?',
      'answer':
          'Yes! You can add multiple accounts. In Settings, navigate to Accounts section to switch between different accounts or add new ones. Your documents are kept separate for each account.',
    },
    {
      'question': 'How do I submit feedback or report issues?',
      'answer':
          'Go to the Feedback tab to submit feedback, report issues, or suggestions. You can attach related documents to your feedback. Our team reviews all feedback and uses it to improve the app.',
    },
    {
      'question': 'What is the difference between Support Center and Feedback?',
      'answer':
          'Support Center handles app-related issues and provides FAQs and contact information. Feedback is for reporting issues with documents, suggesting improvements, or reporting problems with specific features.',
    },
    {
      'question': 'How often should I back up my documents?',
      'answer':
          'Your documents are automatically backed up in our secure cloud storage. However, it\'s still a good practice to keep copies of important documents locally as an additional precaution.',
    },
    {
      'question': 'Can I download my documents?',
      'answer':
          'Yes! In the Documents tab, you can open any document. From there, you can view, share, or download the document to your device.',
    },
    {
      'question': 'How do I manage notifications?',
      'answer':
          'Go to Settings > Notifications to manage what notifications you receive. You can turn on/off notifications for documents, feedback updates, and app announcements.',
    },
    {
      'question': 'What should I do if I forget my email or password?',
      'answer':
          'If you forget your password, use "Forgot password?" on the login page. If you forget your email, contact our support team at support@jayco.com.',
    },
    {
      'question': 'Is there a mobile app available?',
      'answer':
          'Yes! Jayco is available on both Android and iOS. You can download it from Google Play Store or Apple App Store and sign in with your existing account.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _submitSupportTicket() {
    final emailController = TextEditingController();
    final issueController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'App Support',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryOrange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border:
                    Border.all(color: AppTheme.primaryOrange.withOpacity(0.3)),
              ),
              child: Text(
                '💡 For app-related issues, account problems, feature questions, and general help',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  height: 1.4,
                  color: AppTheme.primaryOrange,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                labelText: 'Your Email',
                hintText: 'Enter your email address',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: issueController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'App Issue or Question',
                hintText:
                    'E.g., "I\'m unable to upload documents", "How do I manage folders?", "The app keeps crashing..."',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel', style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text.trim().isNotEmpty &&
                  issueController.text.trim().isNotEmpty) {
                // Submit the ticket
                final success = await SupportService.submitTicket(
                  email: emailController.text.trim(),
                  issue: issueController.text.trim(),
                );

                Navigator.of(context).pop();

                if (success) {
                  // Show success popup
                  _showSuccessDialog();
                } else {
                  _showErrorMessage(
                      'Failed to submit ticket. Please try again.');
                }
              } else {
                _showErrorMessage('Please fill in all fields');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Submit', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              size: 64,
              color: Colors.green[600],
            ),
            const SizedBox(height: 16),
            Text(
              'Thank you!',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The team will reach out to you shortly',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 44),
            ),
            child: Text('OK', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[600],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.grey[50];
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.grey[800];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0.5,
        shadowColor: Colors.black.withOpacity(0.1),
        title: Text(
          'Support Center',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primaryOrange,
          labelColor: AppTheme.primaryOrange,
          unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[600],
          labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'FAQs'),
            Tab(text: 'Contact Support'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFAQTab(),
          _buildContactTab(),
        ],
      ),
    );
  }

  Widget _buildFAQTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor = isDark ? Colors.grey[700]! : Colors.grey[200]!;
    final titleColor = isDark ? Colors.white : Colors.grey[800];
    final answerColor = isDark ? Colors.grey[400] : Colors.grey[700];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Clarification Section
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.primaryOrange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primaryOrange.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_outline,
                      color: AppTheme.primaryOrange, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Where to Report Issues',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AppTheme.primaryOrange,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '📱 Support Center (This Page):\nFor app-related questions, account issues, feature guidance, and general help.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  height: 1.5,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '📄 Feedback Tab:\nFor document-related issues, feature requests, bug reports, and improvement suggestions.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  height: 1.5,
                  color: titleColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // FAQ Title
        Text(
          'Frequently Asked Questions',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 18,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 16),

        // FAQ Items
        ..._faqs.map((faq) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              title: Text(
                faq['question']!,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: titleColor,
                ),
              ),
              iconColor: isDark ? Colors.grey[400] : Colors.grey[600],
              collapsedIconColor: isDark ? Colors.grey[400] : Colors.grey[600],
              backgroundColor: cardColor,
              collapsedBackgroundColor: cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              collapsedShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    faq['answer']!,
                    style: GoogleFonts.inter(
                      color: answerColor,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget _buildContactTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final titleColor = isDark ? Colors.white : Colors.grey[800];
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.computer_outlined,
                  size: 64,
                  color: AppTheme.primaryOrange,
                ),
                const SizedBox(height: 16),
                Text(
                  'App-Related Support',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'For help with app functionality, account issues, feature questions, bugs, or technical problems.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: subtitleColor,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _submitSupportTicket,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Submit Ticket',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color:
                  isDark ? Colors.blue[900]!.withOpacity(0.3) : Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark ? Colors.blue[700]! : Colors.blue[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: isDark ? Colors.blue[300] : Colors.blue[600],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'App-Related Support Only',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.blue[200] : Colors.blue[800],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'This form is for app functionality, account help, and feature questions. For document-related issues or feature requests, please use the Feedback Tab instead.',
                  style: GoogleFonts.inter(
                    color: isDark ? Colors.blue[200] : Colors.blue[800],
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Response time: typically within 24 hours during business days.',
                  style: GoogleFonts.inter(
                    color: isDark ? Colors.blue[200] : Colors.blue[800],
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
