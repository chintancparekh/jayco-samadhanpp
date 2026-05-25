import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import '../../services/feedback_service.dart';
import '../../services/document_service.dart';
import '../../services/permission_service.dart';
import '../../theme/app_theme.dart';

class FeedbackTab extends StatefulWidget {
  const FeedbackTab({super.key});

  @override
  State<FeedbackTab> createState() => _FeedbackTabState();
}

class _FeedbackTabState extends State<FeedbackTab> {
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _keywordSearchController =
      TextEditingController();
  String _selectedSentiment = 'complaint';
  final List<String> _attachedImagePaths = [];
  final List<Uint8List> _attachedImageBytes = [];
  final List<Map<String, dynamic>> _linkedDocuments = [];
  bool _isSubmitting = false;
  bool _isSyncing = false;
  List<Map<String, dynamic>> _feedbackHistory = [];
  List<Map<String, dynamic>> _pendingDrafts = [];
  List<Map<String, dynamic>> _availableDocuments = [];
  bool _isLoadingHistory = false;
  bool _isLoadingDocuments = false;

  // Pagination and Filtering
  int _currentPage = 0;
  static const int _itemsPerPage = 10;
  String _sortOrder = 'newest'; // 'newest' or 'oldest'

  final ImagePicker _imagePicker = ImagePicker();
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<ConnectivityResult>? _connectivitySubscription;
  bool _wasOnline = false;

  @override
  void initState() {
    super.initState();
    _loadFeedbackHistory();
    _loadPendingDrafts();
    _loadAvailableDocuments();

    // Monitor connectivity changes
    _initConnectivityMonitoring();

    // Reset pagination when search text changes
    _keywordSearchController.addListener(() {
      setState(() {
        _currentPage = 0; // Reset to first page when searching
      });
    });
  }

