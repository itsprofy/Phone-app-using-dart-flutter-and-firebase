import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Get current user
  User? get currentUser => _auth.currentUser;
  
  // Auth state changes stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  
  // Register with email and password
  Future<UserCredential> registerWithEmailAndPassword(
    String email, 
    String password, 
    String displayName
  ) async {
    try {
      // Create user with email and password
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email, 
        password: password
      );
      
      // Update display name
      await userCredential.user?.updateDisplayName(displayName);
      
      // Create user document in Firestore
      UserModel userModel = UserModel(
        id: userCredential.user!.uid,
        email: email,
        displayName: displayName,
        lastSeen: DateTime.now().toIso8601String(),
        isOnline: true,
      );
      
      await _firestore.collection('users').doc(userCredential.user!.uid).set(userModel.toJson());
      
      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }
  
  // Sign in with email and password
  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email, 
        password: password
      );
      
      // Update user status
      await _firestore.collection('users').doc(userCredential.user!.uid).update({
        'lastSeen': DateTime.now().toIso8601String(),
        'isOnline': true,
      });
      
      // Save session locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('userId', userCredential.user!.uid);
      
      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }
  
  // Sign out
  Future<void> signOut() async {
    try {
      // Update user status
      if (currentUser != null) {
        await _firestore.collection('users').doc(currentUser!.uid).update({
          'lastSeen': DateTime.now().toIso8601String(),
          'isOnline': false,
        });
      }
      
      // Clear local session
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('userId');
      
      await _auth.signOut();
    } catch (e) {
      throw Exception('Error signing out: $e');
    }
  }
  
  // Reset password
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }
  
  // Get user data from Firestore
  Future<UserModel?> getUserData(String userId) async {
    try {
      DocumentSnapshot doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        return UserModel.fromJson(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      throw Exception('Error getting user data: $e');
    }
  }
  
  // Update user profile
  Future<void> updateUserProfile({
    String? displayName,
    String? photoUrl,
  }) async {
    try {
      if (currentUser == null) throw Exception('No user logged in');
      
      Map<String, dynamic> updateData = {};
      
      if (displayName != null) {
        await currentUser!.updateDisplayName(displayName);
        updateData['displayName'] = displayName;
      }
      
      if (photoUrl != null) {
        await currentUser!.updatePhotoURL(photoUrl);
        updateData['photoUrl'] = photoUrl;
      }
      
      if (updateData.isNotEmpty) {
        await _firestore.collection('users').doc(currentUser!.uid).update(updateData);
      }
    } catch (e) {
      throw Exception('Error updating profile: $e');
    }
  }
  
  // Handle Firebase Auth exceptions
  Exception _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return Exception('No user found with this email');
      case 'wrong-password':
        return Exception('Incorrect password');
      case 'email-already-in-use':
        return Exception('This email is already registered');
      case 'weak-password':
        return Exception('The password is too weak');
      case 'invalid-email':
        return Exception('Invalid email format');
      default:
        return Exception('Authentication error: ${e.message}');
    }
  }
} 