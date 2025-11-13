import 'package:flutter/material.dart';

class ErrorHandler {
  // Show an error dialog
  static void showErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
  
  // Show an error snackbar
  static void showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }
  
  // Show a success snackbar
  static void showSuccessSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }
  
  // Handle Firebase auth errors
  static String handleAuthError(dynamic error) {
    String errorMessage = 'An unknown error occurred';
    
    if (error is Exception) {
      errorMessage = error.toString().replaceAll('Exception: ', '');
    }
    
    return errorMessage;
  }
  
  // Handle Firestore errors
  static String handleFirestoreError(dynamic error) {
    String errorMessage = 'A database error occurred';
    
    if (error is Exception) {
      errorMessage = error.toString().replaceAll('Exception: ', '');
    }
    
    return errorMessage;
  }
  
  // Handle network errors
  static String handleNetworkError(dynamic error) {
    return 'Network error: Please check your internet connection';
  }
  
  // Handle permission errors
  static String handlePermissionError(dynamic error) {
    String errorMessage = 'Permission denied';
    
    if (error is Exception) {
      errorMessage = error.toString().replaceAll('Exception: ', '');
    }
    
    return errorMessage;
  }
  
  // Generic handler based on error type
  static String handleError(dynamic error) {
    if (error.toString().contains('permission')) {
      return handlePermissionError(error);
    } else if (error.toString().contains('network') || 
               error.toString().contains('connection')) {
      return handleNetworkError(error);
    } else if (error.toString().contains('auth') || 
               error.toString().contains('login') ||
               error.toString().contains('password')) {
      return handleAuthError(error);
    } else if (error.toString().contains('firestore') ||
               error.toString().contains('database')) {
      return handleFirestoreError(error);
    }
    
    return 'Error: ${error.toString().replaceAll('Exception: ', '')}';
  }
} 