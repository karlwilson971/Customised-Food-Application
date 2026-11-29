import 'package:flutter/foundation.dart';

enum AnalyticsEventType {
  requestSubmitted('Request Submitted'),
  requestRevised('Request Revised'),
  requestReordered('1-Tap Reorder'),
  quoteSent('Kitchen Quote'),
  counterOfferSent('Counter-Offer'),
  requestDeclined('Request Declined'),
  offerPaid('Order Confirmed & Paid'),
  fulfillmentAdvanced('Fulfillment Update'),
  customerAlternativeSent('User Counter-Reply'),
  negotiationExpired('Order Closed (5m Timeout)'),
  agentActionTriggered('AI Agent Action');

  const AnalyticsEventType(this.label);

  final String label;
}

/// Structured domain telemetry event powering MacroPrep's AI Agent Suite & analytics.
@immutable
class AnalyticsEvent {
  const AnalyticsEvent({
    required this.id,
    required this.type,
    required this.timestamp,
    required this.summary,
    this.requestId,
    this.kitchenId,
    this.amount,
    this.metadata = const {},
  });

  final String id;
  final AnalyticsEventType type;
  final DateTime timestamp;
  final String summary;
  final String? requestId;
  final String? kitchenId;
  final double? amount;
  final Map<String, String> metadata;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'timestamp': timestamp.toIso8601String(),
        'summary': summary,
        'requestId': requestId,
        'kitchenId': kitchenId,
        'amount': amount,
        'metadata': metadata,
      };

  factory AnalyticsEvent.fromJson(Map<String, dynamic> json) {
    final rawMeta = (json['metadata'] as Map<String, dynamic>?) ?? const {};
    return AnalyticsEvent(
      id: json['id'] as String,
      type: AnalyticsEventType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => AnalyticsEventType.requestSubmitted,
      ),
      timestamp: DateTime.parse(json['timestamp'] as String),
      summary: json['summary'] as String,
      requestId: json['requestId'] as String?,
      kitchenId: json['kitchenId'] as String?,
      amount: (json['amount'] as num?)?.toDouble(),
      metadata: rawMeta.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}
