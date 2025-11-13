// @dart=3.2
// ignore_for_file: avoid_print
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:chitchat/utils/app_theme.dart';
import 'package:chitchat/routes/app_router.dart';
import 'package:chitchat/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:chitchat/viewmodels/auth_view_model.dart';
import 'package:chitchat/services/chat_service.dart';
import 'package:chitchat/services/storage_service.dart';
import 'package:chitchat/services/location_service.dart';

// TODO: Replace with your Firebase configuration
import 'firebase_options.dart';

// Main entry point for the ChitChat application
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>(
          create: (_) => AuthService(),
        ),
        Provider<ChatService>(
          create: (_) => ChatService(),
        ),
        Provider<StorageService>(
          create: (_) => StorageService(),
        ),
        Provider<LocationService>(
          create: (_) => LocationService(),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (context) => AuthViewModel(
            Provider.of<AuthService>(context, listen: false),
          ),
        ),
      ],
      child: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // Show loading while waiting for auth state
          if (snapshot.connectionState == ConnectionState.waiting) {
    return MaterialApp(
              title: 'ChitChat',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: ThemeMode.system,
              debugShowCheckedModeBanner: false,
              home: const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            );
          }
          
          final bool isLoggedIn = snapshot.hasData;
          
          return MaterialApp.router(
            title: 'ChitChat',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system,
            debugShowCheckedModeBanner: false,
            routerConfig: AppRouter.router(isLoggedIn: isLoggedIn),
          );
        },
      ),
    );
  }
}

/*
FIREBASE SETUP INSTRUCTIONS:

1. Create a new Firebase project at https://console.firebase.google.com/
2. Add an Android app:
   - Package name: com.kinan.chitchat
   - Register app and download google-services.json
   - Place google-services.json in android/app/ directory

3. Add an iOS app:
   - Bundle ID: com.kinan.chitchat
   - Register app and download GoogleService-Info.plist
   - Place GoogleService-Info.plist in ios/Runner/ directory

4. Generate Firebase options file:
   - Run: flutterfire configure
   - This will create firebase_options.dart automatically

5. Enable Authentication:
   - Go to Firebase Console > Authentication
   - Enable Email/Password authentication

6. Set up Cloud Firestore:
   - Go to Firebase Console > Firestore Database
   - Create database in test mode
   - Set up security rules (see below)

7. Set up Storage:
   - Go to Firebase Console > Storage
   - Initialize storage
   - Set up security rules (see below)

SECURITY RULES EXAMPLES:

// Firestore Rules
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow authenticated users to read/write their own data
    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Allow chat participants to read/write to chats
    match /chats/{chatId} {
      allow read, write: if request.auth != null && 
        request.auth.uid in resource.data.participants;
    }
    
    // Allow chat participants to read/write messages
    match /chats/{chatId}/messages/{messageId} {
      allow read, write: if request.auth != null && 
        request.auth.uid in get(/databases/$(database)/documents/chats/$(chatId)).data.participants;
    }
  }
}

// Storage Rules
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Allow authenticated users to upload profile images
    match /profile_images/{userId}/{allPaths=**} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Allow chat participants to read/write chat images
    match /chat_images/{chatId}/{allPaths=**} {
      allow read, write: if request.auth != null && 
        request.auth.uid in get(/databases/$(database)/documents/chats/$(chatId)).data.participants;
    }
  }
}
*/
