import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/theme_service.dart';
import '../services/translation_service.dart';
import '../services/timezone_service.dart';
import '../services/user_preference_service.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/translated_text.dart';
import 'profile_page.dart';
import 'login_page.dart';

import 'support_center_page.dart';
import 'privacy_policy_page.dart';
import 'terms_of_service_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<Map<String, dynamic>> _savedAccounts = [];
  String? _currentUserEmail;
  String _selectedTimezone = TimezoneService.defaultTimezone;
  final NotificationService _notificationService = NotificationService();
  final ThemeService _themeService = ThemeService();
  final TranslationService _translationService = TranslationService();
  final UserPreferenceService _userPreferenceService = UserPreferenceService();

  @override
  void initState() {
    super.initState();
    _loadSavedAccounts();
    _loadCurrentUser();
    _loadUserTimezone();
    _notificationService.addListener(_onStateChanged);
    _themeService.addListener(_onStateChanged);
    _translationService.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _notificationService.removeListener(_onStateChanged);
    _themeService.removeListener(_onStateChanged);
    _translationService.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _loadCurrentUser() {
    final user = AuthService.currentUser;
    setState(() {
      _currentUserEmail = user?.email;
    });
  }

  Future<void> _loadUserTimezone() async {
    try {
      final tz = await _userPreferenceService.getUserTimezone();
      if (mounted) {
        setState(() {
          _selectedTimezone = tz;
        });
      }
    } catch (e) {
      print('Error loading timezone: $e');
    }
  }

  Future<void> _setUserTimezone(String timezone) async {
    try {
      final success = await _userPreferenceService.setUserTimezone(timezone);
      if (success && mounted) {
        setState(() {
          _selectedTimezone = timezone;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Timezone changed to ${TimezoneService.getAvailableTimezones()[timezone]}',
                style: GoogleFonts.inter()),
            backgroundColor: Colors.green[600],
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error setting timezone: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save timezone', style: GoogleFonts.inter()),
          backgroundColor: Colors.red[600],
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _loadSavedAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = prefs.getStringList('saved_accounts') ?? [];
    setState(() {
      _savedAccounts = accounts.map((email) {
        return {'email': email};
      }).toList();
    });
  }

  Future<void> _saveCurrentAccount() async {
    final user = AuthService.currentUser;
    if (user?.email == null) return;

    final prefs = await SharedPreferences.getInstance();
    final accounts = prefs.getStringList('saved_accounts') ?? [];

    if (!accounts.contains(user!.email)) {
      accounts.add(user.email!);
      await prefs.setStringList('saved_accounts', accounts);
      await _loadSavedAccounts();
    }
  }

  Future<void> _removeAccount(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = prefs.getStringList('saved_accounts') ?? [];
    accounts.remove(email);
    await prefs.setStringList('saved_accounts', accounts);
    await _loadSavedAccounts();
  }

  Future<void> _switchAccount(String email) async {
    // Show password dialog to login to the selected account
    final passwordController = TextEditingController();

    final password = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.primaryOrange.withOpacity(0.1),
              child: Text(
                email[0].toUpperCase(),
                style: const TextStyle(
                    color: AppTheme.primaryOrange, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Switch Account',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600, fontSize: 18),
                  ),
                  Text(
                    email,
                    style: GoogleFonts.inter(
                        fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: TextField(
          controller: passwordController,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Password',
            hintText: 'Enter your password',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: AppTheme.primaryOrange, width: 2),
            ),
            prefixIcon: const Icon(Icons.lock_outline),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel', style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(passwordController.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Login', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );

    if (password == null || password.isEmpty) return;

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(color: AppTheme.primaryOrange),
            const SizedBox(width: 20),
            Text('Switching account...', style: GoogleFonts.inter()),
          ],
        ),
      ),
    );

    try {
      // Sign out current user
      await AuthService.signOut();

      // Sign in to new account
      await AuthService.signIn(email: email, password: password);

      if (mounted) {
        Navigator.of(context).pop(); // Close loading
        Navigator.of(context).pop(); // Close settings
        // Refresh home page
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const SettingsPage()),
        );
        _showSuccessMessage('Switched to $email');
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading
        _showErrorMessage('Failed to switch account: ${e.toString()}');
      }
    }
  }

  void _showAddAccountDialog() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  Future<void> _signOut() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign Out',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Are you sure you want to sign out?',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel', style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[600],
              foregroundColor: Colors.white,
            ),
            child: Text('Sign Out', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );

    if (shouldLogout != true) return;

    try {
      await AuthService.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      _showErrorMessage('Error signing out: ${e.toString()}');
    }
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[600],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
    final subtitleColor = isDark ? Colors.white70 : Colors.grey[600];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0.5,
        shadowColor: Colors.black.withOpacity(0.1),
        title: TranslatedText(
          'Settings',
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
            // Current Account Section
            _buildSectionHeader('Current Account', textColor: subtitleColor),
            const SizedBox(height: 12),
            _buildCurrentAccountCard(
                cardColor: cardColor, textColor: textColor),
            const SizedBox(height: 24),

            // Account Section
            _buildSectionHeader('Account', textColor: subtitleColor),
            const SizedBox(height: 12),
            _buildSettingsCard(cardColor: cardColor, children: [
              _buildSettingsTile(
                icon: Icons.person_outline,
                title: 'Profile',
                subtitle: 'View and edit your profile',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfilePage()),
                  );
                },
              ),
              Divider(height: 1, color: isDark ? Colors.white24 : null),
              _buildSettingsTile(
                icon: Icons.switch_account_outlined,
                title: 'Switch Account',
                subtitle: 'Switch between saved accounts',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: _showSwitchAccountDialog,
              ),
              Divider(height: 1, color: isDark ? Colors.white24 : null),
              _buildSettingsTile(
                icon: Icons.person_add_outlined,
                title: 'Add Account',
                subtitle: 'Add another account',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: _showAddAccountDialog,
              ),
            ]),
            const SizedBox(height: 24),

            // App Settings Section
            _buildSectionHeader('App Settings', textColor: subtitleColor),
            const SizedBox(height: 12),
            _buildSettingsCard(cardColor: cardColor, children: [
              _buildSettingsTileWithSwitch(
                icon: Icons.dark_mode_outlined,
                title: 'Dark Mode',
                subtitle: _themeService.themeModeLabel,
                value: _themeService.isDarkMode,
                textColor: textColor,
                subtitleColor: subtitleColor,
                onChanged: (value) async {
                  await _themeService.toggleTheme();
                },
              ),
              Divider(height: 1, color: isDark ? Colors.white24 : null),
              _buildTimezoneTile(
                cardColor: cardColor,
                textColor: textColor,
                subtitleColor: subtitleColor,
              ),
            ]),
            const SizedBox(height: 24),

            // Permissions Section
            _buildSectionHeader('Permissions', textColor: subtitleColor),
            const SizedBox(height: 12),
            _buildPermissionsCard(
              cardColor: cardColor,
              textColor: textColor,
              subtitleColor: subtitleColor,
              isDark: isDark,
            ),
            const SizedBox(height: 24),

            // Support Section
            _buildSectionHeader('Support', textColor: subtitleColor),
            const SizedBox(height: 12),
            _buildSettingsCard(cardColor: cardColor, children: [
              _buildSettingsTile(
                icon: Icons.help_outline,
                title: 'Help & FAQ',
                subtitle: 'Get help and find answers',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SupportCenterPage(),
                    ),
                  );
                },
              ),
              Divider(height: 1, color: isDark ? Colors.white24 : null),
              _buildSettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                subtitle: 'Read our privacy policy',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PrivacyPolicyPage(),
                    ),
                  );
                },
              ),
              Divider(height: 1, color: isDark ? Colors.white24 : null),
              _buildSettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms of Service',
                subtitle: 'Read our terms of service',
                textColor: textColor,
                subtitleColor: subtitleColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TermsOfServicePage(),
                    ),
                  );
                },
              ),
            ]),
            const SizedBox(height: 24),

            // Sign Out Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: Text('Sign Out',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red[600],
                  side: BorderSide(color: Colors.red[600]!),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // App Version
            Center(
              child: Text(
                'Jayco v1.0.0',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: subtitleColor,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {Color? textColor}) {
    return TranslatedText(
      title,
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textColor ?? Colors.grey[600],
      ),
    );
  }

  Widget _buildCurrentAccountCard({Color? cardColor, Color? textColor}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor ?? Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppTheme.primaryOrange.withOpacity(0.1),
            child: Text(
              _currentUserEmail?[0].toUpperCase() ?? 'U',
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryOrange,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentUserEmail ?? 'Not logged in',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor ?? Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Active',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.green[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              );
            },
            icon: Icon(Icons.arrow_forward_ios,
                size: 16, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard(
      {required List<Widget> children, Color? cardColor}) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor ?? Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? textColor,
    Color? subtitleColor,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppTheme.primaryOrange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: AppTheme.primaryOrange, size: 22),
      ),
      title: TranslatedText(
        title,
        style: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor ?? Colors.grey[800],
        ),
      ),
      subtitle: TranslatedText(
        subtitle,
        style: GoogleFonts.inter(
          fontSize: 13,
          color: subtitleColor ?? Colors.grey[600],
        ),
      ),
      trailing:
          Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  Widget _buildSettingsTileWithSwitch({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    Color? textColor,
    Color? subtitleColor,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppTheme.primaryOrange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: AppTheme.primaryOrange, size: 22),
      ),
      title: TranslatedText(
        title,
        style: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor ?? Colors.grey[800],
        ),
      ),
      subtitle: TranslatedText(
        subtitle,
        style: GoogleFonts.inter(
          fontSize: 13,
          color: subtitleColor ?? Colors.grey[600],
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppTheme.primaryOrange,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  Widget _buildTimezoneTile({
    Color? cardColor,
    Color? textColor,
    Color? subtitleColor,
  }) {
    final timezones = TimezoneService.getAvailableTimezones();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryOrange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.access_time,
                color: AppTheme.primaryOrange, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Timezone',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: textColor ?? Colors.grey[800],
                  ),
                ),
                Text(
                  'Select your region for timestamps',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: subtitleColor ?? Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.primaryOrange),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButton<String>(
              value: _selectedTimezone,
              underline: const SizedBox(),
              items: timezones.entries
                  .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(
                          e.value.split(' - ')[0], // Just show timezone name
                          style: GoogleFonts.inter(fontSize: 12),
                        ),
                      ))
                  .toList(),
              onChanged: (newTz) {
                if (newTz != null && newTz != _selectedTimezone) {
                  _setUserTimezone(newTz);
                }
              },
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.primaryOrange,
              ),
              icon: const Icon(
                Icons.arrow_drop_down,
                color: AppTheme.primaryOrange,
                size: 20,
              ),
              iconSize: 20,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSwitchAccountDialog() async {
    // First save current account
    await _saveCurrentAccount();

    if (!mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.grey[800];
    final handleColor = isDark ? Colors.grey[600] : Colors.grey[300];
    final dividerColor = isDark ? Colors.grey[800] : Colors.grey[300];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.8,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: handleColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const Icon(Icons.switch_account,
                      color: AppTheme.primaryOrange),
                  const SizedBox(width: 12),
                  Text(
                    'Switch Account',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: dividerColor),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  // Current account
                  if (_currentUserEmail != null)
                    _buildAccountTile(
                      email: _currentUserEmail!,
                      isActive: true,
                      onTap: () => Navigator.of(context).pop(),
                      onRemove: null,
                      isDark: isDark,
                    ),
                  // Other saved accounts
                  ..._savedAccounts
                      .where((acc) => acc['email'] != _currentUserEmail)
                      .map((account) => _buildAccountTile(
                            email: account['email'],
                            isActive: false,
                            onTap: () {
                              Navigator.of(context).pop();
                              _switchAccount(account['email']);
                            },
                            onRemove: () {
                              Navigator.of(context).pop();
                              _removeAccount(account['email']);
                            },
                            isDark: isDark,
                          )),
                  // Add account button
                  ListTile(
                    onTap: () {
                      Navigator.of(context).pop();
                      _showAddAccountDialog();
                    },
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color:
                                isDark ? Colors.grey[700]! : Colors.grey[300]!,
                            style: BorderStyle.solid),
                      ),
                      child: Icon(Icons.add,
                          color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                    title: Text(
                      'Add another account',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.grey[300] : Colors.grey[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTile({
    required String email,
    required bool isActive,
    required VoidCallback onTap,
    VoidCallback? onRemove,
    bool isDark = false,
  }) {
    final textColor = isDark ? Colors.white : Colors.black;
    final inactiveAvatarBg = isDark ? Colors.grey[700] : Colors.grey[200];
    final inactiveAvatarText = isDark ? Colors.grey[300] : Colors.grey[600];

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: isActive
            ? AppTheme.primaryOrange.withOpacity(0.1)
            : inactiveAvatarBg,
        child: Text(
          email[0].toUpperCase(),
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            color: isActive ? AppTheme.primaryOrange : inactiveAvatarText,
          ),
        ),
      ),
      title: Text(
        email,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      subtitle: isActive
          ? Text(
              'Currently active',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.green[600],
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child:
                  Icon(Icons.check_circle, color: Colors.green[600], size: 20),
            ),
          if (!isActive && onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: Icon(Icons.close,
                  color: isDark ? Colors.grey[500] : Colors.grey[400],
                  size: 20),
              tooltip: 'Remove account',
            ),
        ],
      ),
    );
  }

  Widget _buildPermissionsCard({
    required Color cardColor,
    required Color? textColor,
    required Color? subtitleColor,
    required bool isDark,
  }) {
    return _buildSettingsCard(
      cardColor: cardColor,
      children: [
        _buildPermissionTile(
          icon: Icons.storage,
          title: 'Storage',
          subtitle: 'Manage document uploads',
          textColor: textColor,
          subtitleColor: subtitleColor,
          permissionKey: PermissionService.storagePermKey,
          onReset: () async {
            await PermissionService.clearPermissionPreference(
              PermissionService.storagePermKey,
            );
            setState(() {});
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Storage permission reset. You\'ll be asked again.',
                    style: GoogleFonts.inter(),
                  ),
                  backgroundColor: Colors.blue[600],
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        ),
        Divider(height: 1, color: isDark ? Colors.white24 : null),
        _buildPermissionTile(
          icon: Icons.photo_camera,
          title: 'Camera',
          subtitle: 'Take photos for reports',
          textColor: textColor,
          subtitleColor: subtitleColor,
          permissionKey: PermissionService.cameraPermKey,
          onReset: () async {
            await PermissionService.clearPermissionPreference(
              PermissionService.cameraPermKey,
            );
            setState(() {});
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Camera permission reset. You\'ll be asked again.',
                    style: GoogleFonts.inter(),
                  ),
                  backgroundColor: Colors.blue[600],
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildPermissionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color? textColor,
    required Color? subtitleColor,
    required String permissionKey,
    required VoidCallback onReset,
  }) {
    return FutureBuilder<bool?>(
      future: PermissionService.getStoredPermissionPreference(permissionKey),
      builder: (context, snapshot) {
        final savedPref = snapshot.data;
        final status = savedPref == true
            ? 'Always Allowed'
            : savedPref == false
                ? 'Denied'
                : 'Not Set';
        final statusColor = savedPref == true
            ? Colors.green[600]
            : savedPref == false
                ? Colors.red[600]
                : Colors.grey[600];

        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Icon(icon, color: AppTheme.primaryOrange),
          title: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12, color: subtitleColor),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor!.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Status: $status',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          trailing: savedPref == true
              ? PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'reset') {
                      onReset();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'reset',
                      child: Row(
                        children: [
                          const Icon(Icons.refresh, size: 18),
                          const SizedBox(width: 10),
                          Text('Reset Permission', style: GoogleFonts.inter()),
                        ],
                      ),
                    ),
                  ],
                  child: Icon(Icons.more_vert, color: subtitleColor, size: 20),
                )
              : null,
        );
      },
    );
  }
}
