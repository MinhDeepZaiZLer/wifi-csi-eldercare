import 'package:equatable/equatable.dart';

class NotificationEntity extends Equatable {
  final String id;
  final String recipientUserId;
  final String? eventId;
  final String title;
  final String body;
  final String type;
  final String status; // UNREAD | READ
  final DateTime? createdAt;
  final DateTime? readAt;

  const NotificationEntity({
    required this.id,
    required this.recipientUserId,
    this.eventId,
    required this.title,
    required this.body,
    required this.type,
    required this.status,
    this.createdAt,
    this.readAt,
  });

  bool get isUnread => status == 'UNREAD';

  @override
  List<Object?> get props => [
        id,
        recipientUserId,
        eventId,
        title,
        body,
        type,
        status,
        createdAt,
        readAt,
      ];
}
