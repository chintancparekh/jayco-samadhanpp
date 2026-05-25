import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import '../services/auth_service.dart';
import '../services/document_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../services/folder_service.dart';
import '../services/pdf_conversion_service.dart';
import '../services/connectivity_service.dart';
import '../theme/app_theme.dart';
import 'feedback_tab.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late AnimationController _fadeAnimationController;
  String? userEmail;
  List<Map<String, dynamic>> uploadedDocuments = [];
  List<Map<String, dynamic>> userFolders = [];
  String? selectedFolderId;
  bool _isOpeningUrl = false;
  bool _isLoading = true;

  // Multi-image capture state
  List<Uint8List> capturedImages = [];
  List<String> capturedImageNames = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fadeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _loadUserData();
    _loadDocuments();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fadeAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final user = AuthService.currentUser;
    if (user != null) {
      setState(() {
        userEmail = user.email;
      });
    }
  }

  Future<void> _loadDocuments() async {
    try {
      setState(() => _isLoading = true);

      // Check connectivity before attempting to load
      print('DEBUG LOAD: Checking connectivity...');
      final hasConnection = await ConnectivityService.hasInternetConnection();

      if (!hasConnection) {
        print('ERROR LOAD: No internet connection');
        if (mounted) {
          setState(() => _isLoading = false);
          _showErrorMessage(
            'No internet connection.\n\nPlease check your network and try again.',
            duration: const Duration(seconds: 5),
          );
        }
        return;
      }

      // Check Supabase connection
      print('DEBUG LOAD: Testing Supabase connection...');
      final supabaseOk =
          await ConnectivityService.testSupabaseConnection(maxRetries: 2);

      if (!supabaseOk) {
        print('ERROR LOAD: Supabase connection failed');
        if (mounted) {
          setState(() => _isLoading = false);
          _showErrorMessage(
            'Unable to connect to server.\n\nPlease check your connection and try again.',
            duration: const Duration(seconds: 5),
          );
        }
        return;
      }

      // Load documents and folders
      print('DEBUG LOAD: Loading documents and folders...');
      final docs = await DocumentService.getUserDocumentsWithFolders(
        folderId: selectedFolderId,
        maxRetries: 3,
      );
      final folders = await FolderService.getUserFolders(
        parentFolderId: selectedFolderId,
        maxRetries: 3,
      );

      if (mounted) {
        setState(() {
          uploadedDocuments = docs;
          userFolders = folders;
          _isLoading = false;
        });
        // Start fade-in animation
        _fadeAnimationController.forward(from: 0.0);

        print(
            'DEBUG LOAD: ✓ Loaded ${docs.length} documents and ${folders.length} folders');
      }
    } catch (e) {
      print('ERROR LOAD: Exception during load: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showErrorMessage(
          'Error loading data: ${e.toString()}\n\nPlease try again.',
          duration: const Duration(seconds: 5),
        );
      }
    }
  }

  Future<void> _loadAllDocuments() async {
    try {
      setState(() => _isLoading = true);

      // Check connectivity
      final hasConnection = await ConnectivityService.hasInternetConnection();
      if (!hasConnection) {
        if (mounted) {
          setState(() => _isLoading = false);
          _showErrorMessage(
            'No internet connection',
            duration: const Duration(seconds: 3),
          );
        }
        return;
      }

      // Load documents from current folder
      final docs = await DocumentService.getUserDocumentsWithFolders(
        folderId: selectedFolderId,
        maxRetries: 3,
      );
      // Load subfolders
      final folders = await FolderService.getUserFolders(
        parentFolderId: selectedFolderId,
        maxRetries: 3,
      );

      if (mounted) {
        setState(() {
          uploadedDocuments = docs;
          userFolders = folders;
          _isLoading = false;
        });
        // Start fade-in animation
        _fadeAnimationController.forward(from: 0.0);
      }
    } catch (e) {
      print('ERROR LOAD: Exception during reload: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showErrorMessage('Failed to reload data');
      }
    }
  }

  // =========================================================================
  // FOLDER MANAGEMENT METHODS
  // =========================================================================

  Future<void> _showCreateFolderDialog() async {
    final nameController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.create_new_folder, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Text(
              'Create Folder',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: TextField(
          controller: nameController,
          decoration: InputDecoration(
            labelText: 'Folder Name',
            hintText: 'e.g., Q4 2024',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: AppTheme.primaryOrange, width: 2),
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
              if (nameController.text.trim().isEmpty) {
                _showErrorMessage('Folder name cannot be empty');
                return;
              }
              Navigator.of(context).pop();

              try {
                final result = await FolderService.createFolder(
                  name: nameController.text.trim(),
                  parentFolderId: selectedFolderId,
                );

                if (result != null) {
                  _showSuccessMessage('Folder created successfully!');
                  _loadAllDocuments();
                } else {
                  _showErrorMessage('Failed to create folder');
                }
              } catch (e) {
                _showErrorMessage('Error creating folder: ${e.toString()}');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text('Create', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Future<void> _showFolderSelectionDialog(
      {required Function(String?) onFolderSelected}) async {
    String? tempSelectedFolderId = selectedFolderId;

    // Fetch ALL folders (not just current level)
    final allFolders = await FolderService.getAllUserFolders();
    print(
        'DEBUG FOLDER_SELECT: Retrieved ${allFolders.length} folders for selection dialog');

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.folder, color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Text(
                  'Select Folder',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RadioListTile<String?>(
                    title: Text('Root (No Folder)', style: GoogleFonts.inter()),
                    value: null,
                    groupValue: tempSelectedFolderId,
                    onChanged: (value) =>
                        setState(() => tempSelectedFolderId = value),
                    activeColor: AppTheme.primaryOrange,
                  ),
                  // Show ALL folders, not just current level
                  ...allFolders.map(
                    (folder) => RadioListTile<String?>(
                      title: Text(folder['name'] ?? '',
                          style: GoogleFonts.inter()),
                      value: folder['id'].toString(),
                      groupValue: tempSelectedFolderId,
                      onChanged: (value) =>
                          setState(() => tempSelectedFolderId = value),
                      activeColor: AppTheme.primaryOrange,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onFolderSelected(tempSelectedFolderId);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Select', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // PDF CONVERSION METHODS
  // =========================================================================

  Future<void> _showPdfConversionDialog(List<Uint8List> imageBytes) async {
    String pdfTitle = 'Document_${DateTime.now().millisecondsSinceEpoch}';
    String? pdfFolderId;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.picture_as_pdf, color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Convert to PDF',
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
                    'Converting ${imageBytes.length} image(s) to PDF',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.info_outline,
                                color: Colors.blue[700], size: 16),
                            const SizedBox(width: 8),
                            Text(
                              'PDF Conversion Info',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue[700],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '• Supports: JPG, JPEG, PNG only\n• Max file size: 10 MB\n• Max images: 10 per PDF',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.blue[700],
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (value) => pdfTitle = value,
                    decoration: InputDecoration(
                      labelText: 'PDF Title',
                      hintText: 'e.g., Tax Documents',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                            color: AppTheme.primaryOrange, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Save to folder (optional)',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _showFolderSelectionDialog(
                          onFolderSelected: (folderId) {
                            setState(() {
                              pdfFolderId = folderId;
                            });
                          },
                        );
                      },
                      icon: const Icon(Icons.folder_open),
                      label: Text(
                        pdfFolderId != null
                            ? 'Folder Selected'
                            : 'Select Folder',
                        style: GoogleFonts.inter(),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryOrange,
                        side: const BorderSide(color: AppTheme.primaryOrange),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _convertImagesToPdf(imageBytes, pdfTitle, pdfFolderId);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Convert & Upload', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _convertImagesToPdf(
    List<Uint8List> imageBytes,
    String pdfTitle,
    String? folderId,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppTheme.primaryOrange),
            const SizedBox(height: 16),
            Text('Converting images to PDF...', style: GoogleFonts.inter()),
          ],
        ),
      ),
    );

    try {
      // CHECK LIMITS BEFORE CONVERSION
      print('DEBUG PDF: Starting conversion for ${imageBytes.length} image(s)');

      // Check image count limit FIRST (before conversion)
      if (imageBytes.length > 10) {
        if (mounted) Navigator.of(context).pop();
        _showErrorMessage(
            'Maximum 10 images per PDF. You selected ${imageBytes.length} images.');
        return;
      }

      // Convert images to PDF
      print('DEBUG PDF: Converting images to PDF...');
      final pdfBytes = await PDFConversionService.imagesToMultiPagePdf(
        imageBytesList: imageBytes,
      );

      if (pdfBytes == null) {
        if (mounted) Navigator.of(context).pop();
        print('DEBUG PDF: ❌ Conversion returned null');
        _showErrorMessage('Failed to convert images to PDF. Please try again.');
        return;
      }

      print(
          'DEBUG PDF: ✓ Conversion successful, PDF size: ${pdfBytes.length} bytes');

      // Check PDF file size (warn if > 10MB)
      if (pdfBytes.length > 10 * 1024 * 1024) {
        if (mounted) Navigator.of(context).pop();
        print('DEBUG PDF: ❌ PDF too large: ${pdfBytes.length} bytes');
        _showErrorMessage(
            'PDF file is too large (${(pdfBytes.length / 1024 / 1024).toStringAsFixed(2)}MB, max 10MB). Try fewer images.');
        return;
      }

      // Get source document IDs (for tracking) - safely convert to list of strings
      final sourceDocIds = <String>[];
      for (var i = 0;
          i < imageBytes.length && i < uploadedDocuments.length;
          i++) {
        final docId = uploadedDocuments[i]['id'];
        if (docId != null) {
          sourceDocIds.add(docId.toString());
        }
      }

      // Upload to database and storage
      final result = await DocumentService.uploadGeneratedPdf(
        pdfBytes: pdfBytes,
        fileName: '$pdfTitle.pdf',
        documentType: 'Generated PDF',
        sourceDocumentIds: sourceDocIds,
        folderId: folderId,
      );

      if (mounted) Navigator.of(context).pop();

      if (result != null) {
        print('DEBUG PDF: ✓ PDF upload successful, ID: $result');
        _showSuccessMessage('PDF created and uploaded successfully!');
        NotificationService().notifySuccess(
          'PDF Generated',
          '$pdfTitle has been created successfully',
        );
        _clearCapturedImages(); // Clear after successful conversion
        _loadAllDocuments();
      } else {
        print('DEBUG PDF: ❌ PDF upload returned null');
        _showErrorMessage('Failed to upload PDF. Please try again.');
      }
    } catch (e, stackTrace) {
      if (mounted) Navigator.of(context).pop();
      print('DEBUG PDF: ❌ ERROR - $e');
      print('DEBUG PDF: Stack trace: $stackTrace');
      _showErrorMessage('PDF error: ${e.toString()}');
    }
  }

  Future<void> _showUploadFolderSelectionDialog({
    required Function(String?) onFolderSelected,
  }) async {
    String? tempSelectedFolderId;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.folder, color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Text(
                  'Select Folder for Upload',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RadioListTile<String?>(
                    title: Text('Root (No Folder)', style: GoogleFonts.inter()),
                    value: null,
                    groupValue: tempSelectedFolderId,
                    onChanged: (value) =>
                        setState(() => tempSelectedFolderId = value),
                    activeColor: AppTheme.primaryOrange,
                  ),
                  ...userFolders.map(
                    (folder) => RadioListTile<String?>(
                      title: Text(folder['name'] ?? '',
                          style: GoogleFonts.inter()),
                      value: folder['id'].toString(),
                      groupValue: tempSelectedFolderId,
                      onChanged: (value) =>
                          setState(() => tempSelectedFolderId = value),
                      activeColor: AppTheme.primaryOrange,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onFolderSelected(tempSelectedFolderId);
                },
                child: Text('Select', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _uploadDocumentManually() async {
    try {
      print('DEBUG Upload: Starting document upload...');

      // Request storage permission on-demand (on mobile)
      if (!kIsWeb) {
        final hasStoragePermission =
            await PermissionService.requestStoragePermission(context);
        if (!hasStoragePermission) {
          print('DEBUG Upload: Storage permission denied');
          _showErrorMessage('Storage permission is required to upload files');
          return;
        }
      }

      print('DEBUG Upload: Launching file picker...');
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        allowMultiple: false,
        withData: true, // Always get bytes data for reliability
      );

      print('DEBUG Upload: File picker result: ${result != null}');

      if (result != null && result.files.isNotEmpty) {
        final pickedFile = result.files.single;
        final fileName = pickedFile.name;

        print(
            'DEBUG Upload: File picked: $fileName (${pickedFile.size} bytes)');

        // Show folder selection
        await _showUploadFolderSelectionDialog(
          onFolderSelected: (selectedFolder) {
            if (kIsWeb) {
              // Web: use bytes
              final bytes = pickedFile.bytes;
              if (bytes != null) {
                print('DEBUG Upload: Web upload with bytes: ${bytes.length}');
                _showDocumentTypeSelectionWeb(bytes, fileName, selectedFolder);
              } else {
                _showErrorMessage('Could not read file data');
              }
            } else {
              // Mobile: prefer bytes if available, fallback to file path
              if (pickedFile.bytes != null) {
                print(
                    'DEBUG Upload: Mobile upload with bytes: ${pickedFile.bytes!.length}');
                _showDocumentTypeSelectionWeb(
                    pickedFile.bytes!, fileName, selectedFolder);
              } else if (pickedFile.path != null) {
                print(
                    'DEBUG Upload: Mobile upload with file path: ${pickedFile.path}');
                final file = File(pickedFile.path!);
                _showDocumentTypeSelection(file, fileName, selectedFolder);
              } else {
                _showErrorMessage('Could not read file data');
              }
            }
          },
        );
      } else {
        print('DEBUG Upload: No file selected or picker cancelled');
      }
    } catch (e) {
      print('ERROR Upload: File picker exception: $e');
      _showErrorMessage('Error picking file: ${e.toString()}');
    }
  }

  Future<void> _uploadFromCamera() async {
    try {
      print('DEBUG Camera: Starting camera upload flow...');

      // Request camera and storage permissions on-demand (on mobile)
      if (!kIsWeb) {
        final hasCameraPermission =
            await PermissionService.requestCameraPermission(context);
        if (!hasCameraPermission) {
          print('DEBUG Camera: Camera permission denied');
          _showErrorMessage('Camera permission is required to take photos');
          return;
        }

        final hasStoragePermission =
            await PermissionService.requestStoragePermission(context);
        if (!hasStoragePermission) {
          print('DEBUG Camera: Storage permission denied');
          _showErrorMessage(
              'Storage permission is required to save photos temporarily');
          return;
        }
      }

      Uint8List? imageBytes;
      String? fileName;

      if (kIsWeb) {
        // Web: Use file picker to select images (NO camera on web)
        print('DEBUG Camera: Web platform - using file picker for images');
        try {
          FilePickerResult? result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['jpg', 'jpeg', 'png'],
          );

          if (result != null) {
            final file = result.files.first;
            imageBytes = file.bytes;
            fileName = file.name;
            print(
                'DEBUG Camera: Web image selected: $fileName (${imageBytes?.length ?? 0} bytes)');
          }
        } catch (e) {
          print('DEBUG Camera: Web file picker error - $e');
          if (mounted) {
            _showErrorMessage('Error accessing file: ${e.toString()}');
          }
        }
      } else {
        // Mobile: Open camera directly (permissions already checked above)
        print('DEBUG Camera: Mobile platform - opening camera...');
        final ImagePicker picker = ImagePicker();
        final XFile? image = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1800,
          maxHeight: 1800,
          imageQuality: 85,
        );

        if (image != null) {
          fileName = 'camera_${DateTime.now().millisecondsSinceEpoch}.jpg';
          imageBytes = await image.readAsBytes();
          print(
              'DEBUG Camera: Image captured from camera: $fileName (${imageBytes.length} bytes)');
        } else {
          print('DEBUG Camera: User cancelled camera');
        }
      }

      // If we have image bytes, proceed with upload flow
      if (imageBytes != null && fileName != null) {
        print(
            'DEBUG Camera: Proceeding with upload - File: $fileName, Size: ${imageBytes.length} bytes');

        // Add to captured images list
        setState(() {
          capturedImages.add(imageBytes!);
          capturedImageNames.add(fileName!);
        });

        // Show options dialog
        if (mounted) {
          _showCapturedImageOptions();
        }
      }
    } catch (e) {
      print('DEBUG Camera: Error - $e');
      _showErrorMessage('Error: ${e.toString()}');
    }
  }

  /// Show options for captured image(s)
  Future<void> _showCapturedImageOptions() async {
    final hasMultipleImages = capturedImages.length > 1;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.image, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                hasMultipleImages
                    ? 'Images Captured (${capturedImages.length})'
                    : 'Image Captured',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasMultipleImages
                  ? 'You have ${capturedImages.length} images captured'
                  : 'What would you like to do with this image?',
              style: GoogleFonts.inter(color: Colors.grey[600]),
            ),
            if (hasMultipleImages) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: Colors.blue[700], size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Captured images:\n${capturedImageNames.map((name) => '• $name').join('\n')}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.blue[700],
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _clearCapturedImages();
            },
            child: Text('Clear', style: GoogleFonts.inter()),
          ),
          // Always show "Capture More" to allow adding more images
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _uploadFromCamera();
            },
            child: Text(
              'Capture More',
              style: GoogleFonts.inter(color: Colors.orange),
            ),
          ),
          // Show "Upload as Single" only when there's exactly 1 image
          if (capturedImages.length == 1)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _showUploadFolderSelectionDialog(
                  onFolderSelected: (folderId) {
                    _showDocumentTypeSelectionForBytes(
                      capturedImages[0],
                      capturedImageNames[0],
                      folderId,
                    );
                    _clearCapturedImages();
                  },
                );
              },
              child: Text(
                'Upload as Image',
                style: GoogleFonts.inter(color: Colors.blue[600]),
              ),
            ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _showPdfConversionDialog(capturedImages);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text(
              hasMultipleImages
                  ? 'Convert ${capturedImages.length} to PDF'
                  : 'Convert to PDF',
              style: GoogleFonts.inter(),
            ),
          ),
        ],
      ),
    );
  }

  /// Clear captured images
  void _clearCapturedImages() {
    setState(() {
      capturedImages.clear();
      capturedImageNames.clear();
    });
  }

  /// Show web camera capture dialog

  // New method for document type selection with bytes (mobile & web compatible)
  Future<void> _showDocumentTypeSelectionForBytes(
    Uint8List fileBytes,
    String fileName,
    String? folderId,
  ) async {
    String? selectedType;
    String customType = '';
    String customName = '';
    final customTypeController = TextEditingController();
    final customNameController = TextEditingController();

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
                            customName = '';
                            customTypeController.clear();
                            customNameController.clear();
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
                        labelText: 'Document Type',
                        hintText: 'e.g., Insurance Certificate',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customType = value;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: customNameController,
                      decoration: InputDecoration(
                        labelText: 'Document Name',
                        hintText: 'e.g., Policy #12345678',
                        helperText: 'Give this document a meaningful name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customName = value;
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

                        // Use custom name if provided for "Other" type, otherwise use original fileName
                        final finalFileName =
                            selectedType == 'Other' && customName.isNotEmpty
                                ? customName
                                : fileName;

                        Navigator.of(context).pop();
                        _uploadDocumentBytes(
                          fileBytes,
                          finalFileName,
                          docType,
                          folderId,
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Upload', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  // Upload bytes directly (mobile & web compatible)
  Future<void> _uploadDocumentBytes(
    Uint8List fileBytes,
    String fileName,
    String docType,
    String? folderId,
  ) async {
    try {
      print(
          'DEBUG: Starting document upload - File: $fileName, Type: $docType');

      // Validate bytes
      if (fileBytes.isEmpty) {
        _showErrorMessage('File is empty. Please select a valid file.');
        return;
      }

      print('DEBUG: File size: ${fileBytes.length} bytes');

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
              const SizedBox(height: 8),
              Text('Please wait...',
                  textAlign: TextAlign.center,
                  style:
                      GoogleFonts.inter(fontSize: 12, color: Colors.grey[600])),
            ],
          ),
        ),
      );

      print('DEBUG: Calling DocumentService.uploadDocument...');
      final success = await DocumentService.uploadDocument(
        fileBytes: fileBytes,
        fileName: fileName,
        documentType: docType,
        userEmail: userEmail ?? '',
        folderId: folderId,
        sourceType: 'upload',
      );

      print('DEBUG: Upload result - success: $success');

      if (mounted) Navigator.of(context).pop();

      if (success) {
        print(
            'DEBUG: Upload successful, showing success message and reloading documents');
        _showSuccessMessage('Document uploaded successfully!');
        NotificationService().notifySuccess(
          'Document Uploaded',
          '$docType has been uploaded successfully',
        );
        // Add a delay to ensure database is updated
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted) {
          _loadAllDocuments();
        }
      } else {
        print('DEBUG: Upload failed - server returned false');
        _showErrorMessage(
            'Failed to upload document. Please check your internet connection and try again.');
      }
    } catch (e) {
      print('ERROR: Upload exception - $e');
      print('ERROR TYPE: ${e.runtimeType}');
      if (mounted) {
        Navigator.of(context).pop();
        _showErrorMessage('Upload error: ${e.toString()}\n\nPlease try again.');
      }
    }
  }

  // Web version - uses bytes
  Future<void> _showDocumentTypeSelectionWeb(
      Uint8List fileBytes, String fileName,
      [String? folderId]) async {
    String? selectedType;
    String customType = '';
    String customName = '';
    final customTypeController = TextEditingController();
    final customNameController = TextEditingController();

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
                            customName = '';
                            customTypeController.clear();
                            customNameController.clear();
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
                        labelText: 'Document Type',
                        hintText: 'e.g., Insurance Certificate',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customType = value;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: customNameController,
                      decoration: InputDecoration(
                        labelText: 'Document Name',
                        hintText: 'e.g., Policy #12345678',
                        helperText: 'Give this document a meaningful name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customName = value;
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

                        // Use custom name if provided for "Other" type, otherwise use original fileName
                        final finalFileName =
                            selectedType == 'Other' && customName.isNotEmpty
                                ? customName
                                : fileName;

                        Navigator.of(context).pop();
                        _showReviewDialogWeb(
                            fileBytes, finalFileName, docType, folderId);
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
      Uint8List fileBytes, String fileName, String docType,
      [String? folderId]) async {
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
              _uploadDocumentWeb(fileBytes, fileName, docType, folderId);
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
      Uint8List fileBytes, String fileName, String docType,
      [String? folderId]) async {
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
        folderId: folderId,
        sourceType: 'upload',
      );

      Navigator.of(context).pop(); // Close loading dialog

      if (success) {
        _showSuccessMessage('Document uploaded successfully!');
        NotificationService().notifySuccess(
          'Document Uploaded',
          '$docType has been uploaded successfully',
        );
        _loadAllDocuments(); // Refresh document list
      } else {
        _showErrorMessage('Failed to upload document. Please try again.');
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      _showErrorMessage('Error: ${e.toString()}');
    }
  }

  Future<void> _showDocumentTypeSelection(File file, String fileName,
      [String? folderId]) async {
    String? selectedType;
    String customType = '';
    String customName = '';
    final customTypeController = TextEditingController();
    final customNameController = TextEditingController();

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
                            customName = '';
                            customTypeController.clear();
                            customNameController.clear();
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
                        labelText: 'Document Type',
                        hintText: 'e.g., Insurance Certificate',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customType = value;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: customNameController,
                      decoration: InputDecoration(
                        labelText: 'Document Name',
                        hintText: 'e.g., Policy #12345678',
                        helperText: 'Give this document a meaningful name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryOrange),
                        ),
                      ),
                      onChanged: (value) {
                        customName = value;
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

                        // Use custom name if provided for "Other" type, otherwise use original fileName
                        final finalFileName =
                            selectedType == 'Other' && customName.isNotEmpty
                                ? customName
                                : fileName;

                        Navigator.of(context).pop();
                        _showReviewDialog(
                            file, finalFileName, docType, folderId);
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

  Future<void> _showReviewDialog(File file, String fileName, String docType,
      [String? folderId]) async {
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
              _uploadToSupabase(file, fileName, docType, folderId);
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

  Future<void> _uploadToSupabase(File file, String fileName, String docType,
      [String? folderId]) async {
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
        folderId: folderId,
        sourceType: 'upload',
      );

      if (mounted) Navigator.of(context).pop();

      if (success) {
        _showSuccessMessage('Document uploaded successfully!');
        NotificationService().notifySuccess(
          'Document Uploaded',
          '$docType has been uploaded successfully',
        );
        _loadAllDocuments();
      } else {
        _showErrorMessage('Failed to upload document.');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showErrorMessage('Upload error: ${e.toString()}');
    }
  }

  Future<void> _deleteDocument(int index) async {
    try {
      // Calculate actual document index (subtract folder count from ListView index)
      final actualDocIndex = index - userFolders.length;

      // Validate index is within bounds
      if (actualDocIndex < 0 || actualDocIndex >= uploadedDocuments.length) {
        _showErrorMessage('Invalid document selection. Please try again.');
        return;
      }

      final doc = uploadedDocuments[actualDocIndex];
      final docType = doc['document_type'] ?? 'Document';
      final fileName = doc['file_name'] ?? 'Document';

      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete Document?'),
          content: Text(
            'Are you sure you want to delete "$fileName"? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(color: Colors.red),
              const SizedBox(width: 20),
              Text('Deleting...', style: GoogleFonts.inter()),
            ],
          ),
        ),
      );

      final success =
          await DocumentService.deleteDocument(doc['id'].toString());

      if (mounted) Navigator.of(context).pop(); // Close loading dialog

      if (success) {
        _showDeleteMessage('Document deleted successfully');
        NotificationService().notifyAction(
          'Document Deleted',
          '$docType has been removed',
        );
        _loadAllDocuments();
      } else {
        _showErrorMessage('Failed to delete document');
      }
    } catch (e) {
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop(); // Close loading dialog if open
      }
      _showErrorMessage('Error deleting document: ${e.toString()}');
    }
  }

  Future<void> _reviewExistingDocument(Map<String, dynamic> doc) async {
    if (_isOpeningUrl) return;
    _isOpeningUrl = true;

    try {
      print('DEBUG VIEW: Document data: $doc');
      print('DEBUG VIEW: Document keys: ${doc.keys.toList()}');

      final fileName = doc['file_name'] ?? 'Document';
      final fileExt = fileName.toLowerCase().split('.').last;
      final isImage = ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(fileExt);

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
      print('DEBUG VIEW: Storage path: $storagePath');

      if (storagePath == null || storagePath.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        print('DEBUG VIEW: ❌ Storage path is null or empty');
        _showErrorMessage('Document path not found. Please try again.');
        return;
      }

      print('DEBUG VIEW: Fetching URL for path: $storagePath');
      String? url = await DocumentService.getDocumentUrl(storagePath);
      print('DEBUG VIEW: Generated URL: $url');

      if (mounted) Navigator.of(context).pop();

      if (url != null && url.isNotEmpty) {
        // For images, show inline preview dialog
        if (isImage) {
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(fileName, style: GoogleFonts.inter()),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return SizedBox(
                          height: 300,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Text(
                          'Unable to load image',
                          style: GoogleFonts.inter(color: Colors.red),
                        );
                      },
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _openUrlExternal(url, fileName);
                    },
                    icon: const Icon(Icons.download),
                    label: const Text('Download'),
                  ),
                ],
              ),
            );
          }
          return;
        }

        // For other documents, try to open externally
        await _openUrlExternal(url, fileName);
      } else {
        print('DEBUG VIEW: ❌ URL is null or empty');
        _showErrorMessage('Failed to load document. Please try again.');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      print('DEBUG VIEW: ❌ Exception: $e');
      _showErrorMessage('Error: ${e.toString()}');
    } finally {
      _isOpeningUrl = false;
    }
  }

  Future<void> _openUrlExternal(String url, String fileName) async {
    try {
      print('DEBUG VIEW: Attempting to open URL: $url');

      // Ensure URL has proper encoding and download parameter
      String finalUrl = url;
      if (!finalUrl.contains('download=')) {
        finalUrl = url.contains('?') ? '$url&download=' : '$url?download=';
      }

      final uri = Uri.parse(finalUrl);

      bool launched = false;

      if (kIsWeb) {
        // On web, open in new tab
        launched = await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
          webOnlyWindowName: '_blank',
        );
      } else {
        // On mobile, try external application first (lets system choose handler)
        try {
          print('DEBUG VIEW: Opening with external application handler...');
          launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );

          if (launched) {
            print('DEBUG VIEW: ✓ Opened with external application');
          } else {
            print(
                'DEBUG VIEW: Failed to open with external application, trying in-app browser');
            // Fallback to in-app browser
            launched = await launchUrl(
              uri,
              mode: LaunchMode.inAppBrowserView,
            );
          }
        } catch (e) {
          print('DEBUG VIEW: Launch error: $e');
          launched = false;
        }
      }

      if (!launched) {
        print('DEBUG VIEW: ❌ Failed to launch URL, showing download option');
        if (mounted) {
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
                  onPressed: () async {
                    Navigator.of(context).pop();
                    // Trigger download by opening URL in browser
                    await launchUrl(
                      uri,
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
        print('DEBUG VIEW: ✓ URL opened successfully');
      }
    } catch (e) {
      print('DEBUG VIEW: ❌ Exception opening URL: $e');
      _showErrorMessage('Error opening document: ${e.toString()}');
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
            const Icon(Icons.share, color: AppTheme.primaryOrange),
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
                    side: const BorderSide(color: AppTheme.primaryOrange),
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
    print('DEBUG RENAME: Starting rename for doc: $doc');
    print('DEBUG RENAME: Doc ID: ${doc['id']}');

    final currentName = doc['file_name'] ?? 'Document';
    final nameController = TextEditingController(text: currentName);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.edit, color: AppTheme.primaryOrange),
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
                      borderSide: const BorderSide(
                          color: AppTheme.primaryOrange, width: 2),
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

              try {
                print(
                    'DEBUG RENAME: Calling renameDocument with ID: ${doc['id']}, newName: $newName');
                final success = await DocumentService.renameDocument(
                  doc['id'].toString(),
                  newName,
                );
                print('DEBUG RENAME: Result: $success');

                if (mounted) Navigator.of(this.context).pop(); // Close loading

                if (success) {
                  _showSuccessMessage('Document renamed successfully!');
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (mounted) {
                      _loadAllDocuments(); // Refresh list after short delay
                    }
                  });
                } else {
                  print('DEBUG RENAME: ❌ Server returned false');
                  _showErrorMessage(
                      'Failed to rename document. Please try again.');
                }
              } catch (e) {
                if (mounted) Navigator.of(this.context).pop(); // Close loading
                print('DEBUG RENAME: ❌ Exception: $e');
                _showErrorMessage('Error renaming document: ${e.toString()}');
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

  /// Move document to a different folder
  Future<void> _moveDocumentToFolder(Map<String, dynamic> doc) async {
    String? targetFolderId = doc['folder_id']; // Current folder

    // Fetch ALL folders (not just current level)
    final allFolders = await FolderService.getAllUserFolders();
    print('DEBUG MOVE: Retrieved ${allFolders.length} folders for move dialog');

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.drive_file_move,
                    color: AppTheme.primaryOrange),
                const SizedBox(width: 12),
                Text(
                  'Move Document',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select a folder to move "${doc['file_name']}" to:',
                    style: GoogleFonts.inter(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  RadioListTile<String?>(
                    title: Text(
                      'Root (No Folder)',
                      style: GoogleFonts.inter(),
                    ),
                    value: null,
                    groupValue: targetFolderId,
                    onChanged: (value) =>
                        setState(() => targetFolderId = value),
                    activeColor: AppTheme.primaryOrange,
                  ),
                  // Show ALL folders, not just current level
                  ...allFolders.map(
                    (folder) => RadioListTile<String?>(
                      title: Text(
                        folder['name'] ?? 'Folder',
                        style: GoogleFonts.inter(),
                      ),
                      value: folder['id'].toString(),
                      groupValue: targetFolderId,
                      onChanged: (value) =>
                          setState(() => targetFolderId = value),
                      activeColor: AppTheme.primaryOrange,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: GoogleFonts.inter()),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.of(context).pop();

                  if (targetFolderId == doc['folder_id']) {
                    _showErrorMessage('Document is already in this folder');
                    return;
                  }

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
                          Text('Moving...', style: GoogleFonts.inter()),
                        ],
                      ),
                    ),
                  );

                  try {
                    final success = await DocumentService.moveDocumentToFolder(
                      doc['id'].toString(),
                      targetFolderId,
                    );

                    if (mounted) Navigator.of(this.context).pop();

                    if (success) {
                      _showSuccessMessage('Document moved successfully!');
                      _loadAllDocuments();
                    } else {
                      _showErrorMessage('Failed to move document');
                    }
                  } catch (e) {
                    if (mounted) Navigator.of(this.context).pop();
                    _showErrorMessage('Error moving document: ${e.toString()}');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryOrange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Move', style: GoogleFonts.inter()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _renameFolder(Map<String, dynamic> folder) async {
    final currentName = folder['name'] ?? 'Folder';
    final nameController = TextEditingController(text: currentName);
    final folderId = folder['id'].toString();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.edit, color: AppTheme.primaryOrange),
            const SizedBox(width: 12),
            Text(
              'Rename Folder',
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
                    labelText: 'Folder Name',
                    hintText: 'Enter new name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                          color: AppTheme.primaryOrange, width: 2),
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
                      Text('Renaming folder...', style: GoogleFonts.inter()),
                    ],
                  ),
                ),
              );

              try {
                await FolderService.renameFolder(folderId, newName);
                Navigator.of(this.context).pop(); // Close loading
                _showSuccessMessage('Folder renamed successfully!');
                _loadAllDocuments(); // Refresh list
              } catch (e) {
                Navigator.of(this.context).pop(); // Close loading
                _showErrorMessage('Failed to rename folder: ${e.toString()}');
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

  Future<void> _deleteFolder(Map<String, dynamic> folder) async {
    final folderName = folder['name'] ?? 'Folder';
    final folderId = folder['id'].toString();

    try {
      // First check if folder has contents
      final docCount = await FolderService.getDocumentCount(folderId);
      final subfolders = await FolderService.getUserFolders(
        parentFolderId: folderId,
      );
      final hasSubfolders = subfolders.isNotEmpty;

      if (docCount > 0 || hasSubfolders) {
        // Show confirmation dialog for cascade delete
        _showCascadeDeleteConfirmation(
          folderName: folderName,
          folderId: folderId,
          docCount: docCount,
          subfolderCount: subfolders.length,
        );
      } else {
        // Empty folder - simple delete
        _showSimpleDeleteConfirmation(
          folderName: folderName,
          folderId: folderId,
        );
      }
    } catch (e) {
      _showErrorMessage('Error checking folder contents: ${e.toString()}');
    }
  }

  Future<void> _showSimpleDeleteConfirmation({
    required String folderName,
    required String folderId,
  }) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_outline, color: Colors.red),
            const SizedBox(width: 12),
            Text(
              'Delete Empty Folder?',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to permanently delete "$folderName"?',
              style: GoogleFonts.inter(),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700], size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This folder is empty and will be deleted.',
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
              await _performDeleteFolder(folderId, folderName);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Delete', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Future<void> _showCascadeDeleteConfirmation({
    required String folderName,
    required String folderId,
    required int docCount,
    required int subfolderCount,
  }) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever, color: Colors.deepOrange),
            const SizedBox(width: 12),
            Text(
              'Delete Folder with Contents?',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Permanently delete "$folderName" and:',
              style: GoogleFonts.inter(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.deepOrange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.deepOrange[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.description,
                          color: Colors.deepOrange[700], size: 16),
                      const SizedBox(width: 8),
                      Text(
                        '$docCount document(s)',
                        style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.deepOrange[700]),
                      ),
                    ],
                  ),
                  if (subfolderCount > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.folder,
                            color: Colors.deepOrange[700], size: 16),
                        const SizedBox(width: 8),
                        Text(
                          '$subfolderCount subfolder(s) and their contents',
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.deepOrange[700]),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.red[700], size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This action cannot be undone!',
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.red[700]),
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
              await _performCascadeDeleteFolder(folderId, folderName);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Delete All', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  Future<void> _performDeleteFolder(String folderId, String folderName) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(color: Colors.red),
            const SizedBox(width: 20),
            Text('Deleting folder...', style: GoogleFonts.inter()),
          ],
        ),
      ),
    );

    try {
      final success = await FolderService.deleteFolder(folderId);

      if (mounted) Navigator.of(context).pop(); // Close loading

      if (success) {
        _showDeleteMessage('Folder "$folderName" deleted successfully');

        // If currently viewing this folder, go back to root
        if (selectedFolderId == folderId) {
          setState(() {
            selectedFolderId = null;
          });
        }

        // Refresh the document list with delay to ensure deletion propagated
        await Future.delayed(const Duration(milliseconds: 500));
        _loadAllDocuments();
      } else {
        _showErrorMessage('Failed to delete folder. Please try again.');
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop(); // Close loading
      _showErrorMessage('Error deleting folder: ${e.toString()}');
    }
  }

  Future<void> _performCascadeDeleteFolder(
      String folderId, String folderName) async {
    // Show loading with progress
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.deepOrange),
            const SizedBox(height: 20),
            Text(
              'Permanently deleting...',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'This may take a moment',
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );

    try {
      final result = await FolderService.deleteFolderWithContents(folderId);

      if (mounted) Navigator.of(context).pop(); // Close loading

      if (result['success'] == true) {
        final message = result['message'] ?? 'Deleted successfully';
        _showDeleteMessage(message);

        // If currently viewing this folder, go back to root
        if (selectedFolderId == folderId) {
          setState(() {
            selectedFolderId = null;
          });
        }

        // Refresh the document list with delay to ensure deletion propagated
        await Future.delayed(const Duration(milliseconds: 500));
        _loadAllDocuments();
      } else {
        final message =
            result['message'] ?? 'Failed to delete folder. Please try again.';
        _showErrorMessage(message);
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop(); // Close loading
      _showErrorMessage('Error during deletion: ${e.toString()}');
    }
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

  // Skeleton Loader Widgets
  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Skeleton title
              Container(
                height: 16,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 10),
              // Skeleton subtitle
              Container(
                height: 12,
                width: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAnimatedListItem(
    Widget child,
    int index,
  ) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _fadeAnimationController,
        curve: Interval(
          (index * 0.1).clamp(0.0, 1.0),
          ((index + 1) * 0.1).clamp(0.0, 1.0),
          curve: Curves.easeInOut,
        ),
      ),
    );

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.1),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  void _showSuccessMessage(String message, {Duration? duration}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[600],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: duration ?? const Duration(seconds: 3),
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

  void _showErrorMessage(String message, {Duration? duration}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[600],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: duration ?? const Duration(seconds: 3),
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
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primaryOrange,
          labelColor: AppTheme.primaryOrange,
          unselectedLabelColor: Colors.grey[600],
          labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(
              text: 'Documents',
              icon: Icon(Icons.folder_open, size: 18),
            ),
            Tab(
              text: 'Issues',
              icon: Icon(Icons.assignment_outlined, size: 18),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Documents Tab
          Column(
            children: [
              // Upload Actions Section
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            if (selectedFolderId != null)
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    selectedFolderId = null;
                                  });
                                  _loadAllDocuments();
                                },
                                icon: const Icon(Icons.arrow_back),
                              ),
                            Text(
                              'Business Documents',
                              style: GoogleFonts.inter(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () async {
                            await showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                title: Row(
                                  children: [
                                    const Icon(Icons.folder_special,
                                        color: AppTheme.primaryOrange),
                                    const SizedBox(width: 12),
                                    Text(
                                      'Folder Management',
                                      style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Organize your documents',
                                      style: GoogleFonts.inter(
                                          color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: _showCreateFolderDialog,
                                    child: Text(
                                      'Create Folder',
                                      style: GoogleFonts.inter(
                                          color: AppTheme.primaryOrange),
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                    },
                                    icon: const Icon(Icons.close),
                                    label: Text('Close',
                                        style: GoogleFonts.inter()),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryOrange,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                          tooltip: 'Manage Folders',
                          icon: const Icon(Icons.folder_open,
                              color: AppTheme.primaryOrange),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _uploadDocumentManually,
                            icon: const Icon(Icons.folder_open),
                            label: Text(
                              'Upload',
                              style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w500),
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
                              'Click',
                              style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w500),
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

              // Folders and Documents List
              Expanded(
                child: _isLoading
                    ? _buildSkeletonLoader()
                    : (userFolders.isEmpty && uploadedDocuments.isEmpty)
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.folder_open,
                                    size: 64,
                                    color: isDark
                                        ? Colors.grey[600]
                                        : Colors.grey[400]),
                                const SizedBox(height: 16),
                                Text(
                                  'No documents uploaded yet',
                                  style: GoogleFonts.inter(
                                      fontSize: 16,
                                      color: isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600]),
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
                            itemCount:
                                userFolders.length + uploadedDocuments.length,
                            itemBuilder: (context, index) {
                              // Show folders first, then documents
                              if (index < userFolders.length) {
                                final folder = userFolders[index];
                                return _buildAnimatedListItem(
                                  Container(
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
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          selectedFolderId =
                                              folder['id'].toString();
                                        });
                                        _loadAllDocuments();
                                      },
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color:
                                                  Colors.blue.withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              Icons.folder,
                                              color: Colors.blue,
                                              size: 24,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  folder['name'] ??
                                                      'Unnamed Folder',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w600,
                                                    color: textColor,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Folder',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 14,
                                                    color: isDark
                                                        ? Colors.grey[400]
                                                        : Colors.grey[600],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (value) {
                                              if (value == 'rename') {
                                                _renameFolder(folder);
                                              } else if (value == 'delete') {
                                                _deleteFolder(folder);
                                              }
                                            },
                                            itemBuilder:
                                                (BuildContext context) => [
                                              const PopupMenuItem<String>(
                                                value: 'rename',
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.edit,
                                                        color: Colors.purple,
                                                        size: 18),
                                                    SizedBox(width: 12),
                                                    Text('Rename'),
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuItem<String>(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.delete,
                                                        color: Colors.red,
                                                        size: 18),
                                                    SizedBox(width: 12),
                                                    Text('Delete'),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  index,
                                );
                              } else {
                                final doc = uploadedDocuments[
                                    index - userFolders.length];
                                return _buildAnimatedListItem(
                                  Container(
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
                                            color: AppTheme.primaryOrange
                                                .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            _getDocumentIcon(doc['file_name']),
                                            color: AppTheme.primaryOrange,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                doc['document_type'] ??
                                                    'Document',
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
                                              onPressed: () =>
                                                  _reviewExistingDocument(doc),
                                              icon: const Icon(
                                                  Icons.visibility_outlined),
                                              color: AppTheme.primaryOrange,
                                              tooltip: 'View Document',
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _renameDocument(doc, index),
                                              icon: const Icon(
                                                  Icons.edit_outlined),
                                              color: Colors.purple[600],
                                              tooltip: 'Rename Document',
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _moveDocumentToFolder(doc),
                                              icon: const Icon(
                                                  Icons.drive_file_move),
                                              color: Colors.green[600],
                                              tooltip: 'Move to Folder',
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _shareDocument(doc),
                                              icon: const Icon(
                                                  Icons.share_outlined),
                                              color: Colors.blue[600],
                                              tooltip: 'Share Document',
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _deleteDocument(index),
                                              icon: const Icon(
                                                  Icons.delete_outline),
                                              color: Colors.red[400],
                                              tooltip: 'Delete Document',
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  index,
                                );
                              }
                            },
                          ),
              ),
            ],
          ),
          // Issues Tab
          const FeedbackTab(),
        ],
      ),
    );
  }
}
