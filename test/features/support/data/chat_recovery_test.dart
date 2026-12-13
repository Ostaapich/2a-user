import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/support/data/chat_provider.dart';
import 'package:twoalogisticcabineuser/src/features/payment_chat/data/payment_chat_provider.dart';
import '../../../helpers/mock_data.dart';

class _ChatApi extends ApiClient {
  Completer<Map<String, dynamic>>? history;
  late final poll = Completer<Map<String, dynamic>>();
  final edit = Completer<ChatMessage>();
  int polls = 0;
  int activityReads = 0;
  bool legacy = false;
  final queries = <Map<String, dynamic>>[];

  Map<String, dynamic> payload(List<int> ids, {bool hasMore = false}) => {
    'conversation': MockData.createMockConversation(id: 1).toJson(),
    'messages': ids
        .map(
          (id) =>
              MockData.createMockMessage(id: id, conversationId: 1).toJson(),
        )
        .toList(),
    if (!legacy) 'pagination': {'hasMore': hasMore},
  };

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path.endsWith('/activity')) {
      activityReads++;
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: <String, dynamic>{} as T,
      );
    }
    final query = queryParameters ?? {};
    queries.add(Map.of(query));
    final Map<String, dynamic> data;
    if (query.containsKey('afterMessageId')) {
      polls++;
      data = await poll.future;
    } else if (query.containsKey('beforeMessageId')) {
      data = payload([1, 2, 3]); // boundary duplicate must not duplicate row 3
    } else {
      data = history == null
          ? payload([3, 4], hasMore: true)
          : await history!.future;
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: data as T,
    );
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final message = await edit.future;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'message': message.toJson()} as T,
    );
  }
}

class _ChatSocket extends WebSocketService {
  _ChatSocket() : super(serverUrl: 'http://127.0.0.1:1');

  final newMessages = StreamController<Map<String, dynamic>>.broadcast(
    sync: true,
  );
  final readEvents = StreamController<Map<String, dynamic>>.broadcast(
    sync: true,
  );
  final editEvents = StreamController<Map<String, dynamic>>.broadcast(
    sync: true,
  );

  @override
  Stream<Map<String, dynamic>> get messages => newMessages.stream;

  @override
  Stream<Map<String, dynamic>> get messagesRead => readEvents.stream;

  @override
  Stream<Map<String, dynamic>> get messageEdited => editEvents.stream;

