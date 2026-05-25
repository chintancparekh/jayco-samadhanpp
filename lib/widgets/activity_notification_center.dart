import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import '../services/activity_service.dart';
import '../theme/app_theme.dart';

class ActivityNotificationCenter extends StatefulWidget {
  const ActivityNotificationCenter({super.key});

  @override
  State<ActivityNotificationCenter> createState() =>
      _ActivityNotificationCenterState();
}

class _ActivityNotificationCenterState
    extends State<ActivityNotificationCenter> {
  late ActivityService _activityService;
  List<Map<String, dynamic>> _activities = [];

  @override
  void initState() {
    super.initState();
    _activityService = ActivityService();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    final activities = await _activityService.getRecentActivities(limit: 50);
    setState(() => _activities = activities);
  }

  Future<void> _clearAllNotifications() async {
    await _activityService.clearAllActivities();
    setState(() => _activities.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('All notifications cleared', style: GoogleFonts.inter()),
        backgroundColor: Colors.green[600],
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Color _getActivityColorValue(String colorName) {
    final colorMap = {
      'blue': Colors.blue[600],
      'red': Colors.red[600],
      'purple': Colors.purple[600],
      'green': Colors.green[600],
      'orange': AppTheme.primaryOrange,
      'teal': Colors.teal[600],
      'cyan': Colors.cyan[600],
      'grey': Colors.grey[600]
    };
    return colorMap[colorName] ?? Colors.grey[600]!;
  }

  IconData _getActivityIconData(String iconName) {
    const iconMap = {
      'upload': Icons.cloud_upload_outlined,
      'delete': Icons.delete_outline,
      'edit': Icons.edit_outlined,
      'move': Icons.drive_file_move,
      'share': Icons.share_outlined,
      'visibility': Icons.visibility_outlined,
      'create_new_folder': Icons.create_new_folder_outlined,
      'delete_outline': Icons.delete_outline,
      'edit_outlined': Icons.edit_outlined,
      'picture_as_pdf': Icons.picture_as_pdf,
      'feedback': Icons.feedback_outlined,
      'info_outline': Icons.info_outline,
      'login': Icons.login_outlined,
      'logout': Icons.logout_outlined,
    };
    return iconMap[iconName] ?? Icons.info_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0.5,
        title: Text(
          'Activity Notifications',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_activities.isNotEmpty)
            TextButton.icon(
              onPressed: _clearAllNotifications,
              icon: const Icon(Icons.clear_all, size: 20),
              label: Text(
                'Clear',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red[600],
              ),
            ),
        ],
      ),
      body: _activities.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 56,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No activities yet',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your actions will appear here',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: _activities.length,
              padding: const EdgeInsets.all(12),
              itemBuilder: (context, index) {
                final activity = _activities[index];
                final timestamp =
                    DateTime.parse(activity['created_at'] as String);
                final timeAgo = _getTimeAgo(timestamp);
                final actionType = activity['action_type'].toString();

                // Parse metadata - handle both string and map formats
                Map<String, dynamic>? metadata;
                final rawMetadata = activity['metadata'];
                if (rawMetadata != null) {
                  if (rawMetadata is String) {
                    try {
                      metadata =
                          jsonDecode(rawMetadata) as Map<String, dynamic>;
                    } catch (e) {
                      print('Failed to parse metadata: $e');
                      metadata = null;
                    }
                  } else if (rawMetadata is Map<String, dynamic>) {
                    metadata = rawMetadata;
                  }
                }

                final isLoginLogout = actionType == 'account_login' ||
                    actionType == 'account_logout';

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  child: InkWell(
                    onTap: isLoginLogout
                        ? () {
                            // Show device details in a dialog for login/logout
                            _showActivityDetails(
                                context, activity, actionType, metadata);
                          }
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: _getActivityColorValue(actionType)
                                      .withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  _getActivityIconData(actionType),
                                  color: _getActivityColorValue(actionType),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      activity['action_description'] ??
                                          'Activity',
                                      style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      timeAgo,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isLoginLogout)
                                Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey[400],
                                ),
                            ],
                          ),
                          // Show device info for login/logout
                          if (isLoginLogout && metadata != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12, left: 44),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.devices,
                                      size: 14,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${metadata['device_type'] ?? 'Unknown'} • ${metadata['os'] ?? 'Unknown'}',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: Colors.grey[600],
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
              },
            ),
    );
  }

  void _showActivityDetails(
    BuildContext context,
    Map<String, dynamic> activity,
    String actionType,
    Map<String, dynamic>? metadata,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _getActivityColorValue(actionType).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _getActivityIconData(actionType),
                color: _getActivityColorValue(actionType),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                actionType == 'account_login'
                    ? 'Login Details'
                    : 'Logout Details',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                activity['action_description'] ?? 'Activity',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              if (metadata != null) ...[
                Text(
                  'Device Information',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                _buildDetailRow(
                  'Device Type',
                  metadata['device_type'] ?? 'Unknown',
                  Icons.devices,
                ),
                const SizedBox(height: 8),
                _buildDetailRow(
                  'Operating System',
                  metadata['os'] ?? 'Unknown',
                  Icons.computer,
                ),
                if (metadata['email'] != null) ...[
                  const SizedBox(height: 8),
                  _buildDetailRow(
                    'Email',
                    metadata['email'],
                    Icons.email,
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Text(
                'Timestamp',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _getTimeAgo(DateTime.parse(activity['created_at'] as String)),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[500]),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.grey[600],
                ),
              ),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[800],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _getTimeAgo(DateTime timestamp) {
    // Convert to IST (UTC+5:30)
    final istNow = DateTime.now().add(const Duration(hours: 5, minutes: 30));
    final istTimestamp = timestamp.add(const Duration(hours: 5, minutes: 30));
    final difference = istNow.difference(istTimestamp);

    if (difference.inMinutes < 1) {
      return 'Just now (IST)';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago (IST)';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago (IST)';
    } else if (difference.inDays == 1) {
      return 'Yesterday (IST)';
    } else {
      return '${difference.inDays}d ago (IST)';
    }
  }
}
