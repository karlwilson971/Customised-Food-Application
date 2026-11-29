import 'package:flutter/foundation.dart';

import 'user_account.dart';

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientRole,
    required this.title,
    required this.body,
    required this.createdAt,
    this.requestId,
    this.isRead = false,
  });

  final String id;
  final AppRole recipientRole;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? requestId;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      recipientRole: recipientRole,
      title: title,
      body: body,
      createdAt: createdAt,
      requestId: requestId,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipientRole': recipientRole.name,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'requestId': requestId,
        'isRead': isRead,
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      recipientRole: AppRole.values.firstWhere(
        (r) => r.name == json['recipientRole'],
        orElse: () => AppRole.customer,
      ),
      title: json['title'] as String,
      body: json['body'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      requestId: json['requestId'] as String?,
      isRead: (json['isRead'] as bool?) ?? false,
    );
  }
}
