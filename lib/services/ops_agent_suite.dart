import '../models/analytics_event.dart';
import '../models/cloud_kitchen.dart';
import '../models/meal_request.dart';
import 'ingredient_master_service.dart';

enum AgentSeverity {
  critical('Critical'),
  warning('Action Needed'),
  opportunity('Opportunity');

  const AgentSeverity(this.label);

  final String label;
}

enum AgentDomain {
  allergenSafety('Allergen & Dietary QA Agent'),
  routingSla('Routing & SLA Watchdog Agent'),
  macroCopilot('Macro Swap Copilot Agent'),
  retentionGrowth('Retention & Growth Agent');

  const AgentDomain(this.label);

  final String label;
}

enum AgentActionType {
  none,
  nudgeKitchens,
  nudgeCustomerCheckout,
  sendWinBackNudge,
  alertAllergenConflict,
}

class AgentInsight {
  const AgentInsight({
    required this.id,
    required this.domain,
    required this.severity,
    required this.title,
    required this.detail,
    required this.recommendedAction,
    this.actionType = AgentActionType.none,
    this.requestId,
  });

  final String id;
  final AgentDomain domain;
  final AgentSeverity severity;
  final String title;
  final String detail;
  final String recommendedAction;
  final AgentActionType actionType;
  final String? requestId;
}

class KitchenScorecard {
  const KitchenScorecard({
    required this.kitchen,
    required this.quotesSent,
    required this.declinesSent,
    required this.ordersWon,
    required this.revenueGenerated,
    required this.bookedBoxes,
  });

  final CloudKitchen kitchen;
  final int quotesSent;
  final int declinesSent;
  final int ordersWon;
  final double revenueGenerated;
  final int bookedBoxes;

  double get winRate => quotesSent == 0 ? 0 : (ordersWon / quotesSent);
}

class MarketplaceMetrics {
  const MarketplaceMetrics({
    required this.totalRequests,
    required this.awaitingQuotesCount,
    required this.offersReadyCount,
    required this.paidOrdersCount,
    required this.declinedCount,
    required this.totalGmv,
    required this.platformFeeRevenue,
    required this.averageOrderValue,
    required this.totalBoxesOrdered,
    required this.quoteCoverageRate,
    required this.checkoutConversionRate,
    required this.declineReasonCounts,
    required this.kitchenScorecards,
    required this.repeatSavedOrdersCount,
  });

  final int totalRequests;
  final int awaitingQuotesCount;
  final int offersReadyCount;
  final int paidOrdersCount;
  final int declinedCount;
  final double totalGmv;
  final double platformFeeRevenue;
  final double averageOrderValue;
  final int totalBoxesOrdered;
  final double quoteCoverageRate;
  final double checkoutConversionRate;
  final Map<String, int> declineReasonCounts;
  final List<KitchenScorecard> kitchenScorecards;
  final int repeatSavedOrdersCount;
}

class OpsSuiteReport {
  const OpsSuiteReport({
    required this.insights,
    required this.metrics,
    required this.generatedAt,
  });

  final List<AgentInsight> insights;
  final MarketplaceMetrics metrics;
  final DateTime generatedAt;

  int get criticalCount =>
      insights.where((i) => i.severity == AgentSeverity.critical).length;
  int get warningCount =>
      insights.where((i) => i.severity == AgentSeverity.warning).length;
  int get attentionCount => criticalCount + warningCount;
}

/// Phase 1 Middle-Agent AI Operations & Analytics Engine.
///
/// Runs 4 specialized agents over live platform requests, partner kitchen
/// scorecards, and the 8,911-item Ingredient Master File. Designed with
/// structured outputs so a backend Gemini API agent can plug directly in.
class OpsAgentSuite {
  static const Map<String, List<String>> _allergenKeywords = {
    'tree nut': [
      'cashew',
      'almond',
      'walnut',
      'pecan',
      'pistachio',
      'hazelnut',
      'macadamia',
      'pesto',
    ],
    'peanut': ['peanut', 'satay'],
    'shellfish': ['shrimp', 'prawn', 'crab', 'lobster', 'scallop', 'mussel'],
    'dairy': [
      'yogurt',
      'cheese',
      'butter',
      'cream',
      'milk',
      'tzatziki',
      'feta',
      'halloumi',
      'ranch',
      'caesar',
    ],
    'gluten': [
      'wheat',
      'pasta',
      'penne',
      'sourdough',
      'bread',
      'couscous',
      'soy sauce',
      'teriyaki',
    ],
    'sesame': ['sesame', 'tahini', 'hummus'],
    'egg': ['egg', 'mayo', 'mayonnaise', 'aioli'],
  };

