import 'package:flutter_test/flutter_test.dart';
import 'package:chitchat/viewmodels/auth_view_model.dart';
import 'package:chitchat/services/auth_service.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

@GenerateMocks([AuthService])
import 'auth_validation_test.mocks.dart';

void main() {
  late MockAuthService mockAuthService;
  late AuthViewModel authViewModel;

  setUp(() {
    mockAuthService = MockAuthService();
    authViewModel = AuthViewModel(mockAuthService);
  });

  group('Authentication ViewModel Tests', () {
    test('Login should return false with empty email', () async {
      // Arrange
      // No need to arrange the mock for this test since we're validating
      // the input before making any service calls

      // Act
      final result = await authViewModel.login(
        email: '',
        password: 'password123',
      );

      // Assert
      expect(result, false);
      expect(authViewModel.errorMessage, isNotNull);
      verify(mockAuthService.signInWithEmailAndPassword('', 'password123')).called(1);
    });

    test('Login should return false with empty password', () async {
      // Arrange
      when(mockAuthService.signInWithEmailAndPassword('test@example.com', ''))
          .thenThrow(Exception('Password cannot be empty'));

      // Act
      final result = await authViewModel.login(
        email: 'test@example.com',
        password: '',
      );

      // Assert
      expect(result, false);
      expect(authViewModel.errorMessage, isNotNull);
      verify(mockAuthService.signInWithEmailAndPassword('test@example.com', '')).called(1);
    });

    test('Register should return false with invalid data', () async {
      // Arrange
      when(mockAuthService.registerWithEmailAndPassword('invalid', 'weak', ''))
          .thenThrow(Exception('Invalid registration data'));

      // Act
      final result = await authViewModel.register(
        email: 'invalid',
        password: 'weak',
        displayName: '',
      );

      // Assert
      expect(result, false);
      expect(authViewModel.errorMessage, isNotNull);
      verify(mockAuthService.registerWithEmailAndPassword('invalid', 'weak', ''))
          .called(1);
    });

    test('Reset password should handle errors properly', () async {
      // Arrange
      when(mockAuthService.resetPassword('nonexistent@example.com'))
          .thenThrow(Exception('No user found with this email'));

      // Act
      final result = await authViewModel.resetPassword('nonexistent@example.com');

      // Assert
      expect(result, false);
      expect(authViewModel.errorMessage, contains('No user found'));
      verify(mockAuthService.resetPassword('nonexistent@example.com')).called(1);
    });
  });
} 