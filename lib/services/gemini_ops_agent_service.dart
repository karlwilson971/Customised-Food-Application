import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/cloud_config.dart';
import '../models/analytics_event.dart';
import '../models/meal_request.dart';
import 'ops_agent_suite.dart';

class GeminiOpsAnswer {
  const GeminiOpsAnswer({
    required this.text,
    required this.poweredByGemini,
    required this.engineLabel,
  });

  final String text;
  final bool poweredByGemini;
  final String engineLabel;
}

/// Phase 2 Gemini API Operations & Negotiation Copilot.
///
/// Calls Google's Gemini API (`gemini-2.5-flash`) with live telemetry context
/// whenever a Gemini API key is configured; otherwise falls back cleanly to
/// the local deterministic [OpsAgentSuite] engine.
class GeminiOpsAgentService {
  GeminiOpsAgentService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  Future<GeminiOpsAnswer> askOpsAgent({
    required String question,
    required OpsSuiteReport report,
    required List<MealRequest> requests,
    required List<AnalyticsEvent> events,
    required CloudRuntimeConfig config,
  }) async {
    if (!config.hasGeminiKey) {
      return GeminiOpsAnswer(
        text: OpsAgentSuite.answerQuestion(
          question: question,
          report: report,
          events: events,
        ),
        poweredByGemini: false,
        engineLabel: 'Local Ops Engine',
      );
    }

    try {
      final contextPayload = {
        'metrics': {
          'totalRequests': report.metrics.totalRequests,
          'awaitingQuotes': report.metrics.awaitingQuotesCount,
          'offersReady': report.metrics.offersReadyCount,
          'paidOrders': report.metrics.paidOrdersCount,
          'declined': report.metrics.declinedCount,
          'totalGmvUsd': report.metrics.totalGmv,
          'platformFeesUsd': report.metrics.platformFeeRevenue,
          'quoteCoveragePct': (report.metrics.quoteCoverageRate * 100).round(),
          'checkoutConversionPct':
              (report.metrics.checkoutConversionRate * 100).round(),
          'declineReasons': report.metrics.declineReasonCounts,
        },
        'activeNegotiations': requests
            .where((r) => r.status.isAwaitingDecision)
            .map(
              (r) => {
                'title': r.title,
                'status': r.status.label,
                'round': '${r.negotiationRound}/$kMaxNegotiationExchanges',
                'awaitingTurn': r.awaitingTurn.label,
                'secondsRemaining': r.remainingTurnTime().inSeconds,
                'allergies': r.allergies,
              },
            )
            .toList(),
        'agentAlerts': report.insights
            .map(
              (i) => {
                'agent': i.domain.label,
                'severity': i.severity.label,
                'title': i.title,
                'detail': i.detail,
              },
            )
            .toList(),
        'recentEvents': events
            .take(10)
            .map((e) => '${e.type.label}: ${e.summary}')
            .toList(),
      };

      final uri = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/${config.geminiModel}:generateContent',
        {'key': config.geminiApiKey.trim()},
      );

      final response = await _http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {
                    'text':
                        'You are MacroPrep AI Ops Copilot — an operations and analytics agent for a customisable meal-prep middle-agent marketplace connecting users and partner kitchens. Kitchens manage their own inventory and decide whether to accept, propose an alternative (max 3 back-and-forth rounds, 5-minute response timer per turn), or decline. Answer concisely in 2-4 grounded sentences using ONLY the live telemetry JSON provided.',
                  },
                ],
              },
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {
                      'text':
                          'LIVE TELEMETRY JSON:\n${jsonEncode(contextPayload)}\n\nOPS QUESTION: $question',
                    },
                  ],
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = decoded['candidates'] as List<dynamic>?;
        final parts =
            ((candidates?.first as Map<String, dynamic>?)?['content']
                as Map<String, dynamic>?)?['parts'] as List<dynamic>?;
        final text =
            ((parts?.first as Map<String, dynamic>?)?['text'] as String?)
                ?.trim();
        if (text != null && text.isNotEmpty) {
          return GeminiOpsAnswer(
            text: text,
            poweredByGemini: true,
            engineLabel: 'Gemini (${config.geminiModel})',
          );
        }
      }
    } catch (_) {
      // Fall back cleanly to local engine if network or API key fails.
    }

    return GeminiOpsAnswer(
      text: OpsAgentSuite.answerQuestion(
        question: question,
        report: report,
        events: events,
      ),
      poweredByGemini: false,
      engineLabel: 'Local Ops Engine (Gemini fallback)',
    );
  }
}
