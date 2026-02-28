import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import '../services/auth_service.dart';
import '../services/camera_service.dart';
import '../services/permission_service.dart';
import '../services/theme_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_logo.dart';
import '../widgets/translated_text.dart';
import '../theme/app_theme.dart';
import 'login_page.dart';
import 'profile_page.dart';
import 'documents_page.dart';
import 'support_center_page.dart';
import 'settings_page.dart';
import 'notifications_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final NotificationService _notificationService = NotificationService();
  String? userEmail;
  String? userName;
  String? companyName;
  String? contactNumber;
  String? gstNumber;
  List<File> uploadedPhotos = [];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _notificationService.addListener(_onNotificationsChanged);
  }

  @override
  void dispose() {
    _notificationService.removeListener(_onNotificationsChanged);
    super.dispose();
  }

  void _onNotificationsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _loadUserData() async {
    final user = AuthService.currentUser;
    if (user != null) {
      // Try to get business data from database first
      final businessData = await AuthService.getBusinessData();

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
      });

      print('Loaded user data - Name: $userName, Company: $companyName');
    }
  }

  Future<void> _signOut() async {
    // Show confirmation dialog
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Confirm Logout',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Are you sure you want to log out?',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: Colors.grey[600]),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[600],
              foregroundColor: Colors.white,
            ),
            child: Text('Logout', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );

    if (shouldLogout != true) return;

    try {
      await AuthService.signOut();
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error signing out: ${e.toString()}'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;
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
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogoSmall(),
            const SizedBox(width: 8),
            Flexible(
              child: TranslatedText(
                'Jayco Dashboard',
                style: GoogleFonts.inter(
                  fontSize: isDesktop ? 20 : 18,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          // Notification Bell Icon
          Stack(
            children: [
              IconButton(
                onPressed: () async {
                  // Mark all as read before navigating
                  await _notificationService.markAllAsRead();
                  if (mounted) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const NotificationsPage()),
                    );
                  }
                },
                icon: Icon(
                  Icons.notifications_outlined,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                ),
                tooltip: 'Notifications',
              ),
              if (_notificationService.unreadCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 18, minHeight: 18),
                    child: Text(
                      _notificationService.unreadCount > 9
                          ? '9+'
                          : '${_notificationService.unreadCount}',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: isDesktop
                ? TextButton.icon(
                    onPressed: _signOut,
                    icon: Icon(
                      Icons.logout,
                      size: 18,
                      color: isDark ? Colors.white70 : Colors.grey[600],
                    ),
                    label: Text(
                      'Sign Out',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: isDark ? Colors.white70 : Colors.grey[600],
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor:
                          isDark ? Colors.white70 : Colors.grey[600],
                    ),
                  )
                : IconButton(
                    onPressed: _signOut,
                    icon: Icon(
                      Icons.logout,
                      size: 20,
                      color: isDark ? Colors.white70 : Colors.grey[600],
                    ),
                    tooltip: 'Sign Out',
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isDesktop ? 32 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Section
              _buildWelcomeSection(),
              SizedBox(height: isDesktop ? 32 : 24),

              // Photos Section
              if (uploadedPhotos.isNotEmpty) ...[
                _buildPhotosSection(),
                SizedBox(height: isDesktop ? 32 : 24),
              ],

              // Bottom padding for floating nav bar
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openChatBox,
        backgroundColor: AppTheme.primaryOrange,
        child: const Icon(
          Icons.smart_toy_outlined,
          color: Colors.white,
        ),
        tooltip: 'Chat with AI',
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: _buildFloatingNavBar(),
    );
  }

  Widget _buildFloatingNavBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 8, left: 8, right: 8, top: 0),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: navColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.1),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
              label: 'Home',
              isActive: true,
              onTap: () {},
            ),
            _buildNavItem(
              icon: Icons.folder_outlined,
              activeIcon: Icons.folder,
              label: 'Documents',
              isActive: false,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DocumentsPage()),
                );
              },
            ),
            _buildNavItem(
              icon: Icons.support_agent_outlined,
              activeIcon: Icons.support_agent,
              label: 'Support',
              isActive: false,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SupportCenterPage()),
                );
              },
            ),
            _buildNavItem(
              icon: Icons.settings_outlined,
              activeIcon: Icons.settings,
              label: 'Settings',
              isActive: false,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inactiveColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? AppTheme.primaryOrange.withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              color: isActive ? AppTheme.primaryOrange : inactiveColor,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive ? AppTheme.primaryOrange : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openChatBox() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ChatBoxWidget(),
    );
  }

  // Photo upload methods
  void _showPhotoUploadDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.add_a_photo, color: AppTheme.primaryOrange),
              const SizedBox(width: 8),
              const Text('Add Safety Photo'),
            ],
          ),
          content: const Text(
            'Choose how you would like to add a safety photo to your report.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                _takePictureWithCamera();
              },
              icon: const Icon(Icons.camera_alt),
              label: const Text('Camera'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryOrange,
                foregroundColor: Colors.white,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                _pickImageFromGallery();
              },
              icon: const Icon(Icons.photo_library),
              label: const Text('Gallery'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryOrange,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );
  }

  void _takePictureWithCamera() async {
    // Request camera permission first
    final hasPermission =
        await PermissionService.requestCameraPermission(context);
    if (!hasPermission) {
      _showPermissionDeniedMessage('Camera');
      return;
    }

    try {
      final imageFile = await CameraService.takePhoto(context);
      if (imageFile != null) {
        await _processUploadedImage(imageFile);
      }
    } catch (e) {
      _showErrorMessage('Failed to take photo: ${e.toString()}');
    }
  }

  void _pickImageFromGallery() async {
    // Request storage permission first
    final hasPermission =
        await PermissionService.requestStoragePermission(context);
    if (!hasPermission) {
      _showPermissionDeniedMessage('Storage');
      return;
    }

    try {
      final imageFile = await CameraService.pickFromGallery(context);
      if (imageFile != null) {
        await _processUploadedImage(imageFile);
      }
    } catch (e) {
      _showErrorMessage('Failed to pick image: ${e.toString()}');
    }
  }

  Future<void> _processUploadedImage(File imageFile) async {
    // Save image locally
    final savedPath = await CameraService.saveImageLocally(imageFile);
    if (savedPath != null) {
      setState(() {
        uploadedPhotos.add(File(savedPath));
      });

      _showSuccessMessage('Photo added successfully!');

      // Optional: Upload to API
      _uploadToAPI(savedPath);
    } else {
      _showErrorMessage('Failed to save photo');
    }
  }

  Future<void> _uploadToAPI(String imagePath) async {
    try {
      // Show upload progress
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text('Uploading photo...'),
              ],
            ),
          );
        },
      );

      // Upload to API (replace with your actual API endpoint)
      final result = await CameraService.uploadImageToAPI(
        imagePath: imagePath,
        apiUrl: 'https://your-api-domain.com/api/safety-images/upload',
        additionalData: {
          'user_email': userEmail,
          'company_name': companyName,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );

      Navigator.of(context).pop(); // Close progress dialog

      if (result != null && result['success'] == true) {
        _showSuccessMessage('Photo uploaded to server successfully!');
      } else {
        _showErrorMessage(
            'Upload failed: ${result?['error'] ?? 'Unknown error'}');
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close progress dialog
      _showErrorMessage('Upload failed: ${e.toString()}');
    }
  }

  void _showPermissionDeniedMessage(String permissionType) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            '$permissionType permission is required to add photos. Please grant permission in settings.'),
        backgroundColor: Colors.orange[600],
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Settings',
          textColor: Colors.white,
          onPressed: () async {
            await PermissionService.requestPermissionsOnStartup(context);
          },
        ),
      ),
    );
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[600],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[600],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildWelcomeSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.primaryOrange,
            AppTheme.secondaryOrange,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.person,
                  size: 32,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, ${userName ?? "User"}!',
                      style: GoogleFonts.inter(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      companyName ?? 'Your Business',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              userEmail ?? 'email@company.com',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessInfoSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.business,
                size: 24,
                color: Colors.grey[600],
              ),
              const SizedBox(width: 12),
              Text(
                'Business Information',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildInfoRow('Company Name', companyName ?? 'Not provided',
              Icons.business_outlined),
          const SizedBox(height: 16),
          _buildInfoRow('Contact Person', userName ?? 'Not provided',
              Icons.person_outline),
          const SizedBox(height: 16),
          _buildInfoRow('Contact Number', contactNumber ?? 'Not provided',
              Icons.phone_outlined),
          const SizedBox(height: 16),
          _buildInfoRow('Email Address', userEmail ?? 'Not provided',
              Icons.email_outlined),
          if (gstNumber != null) ...[
            const SizedBox(height: 16),
            _buildInfoRow('GST Number', gstNumber!, Icons.receipt_outlined),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Colors.grey[500],
        ),
        const SizedBox(width: 12),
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
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final screenWidth = MediaQuery.of(context).size.width;
            final isTablet = screenWidth > 600 && screenWidth <= 800;
            final crossAxisCount = screenWidth > 800 ? 3 : (isTablet ? 3 : 2);
            final aspectRatio =
                screenWidth > 800 ? 1.2 : (isTablet ? 1.1 : 1.0);

            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: aspectRatio,
              children: [
                _buildActionCard(
                  'Profile Settings',
                  Icons.settings_outlined,
                  AppTheme.primaryOrange,
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfilePage()),
                    );
                  },
                ),
                _buildActionCard(
                  'Business Documents',
                  Icons.folder_outlined,
                  const Color(0xFF34A853),
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfilePage()),
                    );
                  },
                ),
                _buildActionCard(
                  'Support Center',
                  Icons.help_outline,
                  const Color(0xFFFF9800),
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const SupportCenterPage()),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildActionCard(
      String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[200]!),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 28,
                color: color,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[800],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotosSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Safety Photos',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: uploadedPhotos.length,
            itemBuilder: (context, index) {
              final photo = uploadedPhotos[index];
              return Container(
                width: 100,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        photo,
                        width: 100,
                        height: 120,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[200],
                            child: const Icon(
                              Icons.broken_image,
                              color: Colors.grey,
                            ),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () => _removePhoto(index),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _removePhoto(int index) {
    setState(() {
      uploadedPhotos.removeAt(index);
    });
    _showSuccessMessage('Photo removed');
  }
}

class _ChatBoxWidget extends StatefulWidget {
  @override
  State<_ChatBoxWidget> createState() => _ChatBoxWidgetState();
}

class _ChatBoxWidgetState extends State<_ChatBoxWidget> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [
    {
      'text': 'Hello! 👋 Welcome to Jayco Support. How can I help you today?',
      'isBot': true,
      'time': DateTime.now(),
    },
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({
        'text': text,
        'isBot': false,
        'time': DateTime.now(),
      });
    });

    _messageController.clear();

    // Simulate bot response
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) {
        setState(() {
          _messages.add({
            'text': _getBotResponse(text),
            'isBot': true,
            'time': DateTime.now(),
          });
        });
      }
    });
  }

  String _getBotResponse(String message) {
    final lowerMessage = message.toLowerCase();

    if (lowerMessage.contains('document') || lowerMessage.contains('upload')) {
      return 'You can upload documents from your Profile page. Go to Profile > Documents tab and use "From Documents" to pick files or "From Camera" to take a photo.';
    } else if (lowerMessage.contains('help')) {
      return 'I can help you with:\n• Document uploads\n• Account settings\n• Business profile\n• General queries\n\nJust type your question!';
    } else if (lowerMessage.contains('profile') ||
        lowerMessage.contains('account')) {
      return 'You can view and edit your profile by tapping on the Profile card on the dashboard. Your business information and documents are all there.';
    } else if (lowerMessage.contains('contact') ||
        lowerMessage.contains('support')) {
      return 'For direct support, you can email us at support@jayco.com or call +91-XXXXXXXXXX during business hours (9 AM - 6 PM IST).';
    } else if (lowerMessage.contains('hi') || lowerMessage.contains('hello')) {
      return 'Hello! How can I assist you today? Feel free to ask about documents, your profile, or any other queries.';
    } else if (lowerMessage.contains('thank')) {
      return 'You\'re welcome! Is there anything else I can help you with?';
    } else {
      return 'Thank you for your message. For specific queries, our support team will get back to you soon. Meanwhile, you can explore the app or ask me about documents, profile, or general help.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.white;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.grey[800];
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final borderColor = isDark ? Colors.grey[700]! : Colors.grey[300]!;

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryOrange,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.support_agent, color: Color(0xFFFF6B35)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jayco Support',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Online',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),

          // Messages
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                final isBot = message['isBot'] as bool;

                return Align(
                  alignment:
                      isBot ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    decoration: BoxDecoration(
                      color: isBot
                          ? (isDark
                              ? const Color(0xFF2A2A2A)
                              : Colors.grey[100])
                          : AppTheme.primaryOrange,
                      borderRadius: BorderRadius.circular(16).copyWith(
                        bottomLeft: isBot ? const Radius.circular(4) : null,
                        bottomRight: !isBot ? const Radius.circular(4) : null,
                      ),
                    ),
                    child: Text(
                      message['text'] as String,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: isBot ? textColor : Colors.white,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    style: TextStyle(color: textColor),
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      hintStyle: GoogleFonts.inter(color: subtitleColor),
                      filled: isDark,
                      fillColor: isDark ? const Color(0xFF2A2A2A) : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: AppTheme.primaryOrange),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: AppTheme.primaryOrange,
                  child: IconButton(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send, color: Colors.white, size: 20),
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
