import 'package:veyra/core/models/entities.dart';

abstract interface class ChatRepository {
  Stream<List<ChatRoom>> watchRooms();
  Stream<List<ChatMessage>> watchMessages(String roomId, {int limit});
  Stream<List<Contact>> get contacts;
  Future<String> create(String name, List<Contact> members);
  Future<void> update(String id, ChatRoom Function(ChatRoom) change);
  Future<void> sendMessage(ChatMessage message);
  Future<void> deleteMessage(String messageId);
  Future<void> edit(ChatMessage message);
  Future<void> retry(ChatMessage message);
  Future<void> deleteRoom(String id);
}
