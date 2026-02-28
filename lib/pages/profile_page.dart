import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? userEmail;
  String? userName;
  String? companyName;
  String? contactNumber;
  String? gstNumber;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  void _loadUserData() async {
    final user = AuthService.currentUser;
    print('DEBUG PROFILE: Current user: ${user?.uid}');
    print('DEBUG PROFILE: User email: ${user?.email}');
    print('DEBUG PROFILE: User display name: ${user?.displayName}');

    if (user != null) {
      final businessData = await AuthService.getBusinessData();
      print('DEBUG PROFILE: Business data received: $businessData');

      setState(() {
        userEmail = user.email;

        if (businessData != null) {
          // Use business data from Firebase
          userName =
              businessData['contact_person']?.toString().isNotEmpty == true
                  ? businessData['contact_person']
                  : (user.displayName ?? 'User');
          companyName =
              businessData['company_name']?.toString().isNotEmpty == true
                  ? businessData['company_name']
                  : 'Company';
          contactNumber = businessData['contact_number'];
          gstNumber = businessData['gst_number'];
        } else {
          // Fallback to user display name from Firebase Auth
          userName = user.displayName ?? 'User';
          companyName = 'Company';
          contactNumber = null;
          gstNumber = null;
        }
        _isLoading = false;
      });

      print(
          'DEBUG PROFILE: Final values - Name: $userName, Company: $companyName, Contact: $contactNumber, Email: $userEmail');
    } else {
      setState(() {
        _isLoading = false;
      });
      print('DEBUG PROFILE: No user found!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.grey[50];
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.grey[800];
    final subtitleColor = isDark ? Colors.white70 : Colors.grey[600];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0.5,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        title: Text(
          'Profile',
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
          children: [
            // Profile Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor:
                        AppTheme.primaryOrange.withValues(alpha: 0.1),
                    child: Text(
                      (userName?.isNotEmpty == true
                          ? userName![0].toUpperCase()
                          : 'U'),
                      style: GoogleFonts.inter(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryOrange,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    userName ?? 'User',
                    style: GoogleFonts.inter(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    userEmail ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Business Information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Business Information',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildInfoField('Company Name', companyName ?? 'Not provided',
                      Icons.business),
                  _buildInfoField('Contact Person', userName ?? 'Not provided',
                      Icons.person),
                  _buildInfoField('Contact Number',
                      contactNumber ?? 'Not provided', Icons.phone),
                  _buildInfoField('Email Address', userEmail ?? 'Not provided',
                      Icons.email),
                  if (gstNumber?.isNotEmpty == true)
                    _buildInfoField('GST Number', gstNumber!, Icons.receipt),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoField(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryOrange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 20,
              color: AppTheme.primaryOrange,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: Colors.grey[800],
                    fontWeight: FontWeight.w500,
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
