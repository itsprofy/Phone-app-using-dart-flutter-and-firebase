# ChitChat - Cross-Platform Messaging App

A cross-platform messaging app built with Flutter and Firebase, featuring real-time messaging, image sharing, and location sharing capabilities.

## Features

- **User Authentication**: Register, login, and password recovery
- **Real-time Messaging**: Instant messaging using Firebase Cloud Firestore
- **Image Sharing**: Camera and gallery integration
- **Location Sharing**: GPS-based location sharing with maps integration
- **User Profiles**: Update profile picture and display name
- **Cross-Platform**: Works on both iOS and Android

## Project Structure

This project follows the MVVM (Model-View-ViewModel) architecture:

- **Models**: Data models for users, messages, and chats
- **Views**: UI screens and components
- **ViewModels**: Business logic and state management
- **Services**: API and service layer for Firebase interactions

## Getting Started

### Prerequisites

- Flutter SDK (3.3.0 or higher)
- Dart SDK (2.19.0 or higher)
- A Firebase project

### Setup Instructions

1. Clone the repository:

   ```bash
   git clone https://github.com/yourusername/chitchat.git
   cd chitchat
   ```

2. Install dependencies:

   ```bash
   flutter pub get
   ```

3. Firebase setup:

   - Create a new Firebase project at [Firebase Console](https://console.firebase.google.com/)
   - Add Android and iOS apps to your Firebase project
   - Download the configuration files:
     - For Android: Place `google-services.json` in `android/app/`
     - For iOS: Place `GoogleService-Info.plist` in `ios/Runner/`
   - Run the FlutterFire CLI to generate the Firebase options file:
     ```bash
     dart pub global activate flutterfire_cli
     flutterfire configure
     ```

4. Enable required Firebase services:

   - Firebase Authentication (Email/Password)
   - Cloud Firestore
   - Firebase Storage

5. Run the app:
   ```bash
   flutter run
   ```

## Testing

Run the tests with:

```bash
flutter test
```

### Test Coverage

The project includes:

- Unit tests for authentication validation
- Widget tests for message rendering

## Dependencies

- **firebase_core**, **firebase_auth**, **cloud_firestore**, **firebase_storage**: Firebase integration
- **provider**: State management
- **go_router**: Navigation
- **image_picker**: Camera and gallery access
- **google_maps_flutter**, **geolocator**: Location services
- **cached_network_image**: Image caching
- **shared_preferences**: Local storage
- **intl**: Internationalization and formatting
- **uuid**: Unique ID generation

## License

This project is licensed under the MIT License - see the LICENSE file for details.
