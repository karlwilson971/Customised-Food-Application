import 'package:material_ui/material_ui.dart';

import '../../config/cloud_config.dart';
import '../../models/analytics_event.dart';
import '../../services/ops_agent_suite.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/role_switcher_bar.dart';

/// Phase 1 + Phase 2 Middle-Agent AI Operations & Analytics Command Center
/// with live Gemini 2.5 Flash integration and Cloud Backend configuration.
class OpsAgentDashboardScreen extends StatefulWidget {
  const OpsAgentDashboardScreen({super.key});

  @override
  State<OpsAgentDashboardScreen> createState() =>
      _OpsAgentDashboardScreenState();
}

class _OpsAgentDashboardScreenState extends State<OpsAgentDashboardScreen> {
  int _tabIndex = 0;
  final _questionController = TextEditingController();
  String? _lastAnswer;
  String? _lastQuestion;
  String? _lastEngineLabel;
  bool _isAsking = false;

  static const List<String> _quickPrompts = [
    'GMV & platform fees?',
    'Why are kitchens declining?',
    'Any allergen risks?',
    'Best partner kitchen?',
    'SLA delays?',
  ];

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _askOpsAgent(MealPrepStore store, String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || _isAsking) return;
    setState(() {
      _isAsking = true;
      _lastQuestion = trimmed;
    });
    _questionController.clear();

