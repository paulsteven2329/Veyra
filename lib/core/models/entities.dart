// Local domain values. Dates are serialized in UTC.
enum MessageStatus { queued, sending, sent, delivered, read, failed }

enum MessageType { text, image, document, voice }

enum ConversationType { personal, group }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.picture,
    this.bio = '',
  });
  final String id;
  final String name;
  final String username;
  final String picture;
  final String bio;
  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    username: j['username'] as String,
    picture: j['picture'] as String,
    bio: j['bio'] as String? ?? '',
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'username': username,
    'picture': picture,
    'bio': bio,
  };
  UserProfile copyWith({
    String? id,
    String? name,
    String? username,
    String? picture,
    String? bio,
  }) => UserProfile(
    id: id ?? this.id,
    name: name ?? this.name,
    username: username ?? this.username,
    picture: picture ?? this.picture,
    bio: bio ?? this.bio,
  );
}

class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.detail,
    required this.color,
  });
  final String id;
  final String name;
  final String detail;
  final int color;
  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
    id: j['id'] as String,
    name: j['name'] as String,
    detail: j['detail'] as String,
    color: j['color'] as int,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'detail': detail,
    'color': color,
  };
  Contact copyWith({String? id, String? name, String? detail, int? color}) =>
      Contact(
        id: id ?? this.id,
        name: name ?? this.name,
        detail: detail ?? this.detail,
        color: color ?? this.color,
      );
}

class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.name,
    required this.members,
    required this.type,
    required this.pinned,
    required this.archived,
    required this.muted,
    required this.unread,
    required this.color,
    required this.updated,
    required this.preview,
  });
  final String id;
  final String name;
  final List<String> members;
  final ConversationType type;
  final bool pinned;
  final bool archived;
  final bool muted;
  final int unread;
  final int color;
  final DateTime updated;
  final String preview;
  factory ChatRoom.fromJson(Map<String, dynamic> j) => ChatRoom(
    id: j['id'] as String,
    name: j['name'] as String,
    members: List<String>.unmodifiable(j['members'] as List),
    type: ConversationType.values.byName(j['type'] as String),
    pinned: j['pinned'] as bool,
    archived: j['archived'] as bool,
    muted: j['muted'] as bool,
    unread: j['unread'] as int,
    color: j['color'] as int,
    updated: DateTime.parse(j['updated'] as String).toUtc(),
    preview: j['preview'] as String,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'members': members,
    'type': type.name,
    'pinned': pinned,
    'archived': archived,
    'muted': muted,
    'unread': unread,
    'color': color,
    'updated': updated.toUtc().toIso8601String(),
    'preview': preview,
  };
  ChatRoom copyWith({
    String? id,
    String? name,
    List<String>? members,
    ConversationType? type,
    bool? pinned,
    bool? archived,
    bool? muted,
    int? unread,
    int? color,
    DateTime? updated,
    String? preview,
  }) => ChatRoom(
    id: id ?? this.id,
    name: name ?? this.name,
    members: members ?? this.members,
    type: type ?? this.type,
    pinned: pinned ?? this.pinned,
    archived: archived ?? this.archived,
    muted: muted ?? this.muted,
    unread: unread ?? this.unread,
    color: color ?? this.color,
    updated: updated ?? this.updated,
    preview: preview ?? this.preview,
  );
}

class MessageAttachment {
  const MessageAttachment({
    required this.id,
    required this.name,
    required this.path,
    required this.kind,
  });
  final String id;
  final String name;
  final String path;
  final String kind;
  factory MessageAttachment.fromJson(Map<String, dynamic> j) =>
      MessageAttachment(
        id: j['id'] as String,
        name: j['name'] as String,
        path: j['path'] as String,
        kind: j['kind'] as String,
      );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'kind': kind,
  };
  MessageAttachment copyWith({
    String? id,
    String? name,
    String? path,
    String? kind,
  }) => MessageAttachment(
    id: id ?? this.id,
    name: name ?? this.name,
    path: path ?? this.path,
    kind: kind ?? this.kind,
  );
}

