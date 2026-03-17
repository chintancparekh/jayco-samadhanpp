import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:image/image.dart' as img;

class PDFConversionService {
  /// Convert single image to PDF bytes
  static Future<Uint8List?> imageToSinglePdf({
    required Uint8List imageBytes,
    String? fileName,
  }) async {
    try {
      final pdf = pw.Document();

      // Decode image
      final image = img.decodeImage(imageBytes);
      if (image == null) {
        print('Error: Could not decode image');
        return null;
      }

      // Convert image to PDF
      final pdfImage = pw.MemoryImage(imageBytes);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Center(
              child: pw.Image(pdfImage),
            );
          },
        ),
      );

      final pdfBytes = await pdf.save();
      print('Single image converted to PDF successfully');
      return pdfBytes;
    } catch (e) {
      print('Error converting single image to PDF: $e');
      return null;
    }
  }

  /// Convert multiple images to single PDF (images merged into one PDF)
  static Future<Uint8List?> imagesToMultiPagePdf({
    required List<Uint8List> imageBytesList,
    List<String>? imageFileNames,
  }) async {
    try {
      if (imageBytesList.isEmpty) {
        print('Error: No images provided');
        return null;
      }

      final pdf = pw.Document();
      int successfulImages = 0;

      // Add each image to a separate page
      for (int i = 0; i < imageBytesList.length; i++) {
        try {
          final imageBytes = imageBytesList[i];
          final image = img.decodeImage(imageBytes);

          if (image == null) {
            print('Warning: Could not decode image $i, skipping');
            continue;
          }

          print(
              'DEBUG PDF: Image $i decoded successfully - ${image.width}x${image.height}');

          // Convert image back to proper format (ensures compatibility with PDF)
          final jpegBytes = img.encodeJpg(image, quality: 85);
          final pdfImage = pw.MemoryImage(Uint8List.fromList(jpegBytes));

          // Calculate aspect ratio for better fitting
          final aspectRatio = image.width / image.height;
          final pageFormat =
              aspectRatio > 1 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;

          pdf.addPage(
            pw.Page(
              pageFormat: pageFormat,
              build: (pw.Context context) {
                return pw.Center(
                  child: pw.Image(pdfImage),
                );
              },
            ),
          );

          successfulImages++;
          print('DEBUG PDF: Image $i added to PDF successfully');
        } catch (e) {
          print('Error processing image $i: $e');
          continue;
        }
      }

      if (successfulImages == 0) {
        print('Error: No images to convert to PDF');
        return null;
      }

      final pdfBytes = await pdf.save();
      print(
          '${successfulImages} images converted to multi-page PDF successfully');
      print('DEBUG PDF: Final PDF size: ${pdfBytes.length} bytes');
      return pdfBytes;
    } catch (e) {
      print('Error converting multiple images to PDF: $e');
      return null;
    }
  }

  /// Convert images from files (mobile only)
  static Future<Uint8List?> imagesToMultiPagePdfFromFiles({
    required List<File> imageFiles,
  }) async {
    try {
      if (imageFiles.isEmpty) {
        print('Error: No image files provided');
        return null;
      }

      final imageBytesList = <Uint8List>[];

      for (var file in imageFiles) {
        if (!await file.exists()) {
          print('Warning: File does not exist: ${file.path}');
          continue;
        }
        final bytes = await file.readAsBytes();
        imageBytesList.add(bytes);
      }

      if (imageBytesList.isEmpty) {
        print('Error: Could not read any image files');
        return null;
      }

      return await imagesToMultiPagePdf(imageBytesList: imageBytesList);
    } catch (e) {
      print('Error converting image files to PDF: $e');
      return null;
    }
  }

  /// Create image-to-PDF conversion with metadata
  static Future<Map<String, dynamic>?> createPdfWithMetadata({
    required List<Uint8List> imageBytesList,
    required String pdfTitle,
    String? description,
    Map<String, String>? metadata,
  }) async {
    try {
      if (imageBytesList.isEmpty) {
        print('Error: No images provided');
        return null;
      }

      final pdf = pw.Document();

      // Add title page if title is provided
      if (pdfTitle.isNotEmpty) {
        pdf.addPage(
          pw.Page(
            build: (pw.Context context) {
              return pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    pdfTitle,
                    style: pw.TextStyle(
                      fontSize: 32,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (description != null && description.isNotEmpty) ...[
                    pw.SizedBox(height: 20),
                    pw.Text(
                      description,
                      style: const pw.TextStyle(fontSize: 14),
                      textAlign: pw.TextAlign.center,
                    ),
                  ],
                  if (metadata != null && metadata.isNotEmpty) ...[
                    pw.SizedBox(height: 40),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: metadata.entries
                          .map(
                            (e) => pw.Text(
                              '${e.key}: ${e.value}',
                              style: const pw.TextStyle(fontSize: 12),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      }

      // Add images as pages
      for (int i = 0; i < imageBytesList.length; i++) {
        try {
          final imageBytes = imageBytesList[i];
          final image = img.decodeImage(imageBytes);

          if (image == null) {
            print('Warning: Could not decode image $i, skipping');
            continue;
          }

          final pdfImage = pw.MemoryImage(imageBytes);
          final aspectRatio = image.width / image.height;
          final pageFormat =
              aspectRatio > 1 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;

          pdf.addPage(
            pw.Page(
              pageFormat: pageFormat,
              build: (pw.Context context) {
                return pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.Center(
                      child: pw.Image(pdfImage),
                    ),
                    pw.SizedBox(height: 20),
                    pw.Text(
                      'Page ${i + 1}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColor.fromInt(0xFF999999),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        } catch (e) {
          print('Error processing image $i: $e');
          continue;
        }
      }

      final pdfBytes = await pdf.save();

      return {
        'pdfBytes': pdfBytes,
        'fileName': '$pdfTitle.pdf',
        'title': pdfTitle,
        'imageCount': imageBytesList.length,
        'pageCount': imageBytesList.length,
        'createdAt': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      print('Error creating PDF with metadata: $e');
      return null;
    }
  }

  /// Validate if file is an image
  static bool isImageFile(String fileName) {
    final ext = fileName.toLowerCase().split('.').last;
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
    return imageExtensions.contains(ext);
  }

  /// Get image metadata (width, height)
  static Future<Map<String, int>?> getImageMetadata(
      Uint8List imageBytes) async {
    try {
      final image = img.decodeImage(imageBytes);
      if (image == null) {
        print('Error: Could not decode image');
        return null;
      }

      return {
        'width': image.width,
        'height': image.height,
      };
    } catch (e) {
      print('Error getting image metadata: $e');
      return null;
    }
  }

  /// Calculate file size in KB/MB format
  static String formatFileSize(int bytes) {
    const int kb = 1024;
    const int mb = kb * kb;

    if (bytes < kb) {
      return '$bytes B';
    } else if (bytes < mb) {
      return '${(bytes / kb).toStringAsFixed(1)} KB';
    } else {
      return '${(bytes / mb).toStringAsFixed(1)} MB';
    }
  }

  /// Create PDF from mixed content (image + text)
  static Future<Uint8List?> createFormattedPdf({
    required String title,
    required List<Uint8List> imageBytesList,
    String? footerText,
    bool includePageNumbers = true,
  }) async {
    try {
      if (imageBytesList.isEmpty) {
        print('Error: No images provided');
        return null;
      }

      final pdf = pw.Document();

      // Add images
      for (int i = 0; i < imageBytesList.length; i++) {
        try {
          final imageBytes = imageBytesList[i];
          final image = img.decodeImage(imageBytes);

          if (image == null) {
            print('Warning: Could not decode image $i, skipping');
            continue;
          }

          final pdfImage = pw.MemoryImage(imageBytes);
          final aspectRatio = image.width / image.height;
          final pageFormat =
              aspectRatio > 1 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;

          pdf.addPage(
            pw.Page(
              pageFormat: pageFormat,
              build: (pw.Context context) {
                return pw.Column(
                  children: [
                    if (i == 0)
                      pw.Text(
                        title,
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    if (i == 0) pw.SizedBox(height: 20),
                    pw.Expanded(
                      child: pw.Center(
                        child: pw.Image(pdfImage),
                      ),
                    ),
                    if (footerText != null && footerText.isNotEmpty)
                      pw.Text(
                        footerText,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    if (includePageNumbers)
                      pw.Text(
                        '${i + 1}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                  ],
                );
              },
            ),
          );
        } catch (e) {
          print('Error processing image $i: $e');
          continue;
        }
      }

      final pdfBytes = await pdf.save();
      print(
          'Formatted PDF created successfully with ${imageBytesList.length} pages');
      return pdfBytes;
    } catch (e) {
      print('Error creating formatted PDF: $e');
      return null;
    }
  }
}
