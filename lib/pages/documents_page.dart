import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import '../services/auth_service.dart';
import '../services/document_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  String? userEmail;
  List<Map<String, dynamic>> uploadedDocuments = [];
  bool _isOpeningUrl = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadDocuments();
  }

  void _loadUserData() async {
    final user = AuthService.currentUser;
    if (user != null) {
      setState(() {
        userEmail = user.email;
      });
    }
  }

  void _loadDocuments() async {
    try {
      final docs = await DocumentService.getUserDocuments();
      setState(() {
        uploadedDocuments = docs;
      });
    } catch (e) {
      print('Error loading documents: $e');
    }
  }

  Future<void> _uploadDocumentManually() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        allowMultiple: false,
        withData: kIsWeb, // Required for web to get bytes
      );

      if (result != null && result.files.isNotEmpty) {
        final pickedFile = result.files.single;
        final fileName = pickedFile.name;

        if (kIsWeb) {
          // Web: use bytes
          final bytes = pickedFile.bytes;
          if (bytes != null) {
            _showDocumentTypeSelectionWeb(bytes, fileName);
          } else {
            _showErrorMessage('Could not read file data');
          }
        } else {
          // Mobile: use file path
          if (pickedFile.path != null) {
            final file = File(pickedFile.path!);
            _showDocumentTypeSelection(file, fileName);
          } else {
            _showErrorMessage('Could not get file path');
          }
        }
      }
    } catch (e) {
      _showErrorMessage('Error picking file: ${e.toString()}');
    }
  }

  Future<void> _uploadFromCamera() async {
    // Skip permission check on web
    if (!kIsWeb) {
      // First attempt to get camera permission
      final hasPermission =
          await PermissionService.requestCameraPermission(context);

      if (!hasPermission) {
        // Permission was denied, show detailed popup
        if (mounted) {
          _showCameraPermissionDeniedDialog();
        }
        return;
      }
    }

    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );

      if (image != null) {
        final fileName = 'camera_${DateTime.now().millisecondsSinceEpoch}.jpg';

        if (kIsWeb) {
          // Web: use bytes
          final bytes = await image.readAsBytes();
          _showDocumentTypeSelectionWeb(bytes, fileName);
        } else {
          // Mobile: use file path
          final file = File(image.path);
          _showDocumentTypeSelection(file, fileName);
        }
      }
    } catch (e) {
      _showErrorMessage('Error capturing image: ${e.toString()}');
    }
  }

  void _showCameraPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.camera_alt, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Text(
              'Camera Access Required',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'To upload documents using your camera, please allow camera access.',
              style: GoogleFonts.inter(color: Colors.grey[700], height: 1.5),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.orange[700], size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You can enable camera access in your device settings.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.orange[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: Colors.grey[600]),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.of(context).pop();
              await PermissionService.openSettings();
            },
            icon: const Icon(Icons.settings, size: 18),
            label: Text('Open Settings', style: GoogleFonts.inter()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Web version - uses bytes
  Future<void> _showDocumentTypeSelectionWeb(
      Uint8List fileBytes, String fileName) async {
    String? selectedType;
    String customType = '';
    final customTypeController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'Select Document Type',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'What type of document is "$fileName"?',
                    style: GoogleFonts.inter(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  ...[
                    'PAN Card',
                    'GST Certificate',
                    'Business License',
                    'Address Proof',
                    'Other'
                  ].map(
                    (type) => RadioListTile<String>(
                      title: Text(type, style: GoogleFonts.inter()),
                      value: type,
                      groupValue: selectedType,
                      onChanged: (value) {
                        setState(() {
                          selectedType = value;
                          if (value != 'Other') {
                            customType = '';
                            customTypeController.clear();
                          }
                        });
                      },
                      activeColor: AppTheme.primaryOrange,
                    ),
                  ),
                  if (selectedType == 'Other') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: customTypeController,
                      decoration: InputDecoration(
                        labelText: 'Enter document type',
                        hintText: 'e.g., Insurance Certificate',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customType = value;
                      },
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: selectedType != null
                    ? () {
                        final docType =
                            selectedType == 'Other' && customType.isNotEmpty
                                ? customType
                                : selectedType!;
                        Navigator.of(context).pop();
                        _showReviewDialogWeb(fileBytes, fileName, docType);
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Continue', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  // Web version - review dialog
  Future<void> _showReviewDialogWeb(
      Uint8List fileBytes, String fileName, String docType) async {
    final fileSize = fileBytes.length;
    final fileSizeStr = fileSize < 1024 * 1024
        ? '${(fileSize / 1024).toStringAsFixed(1)} KB'
        : '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Review Document',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildReviewRow('File Name', fileName),
                  _buildReviewRow('Type', docType),
                  _buildReviewRow('Size', fileSizeStr),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This document will be uploaded to your secure cloud storage.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
                ],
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
            onPressed: () {
              Navigator.of(context).pop();
              _uploadDocumentWeb(fileBytes, fileName, docType);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Upload', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  // Web upload function
  Future<void> _uploadDocumentWeb(
      Uint8List fileBytes, String fileName, String docType) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(color: AppTheme.primaryOrange),
            const SizedBox(width: 20),
            Text('Uploading document...', style: GoogleFonts.inter()),
          ],
        ),
      ),
    );

    try {
      final success = await DocumentService.uploadDocument(
        fileBytes: fileBytes,
        fileName: fileName,
        documentType: docType,
        userEmail: userEmail ?? '',
      );

      Navigator.of(context).pop(); // Close loading dialog

      if (success) {
        _showSuccessMessage('Document uploaded successfully!');
        NotificationService().notifySuccess(
          'Document Uploaded',
          '$docType has been uploaded successfully',
        );
        _loadDocuments(); // Refresh document list
      } else {
        _showErrorMessage('Failed to upload document. Please try again.');
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      _showErrorMessage('Error: ${e.toString()}');
    }
  }

  Future<void> _showDocumentTypeSelection(File file, String fileName) async {
    String? selectedType;
    String customType = '';
    final customTypeController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'Select Document Type',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'What type of document is "$fileName"?',
                    style: GoogleFonts.inter(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  ...[
                    'PAN Card',
                    'GST Certificate',
                    'Business License',
                    'Address Proof',
                    'Other'
                  ].map(
                    (type) => RadioListTile<String>(
                      title: Text(type, style: GoogleFonts.inter()),
                      value: type,
                      groupValue: selectedType,
                      onChanged: (value) {
                        setState(() {
                          selectedType = value;
                          if (value != 'Other') {
                            customType = '';
                            customTypeController.clear();
                          }
                        });
                      },
                      activeColor: AppTheme.primaryOrange,
                    ),
                  ),
                  if (selectedType == 'Other') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: customTypeController,
                      decoration: InputDecoration(
                        labelText: 'Enter document type',
                        hintText: 'e.g., Insurance Certificate',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customType = value;
                      },
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: selectedType != null
                    ? () {
                        final docType =
                            selectedType == 'Other' && customType.isNotEmpty
                                ? customType
                                : selectedType!;
                        Navigator.of(context).pop();
                        _showReviewDialog(file, fileName, docType);
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Continue', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showReviewDialog(
      File file, String fileName, String docType) async {
    final fileSize = await file.length();
    final fileSizeStr = fileSize < 1024 * 1024
        ? '${(fileSize / 1024).toStringAsFixed(1)} KB'
        : '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Review Document',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildReviewRow('File Name', fileName),
                  _buildReviewRow('Type', docType),
                  _buildReviewRow('Size', fileSizeStr),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This document will be uploaded to your secure cloud storage.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
                ],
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
            onPressed: () {
              Navigator.of(context).pop();
              _uploadToSupabase(file, fileName, docType);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Upload Document', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.grey[800],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadToSupabase(
      File file, String fileName, String docType) async {
    try {
      final storageAccessible = await DocumentService.testStorageAccess();
      if (!storageAccessible) {
        _showErrorMessage(
            'Storage not accessible. Please check your Supabase configuration.');
        return;
      }

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Uploading $fileName...',
                  textAlign: TextAlign.center, style: GoogleFonts.inter()),
            ],
          ),
        ),
      );

      final success = await DocumentService.uploadDocument(
        file: file,
        fileName: fileName,
        documentType: docType,
        userEmail: userEmail!,
      );

      if (mounted) Navigator.of(context).pop();

      if (success) {
        _showSuccessMessage('Document uploaded successfully!');
        NotificationService().notifySuccess(
          'Document Uploaded',
          '$docType has been uploaded successfully',
        );
        _loadDocuments();
      } else {
        _showErrorMessage('Failed to upload document.');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showErrorMessage('Upload error: ${e.toString()}');
    }
  }

  Future<void> _linkWithDigiLocker() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'DigiLocker Integration',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.account_balance_wallet_outlined,
                size: 48, color: AppTheme.primaryOrange),
            const SizedBox(height: 16),
            Text(
              'This will redirect you to the DigiLocker app to select and import your documents.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.grey[600], height: 1.5),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Make sure you have DigiLocker installed',
                      style: GoogleFonts.inter(
                          fontSize: 12, color: Colors.blue[700]),
                    ),
                  ),
                ],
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
              Navigator.of(context).pop();
              final Uri digiLockerUrl =
                  Uri.parse('https://www.digilocker.gov.in/');
              final Uri webUri = Uri.parse('https://digilocker.gov.in/');

              if (await canLaunchUrl(digiLockerUrl)) {
                await launchUrl(digiLockerUrl,
                    mode: LaunchMode.externalApplication);
              } else {
                await launchUrl(webUri, mode: LaunchMode.externalApplication);
                _showDocumentSelectionInstructions();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Open DigiLocker', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  void _showDocumentSelectionInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Select Documents',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.file_download_outlined,
                size: 48, color: AppTheme.primaryOrange),
            const SizedBox(height: 16),
            Text('Instructions:',
                style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInstruction('1. Select the documents you want to import'),
                _buildInstruction('2. Use the share option in DigiLocker'),
                _buildInstruction('3. Choose "Jayco" from the share menu'),
                _buildInstruction(
                    '4. The documents will be automatically imported'),
              ],
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _simulateDocumentImport();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Got it', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Widget _buildInstruction(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle, size: 16, color: AppTheme.primaryOrange),
          const SizedBox(width: 8),
          Expanded(
            child:
                Text(text, style: GoogleFonts.inter(fontSize: 14, height: 1.3)),
          ),
        ],
      ),
    );
  }

  Future<void> _simulateDocumentImport() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Importing documents from DigiLocker...',
                style: GoogleFonts.inter()),
          ],
        ),
      ),
    );

    try {
      await Future.delayed(const Duration(seconds: 3));

      if (mounted) Navigator.of(context).pop();

      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final documentsToImport = [
          {
            'user_id': user.id,
            'file_name': 'PAN_Card.pdf',
            'document_type': 'PAN Card',
            'storage_path':
                'digilocker_imports/pan_${DateTime.now().millisecondsSinceEpoch}.pdf',
            'file_size': 245760,
            'uploaded_at': DateTime.now().toIso8601String(),
            'source': 'DigiLocker',
            'issuer': 'Income Tax Department',
          },
          {
            'user_id': user.id,
            'file_name': 'GST_Certificate.pdf',
            'document_type': 'GST Certificate',
            'storage_path':
                'digilocker_imports/gst_${DateTime.now().millisecondsSinceEpoch}.pdf',
            'file_size': 512000,
            'uploaded_at': DateTime.now().toIso8601String(),
            'source': 'DigiLocker',
            'issuer': 'GST Council',
          },
        ];

        await Supabase.instance.client
            .from('business_documents')
            .insert(documentsToImport);
        _loadDocuments();
        _showSuccessMessage(
            'Successfully imported ${documentsToImport.length} documents from DigiLocker!');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showErrorMessage('Failed to import documents: ${e.toString()}');
    }
  }

  Future<void> _deleteDocument(int index) async {
    try {
      final doc = uploadedDocuments[index];
      final docType = doc['document_type'] ?? 'Document';
      final success = await DocumentService.deleteDocument(doc['id']);

      if (success) {
        _showDeleteMessage('Document deleted successfully');
        NotificationService().notifyAction(
          'Document Deleted',
          '$docType has been removed',
        );
        _loadDocuments();
      } else {
        _showErrorMessage('Failed to delete document');
      }
    } catch (e) {
      _showErrorMessage('Error deleting document: ${e.toString()}');
    }
  }

  Future<void> _reviewExistingDocument(Map<String, dynamic> doc) async {
    if (_isOpeningUrl) return;
    _isOpeningUrl = true;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Loading document...', style: GoogleFonts.inter()),
            ],
          ),
        ),
      );

      final storagePath = doc['storage_path'];
      if (storagePath == null || storagePath.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        _showErrorMessage('Document path not found');
        return;
      }

      String? url = await DocumentService.getDocumentUrl(storagePath);

      if (mounted) Navigator.of(context).pop();

      if (url != null) {
        final uri = Uri.parse(url);

        // On web, use platformDefault mode which opens in new tab
        if (kIsWeb) {
          final launched = await launchUrl(
            uri,
            mode: LaunchMode.platformDefault,
            webOnlyWindowName: '_blank',
          );
          if (!launched) {
            _showErrorMessage('Could not open document. Try copying the URL.');
          }
        } else {
          // On mobile/desktop, try external application first
          try {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } catch (e) {
            // Fallback to in-app browser
            try {
              await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
            } catch (e2) {
              _showErrorMessage('Could not open document');
            }
          }
        }
      } else {
        _showErrorMessage('Failed to get document URL');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showErrorMessage('Error loading document: ${e.toString()}');
    } finally {
      _isOpeningUrl = false;
    }
  }

  Future<void> _shareDocument(Map<String, dynamic> doc) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Preparing document...', style: GoogleFonts.inter()),
            ],
          ),
        ),
      );

      final storagePath = doc['storage_path'];
      if (storagePath == null || storagePath.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        _showErrorMessage('Document path not found');
        return;
      }

      String? url = await DocumentService.getDocumentUrl(storagePath);

      if (url == null) {
        if (mounted) Navigator.of(context).pop();
        _showErrorMessage('Failed to get document URL');
        return;
      }

      if (kIsWeb) {
        // Web: Open share dialog or copy link
        if (mounted) Navigator.of(context).pop();
        await _showWebShareDialog(doc, url);
      } else {
        // Mobile: Download and share file
        final response = await http.get(Uri.parse(url));
        if (response.statusCode != 200) {
          if (mounted) Navigator.of(context).pop();
          _showErrorMessage('Failed to download document');
          return;
        }

        final tempDir = await getTemporaryDirectory();
        final fileName = doc['file_name'] ?? 'document.pdf';
        final file = File('${tempDir.path}/$fileName');
        await file.writeAsBytes(response.bodyBytes);

        if (mounted) Navigator.of(context).pop();

        await Share.shareXFiles(
          [XFile(file.path)],
          text: 'Sharing ${doc['document_type'] ?? 'Document'}',
        );
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showErrorMessage('Error sharing document: ${e.toString()}');
    }
  }

  Future<void> _showWebShareDialog(Map<String, dynamic> doc, String url) async {
    final fileName = doc['file_name'] ?? 'Document';
    final docType = doc['document_type'] ?? 'Document';
    final shareText = 'Check out this document: $fileName';

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.share, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Share Document',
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
                fileName,
                style: GoogleFonts.inter(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                docType,
                style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 14),
              ),
              const SizedBox(height: 20),

              // Share to apps section
              Text(
                'Share to',
                style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // WhatsApp
                  _buildShareAppButton(
                    icon: Icons.chat,
                    label: 'WhatsApp',
                    color: const Color(0xFF25D366),
                    onTap: () async {
                      Navigator.of(context).pop();
                      final whatsappUrl =
                          'https://wa.me/?text=${Uri.encodeComponent('$shareText\n$url')}';
                      await launchUrl(Uri.parse(whatsappUrl),
                          mode: LaunchMode.externalApplication);
                    },
                  ),
                  // Email
                  _buildShareAppButton(
                    icon: Icons.email,
                    label: 'Email',
                    color: Colors.red,
                    onTap: () async {
                      Navigator.of(context).pop();
                      final emailUrl =
                          'mailto:?subject=${Uri.encodeComponent('Shared Document: $fileName')}&body=${Uri.encodeComponent('$shareText\n\nDownload link: $url')}';
                      await launchUrl(Uri.parse(emailUrl));
                    },
                  ),
                  // Telegram
                  _buildShareAppButton(
                    icon: Icons.send,
                    label: 'Telegram',
                    color: const Color(0xFF0088CC),
                    onTap: () async {
                      Navigator.of(context).pop();
                      final telegramUrl =
                          'https://t.me/share/url?url=${Uri.encodeComponent(url)}&text=${Uri.encodeComponent(shareText)}';
                      await launchUrl(Uri.parse(telegramUrl),
                          mode: LaunchMode.externalApplication);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),

              // Download button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await launchUrl(Uri.parse(url),
                        mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.download),
                  label: Text('Download', style: GoogleFonts.inter()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Open in new tab button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await launchUrl(Uri.parse(url),
                        webOnlyWindowName: '_blank');
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: Text('Open in New Tab', style: GoogleFonts.inter()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryOrange,
                    side: BorderSide(color: AppTheme.primaryOrange),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Copy link button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: url));
                    Navigator.of(context).pop();
                    _showSuccessMessage('Link copied to clipboard!');
                  },
                  icon: const Icon(Icons.copy),
                  label: Text('Copy Link', style: GoogleFonts.inter()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey[700],
                    side: BorderSide(color: Colors.grey[400]!),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Close', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Widget _buildShareAppButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }

  // Rename document dialog
  Future<void> _renameDocument(Map<String, dynamic> doc, int index) async {
    final currentName = doc['file_name'] ?? 'Document';
    final nameController = TextEditingController(text: currentName);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.edit, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Text(
              'Rename Document',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 220),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Document Name',
                    hintText: 'Enter new name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          BorderSide(color: AppTheme.primaryOrange, width: 2),
                    ),
                  ),
                  autofocus: true,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel', style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = nameController.text.trim();
              if (newName.isEmpty) {
                _showErrorMessage('Please enter a valid name');
                return;
              }
              if (newName == currentName) {
                Navigator.of(context).pop();
                return;
              }

              Navigator.of(context).pop();

              // Show loading
              showDialog(
                context: this.context,
                barrierDismissible: false,
                builder: (context) => AlertDialog(
                  content: Row(
                    children: [
                      const CircularProgressIndicator(
                          color: AppTheme.primaryOrange),
                      const SizedBox(width: 20),
                      Text('Renaming...', style: GoogleFonts.inter()),
                    ],
                  ),
                ),
              );

              final success = await DocumentService.renameDocument(
                doc['id'],
                newName,
              );

              Navigator.of(this.context).pop(); // Close loading

              if (success) {
                _showSuccessMessage('Document renamed successfully!');
                _loadDocuments(); // Refresh list
              } else {
                _showErrorMessage('Failed to rename document');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Rename', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  IconData _getDocumentIcon(String? fileName) {
    if (fileName == null) return Icons.insert_drive_file;
    final ext = fileName.toLowerCase().split('.').last;
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'jpg':
      case 'jpeg':
      case 'png':
        return Icons.image;
      default:
        return Icons.insert_drive_file;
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

  void _showDeleteMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[600],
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

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0.5,
        shadowColor: Colors.black.withOpacity(0.1),
        title: Text(
          'Documents',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      body: Column(
        children: [
          // Upload Actions
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'Business Documents',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _uploadDocumentManually,
                        icon: const Icon(Icons.folder_open),
                        label: Text(
                          'From Documents',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryOrange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _uploadFromCamera,
                        icon: const Icon(Icons.camera_alt),
                        label: Text(
                          'From Camera',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[600],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Documents List
          Expanded(
            child: uploadedDocuments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.folder_open,
                            size: 64,
                            color:
                                isDark ? Colors.grey[600] : Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No documents uploaded yet',
                          style: GoogleFonts.inter(
                              fontSize: 16,
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Upload from files or camera',
                          style: GoogleFonts.inter(
                              fontSize: 14, color: Colors.grey[500]),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: uploadedDocuments.length,
                    itemBuilder: (context, index) {
                      final doc = uploadedDocuments[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: isDark
                                  ? Colors.grey[700]!
                                  : Colors.grey[200]!),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryOrange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                _getDocumentIcon(doc['file_name']),
                                color: AppTheme.primaryOrange,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc['document_type'] ?? 'Document',
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    doc['file_name'] ?? '',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      color: isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () => _reviewExistingDocument(doc),
                                  icon: const Icon(Icons.visibility_outlined),
                                  color: AppTheme.primaryOrange,
                                  tooltip: 'View Document',
                                ),
                                IconButton(
                                  onPressed: () => _renameDocument(doc, index),
                                  icon: const Icon(Icons.edit_outlined),
                                  color: Colors.purple[600],
                                  tooltip: 'Rename Document',
                                ),
                                IconButton(
                                  onPressed: () => _shareDocument(doc),
                                  icon: const Icon(Icons.share_outlined),
                                  color: Colors.blue[600],
                                  tooltip: 'Share Document',
                                ),
                                IconButton(
                                  onPressed: () => _deleteDocument(index),
                                  icon: const Icon(Icons.delete_outline),
                                  color: Colors.red[400],
                                  tooltip: 'Delete Document',
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
