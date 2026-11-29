import 'package:material_ui/material_ui.dart';

import '../../models/food_item.dart';
import '../../models/macro_nutrients.dart';
import '../../services/nutrition_lookup_service.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/macro_summary_card.dart';

/// Opens a bottom sheet for picking an ingredient from the 8,900+ Ingredient Master File
/// OR searching live Open Food Facts / USDA nutrition databases by keyword or barcode.
Future<FoodItem?> showCatalogFoodPickerSheet(
  BuildContext context, {
  required String Function() generateId,
  FoodCategory? initialCategory,
}) {
  return showModalBottomSheet<FoodItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _CatalogFoodPickerSheet(
      generateId: generateId,
      initialCategory: initialCategory,
    ),
  );
}

class _CatalogFoodPickerSheet extends StatefulWidget {
  const _CatalogFoodPickerSheet({
    required this.generateId,
    this.initialCategory,
  });

  final String Function() generateId;
  final FoodCategory? initialCategory;

  @override
  State<_CatalogFoodPickerSheet> createState() =>
      _CatalogFoodPickerSheetState();
}

class _CatalogFoodPickerSheetState extends State<_CatalogFoodPickerSheet> {
  bool _liveLookupMode = false;
  String _query = '';
  FoodCategory? _selectedCategory;
  FoodTemplate? _configuringTemplate;
  double _portionGrams = 150;
  CondimentPlacement _condimentPlacement = CondimentPlacement.onTheSide;
  final TextEditingController _prepNoteController = TextEditingController();