  void _initConnectivityMonitoring() {
    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (ConnectivityResult result) {
        final isOnline = result != ConnectivityResult.none;

        print(
            'DEBUG FEEDBACK: Connectivity changed - Online: $isOnline, Was Online: $_wasOnline');

        // If just came online and has pending drafts, show notification
        if (isOnline && !_wasOnline && _pendingDrafts.isNotEmpty) {
          print(
              'DEBUG FEEDBACK: Internet restored with ${_pendingDrafts.length} pending draft(s)');
          _showPendingDraftsNotification();
        }

        _wasOnline = isOnline;
      },
    );
  }

  void _showPendingDraftsNotification() {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.cloud_upload_outlined, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Internet restored! You have ${_pendingDrafts.length} pending draft(s) ready to sync.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.primaryOrange,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'SYNC NOW',
          textColor: Colors.white,
          onPressed: _syncPendingDrafts,
        ),
      ),
    );
  }

  Future<void> _loadAvailableDocuments() async {
    setState(() => _isLoadingDocuments = true);
    try {
      // Use the new method that gets ALL documents from ALL folders (with retry)
      final docs = await DocumentService.getAllUserDocuments(maxRetries: 3);
      setState(() => _availableDocuments = docs);
      print(
          'DEBUG FEEDBACK: Loaded ${docs.length} available documents (from all folders)');
    } catch (e) {
      print('ERROR FEEDBACK: Error loading documents: $e');
    } finally {
      setState(() => _isLoadingDocuments = false);
    }
  }

  Future<void> _showDocumentSelector() async {
    Map<String, bool> expandedFolders = {}; // Track expanded folders

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          // Group documents by folder
          Map<String, List<Map<String, dynamic>>> groupedDocs = {};
          for (var doc in _availableDocuments) {
            final folderName = doc['folder_name'] ?? 'Root';
            if (!groupedDocs.containsKey(folderName)) {
              groupedDocs[folderName] = [];
            }
            groupedDocs[folderName]!.add(doc);
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: Row(
              children: [
                const Icon(Icons.folder_open, color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Text(
                  'Link Documents',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: _isLoadingDocuments
                  ? const Center(child: CircularProgressIndicator())
                  : _availableDocuments.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.folder_open,
                                  size: 48, color: Colors.grey[400]),
                              const SizedBox(height: 12),
                              Text('No documents available',
                                  style: GoogleFonts.inter(
                                      color: Colors.grey[600])),
                            ],
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: groupedDocs.length,
                          itemBuilder: (context, folderIndex) {
                            final folderName =
                                groupedDocs.keys.toList()[folderIndex];
                            final docsInFolder = groupedDocs[folderName]!;
                            final isExpanded =
                                expandedFolders[folderName] ?? true;

                            return Column(
                              children: [
                                // Folder Header
                                ListTile(
                                  leading: Icon(
                                    isExpanded
                                        ? Icons.folder_open
                                        : Icons.folder,
                                    color: AppTheme.primaryOrange,
                                  ),
                                  title: Text(
                                    folderName,
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${docsInFolder.length} document(s)',
                                    style: GoogleFonts.inter(fontSize: 11),
                                  ),
                                  onTap: () {
                                    setDialogState(() {
                                      expandedFolders[folderName] =
                                          !(expandedFolders[folderName] ??
                                              true);
                                    });
                                  },
                                ),
                                // Documents in folder
                                if (isExpanded)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 16),
                                    child: Column(
                                      children: docsInFolder.map((doc) {
                                        final isLinked = _linkedDocuments
                                            .any((d) => d['id'] == doc['id']);

                                        return CheckboxListTile(
                                          value: isLinked,
                                          onChanged: (value) {
                                            setDialogState(() {
                                              if (value == true) {
                                                _linkedDocuments.add(doc);
                                              } else {
                                                _linkedDocuments.removeWhere(
                                                    (d) =>
                                                        d['id'] == doc['id']);
                                              }
                                            });
                                          },
                                          title: Text(
                                            doc['file_name'] ?? 'Document',
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.w500,
                                              fontSize: 13,
                                            ),
                                          ),
                                          subtitle: Text(
                                            doc['document_type'] ?? '',
                                            style: GoogleFonts.inter(
                                              fontSize: 10,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                          activeColor: AppTheme.primaryOrange,
                                          dense: true,
                                        );
                                      }).toList(),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                ),
                child: Text(
                  'Done',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    // Rebuild parent to show selected documents
    if (mounted) {
      setState(() {});
    }
  }

  void _removeLinkedDocument(int index) {
    setState(() => _linkedDocuments.removeAt(index));
  }

  void _previewLinkedDocument(Map<String, dynamic> doc) {
    final fileName = doc['file_name'] ?? 'Document';
    final docType = doc['document_type'] ?? '';
    final fileSize = doc['file_size'] ?? 0;
    final createdAt = doc['created_at'] ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            const Icon(Icons.description, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fileName,
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Type', docType),
              const SizedBox(height: 10),
              _buildDetailRow('Folder', doc['folder_name'] ?? 'Root'),
              const SizedBox(height: 10),
              _buildDetailRow(
                'Size',
                _formatFileSize(fileSize as int),
              ),
              const SizedBox(height: 10),
              _buildDetailRow('Created', createdAt),
              const SizedBox(height: 20),
              // View Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    // Open document URL
                    if (doc['storage_path'] != null) {
                      final url = await DocumentService.getDocumentUrl(
                          doc['storage_path']);
                      if (url != null && url.isNotEmpty) {
                        bool launched = false;
                        try {
                          launched = await launchUrl(
                            Uri.parse(url),
                            mode: LaunchMode.externalApplication,
                          );
                        } catch (e) {
                          print('Error launching URL: $e');
                        }

                        if (!launched && mounted) {
                          // Fallback: Show download option
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Cannot Open File'),
                              content: Text(
                                'This file could not be opened directly. Would you like to download it instead?',
                                style: GoogleFonts.inter(),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('Cancel'),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    launchUrl(
                                      Uri.parse(url),
                                      mode: LaunchMode.platformDefault,
                                    );
                                  },
                                  icon: const Icon(Icons.download),
                                  label: const Text('Download'),
                                ),
                              ],
                            ),
                          );
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Failed to load document',
                              style: GoogleFonts.inter(),
                            ),
                            backgroundColor: Colors.red[600],
                          ),
                        );
                      }
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Document path not found',
                            style: GoogleFonts.inter(),
                          ),
                          backgroundColor: Colors.red[600],
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.open_in_browser),
                  label: const Text('View Document'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryOrange,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[700]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  void dispose() {
    _commentController.dispose();
    _keywordSearchController.dispose();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadFeedbackHistory() async {
    setState(() => _isLoadingHistory = true);
    final history = await FeedbackService.getUserFeedbackHistory();
    setState(() {
      _feedbackHistory = history;
      _isLoadingHistory = false;
      _currentPage = 0; // Reset to first page when loading new feedback
    });
  }

  Future<void> _loadPendingDrafts() async {
    final drafts = await FeedbackService.getPendingDrafts();
    setState(() => _pendingDrafts = drafts);
  }

  Future<void> _syncPendingDrafts() async {
    setState(() => _isSyncing = true);
    try {
      await FeedbackService.syncPendingDrafts();
      await _loadPendingDrafts();
      await _loadFeedbackHistory();
      _showSuccessMessage('Drafts synced successfully!');
    } catch (e) {
      _showErrorMessage('Error syncing drafts: $e');
    } finally {
      setState(() => _isSyncing = false);
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      // Request storage permission on-demand (photos/gallery access)
      final hasStoragePermission =
          await PermissionService.requestStoragePermission(context);
      if (!hasStoragePermission) {
        _showErrorMessage('Storage permission is required to access photos');
        return;
      }

      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
        withData: true, // IMPORTANT: Get file bytes on all platforms
      );

      if (result != null) {
        int addedCount = 0;
        for (var file in result.files) {
          final bytes = file.bytes;
          print(
              'DEBUG GALLERY: File ${file.name}, bytes=${bytes?.length ?? 0}');

          if (bytes != null && bytes.isNotEmpty) {
            setState(() {
              _attachedImageBytes.add(bytes);
              _attachedImagePaths.add(file.name);
              addedCount++;
            });
          } else if (file.path != null) {
            // Fallback: read from file path if bytes not available
            try {
              final fileBytes = await File(file.path!).readAsBytes();
              setState(() {
                _attachedImageBytes.add(fileBytes);
                _attachedImagePaths.add(file.name);
                addedCount++;
              });
            } catch (e) {
              print('DEBUG GALLERY: Error reading file: $e');
            }
          }
        }
        print(
            'DEBUG FEEDBACK: Successfully added $addedCount images from gallery');
      } else {
        print('DEBUG GALLERY: No files selected');
      }
    } catch (e) {
      print('DEBUG GALLERY: Error picking images: $e');
      _showErrorMessage('Error picking images: $e');
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      // Request camera permission on-demand (camera capture)
      final hasCameraPermission =
          await PermissionService.requestCameraPermission(context);
      if (!hasCameraPermission) {
        _showErrorMessage('Camera permission is required to capture photos');
        return;
      }

      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _attachedImageBytes.add(bytes);
          _attachedImagePaths.add(image.name);
        });
        print('DEBUG FEEDBACK: Added image from camera');
      }
    } catch (e) {
      _showErrorMessage('Error capturing image: $e');
    }
  }

  void _removeAttachment(int index) {
    setState(() {
      _attachedImageBytes.removeAt(index);
      _attachedImagePaths.removeAt(index);
    });
  }

  Future<void> _submitFeedback() async {
    if (_commentController.text.trim().isEmpty) {
      _showErrorMessage('Please describe your issue');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload images to storage
      print(
          'DEBUG SUBMIT: Starting submission with ${_attachedImageBytes.length} images and ${_attachedImagePaths.length} image paths');

      List<String> uploadedPaths = [];
      for (int i = 0; i < _attachedImageBytes.length; i++) {
        print(
            'DEBUG SUBMIT: Uploading image $i/${_attachedImageBytes.length}: ${_attachedImagePaths[i]} (${_attachedImageBytes[i].length} bytes)');

        final uploadedPath = await FeedbackService.uploadFeedbackImage(
          fileName: _attachedImagePaths[i],
          fileBytes: _attachedImageBytes[i],
        );

        if (uploadedPath != null) {
          print('DEBUG SUBMIT: ✓ Image $i uploaded: $uploadedPath');
          uploadedPaths.add(uploadedPath);
        } else {
          print('DEBUG SUBMIT: ✗ Image $i failed to upload');
        }
      }

      print(
          'DEBUG SUBMIT: Successfully uploaded ${uploadedPaths.length}/${_attachedImageBytes.length} images');

      // Try to submit feedback online
      final result = await FeedbackService.submitFeedback(
        commentText: _commentController.text.trim(),
        sentiment: _selectedSentiment,
        attachmentPaths: uploadedPaths,
        linkedDocuments: _linkedDocuments.isNotEmpty ? _linkedDocuments : null,
      );

      if (result != null) {
        // ✅ ONLINE SUCCESS - Feedback submitted immediately
        _showSuccessMessage('✅ Issue submitted successfully!');
        _commentController.clear();
        setState(() {
          _selectedSentiment = 'complaint';
          _attachedImagePaths.clear();
          _attachedImageBytes.clear();
          _linkedDocuments.clear();
        });
        await _loadFeedbackHistory();
      } else {
        throw Exception('Failed to submit feedback - returning null');
      }
    } catch (e) {
      print('❌ Online submission failed: $e');

      // OFFLINE FALLBACK - Save as draft
      try {
        await FeedbackService.saveFeedbackDraft(
          commentText: _commentController.text.trim(),
          sentiment: _selectedSentiment,
          attachmentPaths: _attachedImagePaths,
          linkedDocuments:
              _linkedDocuments.isNotEmpty ? _linkedDocuments : null,
        );

        _showErrorMessage(
          '📱 Saved as draft - will sync when you\'re back online!',
          isWarning: true,
        );
        _commentController.clear();
        setState(() {
          _selectedSentiment = 'complaint';
          _attachedImagePaths.clear();
          _attachedImageBytes.clear();
          _linkedDocuments.clear();
        });
        await _loadPendingDrafts();
      } catch (draftError) {
        _showErrorMessage('Error: ${e.toString()}');
      }
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _showErrorMessage(String message, {bool isWarning = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: isWarning ? Colors.orange[600] : Colors.red[600],
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: Colors.green[600],
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showPendingDraftsBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.drafts_outlined,
                          color: AppTheme.primaryOrange, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Pending Drafts',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${_pendingDrafts.length}',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryOrange,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(color: Colors.grey[200]),
            // Draft List
            Expanded(
              child: _pendingDrafts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline,
                              color: Colors.green[400], size: 48),
                          const SizedBox(height: 12),
                          Text(
                            'No pending drafts',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _pendingDrafts.length,
                      itemBuilder: (context, index) {
                        final draft = _pendingDrafts[index];
                        final comment = draft['comment_text'] ?? '';
                        final sentiment = draft['sentiment'] ?? 'general';
                        final attachments =
                            (draft['attachment_paths'] as String?)
                                    ?.split('|') ??
                                [];
                        final attachmentCount =
                            attachments.where((a) => a.isNotEmpty).length;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Draft ID and Type
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange[50],
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        sentiment.toUpperCase(),
                                        style: GoogleFonts.inter(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.orange[700],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Draft ${index + 1}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.cloud_off_outlined,
                                      size: 16,
                                      color: Colors.orange[600],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                // Comment Preview
                                Text(
                                  comment.isEmpty ? '(Empty comment)' : comment,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (attachmentCount > 0) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.image_outlined,
                                        size: 14,
                                        color: Colors.grey[500],
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$attachmentCount image(s) attached',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            // Sync Button
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSyncing ? null : _syncPendingDrafts,
                  icon: _isSyncing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _isSyncing ? 'Syncing...' : 'Sync All Drafts',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: AppTheme.primaryOrange,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.assignment_outlined,
                    color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Text(
                  'Report Issue',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Pending Drafts Alert (Offline Mode)
            if (_pendingDrafts.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cloud_off_outlined,
                            color: Colors.orange[700], size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'You have ${_pendingDrafts.length} pending issue draft(s)',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange[700],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'These will be synced when you\'re back online',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: Colors.orange[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showPendingDraftsBottomSheet,
                          icon: const Icon(Icons.visibility_outlined, size: 16),
                          label: Text(
                            'View',
                            style: GoogleFonts.inter(fontSize: 11),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange[700],
                            side: BorderSide(
                              color: Colors.orange[700]!,
                              width: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _isSyncing ? null : _syncPendingDrafts,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange[700],
                          ),
                          child: _isSyncing
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  'Sync Now',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            if (_pendingDrafts.isNotEmpty) const SizedBox(height: 20),

            // Feedback Form Card
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sentiment Selection
                    Text(
                      'Issue Type',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildSentimentChip('complaint', 'Report Issue'),
                        _buildSentimentChip('suggestion', 'Suggestion'),
                        _buildSentimentChip('query', 'Question/Query'),
                        _buildSentimentChip('general', 'General Feedback'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Comment Input
                    Text(
                      'Issue Description',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _commentController,
                      maxLines: 5,
                      maxLength: 1000,
                      decoration: InputDecoration(
                        hintText: 'Describe the issue you encountered...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: AppTheme.primaryOrange,
                            width: 2,
                          ),
                        ),
                        hintStyle: GoogleFonts.inter(color: Colors.grey[400]),
                        counterText: '${_commentController.text.length}/1000',
                      ),
                      style: GoogleFonts.inter(),
                    ),
                    const SizedBox(height: 15),

                    // Image Attachments Section
                    Text(
                      'Attach Images (${_attachedImageBytes.length} attached)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Image Preview Grid
                    if (_attachedImageBytes.isNotEmpty)
                      Column(
                        children: [
                          SizedBox(
                            height: 120,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _attachedImageBytes.length,
                              itemBuilder: (context, index) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.memory(
                                          _attachedImageBytes[index],
                                          width: 100,
                                          height: 100,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: GestureDetector(
                                          onTap: () => _removeAttachment(index),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.red[600],
                                              shape: BoxShape.circle,
                                            ),
                                            padding: const EdgeInsets.all(4),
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
                          const SizedBox(height: 10),
                        ],
                      ),

                    // Image Upload Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickImageFromCamera,
                            icon: const Icon(Icons.camera_alt),
                            label: Text('Camera', style: GoogleFonts.inter()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryOrange,
                              side: const BorderSide(
                                  color: AppTheme.primaryOrange),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickImageFromGallery,
                            icon: const Icon(Icons.image),
                            label: Text('Gallery', style: GoogleFonts.inter()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryOrange,
                              side: const BorderSide(
                                  color: AppTheme.primaryOrange),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Linked Documents Section
                    Text(
                      'Attach Documents (${_linkedDocuments.length} linked)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Selected Documents List
                    if (_linkedDocuments.isNotEmpty)
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue[200]!),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ..._linkedDocuments.asMap().entries.map(
                                  (entry) {
                                    final index = entry.key;
                                    final doc = entry.value;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          Icon(Icons.description_outlined,
                                              size: 18,
                                              color: Colors.blue[700]),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  doc['file_name'] ??
                                                      'Document',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.blue[700],
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${doc['folder_name'] ?? 'Root'} · ${doc['document_type'] ?? ''}',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 10,
                                                    color: Colors.blue[600],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // View Button
                                          Tooltip(
                                            message: 'View Document',
                                            child: GestureDetector(
                                              onTap: () =>
                                                  _previewLinkedDocument(doc),
                                              child: Icon(Icons.preview,
                                                  size: 18,
                                                  color: Colors.blue[600]),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          // Remove Button
                                          Tooltip(
                                            message: 'Remove Document',
                                            child: GestureDetector(
                                              onTap: () =>
                                                  _removeLinkedDocument(index),
                                              child: Icon(Icons.close,
                                                  size: 18,
                                                  color: Colors.red[600]),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),

                    // Link Documents Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _showDocumentSelector,
                        icon: const Icon(Icons.folder_open),
                        label: Text(
                          'Link Documents',
                          style: GoogleFonts.inter(),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue[700],
                          side: BorderSide(color: Colors.blue[700]!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submitFeedback,
                        icon: _isSubmitting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.grey[600]!,
                                  ),
                                ),
                              )
                            : const Icon(Icons.send),
                        label: Text(
                          _isSubmitting ? 'Submitting...' : 'Submit Issue',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryOrange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          disabledBackgroundColor: Colors.grey[400],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            // Issue History Section Header with Sort
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Issue History',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_feedbackHistory.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: DropdownButton<String>(
                      value: _sortOrder,
                      isDense: true,
                      underline: const SizedBox(),
                      items: [
                        DropdownMenuItem(
                          value: 'newest',
                          child: Row(
                            children: [
                              Icon(Icons.arrow_downward,
                                  size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 4),
                              Text(
                                'Most Recent',
                                style: GoogleFonts.inter(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'oldest',
                          child: Row(
                            children: [
                              Icon(Icons.arrow_upward,
                                  size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 4),
                              Text(
                                'Oldest First',
                                style: GoogleFonts.inter(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _sortOrder = value;
                            _currentPage = 0; // Reset to first page
                          });
                        }
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Keyword Search Box
            if (_feedbackHistory.isNotEmpty)
              Column(
                children: [
                  _buildKeywordSearchBox(),
                  const SizedBox(height: 12),
                ],
              ),

            if (_isLoadingHistory)
              const Center(
                child: CircularProgressIndicator(
                  color: AppTheme.primaryOrange,
                ),
              )
            else if (_feedbackHistory.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 40),
                alignment: Alignment.center,
                child: Column(
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 48,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No issues reported yet',
                      style: GoogleFonts.inter(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              )
            else if (_getFilteredFeedback().isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 40),
                alignment: Alignment.center,
                child: Column(
                  children: [
                    Icon(
                      Icons.filter_list_outlined,
                      size: 48,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No issues match this filter',
                      style: GoogleFonts.inter(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  // Issues List (Paginated)
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _getPaginatedFeedback().length,
                    itemBuilder: (context, index) {
                      final feedback = _getPaginatedFeedback()[index];
                      return _buildFeedbackCard(feedback);
                    },
                  ),

                  const SizedBox(height: 16),

                  // Pagination Controls
                  if (_getTotalPages() > 1)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey[50],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _currentPage > 0
                                ? () {
                                    setState(() => _currentPage--);
                                    // Scroll to top of list
                                  }
                                : null,
                            icon: const Icon(Icons.arrow_back, size: 18),
                            label: Text('Previous',
                                style: GoogleFonts.inter(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryOrange,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey[300],
                              disabledForegroundColor: Colors.grey[600],
                            ),
                          ),
                          Text(
                            'Page ${_currentPage + 1} of ${_getTotalPages()} (${_getFilteredFeedback().length} total issues)',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _currentPage < _getTotalPages() - 1
                                ? () {
                                    setState(() => _currentPage++);
                                  }
                                : null,
                            label: Text('Next',
                                style: GoogleFonts.inter(fontSize: 12)),
                            icon: const Icon(Icons.arrow_forward, size: 18),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryOrange,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey[300],
                              disabledForegroundColor: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// Filter feedback based on keyword search
  List<Map<String, dynamic>> _getFilteredFeedback() {
    final searchText = _keywordSearchController.text.trim().toLowerCase();

    List<Map<String, dynamic>> filtered = _feedbackHistory;

    if (searchText.isNotEmpty) {
      final searchKeywords = searchText.split(RegExp(r'\s+'));

      filtered = _feedbackHistory.where((feedback) {
        // Get all searchable fields
        final commentText =
            (feedback['comment_text'] as String? ?? '').toLowerCase();
        final keywords = List<String>.from(feedback['keywords'] ?? []);
        final attachmentPaths =
            List<String>.from(feedback['attachment_paths'] ?? []);
        final linkedDocNames = (feedback['linked_documents'] as List? ?? [])
            .map<String>(
                (doc) => (doc['file_name'] as String? ?? '').toLowerCase())
            .join(' ');

        // Combine all searchable text
        final searchableText =
            '$commentText ${keywords.join(' ')} $attachmentPaths $linkedDocNames'
                .toLowerCase();

        // Check if ALL search keywords are found in the searchable text (AND logic)
        return searchKeywords
            .every((keyword) => searchableText.contains(keyword));
      }).toList();
    }

    // Apply sorting
    if (_sortOrder == 'newest') {
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA); // Newest first
      });
    } else {
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
        return dateA.compareTo(dateB); // Oldest first
      });
    }

    return filtered;
  }

  /// Get paginated feedback for current page
  List<Map<String, dynamic>> _getPaginatedFeedback() {
    final allFiltered = _getFilteredFeedback();
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = startIndex + _itemsPerPage;

    if (startIndex >= allFiltered.length) {
      return [];
    }

    return allFiltered.sublist(
      startIndex,
      endIndex > allFiltered.length ? allFiltered.length : endIndex,
    );
  }

  /// Get total number of pages
  int _getTotalPages() {
    final total = _getFilteredFeedback().length;
    return (total / _itemsPerPage).ceil();
  }

  Widget _buildKeywordSearchBox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Search by Keywords',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _keywordSearchController,
          onChanged: (value) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search by keywords (e.g., "upload error", "pdf")',
            hintStyle: GoogleFonts.inter(color: Colors.grey[400]),
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _keywordSearchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      _keywordSearchController.clear();
                      setState(() {});
                    },
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: AppTheme.primaryOrange,
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
          style: GoogleFonts.inter(),
        ),
        if (_keywordSearchController.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Tips: Separate multiple keywords with spaces. All keywords must match.',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: Colors.grey[500],
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSentimentChip(String value, String label) {
    final isSelected = _selectedSentiment == value;
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            FeedbackService.getSentimentIcon(value),
            size: 16,
            color: isSelected
                ? Colors.white
                : FeedbackService.getSentimentColor(value),
          ),
          const SizedBox(width: 6),
          Text(label, style: GoogleFonts.inter()),
        ],
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _selectedSentiment = value);
      },
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF2C2C2C)
          : Colors.white,
      selectedColor: FeedbackService.getSentimentColor(value),
      labelStyle: GoogleFonts.inter(
        color: isSelected
            ? Colors.white
            : (Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : Colors.black87),
        fontWeight: FontWeight.w500,
      ),
    );
  }

  /// Build highlighted text based on search keywords
  Widget _buildHighlightedText(String text, TextStyle baseStyle) {
    final searchText = _keywordSearchController.text.trim().toLowerCase();

    if (searchText.isEmpty) {
      return Text(
        text,
        style: baseStyle,
      );
    }

    final searchKeywords = searchText.split(RegExp(r'\s+'));
    final lowerText = text.toLowerCase();
    final List<TextSpan> spans = [];

    int currentIndex = 0;

    while (currentIndex < text.length) {
      bool foundKeyword = false;

      // Check which keyword matches at current position
      for (final keyword in searchKeywords) {
        if (currentIndex + keyword.length <= text.length) {
          if (lowerText.substring(
                  currentIndex, currentIndex + keyword.length) ==
              keyword) {
            // Found a matching keyword - add highlighted span
            spans.add(
              TextSpan(
                text:
                    text.substring(currentIndex, currentIndex + keyword.length),
                style: baseStyle.copyWith(
                  backgroundColor: Colors.yellow[300],
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
            currentIndex += keyword.length;
            foundKeyword = true;
            break;
          }
        }
      }

      if (!foundKeyword) {
        // No keyword match - add normal span
        spans.add(
          TextSpan(
            text: text[currentIndex],
            style: baseStyle,
          ),
        );
        currentIndex++;
      }
    }

    return RichText(
      text: TextSpan(children: spans),
    );
  }

  Widget _buildFeedbackCard(Map<String, dynamic> feedback) {
    final sentiment = feedback['sentiment'] ?? 'general';
    final createdAt = DateTime.parse(feedback['created_at']);
    final attachmentPaths =
        List<String>.from(feedback['attachment_paths'] ?? []);
    final linkedDocIds =
        List<String>.from(feedback['linked_document_ids'] ?? []);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Sentiment, Status, Date, Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(
                      FeedbackService.getSentimentIcon(sentiment),
                      size: 18,
                      color: FeedbackService.getSentimentColor(sentiment),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      FeedbackService.getIssueCategoryLabel(sentiment),
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: FeedbackService.getSentimentColor(sentiment),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    // Action Menu
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert,
                          size: 18, color: Colors.grey[600]),
                      onSelected: (choice) async {
                        if (choice == 'delete') {
                          // Confirm delete
                          final result = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete Issue?'),
                              content: const Text(
                                'This action cannot be undone. Are you sure you want to delete this issue?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: Text('Delete',
                                      style: TextStyle(color: Colors.red[600])),
                                ),
                              ],
                            ),
                          );

                          if (result == true) {
                            final success =
                                await FeedbackService.deleteFeedback(
                                    feedback['id']);
                            if (success) {
                              _loadFeedbackHistory();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                        'Issue deleted successfully'),
                                    backgroundColor: Colors.green[600],
                                  ),
                                );
                              }
                            } else {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                        'Failed to delete issue. Please try again.'),
                                    backgroundColor: Colors.red[600],
                                  ),
                                );
                              }
                            }
                          }
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline,
                                  size: 18, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Delete Issue',
                                  style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Comment Text with Keyword Highlighting
            _buildHighlightedText(
              feedback['comment_text'] ?? '',
              GoogleFonts.inter(
                fontSize: 13,
                height: 1.5,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            // Image Attachments Preview
            if (attachmentPaths.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '� Attachments (${attachmentPaths.length})',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF3C3C3C)
                          : Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]!
                            : Colors.grey[300]!,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: attachmentPaths.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final path = entry.value;

                        // Extract filename properly - handle both URLs and file paths
                        String fileName = path.split('/').last;
                        // Remove query parameters if any (from URL)
                        if (fileName.contains('?')) {
                          fileName = fileName.split('?').first;
                        }

                        final isImage = _isImageFile(fileName);

                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: idx < attachmentPaths.length - 1 ? 8 : 0,
                          ),
                          child: Row(
                            children: [
                              if (isImage)
                                SizedBox(
                                  width: 50,
                                  height: 50,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Builder(
                                      builder: (_) {
                                        print(
                                            'DEBUG HISTORY: Loading image from URL: $path');
                                        return Image.network(
                                          path,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, error, stack) {
                                            print(
                                                'DEBUG HISTORY: Image load error for $path: $error');
                                            return Container(
                                              color: Colors.grey[300],
                                              child: const Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(Icons.image, size: 20),
                                                  SizedBox(height: 4),
                                                  Text('Failed',
                                                      style: TextStyle(
                                                          fontSize: 8)),
                                                ],
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: _getFileTypeColor(fileName),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Icon(
                                    _getFileTypeIcon(fileName),
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fileName,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      _getFileTypeLabel(fileName),
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.white54
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!isImage)
                                Tooltip(
                                  message: 'View File',
                                  child: GestureDetector(
                                    onTap: () async {
                                      // path is now the full URL
                                      if (await canLaunchUrl(Uri.parse(path))) {
                                        await launchUrl(
                                          Uri.parse(path),
                                          mode: LaunchMode.externalApplication,
                                        );
                                      } else {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  'Could not open file',
                                                  style: GoogleFonts.inter()),
                                              backgroundColor: Colors.red[600],
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    child: Icon(
                                      Icons.open_in_new,
                                      size: 16,
                                      color: Colors.blue[600],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),

            // Linked Documents Preview
            if (linkedDocIds.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📎 Linked Documents (${linkedDocIds.length})',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.blue[200]!,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children:
                          (feedback['linked_documents'] as List<dynamic>? ?? [])
                              .map<Widget>((linkedDoc) {
                        final idx = (feedback['linked_documents'] as List)
                            .indexOf(linkedDoc);
                        final totalDocs =
                            (feedback['linked_documents'] as List).length;
                        final fileName = linkedDoc['file_name'] ?? 'Document';
                        final folderName = linkedDoc['folder_name'] ?? 'Root';
                        final storagePath = linkedDoc['storage_path'];

                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: idx < totalDocs - 1 ? 8 : 0,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.description_outlined,
                                size: 16,
                                color: Colors.blue[600],
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fileName,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.blue[700],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      folderName,
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        color: Colors.blue[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // View Button
                              GestureDetector(
                                onTap: () async {
                                  if (storagePath == null ||
                                      storagePath.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Document path not found',
                                          style: GoogleFonts.inter(),
                                        ),
                                        backgroundColor: Colors.red[600],
                                      ),
                                    );
                                    return;
                                  }

                                  // Detect if it's an image
                                  final fileExt =
                                      fileName.toLowerCase().split('.').last;
                                  final isImage = [
                                    'jpg',
                                    'jpeg',
                                    'png',
                                    'gif',
                                    'webp'
                                  ].contains(fileExt);

                                  final url =
                                      await DocumentService.getDocumentUrl(
                                          storagePath);

                                  if (url == null || url.isEmpty) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Failed to load document',
                                            style: GoogleFonts.inter(),
                                          ),
                                          backgroundColor: Colors.red[600],
                                        ),
                                      );
                                    }
                                    return;
                                  }

                                  // Show image preview for images
                                  if (isImage && mounted) {
                                    showDialog(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: Text(fileName,
                                            style: GoogleFonts.inter()),
                                        content: SizedBox(
                                          width: double.maxFinite,
                                          child: SingleChildScrollView(
                                            child: Image.network(
                                              url,
                                              fit: BoxFit.contain,
                                              errorBuilder:
                                                  (context, error, stackTrace) {
                                                return Text(
                                                  'Unable to load preview',
                                                  style: GoogleFonts.inter(),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(context).pop(),
                                            child: const Text('Close'),
                                          ),
                                          ElevatedButton.icon(
                                            onPressed: () {
                                              Navigator.of(context).pop();
                                              launchUrl(Uri.parse(url),
                                                  mode: LaunchMode
                                                      .externalApplication);
                                            },
                                            icon: const Icon(Icons.download),
                                            label: const Text('Download'),
                                          ),
                                        ],
                                      ),
                                    );
                                  } else {
                                    // For non-images, try to open externally
                                    bool launched = false;
                                    try {
                                      final uri = Uri.parse(url);
                                      launched = await launchUrl(
                                        uri,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    } catch (e) {
                                      print('Error launching URL: $e');
                                    }

                                    if (!launched && mounted) {
                                      // If external app fails, show download option
                                      showDialog(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Cannot Open File'),
                                          content: Text(
                                            'This file could not be opened directly. Would you like to download it instead?',
                                            style: GoogleFonts.inter(),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(context).pop(),
                                              child: const Text('Cancel'),
                                            ),
                                            ElevatedButton.icon(
                                              onPressed: () {
                                                Navigator.of(context).pop();
                                                launchUrl(
                                                  Uri.parse(url),
                                                  mode: LaunchMode
                                                      .platformDefault,
                                                );
                                              },
                                              icon: const Icon(Icons.download),
                                              label: const Text('Download'),
                                            ),
                                          ],
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: Icon(
                                  Icons.open_in_new,
                                  size: 16,
                                  color: Colors.blue[600],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),

            // Footer: Date
            Text(
              _formatDate(createdAt),
              style: GoogleFonts.inter(
                fontSize: 11,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // File type detection helpers
  bool _isImageFile(String fileName) {
    final ext = fileName.toLowerCase();
    return ext.endsWith('.jpg') ||
        ext.endsWith('.jpeg') ||
        ext.endsWith('.png') ||
        ext.endsWith('.gif') ||
        ext.endsWith('.webp');
  }

  IconData _getFileTypeIcon(String fileName) {
    final ext = fileName.toLowerCase();
    if (ext.endsWith('.pdf')) return Icons.picture_as_pdf;
    if (ext.endsWith('.doc') || ext.endsWith('.docx')) return Icons.description;
    if (ext.endsWith('.xls') || ext.endsWith('.xlsx')) return Icons.table_chart;
    if (ext.endsWith('.ppt') || ext.endsWith('.pptx')) return Icons.slideshow;
    if (ext.endsWith('.zip') || ext.endsWith('.rar')) return Icons.folder_zip;
    if (ext.endsWith('.txt')) return Icons.description;
    return Icons.attachment;
  }

  Color _getFileTypeColor(String fileName) {
    final ext = fileName.toLowerCase();
    if (ext.endsWith('.pdf')) return Colors.red[600]!;
    if (ext.endsWith('.doc') || ext.endsWith('.docx')) return Colors.blue[600]!;
    if (ext.endsWith('.xls') || ext.endsWith('.xlsx')) {
      return Colors.green[600]!;
    }
    if (ext.endsWith('.ppt') || ext.endsWith('.pptx')) {
      return Colors.orange[600]!;
    }
    if (ext.endsWith('.zip') || ext.endsWith('.rar')) {
      return Colors.purple[600]!;
    }
    return Colors.grey[600]!;
  }

  String _getFileTypeLabel(String fileName) {
    final ext = fileName.toLowerCase().split('.').last;
    return ext.toUpperCase();
  }

  String _formatDate(DateTime date) {
    // Convert to IST (UTC+5:30)
    final istDate = date.add(const Duration(hours: 5, minutes: 30));
    final istNow = DateTime.now().add(const Duration(hours: 5, minutes: 30));
    final difference = istNow.difference(istDate);

    if (difference.inDays == 0) {
      final time =
          '${istDate.hour.toString().padLeft(2, '0')}:${istDate.minute.toString().padLeft(2, '0')}';
      return 'Today at $time IST';
    } else if (difference.inDays == 1) {
      final time =
          '${istDate.hour.toString().padLeft(2, '0')}:${istDate.minute.toString().padLeft(2, '0')}';
      return 'Yesterday at $time IST';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${istDate.day}/${istDate.month}/${istDate.year} IST';
    }
  }
}