    final answer = await store.askOpsAgent(trimmed);
    if (!mounted) return;
    setState(() {
      _isAsking = false;
      _lastAnswer = answer.text;
      _lastEngineLabel = answer.engineLabel;
    });
  }

  Future<void> _openCloudConfigSheet(MealPrepStore store) async {
    final current = store.cloudConfig;
    var provider = current.provider;
    final endpointCtrl = TextEditingController(text: current.endpointUrl);
    final backendKeyCtrl = TextEditingController(text: current.backendApiKey);
    final geminiKeyCtrl = TextEditingController(text: current.geminiApiKey);
    var geminiModel = current.geminiModel;

    final saved = await showModalBottomSheet<CloudRuntimeConfig>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Phase 2: Cloud Sync & Gemini AI Config',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Current sync: ${store.cloudSyncStatus}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<CloudBackendProvider>(
                    initialValue: provider,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Cloud Database Backend',
                    ),
                    items: CloudBackendProvider.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.label, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => provider = v);
                    },
                  ),
                  if (provider != CloudBackendProvider.localOnly) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: endpointCtrl,
                      decoration: InputDecoration(
                        labelText: provider == CloudBackendProvider.supabaseRest
                            ? 'Supabase Project URL'
                            : 'Firebase Project ID',
                        hintText: provider == CloudBackendProvider.supabaseRest
                            ? 'https://your-project.supabase.co'
                            : 'macroprep-prod',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: backendKeyCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: provider == CloudBackendProvider.supabaseRest
                            ? 'Supabase Anon / Service Key'
                            : 'Firebase Web API Key (optional)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 10),
                  TextField(
                    controller: geminiKeyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Gemini API Key (Phase 2 Live AI Agent)',
                      hintText: 'AIza...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: geminiModel,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Gemini Model',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'gemini-2.5-flash',
                        child: Text('gemini-2.5-flash (Fast Ops)'),
                      ),
                      DropdownMenuItem(
                        value: 'gemini-2.5-pro',
                        child: Text('gemini-2.5-pro (Deep Reasoning)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => geminiModel = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(
                        CloudRuntimeConfig(
                          provider: provider,
                          endpointUrl: endpointCtrl.text.trim(),
                          backendApiKey: backendKeyCtrl.text.trim(),
                          geminiApiKey: geminiKeyCtrl.text.trim(),
                          geminiModel: geminiModel,
                        ),
                      ),
                      icon: const Icon(Icons.cloud_done_outlined, size: 18),
                      label: const Text('Save & Connect Phase 2 Config'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    endpointCtrl.dispose();
    backendKeyCtrl.dispose();
    geminiKeyCtrl.dispose();

    if (saved != null && mounted) {
      await store.updateCloudConfig(saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved Phase 2 config (${saved.provider.label}${saved.hasGeminiKey ? ' + Gemini Live' : ''}).',
          ),
        ),
      );
    }
  }

  void _runAgentAction(MealPrepStore store, AgentInsight insight) {
    final result = store.executeAgentAction(insight);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final report = store.opsReport;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: const Text(
          'AI Ops',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Cloud & Gemini Config',
            visualDensity: VisualDensity.compact,
            onPressed: () => _openCloudConfigSheet(store),
            icon: Icon(
              store.cloudConfig.hasGeminiKey ||
                      store.cloudConfig.isCloudBackendEnabled
                  ? Icons.cloud_done_rounded
                  : Icons.tune_rounded,
              color: store.cloudConfig.hasGeminiKey
                  ? AppColors.accepted
                  : null,
            ),
          ),
          IconButton(
            tooltip: 'Sign Out',
            visualDensity: VisualDensity.compact,
            onPressed: store.signOut,
            icon: const Icon(Icons.logout_rounded, size: 20),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: Center(child: RoleSwitcherBar()),
          ),
        ],
      ),
      body: switch (_tabIndex) {
        0 => _buildAgentsTab(store, report),
        1 => _buildAnalyticsTab(report),
        _ => _buildEventLogTab(store),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy_rounded),
            label: 'AI Agents',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics_rounded),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.stream_outlined),
            selectedIcon: Icon(Icons.stream_rounded),
            label: 'Event Log',
          ),
        ],
      ),
    );
  }

  Widget _buildAgentsTab(MealPrepStore store, OpsSuiteReport report) {
    return ListView(
      key: const ValueKey('ops_agents_list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F766E).withAlpha(120),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 13,
                          color: Color(0xFF5EEAD4),
                        ),
                        SizedBox(width: 5),
                        Text(
                          '4 Middle-Agents Active',
                          style: TextStyle(
                            color: Color(0xFFCCFBF1),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${store.events.length} events',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Operations & Marketplace Copilot',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Monitors Allergen QA, Kitchen Quote SLAs, Macro Swaps & Customer Retention across every order.',
                style: TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _DarkStat(
                    label: 'Critical',
                    value: '${report.criticalCount}',
                    color: const Color(0xFFFB7185),
                  ),
                  const SizedBox(width: 8),
                  _DarkStat(
                    label: 'Action Needed',
                    value: '${report.warningCount}',
                    color: const Color(0xFFFBBF24),
                  ),
                  const SizedBox(width: 8),
                  _DarkStat(
                    label: 'Paid GMV',
                    value: AppFormatters.currency(report.metrics.totalGmv),
                    color: const Color(0xFF34D399),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Interactive Ops Agent Q&A Box
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 17,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Ask Ops Analytics Agent',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _questionController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (q) => _askOpsAgent(store, q),
                      decoration: const InputDecoration(
                        hintText: 'Ask about GMV, declines, SLAs, allergens...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _isAsking
                        ? null
                        : () => _askOpsAgent(store, _questionController.text),
                    child: _isAsking
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Ask'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickPrompts
                    .map(
                      (prompt) => ActionChip(
                        label: Text(
                          prompt,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _askOpsAgent(store, prompt),
                      ),
                    )
                    .toList(),
              ),
              if (_lastAnswer != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withAlpha(80)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_lastQuestion != null)
                        Text(
                          'Q: $_lastQuestion',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      if (_lastEngineLabel != null)
                        Text(
                          'Answered by $_lastEngineLabel',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        _lastAnswer!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'Live Agent Feed (${report.insights.length})',
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        if (report.insights.isEmpty)
          const SurfaceCard(
            padding: EdgeInsets.all(20),
            child: Text(
              'All systems green — no SLA breaches, allergen conflicts, or churn alerts right now.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final insight in report.insights) ...[
            _AgentInsightCard(
              insight: insight,
              onRunAction: insight.actionType != AgentActionType.none
                  ? () => _runAgentAction(store, insight)
                  : null,
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildAnalyticsTab(OpsSuiteReport report) {
    final m = report.metrics;
    return ListView(
      key: const ValueKey('ops_analytics_list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text(
          'Marketplace Unit Economics',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _MetricCard(
              label: 'Paid GMV',
              value: AppFormatters.currency(m.totalGmv),
              accent: AppColors.accepted,
            ),
            const SizedBox(width: 10),
            _MetricCard(
              label: 'Platform Fees (5%)',
              value: AppFormatters.currency(m.platformFeeRevenue),
              accent: AppColors.primary,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _MetricCard(
              label: 'Quote Coverage',
              value: '${(m.quoteCoverageRate * 100).round()}%',
              accent: AppColors.protein,
            ),
            const SizedBox(width: 10),
            _MetricCard(
              label: 'Checkout Conv.',
              value: '${(m.checkoutConversionRate * 100).round()}%',
              accent: AppColors.secondary,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Order Funnel & Saved Repeat Demand',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              _FunnelRow('Total Meal Requests', '${m.totalRequests}'),
              _FunnelRow('Awaiting First Quote', '${m.awaitingQuotesCount}'),
              _FunnelRow('Quotes Ready (Customer Review)', '${m.offersReadyCount}'),
              _FunnelRow('Confirmed & Paid Orders', '${m.paidOrdersCount}'),
              _FunnelRow('Declined Requests', '${m.declinedCount}'),
              _FunnelRow('Saved Customer Favorites', '${m.repeatSavedOrdersCount}'),
              _FunnelRow('Total Meal Boxes Requested', '${m.totalBoxesOrdered}'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Decline Reason Analytics',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              if (m.declineReasonCounts.isEmpty)
                const Text(
                  'No declined orders recorded yet.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                )
              else
                for (final entry in m.declineReasonCounts.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.key,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${entry.value}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.declined,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: m.declinedCount == 0
                                ? 0
                                : entry.value / m.declinedCount,
                            minHeight: 6,
                            backgroundColor: AppColors.declinedBg,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.declined,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Partner Kitchen Scorecards',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        for (final card in m.kitchenScorecards) ...[
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        card.kitchen.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '★ ${card.kitchen.rating.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${card.quotesSent} quotes • ${card.ordersWon} won • ${card.declinesSent} declines • ${AppFormatters.currency(card.revenueGenerated)} booked',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildEventLogTab(MealPrepStore store) {
    final events = store.events;
    return ListView(
      key: const ValueKey('ops_events_list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'Live Domain Event Stream (${events.length})',
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Structured telemetry captured for backend analytics & Phase 2 Gemini agents.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final event in events) ...[
          SurfaceCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _eventColor(event.type).withAlpha(24),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        event.type.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _eventColor(event.type),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppFormatters.relativeTime(event.timestamp),
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  event.summary,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Color _eventColor(AnalyticsEventType type) {
    return switch (type) {
      AnalyticsEventType.offerPaid => AppColors.accepted,
      AnalyticsEventType.requestDeclined => AppColors.declined,
      AnalyticsEventType.counterOfferSent => AppColors.secondary,
      AnalyticsEventType.agentActionTriggered => const Color(0xFF7C3AED),
      _ => AppColors.primary,
    };
  }
}

class _DarkStat extends StatelessWidget {
  const _DarkStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgentInsightCard extends StatelessWidget {
  const _AgentInsightCard({required this.insight, required this.onRunAction});

  final AgentInsight insight;
  final VoidCallback? onRunAction;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon) = switch (insight.severity) {
      AgentSeverity.critical => (
          AppColors.declined,
          AppColors.declinedBg,
          Icons.gpp_maybe_rounded,
        ),
      AgentSeverity.warning => (
          AppColors.pending,
          AppColors.pendingBg,
          Icons.bolt_rounded,
        ),
      AgentSeverity.opportunity => (
          AppColors.protein,
          const Color(0xFFDBEAFE),
          Icons.tips_and_updates_rounded,
        ),
    };

    return SurfaceCard(
      borderColor: fg.withAlpha(100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 13, color: fg),
                    const SizedBox(width: 4),
                    Text(
                      insight.severity.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  insight.domain.label,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            insight.title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            insight.detail,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          if (onRunAction != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: onRunAction,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(insight.recommendedAction),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: accent,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FunnelRow extends StatelessWidget {
  const _FunnelRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
