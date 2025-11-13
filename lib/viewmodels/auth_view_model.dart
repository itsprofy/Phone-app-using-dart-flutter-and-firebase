import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';

class AuthViewModel extends ChangeNotifier {
  final AuthService _authService;
  
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  
  // Getters
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _currentUser != null;
  
  // Constructor
  AuthViewModel(this._authService) {
    _loadCurrentUser();
  }
  
  // Load current user data if logged in
  Future<void> _loadCurrentUser() async {
    if (_authService.currentUser != null) {
      _setLoading(true);
      
      try {
        UserModel? user = await _authService.getUserData(_authService.currentUser!.uid);
        _currentUser = user;
      } catch (e) {
        _setError(e.toString());
      } finally {
        _setLoading(false);
      }
    }
  }
  
  // Register new user
  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _clearError();
    _setLoading(true);
    
    try {
      await _authService.registerWithEmailAndPassword(
        email.trim(),
        password,
        displayName.trim(),
      );
      
      // Load user data after registration
      await _loadCurrentUser();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }
  
  // Login user
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _clearError();
    _setLoading(true);
    
    try {
      await _authService.signInWithEmailAndPassword(
        email.trim(),
        password,
      );
      
      // Load user data after login
      await _loadCurrentUser();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }
  
  // Logout user
  Future<void> logout() async {
    _clearError();
    _setLoading(true);
    
    try {
      await _authService.signOut();
      _currentUser = null;
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }
  
  // Reset password
  Future<bool> resetPassword(String email) async {
    _clearError();
    _setLoading(true);
    
    try {
      await _authService.resetPassword(email.trim());
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }
  
  // Update user profile
  Future<bool> updateProfile({
    String? displayName,
    String? photoUrl,
  }) async {
    _clearError();
    _setLoading(true);
    
    try {
      await _authService.updateUserProfile(
        displayName: displayName,
        photoUrl: photoUrl,
      );
      
      // Reload user data after update
      await _loadCurrentUser();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }
  
  // Helper methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
  
  void _setError(String error) {
    _errorMessage = error.replaceAll('Exception: ', '');
    notifyListeners();
  }
  
  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
} 