  // Live Open Food Facts lookup state
  final TextEditingController _liveSearchController = TextEditingController();
  bool _isSearchingLive = false;
  NutritionSearchResult? _liveResult;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _prepNoteController.dispose();
    _liveSearchController.dispose();
    super.dispose();
  }

  List<FoodTemplate> _filteredTemplates(MealPrepStore store) {
    return store.ingredientMaster.search(
      _query,
      category: _selectedCategory,
      limit: 80,
    );
  }

  Future<void> _runLiveSearch() async {
    final query = _liveSearchController.text.trim();
    if (query.isEmpty) return;
    setState(() => _isSearchingLive = true);
    final store = MealPrepScope.read(context);
    final result = await store.nutritionLookup.search(query);
    if (!mounted) return;
    setState(() {
      _isSearchingLive = false;
      _liveResult = result;
    });
  }

  void _selectTemplate(FoodTemplate template) {
    setState(() {
      _configuringTemplate = template;
      _portionGrams = template.defaultPortionGrams;
      _condimentPlacement = template.isCondiment
          ? CondimentPlacement.onTheSide
          : CondimentPlacement.none;
      _prepNoteController.text = template.suggestedPrep;
    });
  }

  void _confirmSelection() {
    final tpl = _configuringTemplate;
    if (tpl == null) return;
    final item = tpl.toFoodItem(
      itemId: widget.generateId(),
      portionGrams: _portionGrams,
      prepNote: _prepNoteController.text.trim(),
      condimentPlacement:
          tpl.isCondiment ? _condimentPlacement : CondimentPlacement.none,
    );
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (context, scrollController) {
          if (_configuringTemplate != null) {
            return _buildPortionConfigurator(_configuringTemplate!);
          }
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ingredient Master & Live DB',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(
                        'Master (${store.ingredientMaster.items.length})',
                      ),
                      icon: const Icon(Icons.restaurant_menu_rounded, size: 16),
                    ),
                    const ButtonSegment(
                      value: true,
                      label: Text('Live DB / Barcode'),
                      icon: Icon(Icons.qr_code_scanner_rounded, size: 16),
                    ),
                  ],
                  selected: {_liveLookupMode},
                  onSelectionChanged: (values) =>
                      setState(() => _liveLookupMode = values.first),
                ),
              ),
              const SizedBox(height: 10),
              if (_liveLookupMode)
                Expanded(child: _buildLiveLookupBody(scrollController))
              else
                Expanded(child: _buildCatalogBody(store, scrollController)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCatalogBody(
    MealPrepStore store,
    ScrollController scrollController,
  ) {
    final templates = _filteredTemplates(store);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search Grilled Chicken, Salmon, Rice, Avocado...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedCategory == null,
                  onSelected: (_) => setState(() => _selectedCategory = null),
                ),
              ),
              for (final category in FoodCategory.values.where(
                (c) => c != FoodCategory.custom,
              ))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category.label),
                    selected: _selectedCategory == category,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = category),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.separated(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _buildTemplateCard(templates[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveLookupBody(ScrollController scrollController) {
    final results = _liveResult?.templates ?? const <FoodTemplate>[];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _liveSearchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _runLiveSearch(),
                  decoration: const InputDecoration(
                    hintText: 'Food name or barcode (e.g. sea bass, 301762...)',
                    prefixIcon: Icon(Icons.travel_explore_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _isSearchingLive ? null : _runLiveSearch,
                child: _isSearchingLive
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Search'),
              ),
            ],
          ),
        ),
        if (_liveResult?.statusNote != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  _liveResult!.fromLiveApi
                      ? Icons.cloud_done_outlined
                      : Icons.offline_pin_outlined,
                  size: 15,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _liveResult!.statusNote!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.manage_search_rounded,
                          size: 40,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Search Open Food Facts & USDA Database',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Look up verified per-100g macros for branded foods, raw ingredients, or EAN/UPC barcodes.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children:
                              ['Greek Yogurt', 'Sea Bass', 'Lentils', 'Edamame']
                                  .map(
                                    (term) => ActionChip(
                                      label: Text(term),
                                      onPressed: () {
                                        _liveSearchController.text = term;
                                        _runLiveSearch();
                                      },
                                    ),
                                  )
                                  .toList(),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildTemplateCard(results[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildTemplateCard(FoodTemplate tpl) {
    final defaultMacros = tpl.macrosForGrams(tpl.defaultPortionGrams);
    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      onTap: () => _selectTemplate(tpl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tpl.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (tpl.brand != null ||
                        tpl.sourceLabel != 'Ingredient Master')
                      Text(
                        [
                          if (tpl.brand != null) tpl.brand!,
                          tpl.sourceLabel,
                          if (tpl.barcode != null) '#${tpl.barcode}',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppFormatters.grams(tpl.defaultPortionGrams),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          MacroPillStrip(macros: defaultMacros),
        ],
      ),
    );
  }

  Widget _buildPortionConfigurator(FoodTemplate tpl) {
    final previewMacros = tpl.macrosForGrams(_portionGrams);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _configuringTemplate = null),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  tpl.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MacroSummaryCard(
            macros: previewMacros,
            title: 'Item Macro Preview',
            subtitle:
                '${AppFormatters.grams(_portionGrams)} serving • ${tpl.category.label}',
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Portion Weight',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                AppFormatters.grams(_portionGrams),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          Slider(
            value: _portionGrams.clamp(5, 450),
            min: 5,
            max: 450,
            divisions: 89,
            label: AppFormatters.grams(_portionGrams),
            onChanged: (value) => setState(() {
              _portionGrams = (value / 5).round() * 5.0;
            }),
          ),
          if (tpl.isCondiment) ...[
            const SizedBox(height: 12),
            const Text(
              'Condiment Placement',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<CondimentPlacement>(
                segments: const [
                  ButtonSegment(
                    value: CondimentPlacement.withinMeal,
                    label: Text('Mixed In'),
                    icon: Icon(Icons.blender_outlined, size: 16),
                  ),
                  ButtonSegment(
                    value: CondimentPlacement.onTheSide,
                    label: Text('On the Side'),
                    icon: Icon(Icons.takeout_dining_outlined, size: 16),
                  ),
                ],
                selected: {_condimentPlacement},
                onSelectionChanged: (values) =>
                    setState(() => _condimentPlacement = values.first),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _prepNoteController,
            decoration: const InputDecoration(
              labelText: 'Preparation preference (optional)',
              hintText: 'e.g., grilled plain, sauce on the side, no oil',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _confirmSelection,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add to Meal Request'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a bottom sheet for adding a food manually — with live Ingredient Master
/// autocomplete that auto-fills verified macros and dynamically scales with portion grams.
Future<FoodItem?> showCustomFoodSheet(
  BuildContext context, {
  required String Function() generateId,
}) {
  return showModalBottomSheet<FoodItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _CustomFoodSheet(generateId: generateId),
  );
}

class _CustomFoodSheet extends StatefulWidget {
  const _CustomFoodSheet({required this.generateId});

  final String Function() generateId;

  @override
  State<_CustomFoodSheet> createState() => _CustomFoodSheetState();
}

class _CustomFoodSheetState extends State<_CustomFoodSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _portionController = TextEditingController(text: '150');
  final _proteinController = TextEditingController(text: '25');
  final _carbsController = TextEditingController(text: '20');
  final _fatController = TextEditingController(text: '8');
  final _noteController = TextEditingController();
  FoodCategory _category = FoodCategory.custom;
  CondimentPlacement _condimentPlacement = CondimentPlacement.onTheSide;

  /// Currently selected Ingredient Master match (used for live gram-to-macro scaling).
  FoodTemplate? _matchedTemplate;
  bool _showSuggestions = false;

  @override
  void dispose() {
    _nameController.dispose();
    _portionController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  MacroNutrients get _liveMacros {
    return MacroNutrients(
      proteinGrams: double.tryParse(_proteinController.text.trim()) ?? 0,
      carbsGrams: double.tryParse(_carbsController.text.trim()) ?? 0,
      fatGrams: double.tryParse(_fatController.text.trim()) ?? 0,
    );
  }

  String _formatMacro(double value) {
    final rounded = double.parse(value.toStringAsFixed(1));
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
  }

  void _applyMasterTemplate(FoodTemplate tpl) {
    final grams = tpl.defaultPortionGrams;
    final macros = tpl.macrosForGrams(grams);
    setState(() {
      _matchedTemplate = tpl;
      _showSuggestions = false;
      _nameController.text = tpl.name;
      _portionController.text = grams.round().toString();
      _category = tpl.category;
      _proteinController.text = _formatMacro(macros.proteinGrams);
      _carbsController.text = _formatMacro(macros.carbsGrams);
      _fatController.text = _formatMacro(macros.fatGrams);
      if (tpl.suggestedPrep.isNotEmpty) {
        _noteController.text = tpl.suggestedPrep;
      }
    });
  }

  void _onPortionChanged(String value) {
    final tpl = _matchedTemplate;
    final grams = double.tryParse(value.trim());
    if (tpl != null && grams != null && grams > 0) {
      final scaled = tpl.macrosForGrams(grams);
      _proteinController.text = _formatMacro(scaled.proteinGrams);
      _carbsController.text = _formatMacro(scaled.carbsGrams);
      _fatController.text = _formatMacro(scaled.fatGrams);
    }
    setState(() {});
  }

  void _onManualMacroOverride() {
    // Allow manual tweaks without fighting the user
    if (_matchedTemplate != null) {
      setState(() => _matchedTemplate = null);
    } else {
      setState(() {});
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final isCondiment = _category == FoodCategory.sauceOrSeasoning;
    final item = FoodItem(
      id: widget.generateId(),
      name: _nameController.text.trim(),
      portionGrams: double.parse(_portionController.text.trim()),
      category: _category,
      macros: _liveMacros,
      prepNote: _noteController.text.trim(),
      templateId: _matchedTemplate?.id,
      condimentPlacement:
          isCondiment ? _condimentPlacement : CondimentPlacement.none,
    );
    Navigator.of(context).pop(item);
  }

  String? _validateNonNegativeNumber(String? value, {bool allowZero = true}) {
    if (value == null || value.trim().isEmpty) return 'Required';
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return 'Invalid';
    if (allowZero ? parsed < 0 : parsed <= 0) return 'Must be > 0';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final suggestions = _showSuggestions
        ? store.ingredientMaster.search(_nameController.text, limit: 5)
        : const <FoodTemplate>[];
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Add Food & Macros',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Text(
                'Start typing to match the Ingredient Master File, or enter custom macros.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Food Name',
                  hintText: 'e.g., Grilled Chicken, Jasmine Rice, Salmon...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  suffixIcon: _nameController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _nameController.clear();
                            setState(() {
                              _matchedTemplate = null;
                              _showSuggestions = false;
                            });
                          },
                        )
                      : null,
                ),
                onChanged: (value) {
                  setState(() {
                    _showSuggestions = value.trim().isNotEmpty;
                    if (_matchedTemplate != null &&
                        value.trim() != _matchedTemplate!.name) {
                      _matchedTemplate = null;
                    }
                  });
                },
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a food name'
                    : null,
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withAlpha(90)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                'Ingredient Master Matches (tap to auto-fill)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (int i = 0; i < suggestions.length; i++) ...[
                        InkWell(
                          onTap: () => _applyMasterTemplate(suggestions[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        suggestions[i].name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Per 100g: P ${suggestions[i].macrosPer100g.proteinGrams.toStringAsFixed(1)}g • '
                                        'C ${suggestions[i].macrosPer100g.carbsGrams.toStringAsFixed(1)}g • '
                                        'F ${suggestions[i].macrosPer100g.fatGrams.toStringAsFixed(1)}g '
                                        '(${suggestions[i].macrosPer100g.calories.round()} kcal)',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${suggestions[i].defaultPortionGrams.round()}g',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < suggestions.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
              ],
              if (_matchedTemplate != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.acceptedBg.withAlpha(150),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: AppColors.accepted,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Synced with Ingredient Master • Changing grams auto-scales macros',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accepted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _portionController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Portion (g)',
                      ),
                      onChanged: _onPortionChanged,
                      validator: (v) =>
                          _validateNonNegativeNumber(v, allowZero: false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<FoodCategory>(
                      key: ValueKey(_category),
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: FoodCategory.values
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(
                                c.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _category = value);
                      },
                    ),
                  ),
                ],
              ),
              if (_category == FoodCategory.sauceOrSeasoning) ...[
                const SizedBox(height: 12),
                const Text(
                  'Condiment Placement',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<CondimentPlacement>(
                    segments: const [
                      ButtonSegment(
                        value: CondimentPlacement.withinMeal,
                        label: Text('Mixed In'),
                        icon: Icon(Icons.blender_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: CondimentPlacement.onTheSide,
                        label: Text('On the Side'),
                        icon: Icon(Icons.takeout_dining_outlined, size: 16),
                      ),
                    ],
                    selected: {_condimentPlacement},
                    onSelectionChanged: (values) =>
                        setState(() => _condimentPlacement = values.first),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Macros for this portion (grams)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _proteinController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Protein (g)'),
                      onChanged: (_) => _onManualMacroOverride(),
                      validator: _validateNonNegativeNumber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _carbsController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Carbs (g)'),
                      onChanged: (_) => _onManualMacroOverride(),
                      validator: _validateNonNegativeNumber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _fatController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Fat (g)'),
                      onChanged: (_) => _onManualMacroOverride(),
                      validator: _validateNonNegativeNumber,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Calculated Energy',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_liveMacros.calories.round()} kcal',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Prep note (optional)',
                  hintText: 'e.g., steamed, salt-free, extra crispy',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Add Custom Food'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
