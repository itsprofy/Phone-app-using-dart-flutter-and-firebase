import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../views/auth/login_screen.dart';
import '../views/auth/register_screen.dart';
import '../views/chat/chat_list_screen.dart';
import '../views/chat/chat_room_screen.dart';
import '../views/profile/profile_screen.dart';
import '../views/camera/camera_screen.dart';
import '../views/location/location_screen.dart';

class AppRouter {
  // Routes
  static const String login = '/login';
  static const String register = '/register';
  static const String chatList = '/chats';
  static const String chatRoom = '/chats/:chatId';
  static const String profile = '/profile';
  static const String camera = '/camera';
  static const String location = '/location/:chatId';

  // Router configuration
  static GoRouter router({required bool isLoggedIn}) {
    return GoRouter(
      initialLocation: isLoggedIn ? chatList : login,
      routes: [
        // Auth routes
        GoRoute(
          path: login,
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: register,
          builder: (context, state) => const RegisterScreen(),
        ),

        // Main app routes
        GoRoute(
          path: chatList,
          builder: (context, state) => const ChatListScreen(),
        ),
        GoRoute(
          path: chatRoom,
          builder: (context, state) {
            final chatId = state.pathParameters['chatId']!;
            return ChatRoomScreen(chatId: chatId);
          },
        ),
        GoRoute(
          path: profile,
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: camera,
          builder: (context, state) => const CameraScreen(),
        ),
        GoRoute(
          path: location,
          builder: (context, state) {
            final chatId = state.pathParameters['chatId']!;
            final params = state.extra as Map<String, String>?;
            final location = params?['location'];
            final isView = params?['isView'] == 'true';

            return LocationScreen(
              chatId: chatId,
              locationString: location,
              isViewOnly: isView,
            );
          },
        ),
      ],
      redirect: (context, state) {
        // If user is not logged in and trying to access a protected route, redirect to login
        if (!isLoggedIn &&
            state.uri.path != login &&
            state.uri.path != register) {
          return login;
        }

        // If user is logged in and trying to access auth routes, redirect to chat list
        if (isLoggedIn &&
            (state.uri.path == login || state.uri.path == register)) {
          return chatList;
        }

        return null;
      },
    );
  }

  // Helper methods for navigation
  static void navigateToChatRoom(BuildContext context, String chatId) {
    context.go('/chats/$chatId');
  }

  static void navigateToLocation(
      BuildContext context,
      String chatId,
      {String? location, bool isView = false}
      ) {
    final params = <String, String>{};
    if (location != null) params['location'] = location;
    if (isView) params['isView'] = 'true';

    context.go('/location/$chatId', extra: params);
  }

  static void navigateToCamera(BuildContext context) {
    context.push('/camera');
  }
} 