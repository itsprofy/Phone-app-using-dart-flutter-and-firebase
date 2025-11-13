import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as path;

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();
  
  // Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;
  
  // Upload profile image
  Future<String> uploadProfileImage(File imageFile) async {
    if (currentUserId == null) throw Exception('User not authenticated');
    
    try {
      // Ensure file exists
      if (!await imageFile.exists()) {
        throw Exception('Image file does not exist');
      }

      String fileName = 'profile_${currentUserId}_${DateTime.now().millisecondsSinceEpoch}${path.extension(imageFile.path)}';
      Reference storageRef = _storage.ref().child('profile_images/$fileName');
      
      // Set metadata for better handling
      SettableMetadata metadata = SettableMetadata(
        contentType: 'image/${path.extension(imageFile.path).substring(1)}',
        customMetadata: {
          'uploaded_by': currentUserId!,
          'upload_time': DateTime.now().toIso8601String(),
        },
      );

      UploadTask uploadTask = storageRef.putFile(imageFile, metadata);
      TaskSnapshot taskSnapshot = await uploadTask;
      
      String downloadUrl = await taskSnapshot.ref.getDownloadURL();
      return downloadUrl;
    } on FirebaseException catch (e) {
      throw Exception('Firebase Storage Error: ${e.message}');
    } catch (e) {
      throw Exception('Error uploading profile image: ${e.toString()}');
    }
  }
  
  // Upload chat image
  Future<String> uploadChatImage(File imageFile, String chatId) async {
    if (currentUserId == null) throw Exception('User not authenticated');
    
    try {
      print('📤 STARTING IMAGE UPLOAD');
      print('📁 Current User ID: $currentUserId');
      print('💬 Chat ID: $chatId');
      print('📷 Image file path: ${imageFile.path}');
      
      // Ensure file exists
      if (!await imageFile.exists()) {
        print('❌ Image file does not exist at path: ${imageFile.path}');
        throw Exception('Image file does not exist');
      }
      print('✅ Image file exists');

      // Validate file size (10MB max)
      final fileSize = await imageFile.length();
      print('📊 File size: ${fileSize} bytes (${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB)');
      if (fileSize > 10 * 1024 * 1024) {
        throw Exception('File too large. Maximum size is 10MB.');
      }
      print('✅ File size is acceptable');

      String fileName = 'chat_${_uuid.v4()}${path.extension(imageFile.path)}';
      print('📝 Generated filename: $fileName');
      
      String uploadPath = 'chat_images/$chatId/$fileName';
      print('🗂️ Upload path: $uploadPath');
      
      Reference storageRef = _storage.ref().child(uploadPath);
      print('📂 Firebase Storage reference created');
      
      // Set metadata
      SettableMetadata metadata = SettableMetadata(
        contentType: 'image/${path.extension(imageFile.path).substring(1)}',
        customMetadata: {
          'uploaded_by': currentUserId!,
          'chat_id': chatId,
          'upload_time': DateTime.now().toIso8601String(),
        },
      );
      print('📋 Metadata prepared: ${metadata.contentType}');

      print('🚀 Starting upload to Firebase Storage...');
      UploadTask uploadTask = storageRef.putFile(imageFile, metadata);
      
      // Wait for upload to complete with detailed monitoring
      bool uploadCompleted = false;
      String? uploadError;
      
      uploadTask.snapshotEvents.listen(
        (TaskSnapshot snapshot) {
          double progress = (snapshot.bytesTransferred / snapshot.totalBytes * 100);
          print('📈 Upload progress: ${progress.toStringAsFixed(1)}% (${snapshot.bytesTransferred}/${snapshot.totalBytes} bytes)');
          
          if (snapshot.state == TaskState.success) {
            uploadCompleted = true;
            print('✅ Upload state: SUCCESS');
          } else if (snapshot.state == TaskState.error) {
            uploadError = 'Upload failed';
            print('❌ Upload state: ERROR');
          } else if (snapshot.state == TaskState.running) {
            print('🔄 Upload state: RUNNING');
          }
        },
        onError: (error) {
          uploadError = error.toString();
          print('❌ Upload stream error: $error');
        },
      );

      // Wait for upload to complete
      TaskSnapshot taskSnapshot = await uploadTask;
      print('✅ Upload completed successfully');
      print('📊 Final state: ${taskSnapshot.state}');
      print('📊 Upload metadata exists: ${taskSnapshot.metadata != null}');
      
      // Verify upload was successful
      if (taskSnapshot.state != TaskState.success) {
        throw Exception('Upload failed with state: ${taskSnapshot.state}');
      }
      
      // Small delay to ensure Firebase processes the upload
      await Future.delayed(const Duration(milliseconds: 500));
      
      print('🔗 Getting download URL...');
      
      // Try to get download URL with retry logic
      String? downloadUrl;
      for (int attempt = 1; attempt <= 3; attempt++) {
        try {
          downloadUrl = await taskSnapshot.ref.getDownloadURL();
          print('✅ Download URL obtained: $downloadUrl');
          break;
        } catch (e) {
          print('❌ Attempt $attempt failed to get download URL: $e');
          if (attempt < 3) {
            print('⏳ Waiting 1 second before retry...');
            await Future.delayed(const Duration(seconds: 1));
          } else {
            throw Exception('Failed to get download URL after 3 attempts: $e');
          }
        }
      }
      
      if (downloadUrl == null) {
        throw Exception('Download URL is null after successful upload');
      }
      
      return downloadUrl;
      
    } on FirebaseException catch (e) {
      print('❌ Firebase Storage Error:');
      print('   Code: ${e.code}');
      print('   Message: ${e.message}');
      print('   Details: ${e.toString()}');
      throw Exception('Storage Error: ${e.message ?? e.code}');
    } catch (e) {
      print('❌ General Storage Upload Error: $e');
      throw Exception('Error uploading image: ${e.toString()}');
    }
  }
  
  // Delete an image
  Future<void> deleteImage(String imageUrl) async {
    try {
      Reference storageRef = _storage.refFromURL(imageUrl);
      await storageRef.delete();
    } on FirebaseException catch (e) {
      // Ignore if file doesn't exist
      if (e.code != 'object-not-found') {
        throw Exception('Error deleting image: ${e.message}');
      }
    } catch (e) {
      throw Exception('Error deleting image: ${e.toString()}');
    }
  }
  
  // Delete all images from a chat
  Future<void> deleteChatImages(String chatId) async {
    try {
      Reference storageRef = _storage.ref().child('chat_images/$chatId');
      
      ListResult result = await storageRef.listAll();
      for (var item in result.items) {
        await item.delete();
      }
    } catch (e) {
      // Ignore if no images exist
      print('Note: No chat images to delete or error occurred: $e');
    }
  }
  
  // Get image upload progress stream
  Stream<double> getUploadProgress(UploadTask uploadTask) {
    return uploadTask.snapshotEvents.map((snapshot) {
      return snapshot.bytesTransferred / snapshot.totalBytes;
    });
  }
} 