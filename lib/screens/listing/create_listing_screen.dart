import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../constants/app_constants.dart';
import '../../models/listing_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/listing_provider.dart';
import '../../services/cloud_video_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class CreateListingScreen extends StatefulWidget {
  final ListingModel? existingListing;

  const CreateListingScreen({super.key, this.existingListing});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _selectedCategory = 'Electronics & Phones';
  final List<XFile> _newImages = [];
  List<String> _existingImageUrls = [];
  XFile? _newVideoFile;
  String? _videoUrl;
  bool _clearExistingVideo = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingListing != null) {
      final listing = widget.existingListing!;
      _titleController.text = listing.title;
      _priceController.text = listing.price.toStringAsFixed(2);
      _descriptionController.text = listing.description;
      _selectedCategory = listing.category;
      _existingImageUrls = List<String>.from(listing.images);
      _videoUrl = listing.videoUrl;
    }
    CloudVideoService.loadRemoteConfig().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> picked = await _picker.pickMultiImage(
        maxWidth: 1024,
        imageQuality: 80,
      );

      if (picked.isNotEmpty) {
        setState(() {
          _newImages.addAll(picked);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick images: $e')),
        );
      }
    }
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        imageQuality: 80,
      );

      if (photo != null) {
        setState(() {
          _newImages.add(photo);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera error: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppConstants.primaryColor),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImages();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppConstants.primaryColor),
              title: const Text('Take Photo with Camera'),
              onTap: () {
                Navigator.pop(ctx);
                _takePhoto();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (picked != null) {
        setState(() {
          _newVideoFile = picked;
          _videoUrl = null;
          _clearExistingVideo = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to select video: $e')),
        );
      }
    }
  }

  void _showVideoUrlDialog() {
    final controller = TextEditingController(text: _videoUrl ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste Video URL (MP4 / WebM)'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'https://example.com/item-reel.mp4',
            prefixIcon: Icon(Icons.link_rounded),
          ),
          keyboardType: TextInputType.url,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                setState(() {
                  _videoUrl = url;
                  _newVideoFile = null;
                  _clearExistingVideo = false;
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Attach Video'),
          ),
        ],
      ),
    );
  }

  void _showVideoSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.video_library_outlined, color: AppConstants.primaryColor),
              title: const Text('Choose Video from Gallery'),
              subtitle: const Text('MP4 / MOV clip (up to 60s)'),
              onTap: () {
                Navigator.pop(ctx);
                _pickVideo(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: AppConstants.primaryColor),
              title: const Text('Record Video with Camera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickVideo(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded, color: AppConstants.secondaryColor),
              title: const Text('Paste Direct Video URL'),
              subtitle: const Text('Great for large HD MP4 / WebM links'),
              onTap: () {
                Navigator.pop(ctx);
                _showVideoUrlDialog();
              },
            ),
            ListTile(
              leading: Icon(
                CloudVideoService.hasCloudinaryConfig
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_queue_rounded,
                color: CloudVideoService.hasCloudinaryConfig
                    ? Colors.green
                    : AppConstants.primaryColor,
              ),
              title: Text(
                CloudVideoService.hasCloudinaryConfig
                    ? 'Free Video Cloud Connected (${CloudVideoService.cloudinaryCloudName})'
                    : 'Connect Free Video Cloud (100 MB, No Card)',
              ),
              subtitle: const Text('Free Cloudinary unsigned upload preset for Web & Mobile'),
              onTap: () {
                Navigator.pop(ctx);
                _showCloudinarySetupDialog();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCloudinarySetupDialog({String? initialError}) async {
    final cloudController = TextEditingController(
      text: CloudVideoService.cloudinaryCloudName,
    );
    final presetController = TextEditingController(
      text: CloudVideoService.cloudinaryUploadPreset,
    );
    final auth = Provider.of<AuthProvider>(context, listen: false);
    String? dialogError = initialError;
    bool isVerifying = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Free Video Cloud Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dialogError != null && dialogError!.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      dialogError!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red.shade900,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const Text(
                  'Upload MP4 videos up to 100 MB for free (no credit card):\n'
                  '1. Open cloudinary.com -> Programmable Media Dashboard\n'
                  '2. Copy the exact lowercase Cloud Name (top-left, NOT API Key)\n'
                  '3. Settings -> Upload -> Upload presets -> Add preset -> Signing Mode = Unsigned\n'
                  '4. Paste Cloud Name and Upload Preset Name below:',
                  style: TextStyle(fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: cloudController,
                  enabled: !isVerifying,
                  decoration: const InputDecoration(
                    labelText: 'Cloud Name',
                    hintText: 'e.g. dxyz123abc',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: presetController,
                  enabled: !isVerifying,
                  decoration: const InputDecoration(
                    labelText: 'Unsigned Upload Preset',
                    hintText: 'e.g. campus_videos',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (CloudVideoService.hasCloudinaryConfig)
              TextButton(
                onPressed: isVerifying
                    ? null
                    : () async {
                        final persistGlobal = auth.userModel?.isAdmin ?? false;
                        await CloudVideoService.saveConfig(
                          cloudName: '',
                          uploadPreset: '',
                          persistToFirestore: persistGlobal,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        setState(() {});
                      },
                child: const Text('Clear', style: TextStyle(color: Colors.redAccent)),
              ),
            TextButton(
              onPressed: isVerifying ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isVerifying
                  ? null
                  : () async {
                      final cloud = CloudVideoService.sanitizeCredential(
                        cloudController.text,
                      );
                      final preset = CloudVideoService.sanitizeCredential(
                        presetController.text,
                      );
                      setDialogState(() {
                        isVerifying = true;
                        dialogError = null;
                      });

                      final verifyError = await CloudVideoService.verifyCloudinaryConfig(
                        cloudName: cloud,
                        uploadPreset: preset,
                      );
                      if (!ctx.mounted) return;

                      if (verifyError != null) {
                        setDialogState(() {
                          isVerifying = false;
                          dialogError = verifyError;
                        });
                        return;
                      }

                      try {
                        final persistGlobal = auth.userModel?.isAdmin ?? false;
                        await CloudVideoService.saveConfig(
                          cloudName: cloud,
                          uploadPreset: preset,
                          persistToFirestore: persistGlobal,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              persistGlobal
                                  ? 'Verified & saved for all users! Click Publish Listing now.'
                                  : 'Verified & connected! Click Publish Listing now.',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } catch (e) {
                        setDialogState(() {
                          isVerifying = false;
                          dialogError = 'Could not save config: $e';
                        });
                      }
                    },
              child: isVerifying
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verify & Save'),
            ),
          ],
        ),
      ),
    );
    cloudController.dispose();
    presetController.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please check Title (4+ chars), Price, and Description (10+ chars).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final hasVideo = _newVideoFile != null || (_videoUrl != null && _videoUrl!.trim().isNotEmpty);
    if (_existingImageUrls.isEmpty && _newImages.isEmpty && !hasVideo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one photo or video of your item'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final listingProvider = Provider.of<ListingProvider>(context, listen: false);

    if (auth.userModel == null && auth.firebaseUser != null) {
      await auth.refreshProfile();
    }

    if (auth.userModel == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You must be logged in to post')),
        );
      }
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
    bool success = false;
    String? failureMessage;

    try {
      if (widget.existingListing != null) {
        success = await listingProvider.updateListing(
          id: widget.existingListing!.id,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          price: price,
          category: _selectedCategory,
          images: _existingImageUrls,
          newImages: _newImages,
          newVideoFile: _newVideoFile,
          videoUrl: _videoUrl,
          clearVideo: _clearExistingVideo,
        );
      } else {
        success = await listingProvider.createListing(
          sellerId: auth.userModel!.uid,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          price: price,
          category: _selectedCategory,
          images: _newImages,
          videoFile: _newVideoFile,
          videoUrl: _videoUrl,
        );
      }
      failureMessage = listingProvider.errorMessage;
    } catch (e) {
      success = false;
      failureMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.existingListing != null
              ? 'Listing updated successfully!'
              : 'Listing posted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } else if (failureMessage != null &&
        (failureMessage.contains('Connect free Cloudinary') ||
            failureMessage.contains('Unknown API key') ||
            failureMessage.contains('not recognized by Cloudinary') ||
            failureMessage.contains('Upload Preset') ||
            failureMessage.contains('Signing Mode'))) {
      final cleanedMessage = failureMessage
          .replaceFirst('Failed to create listing: Exception: ', '')
          .replaceFirst('Failed to update listing: Exception: ', '');
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Video Hosting Setup Needed'),
          content: Text(cleanedMessage),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showVideoUrlDialog();
              },
              child: const Text('Paste Direct Link'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showCloudinarySetupDialog(initialError: cleanedMessage);
              },
              child: const Text('Fix Cloud Setup'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failureMessage ?? 'Submission failed'),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories =
        AppConstants.categories.where((c) => c != 'All').toList();
    final isEditing = widget.existingListing != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Listing' : 'Post New Item'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Item Photos',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Upload clear photos (compressed to max 1024px width, 80% quality)',
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
                const SizedBox(height: 12),

                // Horizontal Image Previews
                SizedBox(
                  height: 110,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      // Add Image Button
                      InkWell(
                        onTap: _showImageSourceDialog,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppConstants.primaryColor.withOpacity(0.4),
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined,
                                  size: 32, color: AppConstants.primaryColor),
                              SizedBox(height: 6),
                              Text(
                                'Add Photo',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppConstants.primaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Existing image thumbnails
                      ..._existingImageUrls.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final url = entry.value;
                        return Container(
                          margin: const EdgeInsets.only(left: 10),
                          width: 110,
                          height: 110,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: url,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _existingImageUrls.removeAt(idx);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close,
                                        size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      // New picked local image thumbnails
                      ..._newImages.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final file = entry.value;
                        return Container(
                          margin: const EdgeInsets.only(left: 10),
                          width: 110,
                          height: 110,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: kIsWeb
                                    ? Image.network(file.path, fit: BoxFit.cover)
                                    : Image.file(File(file.path), fit: BoxFit.cover),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _newImages.removeAt(idx);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close,
                                        size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Video Reel Picker Section
                const Text(
                  'TikTok Video Reel (Optional 🎬)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add a short product video from your device or attach an MP4 link',
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
                const SizedBox(height: 10),
                if (_newVideoFile != null || (_videoUrl != null && _videoUrl!.isNotEmpty))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppConstants.primaryColor.withOpacity(0.35)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppConstants.primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Video Reel Attached',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                  ),
                                  if (_newVideoFile != null)
                                    FutureBuilder<int>(
                                      future: _newVideoFile!.length(),
                                      builder: (context, snap) {
                                        if (!snap.hasData) return const SizedBox.shrink();
                                        final mb = (snap.data! / (1024 * 1024)).toStringAsFixed(1);
                                        return Padding(
                                          padding: const EdgeInsets.only(left: 8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppConstants.primaryColor.withOpacity(0.14),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '$mb MB',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppConstants.primaryColor,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _newVideoFile?.name ?? _videoUrl ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: 'Change Video',
                          onPressed: _showVideoSourceDialog,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                          tooltip: 'Remove Video',
                          onPressed: () {
                            setState(() {
                              _newVideoFile = null;
                              _videoUrl = null;
                              _clearExistingVideo = true;
                            });
                          },
                        ),
                      ],
                    ),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      side: BorderSide(color: AppConstants.primaryColor.withOpacity(0.45)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.video_call_rounded, color: AppConstants.primaryColor),
                    label: const Text(
                      'Add Video Reel (Upload or Link)',
                      style: TextStyle(fontWeight: FontWeight.w600, color: AppConstants.primaryColor),
                    ),
                    onPressed: _showVideoSourceDialog,
                  ),
                const SizedBox(height: 24),

                // Title
                CustomTextField(
                  controller: _titleController,
                  label: 'Item Title',
                  hint: 'e.g., Intro to Algorithms Textbook 4th Ed.',
                  prefixIcon: Icons.title_rounded,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please provide a title';
                    }
                    if (val.trim().length < 4) {
                      return 'Title must be at least 4 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Price and Category Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price
                    Expanded(
                      flex: 4,
                      child: CustomTextField(
                        controller: _priceController,
                        label: 'Price (ETB)',
                        hint: '500.00',
                        prefixIcon: Icons.account_balance_wallet_outlined,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Enter price';
                          }
                          final parsed = double.tryParse(val.trim());
                          if (parsed == null || parsed < 0) {
                            return 'Valid price';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Category Dropdown
                    Expanded(
                      flex: 5,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedCategory,
                        decoration: InputDecoration(
                          labelText: 'Category',
                          prefixIcon: const Icon(Icons.category_outlined, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                        ),
                        items: availableCategories.map((cat) {
                          return DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedCategory = val;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Description
                CustomTextField(
                  controller: _descriptionController,
                  label: 'Description',
                  hint: 'Describe condition, brand, specs, meetup location in your community/neighborhood, etc.',
                  maxLines: 5,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please provide a description';
                    }
                    if (val.trim().length < 10) {
                      return 'Description must be at least 10 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                // Submit Button
                CustomButton(
                  text: isEditing ? 'Save Changes' : 'Publish Listing',
                  loadingText: _newVideoFile != null
                      ? 'Uploading video reel...'
                      : 'Publishing listing...',
                  icon: isEditing ? Icons.save_rounded : Icons.cloud_upload_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