class MessageReaction {
  const MessageReaction({required this.emoji, required this.author});
  final String emoji;
  final String author;
  factory MessageReaction.fromJson(Map<String, dynamic> j) => MessageReaction(
    emoji: j['emoji'] as String,
    author: j['author'] as String,
  );
  Map<String, dynamic> toJson() => {'emoji': emoji, 'author': author};
  MessageReaction copyWith({String? emoji, String? author}) => MessageReaction(
    emoji: emoji ?? this.emoji,
    author: author ?? this.author,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.author,
    required this.body,
    required this.created,
    required this.status,
    required this.type,
    required this.reply,
    required this.attachment,
    required this.reactions,
    required this.edited,
  });
  final String id;
  final String roomId;
  final String author;
  final String body;
  final DateTime created;
  final MessageStatus status;
  final MessageType type;
  final String reply;
  final MessageAttachment? attachment;
  final List<MessageReaction> reactions;
  final bool edited;
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    roomId: j['roomId'] as String,
    author: j['author'] as String,
    body: j['body'] as String,
    created: DateTime.parse(j['created'] as String).toUtc(),
    status: MessageStatus.values.byName(j['status'] as String),
    type: MessageType.values.byName(j['type'] as String),
    reply: j['reply'] as String,
    attachment: j['attachment'] == null
        ? null
        : MessageAttachment.fromJson(j['attachment'] as Map<String, dynamic>),
    reactions: List.unmodifiable(
      (j['reactions'] as List).map(
        (e) => MessageReaction.fromJson(e as Map<String, dynamic>),
      ),
    ),
    edited: j['edited'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'roomId': roomId,
    'author': author,
    'body': body,
    'created': created.toUtc().toIso8601String(),
    'status': status.name,
    'type': type.name,
    'reply': reply,
    'attachment': attachment?.toJson(),
    'reactions': reactions.map((e) => e.toJson()).toList(),
    'edited': edited,
  };
  ChatMessage copyWith({
    String? id,
    String? roomId,
    String? author,
    String? body,
    DateTime? created,
    MessageStatus? status,
    MessageType? type,
    String? reply,
    MessageAttachment? attachment,
    List<MessageReaction>? reactions,
    bool? edited,
  }) => ChatMessage(
    id: id ?? this.id,
    roomId: roomId ?? this.roomId,
    author: author ?? this.author,
    body: body ?? this.body,
    created: created ?? this.created,
    status: status ?? this.status,
    type: type ?? this.type,
    reply: reply ?? this.reply,
    attachment: attachment ?? this.attachment,
    reactions: reactions ?? this.reactions,
    edited: edited ?? this.edited,
  );
}

class AppSettings {
  const AppSettings({
    required this.appearance,
    this.accent = 'Emerald',
    required this.textScale,
    required this.receipts,
    required this.lastSeen,
    required this.notifications,
    required this.previews,
    required this.failSend,
  });
  final String appearance, accent;
  final double textScale;
  final bool receipts;
  final bool lastSeen;
  final bool notifications;
  final bool previews;
  final bool failSend;
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    appearance: j['appearance'] as String,
    accent: switch (j['accent']) {
      'Sage' => 'Sage',
      'Forest' || 'Plum' => 'Forest',
      _ => 'Emerald',
    },
    textScale: j['textScale'] as double,
    receipts: j['receipts'] as bool,
    lastSeen: j['lastSeen'] as bool,
    notifications: j['notifications'] as bool,
    previews: j['previews'] as bool,
    failSend: j['failSend'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'appearance': appearance,
    'accent': accent,
    'textScale': textScale,
    'receipts': receipts,
    'lastSeen': lastSeen,
    'notifications': notifications,
    'previews': previews,
    'failSend': failSend,
  };
  AppSettings copyWith({
    String? appearance,
    String? accent,
    double? textScale,
    bool? receipts,
    bool? lastSeen,
    bool? notifications,
    bool? previews,
    bool? failSend,
  }) => AppSettings(
    appearance: appearance ?? this.appearance,
    accent: accent ?? this.accent,
    textScale: textScale ?? this.textScale,
    receipts: receipts ?? this.receipts,
    lastSeen: lastSeen ?? this.lastSeen,
    notifications: notifications ?? this.notifications,
    previews: previews ?? this.previews,
    failSend: failSend ?? this.failSend,
  );
}
