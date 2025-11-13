import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../services/auth_service.dart';
import '../../services/storage_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/error_handler.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isEditing = false;
  bool _isLoading = false;
  final ImagePicker _imagePicker = ImagePicker();
  File? _pickedImage;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, model, child) {
        // Initialize the name controller with the current user's name
        if (!_isEditing && model.currentUser != null) {
          _nameController.text = model.currentUser!.displayName;
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Profile'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go('/chats'),
            ),
            actions: [
              if (!_isEditing)
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () {
                    setState(() {
                      _isEditing = true;
                    });
                  },
                ),
            ],
          ),
          body: _buildProfileContent(context, model),
        );
      },
    );
  }

  Widget _buildProfileContent(BuildContext context, AuthViewModel model) {
    if (model.isLoading || _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (model.currentUser == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Error loading profile'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go('/login'),
              child: const Text('Back to Login'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: AppTheme.screenPadding,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 16),
            _buildProfileImage(context, model),
            const SizedBox(height: 24),
            _isEditing ? _buildEditForm(model) : _buildProfileInfo(model),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileImage(BuildContext context, AuthViewModel model) {
    final user = model.currentUser!;
    
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        // Profile image
        CircleAvatar(
          radius: 70,
          backgroundColor: Colors.grey.shade200,
          backgroundImage: _pickedImage != null
              ? FileImage(_pickedImage!) as ImageProvider
              : (user.photoUrl != null
                  ? CachedNetworkImageProvider(user.photoUrl!)
                  : null),
          child: (_pickedImage == null && user.photoUrl == null)
              ? Text(
                  user.displayName.isNotEmpty
                      ? user.displayName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigoAccent,
                  ),
                )
              : null,
        ),
        
        // Edit button
        if (_isEditing)
          GestureDetector(
            onTap: () => _pickProfileImage(),
            child: CircleAvatar(
              backgroundColor: Colors.indigoAccent,
              radius: 22,
              child: const Icon(
                Icons.camera_alt,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProfileInfo(AuthViewModel model) {
    final user = model.currentUser!;
    
    return Column(
      children: [
        Text(
          user.displayName,
          style: AppTheme.headingStyle,
        ),
        const SizedBox(height: 8),
        Text(
          user.email,
          style: AppTheme.captionStyle,
        ),
        const SizedBox(height: 4),
        Text(
          user.isOnline ? 'Online' : 'Last seen: ${user.lastSeen ?? 'unknown'}',
          style: TextStyle(
            fontSize: 14,
            color: user.isOnline ? Colors.green : Colors.grey,
          ),
        ),
        const SizedBox(height: 32),
        const Divider(),
        
        // Logout button
        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: const Text('Logout'),
          onTap: () => _confirmLogout(context, model),
        ),
        const Divider(),
      ],
    );
  }

  Widget _buildEditForm(AuthViewModel model) {
    return Column(
      children: [
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your name';
            }
            return null;
          },
        ),
        const SizedBox(height: 32),
        
        // Save & Cancel buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton(
              onPressed: () {
                setState(() {
                  _isEditing = false;
                  _pickedImage = null;
                  _nameController.text = model.currentUser!.displayName;
                });
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => _updateProfile(context, model),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ],
    );
  }

  void _pickProfileImage() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        setState(() {
          _pickedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error picking image: ${e.toString()}');
      }
    }
  }

  void _updateProfile(BuildContext context, AuthViewModel model) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      String? photoUrl;
      
      // Upload image if picked
      if (_pickedImage != null) {
        final storageService = Provider.of<StorageService>(context, listen: false);
        photoUrl = await storageService.uploadProfileImage(_pickedImage!);
      }
      
      // Update profile
      final success = await model.updateProfile(
        displayName: _nameController.text,
        photoUrl: photoUrl,
      );

      if (success && context.mounted) {
        ErrorHandler.showSuccessSnackBar(context, 'Profile updated successfully');
        setState(() {
          _isEditing = false;
          _pickedImage = null;
        });
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error updating profile: ${e.toString()}');
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _confirmLogout(BuildContext context, AuthViewModel model) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await model.logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
} 