  static OpsSuiteReport evaluate({
    required List<MealRequest> requests,
    required List<CloudKitchen> kitchens,
    required IngredientMasterService ingredientMaster,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final insights = <AgentInsight>[];

    // 1. Allergen & Dietary Safety Agent
    for (final req in requests) {
      final allergenLower = req.allergies.toLowerCase();
      if (allergenLower.trim().isNotEmpty) {
        for (final entry in _allergenKeywords.entries) {
          if (!allergenLower.contains(entry.key)) continue;
          final hits = <String>[];
          for (final item in req.items) {
            final blob = '${item.name} ${item.prepNote}'.toLowerCase();
            if (entry.value.any(blob.contains)) {
              hits.add(item.name);
            }
          }
          if (hits.isNotEmpty) {
            insights.add(
              AgentInsight(
                id: 'qa_${req.id}_${entry.key}',
                domain: AgentDomain.allergenSafety,
                severity: AgentSeverity.critical,
                title: 'Allergen Conflict on "${req.title}"',
                detail:
                    'Customer declared "${req.allergies}" but requested ${hits.join(', ')}. Flag before kitchen prep or suggest a safe swap.',
                recommendedAction: 'Alert Customer & Kitchen',
                actionType: AgentActionType.alertAllergenConflict,
                requestId: req.id,
              ),
            );
          }
        }
      }
    }

    // 2. Routing & SLA Watchdog Agent
    for (final req in requests) {
      if (req.status == MealRequestStatus.pending) {
        final ageMins = currentTime.difference(req.createdAt).inMinutes;
        final matched = kitchens
            .where((k) => k.matchesDietaryTags(req.dietaryTags))
            .toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final topKitchenNames = matched.take(2).map((k) => k.name).join(' & ');

        if (ageMins >= 30) {
          insights.add(
            AgentInsight(
              id: 'sla_${req.id}',
              domain: AgentDomain.routingSla,
              severity: AgentSeverity.warning,
              title: 'Unquoted Request SLA Breach (${ageMins}m)',
              detail:
                  '"${req.title}" (${req.mealCount} boxes) has waited ${ageMins}m with 0 quotes. Best certified match: ${topKitchenNames.isEmpty ? 'All partner kitchens' : topKitchenNames}.',
              recommendedAction: 'Nudge Matched Kitchens',
              actionType: AgentActionType.nudgeKitchens,
              requestId: req.id,
            ),
          );
        }
      } else if (req.status == MealRequestStatus.offersReceived) {
        final lowestQuote = req.activeQuotes
            .map((o) => o.quotedPrice ?? double.infinity)
            .reduce((a, b) => a < b ? a : b);
        insights.add(
          AgentInsight(
            id: 'checkout_${req.id}',
            domain: AgentDomain.routingSla,
            severity: AgentSeverity.opportunity,
            title:
                '${req.activeQuotes.length} Quotes Ready for "${req.title}"',
            detail:
                'Best quote is AED ${lowestQuote.toStringAsFixed(2)} for ${req.mealCount} boxes. Remind ${req.customerName} to lock in their delivery slot.',
            recommendedAction: 'Nudge Customer to Checkout',
            actionType: AgentActionType.nudgeCustomerCheckout,
            requestId: req.id,
          ),
        );
      }
    }

    // 3. Macro Swap Copilot & 4. Retention Agent
    for (final req in requests) {
      if (req.status == MealRequestStatus.declined) {
        final altFoods = ingredientMaster.search(
          req.dietaryTags.contains(DietaryTag.vegan) ? 'quinoa' : 'sea bass',
          limit: 2,
        );
        final swapHint = altFoods.isNotEmpty
            ? 'Suggested safe swap from Master DB: ${altFoods.map((e) => e.name).join(' or ')}.'
            : 'Suggest an alternative meal template.';
        insights.add(
          AgentInsight(
            id: 'retain_${req.id}',
            domain: AgentDomain.retentionGrowth,
            severity: AgentSeverity.warning,
            title: 'Churn Risk: Declined Request for ${req.customerName}',
            detail:
                '"${req.title}" was declined (${req.primaryDecision?.declineReason ?? 'capacity/allergen'}). $swapHint',
            recommendedAction: 'Send Win-Back Suggestion',
            actionType: AgentActionType.sendWinBackNudge,
            requestId: req.id,
          ),
        );
      } else if (!req.isWithinMacroTarget && req.status.isAwaitingDecision) {
        final delta =
            (req.perMealMacros.calories - (req.targetMacros?.calories ?? 0))
                .round();
        insights.add(
          AgentInsight(
            id: 'macro_${req.id}',
            domain: AgentDomain.macroCopilot,
            severity: AgentSeverity.opportunity,
            title: 'Macro Variance (${delta > 0 ? '+' : ''}$delta kcal)',
            detail:
                '"${req.title}" differs by >10% from target calories. Recommend the customer tap Auto-Balance or let kitchens send a macro-tuned Counter-Offer.',
            recommendedAction: 'Inspect Meal Plan',
            actionType: AgentActionType.none,
            requestId: req.id,
          ),
        );
      }
    }

    // Sort Critical -> Warning -> Opportunity
    insights.sort((a, b) => a.severity.index.compareTo(b.severity.index));

    final metrics = _computeMetrics(requests: requests, kitchens: kitchens);
    return OpsSuiteReport(
      insights: insights,
      metrics: metrics,
      generatedAt: currentTime,
    );
  }

  static MarketplaceMetrics _computeMetrics({
    required List<MealRequest> requests,
    required List<CloudKitchen> kitchens,
  }) {
    final total = requests.length;
    int awaitingQuotes = 0;
    int offersReady = 0;
    int paidCount = 0;
    int declinedCount = 0;
    int quotedRequests = 0;
    int totalBoxes = 0;
    int savedCount = 0;
    double gmv = 0;
    double feeRevenue = 0;
    final declineReasons = <String, int>{};

    for (final req in requests) {
      totalBoxes += req.mealCount;
      if (req.isFavorite) savedCount += 1;

      if (req.activeQuotes.isNotEmpty || req.acceptedOffer != null) {
        quotedRequests += 1;
      }

      if (req.status == MealRequestStatus.pending) {
        awaitingQuotes += 1;
      } else if (req.status == MealRequestStatus.offersReceived) {
        offersReady += 1;
      } else if (req.status == MealRequestStatus.declined) {
        declinedCount += 1;
        final reason = req.primaryDecision?.declineReason ?? 'Other';
        declineReasons[reason] = (declineReasons[reason] ?? 0) + 1;
      } else {
        paidCount += 1;
        if (req.paymentReceipt != null) {
          gmv += req.paymentReceipt!.totalPaid;
          feeRevenue += req.paymentReceipt!.serviceFee;
        } else if (req.acceptedOffer?.quotedPrice != null) {
          gmv += req.acceptedOffer!.quotedPrice!;
          feeRevenue += req.acceptedOffer!.quotedPrice! * 0.05;
        }
      }
    }

    final scorecards = kitchens.map((k) {
      int quotes = 0;
      int declines = 0;
      int won = 0;
      double rev = 0;
      int booked = 0;
      for (final req in requests) {
        for (final offer in req.offers) {
          if (offer.kitchenId != k.id) continue;
          if (offer.isActionableQuote) {
            quotes += 1;
          } else if (offer.type == KitchenOfferType.decline) {
            declines += 1;
          }
        }
        if (req.acceptedOffer?.kitchenId == k.id) {
          won += 1;
          rev += req.acceptedOffer?.quotedPrice ?? 0;
          if (req.status.isActiveFulfillment) {
            booked += req.mealCount;
          }
        }
      }
      return KitchenScorecard(
        kitchen: k,
        quotesSent: quotes,
        declinesSent: declines,
        ordersWon: won,
        revenueGenerated: rev,
        bookedBoxes: booked,
      );
    }).toList()
      ..sort((a, b) {
        final wonDiff = b.ordersWon.compareTo(a.ordersWon);
        if (wonDiff != 0) return wonDiff;
        return b.quotesSent.compareTo(a.quotesSent);
      });

    return MarketplaceMetrics(
      totalRequests: total,
      awaitingQuotesCount: awaitingQuotes,
      offersReadyCount: offersReady,
      paidOrdersCount: paidCount,
      declinedCount: declinedCount,
      totalGmv: gmv,
      platformFeeRevenue: feeRevenue,
      averageOrderValue: paidCount == 0 ? 0 : gmv / paidCount,
      totalBoxesOrdered: totalBoxes,
      quoteCoverageRate: total == 0 ? 0 : quotedRequests / total,
      checkoutConversionRate:
          quotedRequests == 0 ? 0 : paidCount / quotedRequests,
      declineReasonCounts: declineReasons,
      kitchenScorecards: scorecards,
      repeatSavedOrdersCount: savedCount,
    );
  }

  /// Natural-language Ops Q&A grounded in live telemetry and agent findings.
  static String answerQuestion({
    required String question,
    required OpsSuiteReport report,
    required List<AnalyticsEvent> events,
  }) {
    final q = question.trim().toLowerCase();
    final m = report.metrics;

    if (q.contains('revenue') || q.contains('gmv') || q.contains('money')) {
      return 'Live GMV is AED ${m.totalGmv.toStringAsFixed(2)} across ${m.paidOrdersCount} paid order(s), '
          'generating AED ${m.platformFeeRevenue.toStringAsFixed(2)} in 5% middle-agent platform fees '
          '(avg order value: AED ${m.averageOrderValue.toStringAsFixed(2)}).';
    }
    if (q.contains('decline') || q.contains('reject') || q.contains('why')) {
      if (m.declineReasonCounts.isEmpty) {
        return 'Great news — there are currently 0 declined requests on the platform.';
      }
      final top = m.declineReasonCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final summary =
          top.map((e) => '${e.key} (${e.value})').join('; ');
      return '${m.declinedCount} request(s) declined so far. Top drivers: $summary. '
          'Tip: encourage kitchens to send a Counter-Offer instead of a hard decline to save conversion.';
    }
    if (q.contains('allergen') || q.contains('safety') || q.contains('risk')) {
      final qa = report.insights
          .where((i) => i.domain == AgentDomain.allergenSafety)
          .toList();
      if (qa.isEmpty) {
        return 'Allergen QA Agent scanned all ${m.totalRequests} requests — 0 active allergen conflicts detected.';
      }
      return 'Allergen QA Agent detected ${qa.length} conflict(s): '
          '${qa.map((e) => '${e.title} — ${e.detail}').join(' | ')}';
    }
    if (q.contains('kitchen') || q.contains('partner') || q.contains('best')) {
      final leader = m.kitchenScorecards.first;
      return 'Top partner kitchen: ${leader.kitchen.name} (★ ${leader.kitchen.rating.toStringAsFixed(1)}) '
          'with ${leader.quotesSent} quote(s), ${leader.ordersWon} confirmed order(s), '
          'and AED ${leader.revenueGenerated.toStringAsFixed(2)} booked.';
    }
    if (q.contains('sla') || q.contains('pending') || q.contains('delay')) {
      return '${m.awaitingQuotesCount} request(s) are currently awaiting their first kitchen quote, '
          'and ${m.offersReadyCount} have active quotes awaiting customer checkout. '
          'Quote coverage rate is ${(m.quoteCoverageRate * 100).round()}%.';
    }

    return 'Ops Briefing: ${m.totalRequests} total meal plans (${m.totalBoxesOrdered} boxes), '
        '${(m.quoteCoverageRate * 100).round()}% quote coverage, '
        'AED ${m.totalGmv.toStringAsFixed(2)} paid GMV (AED ${m.platformFeeRevenue.toStringAsFixed(2)} platform fees), '
        '${report.attentionCount} agent alert(s) needing attention, and ${events.length} logged telemetry events.';
  }
}
