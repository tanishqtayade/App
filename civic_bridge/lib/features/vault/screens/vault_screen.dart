import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);
  static const Color _textColor = Color(0xFF0F172A);
  static const Color _subTextColor = Color(0xFF64748B);

  final ImagePicker _imagePicker = ImagePicker();

  final List<_VaultDocument> _documents = const [
    _VaultDocument(
      title: 'Aadhaar Card',
      prefsKey: 'vault_aadhaar_image',
      icon: Icons.badge_rounded,
    ),
    _VaultDocument(
      title: 'PAN Card',
      prefsKey: 'vault_pan_image',
      icon: Icons.credit_card_rounded,
    ),
    _VaultDocument(
      title: 'Income Certificate',
      prefsKey: 'vault_income_certificate_image',
      icon: Icons.description_rounded,
    ),
    _VaultDocument(
      title: 'Ration Card',
      prefsKey: 'vault_ration_card_image',
      icon: Icons.receipt_long_rounded,
    ),
  ];

  final Map<String, _VaultDocumentRecord> _documentRecords = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDocumentRecords();
  }

  Future<void> _loadDocumentRecords() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (!mounted) {
      return;
    }

    setState(() {
      for (final _VaultDocument document in _documents) {
        final _VaultDocumentRecord? record = _readDocumentRecord(
          prefs,
          document.prefsKey,
        );

        if (record != null) {
          _documentRecords[document.prefsKey] = record;
        }
      }
      _isLoading = false;
    });
  }

  _VaultDocumentRecord? _readDocumentRecord(
    SharedPreferences prefs,
    String key,
  ) {
    final String? storedValue = prefs.getString(key);
    if (storedValue == null || storedValue.isEmpty) {
      return null;
    }

    try {
      final dynamic decoded = json.decode(storedValue);
      if (decoded is Map<String, dynamic>) {
        return _VaultDocumentRecord.fromJson(decoded);
      }

      if (decoded is Map) {
        return _VaultDocumentRecord.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  Future<void> _saveDocumentRecord(
    String key,
    _VaultDocumentRecord record,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, json.encode(record.toJson()));
  }

  bool _hasDocument(_VaultDocument document) {
    return _documentRecords[document.prefsKey]?.isUploaded == true;
  }

  _VaultDocumentRecord? _recordFor(_VaultDocument document) {
    return _documentRecords[document.prefsKey];
  }

  Future<Directory> _getVaultDirectory() async {
    final Directory appDirectory = await getApplicationDocumentsDirectory();
    final Directory vaultDirectory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}vault_documents',
    );

    if (!await vaultDirectory.exists()) {
      await vaultDirectory.create(recursive: true);
    }

    return vaultDirectory;
  }

  String _buildFileName(_VaultDocument document, String extension) {
    final String safeName = document.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    final String normalizedExtension = extension.startsWith('.')
        ? extension
        : '.jpg';

    return '${safeName.isEmpty ? 'document' : safeName}$normalizedExtension';
  }

  String _extractExtension(String sourcePath) {
    final int dotIndex = sourcePath.lastIndexOf('.');
    if (dotIndex == -1) {
      return '.jpg';
    }

    final String extension = sourcePath.substring(dotIndex);
    if (extension.length > 5) {
      return '.jpg';
    }

    return extension;
  }

  Future<void> _pickDocument(
    _VaultDocument document,
    ImageSource source,
  ) async {
    final XFile? selectedImage = await _imagePicker.pickImage(
      source: source,
      imageQuality: 90,
    );

    if (selectedImage == null) {
      return;
    }

    final Directory vaultDirectory = await _getVaultDirectory();
    final String extension = _extractExtension(selectedImage.path);
    final String targetPath =
        '${vaultDirectory.path}${Platform.pathSeparator}${_buildFileName(document, extension)}';
    final File targetFile = File(targetPath);

    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    final File copiedFile = await File(selectedImage.path).copy(targetPath);
    final _VaultDocumentRecord record = _VaultDocumentRecord(
      docName: document.title,
      path: copiedFile.path,
      isUploaded: true,
    );

    setState(() {
      _documentRecords[document.prefsKey] = record;
    });

    await _saveDocumentRecord(document.prefsKey, record);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${document.title} uploaded successfully.'),
        backgroundColor: _primaryColor,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _showAddDocumentSheet() async {
    if (!mounted) {
      return;
    }

    final _VaultDocument? selectedDocument =
        await showModalBottomSheet<_VaultDocument>(
          context: context,
          showDragHandle: true,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (BuildContext sheetContext) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Add New Document',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose the document type to upload.',
                      style: TextStyle(fontSize: 13, color: _subTextColor),
                    ),
                    const SizedBox(height: 12),
                    ..._documents.map((document) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFF0F7F2),
                          child: Icon(document.icon, color: _primaryColor),
                        ),
                        title: Text(document.title),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(sheetContext).pop(document),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );

    if (selectedDocument != null) {
      final ImageSource? source = await _showImageSourceSheet(selectedDocument);
      if (source != null) {
        await _pickDocument(selectedDocument, source);
      }
    }
  }

  Future<ImageSource?> _showImageSourceSheet(_VaultDocument document) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Upload ${document.title}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose where to pick the image from.',
                  style: TextStyle(fontSize: 13, color: _subTextColor),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF0F7F2),
                    child: Icon(
                      Icons.photo_library_rounded,
                      color: _primaryColor,
                    ),
                  ),
                  title: const Text('Gallery'),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.gallery),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF0F7F2),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      color: _primaryColor,
                    ),
                  ),
                  title: const Text('Camera'),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openDocumentViewer(_VaultDocumentRecord record) async {
    final File imageFile = File(record.path);
    if (!await imageFile.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved image not found.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close document viewer',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Material(
          color: Colors.black,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4,
                      child: Image.file(imageFile, fit: BoxFit.contain),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: Colors.white,
                    tooltip: 'Close',
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        record.docName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        imageFile.path,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFD1D5DB),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusBadge(bool isUploaded) {
    final Color backgroundColor = isUploaded
        ? const Color(0xFFD1FAE5)
        : const Color(0xFFFEE2E2);
    final Color textColor = isUploaded
        ? const Color(0xFF166534)
        : const Color(0xFFB91C1C);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isUploaded ? 'Uploaded' : 'Missing',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildViewButton(_VaultDocument document) {
    final _VaultDocumentRecord? record = _recordFor(document);
    if (record == null || !record.isUploaded) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      height: 34,
      child: OutlinedButton.icon(
        onPressed: () => _openDocumentViewer(record),
        icon: const Icon(Icons.visibility_rounded, size: 18),
        label: const Text('View'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _primaryColor,
          side: const BorderSide(color: _primaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildDocumentCard(_VaultDocument document) {
    final bool isUploaded = _hasDocument(document);
    final _VaultDocumentRecord? record = _recordFor(document);
    final File? imageFile = record == null ? null : File(record.path);
    final Color cardColor = isUploaded
        ? const Color(0xFFEAF8ED)
        : const Color(0xFFFDECEC);
    final Color borderColor = isUploaded
        ? const Color(0xFFB7E4C7)
        : const Color(0xFFF3B4B4);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          final ImageSource? source = await _showImageSourceSheet(document);
          if (source != null) {
            await _pickDocument(document, source);
          }
        },
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildStatusBadge(isUploaded),
                    const Spacer(),
                    Icon(
                      isUploaded ? Icons.verified_rounded : Icons.cloud_rounded,
                      color: isUploaded
                          ? const Color(0xFF166534)
                          : Colors.blueGrey.shade500,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: Container(
                      height: 78,
                      width: 78,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: imageFile != null && imageFile.existsSync()
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.file(
                                imageFile,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            )
                          : Icon(
                              Icons.cloud_upload_rounded,
                              color: Colors.blueGrey.shade400,
                              size: 34,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  document.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isUploaded ? 'Tap to replace' : 'Tap to upload',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _subTextColor,
                  ),
                ),
                const SizedBox(height: 8),
                _buildViewButton(document),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F9FF),
      appBar: AppBar(
        title: const Text('Document Vault'),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDocumentSheet,
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add New Document'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Secure document space',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Keep your verification documents ready in one place.',
              style: TextStyle(fontSize: 14, color: _subTextColor, height: 1.4),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: _primaryColor),
                    )
                  : GridView.builder(
                      itemCount: _documents.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            childAspectRatio: 0.92,
                          ),
                      itemBuilder: (context, index) {
                        return _buildDocumentCard(_documents[index]);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaultDocument {
  const _VaultDocument({
    required this.title,
    required this.prefsKey,
    required this.icon,
  });

  final String title;
  final String prefsKey;
  final IconData icon;
}

class _VaultDocumentRecord {
  const _VaultDocumentRecord({
    required this.docName,
    required this.path,
    required this.isUploaded,
  });

  factory _VaultDocumentRecord.fromJson(Map<String, dynamic> json) {
    return _VaultDocumentRecord(
      docName: json['docName'] as String? ?? '',
      path: json['path'] as String? ?? '',
      isUploaded: json['isUploaded'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'docName': docName,
      'path': path,
      'isUploaded': isUploaded,
    };
  }

  final String docName;
  final String path;
  final bool isUploaded;
}