  @override
  void dispose() {
    unawaited(newMessages.close());
    unawaited(readEvents.close());
    unawaited(editEvents.close());
    super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final payment in [false, true]) {
    group(payment ? 'payment chat recovery' : 'support chat recovery', () {
      late _ChatApi api;
      late ProviderContainer container;
      late _ChatSocket socket;
      late dynamic controller;
      var disposed = false;
      dynamic currentState() => payment
          ? container.read(paymentChatControllerProvider)
          : container.read(chatControllerProvider);
      setUp(() {
        disposed = false;
        api = _ChatApi();
        socket = _ChatSocket();
        container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            webSocketServiceProvider.overrideWithValue(socket),
          ],
        );
        controller = payment
            ? container.read(paymentChatControllerProvider.notifier)
            : container.read(chatControllerProvider.notifier);
        controller.setRealtimeActive(true);
      });
      tearDown(() {
        if (!disposed) container.dispose();
        socket.dispose();
      });

      testWidgets('reopening fetches one page, resuming recovers missed rows', (
        tester,
      ) async {
        await controller.loadConversation();
        await controller.loadOlderMessages();
        await tester.pump();
        controller.setRealtimeActive(false);
        api.queries.clear();
        api.activityReads = 0;

        controller.setRealtimeActive(true);
        await controller.loadConversation();
        await tester.pump();
        expect(api.queries, [
          {'limit': 50},
        ]);
        expect(api.activityReads, payment ? 0 : 1);
        expect(currentState().hasMoreHistory, isTrue);

        controller.setRealtimeActive(false);
        controller.setRealtimeActive(true);
        api.poll.complete(api.payload([4, 5]));
        await tester.pump();
        expect(api.polls, 1);
        expect((currentState().messages as List).map((m) => m.id), [4, 5]);
        controller.setRealtimeActive(false);
      });

      testWidgets('hiding immediately cancels the pending refresh', (
        tester,
      ) async {
        await controller.loadConversation();
        await tester.pump();
        controller.setRealtimeActive(false);
        controller.setRealtimeActive(true);
        controller.setRealtimeActive(false);
        await tester.pump();
        expect(api.polls, 0);
      });

      test(
        'repeated receipts only change newly unread client messages',
        () async {
          await controller.loadConversation();
          final original = currentState().messages as List<ChatMessage>;
          const receipt = {'conversationId': 1, 'readBy': 'support'};
          socket.readEvents.add(receipt);
          final read = currentState().messages as List<ChatMessage>;
          expect(original.first.isRead, isFalse);
          expect(read.every((message) => message.isRead), isTrue);
          socket.readEvents.add(receipt);
          expect(currentState().messages, same(read));
          socket.newMessages.add(MockData.createMockMessage(id: 5).toJson());
          expect(currentState().messages.last.isRead, isFalse);
          socket.readEvents.add(receipt);
          expect(currentState().messages.last.isRead, isTrue);
          expect(currentState().messages.first, same(read.first));
        },
      );

      test(
        'socket and overlapping poll keep unique rows and newest cursor',
        () async {
          await controller.loadConversation();
          final polling = controller.pollNewMessages() as Future<void>;
          final event = MockData.createMockMessage(id: 7).toJson();
          socket.newMessages.add(event);
          final received = currentState().messages;
          socket.newMessages.add(event);
          expect(currentState().messages, same(received));
          socket.newMessages.add(MockData.createMockMessage(id: 6).toJson());
          expect(currentState().lastMessageId, 7);
          api.poll.complete(api.payload([5, 5, 6]));
          await polling;
          expect((currentState().messages as List).map((m) => m.id), [
            3,
            4,
            5,
            6,
            7,
          ]);
          expect(currentState().lastMessageId, 7);
        },
      );

      testWidgets('already disconnected socket polls only while visible', (
        tester,
      ) async {
        await controller.loadConversation();
        await tester.pump(const Duration(seconds: 5));
        expect(api.polls, 1);
        controller.setRealtimeActive(false);
        api.poll.complete(api.payload([4, 5]));
        await tester.pump(const Duration(seconds: 15));
        expect(api.polls, 1);
        expect(currentState().lastMessageId, 4);
        controller.setRealtimeActive(true);
        await tester.pump();
        expect(api.polls, 2);
        expect(currentState().lastMessageId, 5);
        controller.setRealtimeActive(false);
      });

      test(
        'poll is single flight and ignores response after tab deactivation',
        () async {
          await controller.loadConversation();
          final first = controller.pollNewMessages() as Future<void>;
          await controller.pollNewMessages();
          expect(api.polls, 1);
          controller.setRealtimeActive(false);
          api.poll.complete(api.payload([5]));
          await first;
          expect((currentState().messages as List).map((m) => m.id), [3, 4]);
        },
      );

      test(
        'older page deduplicates boundary and keeps new-message cursor',
        () async {
          await controller.loadConversation();
          expect(currentState().hasMoreHistory, true);
          await controller.loadOlderMessages();
          expect((currentState().messages as List).map((m) => m.id), [
            1,
            2,
            3,
            4,
          ]);
          expect(currentState().lastMessageId, 4);
          expect(currentState().hasMoreHistory, false);
          expect(api.queries.last, {'limit': 50, 'beforeMessageId': 3});
        },
      );

      test('reconnect applies missed edits and deletions', () async {
        await controller.loadConversation();
        final refresh = controller.refreshVisibleHistory() as Future<void>;
        final data = api.payload([4, 5]);
        final rows = data['messages'] as List<Map<String, dynamic>>;
        rows.first = {...rows.first, 'content': 'Updated', 'isEdited': true};
        api.poll.complete(data);
        await refresh;
        final messages = currentState().messages as List<ChatMessage>;
        expect(messages.map((message) => message.id), [4, 5]);
        expect(messages.first.content, 'Updated');
        expect(messages.first.isEdited, isTrue);
        expect(currentState().lastMessageId, 5);
      });

      test(
        'late edit response preserves a newly received read receipt',
        () async {
          await controller.loadConversation();
          final before = (currentState().messages as List<ChatMessage>).first;
          expect(before.isRead, isFalse);
          final save = controller.editMessage(before, 'Edited') as Future<bool>;
          socket.readEvents.add({'conversationId': 1, 'readBy': 'support'});
          expect(
            (currentState().messages as List<ChatMessage>).first.isRead,
            isTrue,
          );
          api.edit.complete(before.copyWith(content: 'Edited', isEdited: true));
          expect(await save, isTrue);
          final after = (currentState().messages as List<ChatMessage>).first;
          expect(after.content, 'Edited');
          expect(after.isRead, isTrue);
        },
      );

      test('edit event preserves a newly received read receipt', () async {
        await controller.loadConversation();
        final before = (currentState().messages as List<ChatMessage>).first;
        socket.readEvents.add({'conversationId': 1, 'readBy': 'support'});
        socket.editEvents.add(
          before
              .copyWith(content: 'Edited on another device', isEdited: true)
              .toJson(),
        );
        final after = (currentState().messages as List<ChatMessage>).first;
        expect(after.content, 'Edited on another device');
        expect(after.isRead, isTrue);
      });

      test('reconnect keeps history when the network fails', () async {
        await controller.loadConversation();
        final refresh = controller.refreshVisibleHistory() as Future<void>;
        api.poll.completeError(
          DioException.connectionError(
            requestOptions: RequestOptions(path: '/client/chat'),
            reason: 'offline',
          ),
        );
        await refresh;
        expect((currentState().messages as List).map((m) => m.id), [3, 4]);
      });

      test('legacy backend full-history response remains readable', () async {
        api.legacy = true;
        await controller.loadConversation();
        expect((currentState().messages as List).length, 2);
        expect(currentState().hasMoreHistory, false);
      });

      test(
        'late initial failure after disposal does not access dead provider',
        () async {
          api.history = Completer<Map<String, dynamic>>();
          final loading = controller.loadConversation() as Future<void>;
          container.dispose();
          disposed = true;
          api.history!.completeError(Exception('offline'));
          await expectLater(loading, completes);
        },
      );

      test(
        'tab activation does not strand an in-flight initial load',
        () async {
          controller.setRealtimeActive(false);
          api.history = Completer<Map<String, dynamic>>();
          final loading = controller.loadConversation() as Future<void>;
          controller.setRealtimeActive(true);
          api.history!.complete(api.payload([3, 4], hasMore: true));
          await loading;
          expect(currentState().isLoading, false);
          expect((currentState().messages as List).length, 2);
        },
      );
    });
  }
}
