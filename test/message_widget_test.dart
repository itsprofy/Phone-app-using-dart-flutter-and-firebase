import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chitchat/models/message_model.dart';
import 'package:chitchat/viewmodels/chat_view_model.dart';
import 'package:chitchat/services/chat_service.dart';
import 'package:chitchat/services/storage_service.dart';
import 'package:chitchat/services/location_service.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

@GenerateMocks([ChatService, StorageService, LocationService])
import 'message_widget_test.mocks.dart';

// Create a simple message widget for testing
class MessageWidget extends StatelessWidget {
  final MessageModel message;
  final bool isMyMessage;

  const MessageWidget({
    super.key,
    required this.message,
    required this.isMyMessage,
  });

  @override
  Widget build(BuildContext context) {
    final messageTime = DateFormat('HH:mm').format(message.timestamp);
    
    return Align(
      alignment: isMyMessage ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isMyMessage ? Colors.indigoAccent.shade100 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Show sender name if not my message
            if (!isMyMessage)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  message.senderName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isMyMessage ? Colors.white70 : Colors.black54,
                  ),
                ),
              ),
              
            // Message content
            Text(
              message.content,
              style: TextStyle(
                color: isMyMessage ? Colors.white : Colors.black,
              ),
            ),
            
            // Message time
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  messageTime,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMyMessage ? Colors.white70 : Colors.black54,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  late MockChatService mockChatService;
  late MockStorageService mockStorageService;
  late MockLocationService mockLocationService;
  late ChatViewModel chatViewModel;

  setUp(() {
    mockChatService = MockChatService();
    mockStorageService = MockStorageService();
    mockLocationService = MockLocationService();
    chatViewModel = ChatViewModel(
      currentUserId: 'user1',
      chatService: mockChatService,
      storageService: mockStorageService,
      locationService: mockLocationService,
    );
  });

  testWidgets('Message widget renders correctly for my message', (WidgetTester tester) async {
    // Create test message from current user
    final myMessage = MessageModel(
      id: '123',
      senderId: 'user1',
      senderName: 'Test User',
      chatId: 'chat1',
      content: 'Hello world!',
      type: MessageType.text,
      timestamp: DateTime.now(),
    );

    // Build the widget
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangeNotifierProvider.value(
            value: chatViewModel,
            child: MessageWidget(
              message: myMessage,
              isMyMessage: true,
            ),
          ),
        ),
      ),
    );

    // Verify the message content is displayed
    expect(find.text('Hello world!'), findsOneWidget);
    
    // Verify the time is displayed
    expect(find.text(DateFormat('HH:mm').format(myMessage.timestamp)), findsOneWidget);
    
    // Verify sender name is not shown for my messages
    expect(find.text('Test User'), findsNothing);
    
    // Verify the message is aligned to the right
    final alignWidget = tester.widget<Align>(find.byType(Align));
    expect(alignWidget.alignment, Alignment.centerRight);
  });

  testWidgets('Message widget renders correctly for other user message', (WidgetTester tester) async {
    // Create test message from another user
    final otherMessage = MessageModel(
      id: '456',
      senderId: 'user2',
      senderName: 'Other User',
      chatId: 'chat1',
      content: 'Hi there!',
      type: MessageType.text,
      timestamp: DateTime.now(),
    );

    // Build the widget
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangeNotifierProvider.value(
            value: chatViewModel,
            child: MessageWidget(
              message: otherMessage,
              isMyMessage: false,
            ),
          ),
        ),
      ),
    );

    // Verify the message content is displayed
    expect(find.text('Hi there!'), findsOneWidget);
    
    // Verify the time is displayed
    expect(find.text(DateFormat('HH:mm').format(otherMessage.timestamp)), findsOneWidget);
    
    // Verify sender name is shown for other user messages
    expect(find.text('Other User'), findsOneWidget);
    
    // Verify the message is aligned to the left
    final alignWidget = tester.widget<Align>(find.byType(Align));
    expect(alignWidget.alignment, Alignment.centerLeft);
  });
} 