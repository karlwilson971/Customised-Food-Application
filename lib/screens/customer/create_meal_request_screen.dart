import 'package:material_ui/material_ui.dart';

import '../../data/food_catalog.dart';
import '../../models/food_item.dart';
import '../../models/macro_nutrients.dart';
import '../../models/meal_request.dart';
import '../../services/macro_solver.dart';
import '../../services/offer_pricing_service.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/food_item_tile.dart';
import '../../widgets/macro_summary_card.dart';
import 'food_picker_sheets.dart';

/// Multi-meal builder where customers can create 1 or more distinct meals
/// (e.g. Breakfast, Lunch, Dinner), each with its own food line items, box count,
/// and macro breakdown, then submit the complete plan to cloud kitchens.
class CreateMealRequestScreen extends StatefulWidget {
  const CreateMealRequestScreen({
    super.key,
    this.initialPreset,
    this.existingRequest,
  });

  final MacroGoalPreset? initialPreset;
  final MealRequest? existingRequest;

  @override
  State<CreateMealRequestScreen> createState() =>
      _CreateMealRequestScreenState();
}

class _CreateMealRequestScreenState extends State<CreateMealRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quickAddController = TextEditingController();
  late final TextEditingController _titleController;
  late final TextEditingController _activeMealNameController;
  late final TextEditingController _targetProteinController;
  late final TextEditingController _targetCarbsController;
  late final TextEditingController _targetFatController;
  late final TextEditingController _allergiesController;
  late final TextEditingController _instructionsController;

  late List<CustomMeal> _meals;
  int _activeMealIndex = 0;

  late DateTime _deliveryDate;
  late String _deliveryWindow;
  late String _deliveryZone;
  late RecurrenceFrequency _recurrence;
  late bool _useMacroTargets;
  late Set<DietaryTag> _dietaryTags;

  int _localMealSeq = 1;

  bool get _isEditing => widget.existingRequest != null;
  CustomMeal get _activeMeal => _meals[_activeMealIndex];

  int get _totalBoxes => _meals.fold<int>(0, (sum, m) => sum + m.quantity);

  MacroNutrients get _combinedOneEachMacros => _meals.fold<MacroNutrients>(
        MacroNutrients.zero,
        (sum, m) => sum + m.perBoxMacros,
      );

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRequest;
    final preset = widget.initialPreset;

    _titleController = TextEditingController(
      text: existing?.title ?? preset?.recommendedTitle ?? '',
    );

    final initialTarget = existing?.targetMacros ?? preset?.targetMacros;
    _useMacroTargets = initialTarget != null || existing == null;

    if (existing != null && existing.meals.isNotEmpty) {
      _meals = List<CustomMeal>.from(existing.meals);
    } else {
      _meals = [
        CustomMeal(
          id: 'draft_meal_1',
          name: 'Meal 1 — Lunch',
          quantity: 1,
          items: const [],
          targetMacros: initialTarget ??
              const MacroNutrients(
                proteinGrams: 45,
                carbsGrams: 50,
                fatGrams: 15,
              ),
        ),
      ];
    }

    _activeMealNameController = TextEditingController(text: _activeMeal.name);
    final activeTarget = _activeMeal.targetMacros ??
        initialTarget ??
        const MacroNutrients(proteinGrams: 45, carbsGrams: 50, fatGrams: 15);
    _targetProteinController =
        TextEditingController(text: activeTarget.proteinGrams.round().toString());
    _targetCarbsController =
        TextEditingController(text: activeTarget.carbsGrams.round().toString());
    _targetFatController =
        TextEditingController(text: activeTarget.fatGrams.round().toString());

    _allergiesController =
        TextEditingController(text: existing?.allergies ?? '');
    _instructionsController =
        TextEditingController(text: existing?.prepInstructions ?? '');

    _deliveryDate =
        existing?.deliveryDate ?? DateTime.now().add(const Duration(days: 1));
    _deliveryWindow = existing?.deliveryWindow ?? kDeliveryWindows[1];
    final existingZone = existing?.deliveryZone ?? '';
    _deliveryZone = kUaeDeliveryZones.contains(existingZone)
        ? existingZone
        : kUaeDeliveryZones.first;
    _recurrence = existing?.recurrence ?? RecurrenceFrequency.oneTime;
    _dietaryTags = Set<DietaryTag>.from(existing?.dietaryTags ?? const {});
  }

  @override
  void dispose() {
    _quickAddController.dispose();
    _titleController.dispose();
    _activeMealNameController.dispose();
    _targetProteinController.dispose();
    _targetCarbsController.dispose();
    _targetFatController.dispose();
    _allergiesController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  MacroNutrients? get _parsedActiveTargetMacros {
    if (!_useMacroTargets) return null;
    return MacroNutrients(
      proteinGrams: double.tryParse(_targetProteinController.text.trim()) ?? 0,
      carbsGrams: double.tryParse(_targetCarbsController.text.trim()) ?? 0,
      fatGrams: double.tryParse(_targetFatController.text.trim()) ?? 0,
    );
  }

  void _syncActiveMealMetaBeforeSwitch() {
    final name = _activeMealNameController.text.trim();
    _meals[_activeMealIndex] = _activeMeal.copyWith(
      name: name.isEmpty ? 'Meal ${_activeMealIndex + 1}' : name,
      targetMacros: _parsedActiveTargetMacros,
      clearTargetMacros: !_useMacroTargets,
    );
  }

  void _selectMeal(int index) {
    if (index == _activeMealIndex || index < 0 || index >= _meals.length) {
      return;
    }
    _syncActiveMealMetaBeforeSwitch();
    setState(() {
      _activeMealIndex = index;
      _quickAddController.clear();
      _activeMealNameController.text = _activeMeal.name;
      final t = _activeMeal.targetMacros ??
          const MacroNutrients(proteinGrams: 45, carbsGrams: 50, fatGrams: 15);
      _targetProteinController.text = t.proteinGrams.round().toString();
      _targetCarbsController.text = t.carbsGrams.round().toString();
      _targetFatController.text = t.fatGrams.round().toString();
    });
  }

  void _addNewMeal() {
    _syncActiveMealMetaBeforeSwitch();
    _localMealSeq += 1;
    const defaultLabels = ['Lunch', 'Dinner', 'Breakfast', 'Snack', 'Post-Workout'];
    final suggestedSlot = defaultLabels[_meals.length % defaultLabels.length];
    final newMeal = CustomMeal(
      id: 'draft_meal_$_localMealSeq',
      name: 'Meal ${_meals.length + 1} — $suggestedSlot',
      quantity: 1,
      items: const [],
      targetMacros: _parsedActiveTargetMacros ??
          const MacroNutrients(proteinGrams: 45, carbsGrams: 50, fatGrams: 15),
    );
    setState(() {
      _meals.add(newMeal);
      _activeMealIndex = _meals.length - 1;
      _quickAddController.clear();
      _activeMealNameController.text = newMeal.name;
    });
  }

  void _duplicateActiveMeal() {
    _syncActiveMealMetaBeforeSwitch();
    final store = MealPrepScope.read(context);
    _localMealSeq += 1;
    final cloned = _activeMeal.copyWith(
      id: 'draft_meal_$_localMealSeq',
      name: '${_activeMeal.name} (Copy)',
      items: _activeMeal.items
          .map((i) => i.copyWith(id: store.nextId('item')))
          .toList(growable: false),
    );
    setState(() {
      _meals.add(cloned);
      _activeMealIndex = _meals.length - 1;
      _activeMealNameController.text = cloned.name;
    });
  }

  void _deleteActiveMeal() {
    if (_meals.length <= 1) return;
    setState(() {
      _meals.removeAt(_activeMealIndex);
      _activeMealIndex = _activeMealIndex.clamp(0, _meals.length - 1);
      _activeMealNameController.text = _activeMeal.name;
    });
  }

  void _updateActiveMeal(CustomMeal updated) {
    setState(() {
      _meals[_activeMealIndex] = updated;
    });
  }

  void _quickAddFromMaster(FoodTemplate tpl) {
    final store = MealPrepScope.read(context);
    final item = tpl.toFoodItem(itemId: store.nextId('item'));
    _updateActiveMeal(
      _activeMeal.copyWith(items: [..._activeMeal.items, item]),
    );
    _quickAddController.clear();
  }

  void _autoBalanceActiveMeal() {
    final target = _parsedActiveTargetMacros;
    if (target == null || _activeMeal.items.isEmpty) return;
    final solved =
        MacroPortionSolver.solve(items: _activeMeal.items, target: target);
    _updateActiveMeal(_activeMeal.copyWith(items: solved.optimizedItems));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${_activeMeal.name} balanced to ${solved.achievedMacros.calories.round()} kcal '
          '(P ${solved.achievedMacros.proteinGrams.round()}g • '
          'C ${solved.achievedMacros.carbsGrams.round()}g • '
          'F ${solved.achievedMacros.fatGrams.round()}g)',
        ),
      ),
    );
  }

  Future<void> _addFromCatalog({FoodCategory? initialCategory}) async {
    final store = MealPrepScope.read(context);
    final item = await showCatalogFoodPickerSheet(
      context,
      generateId: () => store.nextId('item'),
      initialCategory: initialCategory,
    );
    if (item != null) {
      _updateActiveMeal(
        _activeMeal.copyWith(items: [..._activeMeal.items, item]),
      );
    }
  }

  Future<void> _addCustomFood() async {
    final store = MealPrepScope.read(context);
    final item = await showCustomFoodSheet(
      context,
      generateId: () => store.nextId('item'),
    );
    if (item != null) {
      _updateActiveMeal(
        _activeMeal.copyWith(items: [..._activeMeal.items, item]),
      );
    }
  }

  void _adjustPortion(int itemIndex, double deltaGrams) {
    final updatedItems = List<FoodItem>.from(_activeMeal.items);
    final current = updatedItems[itemIndex];
    final step = current.isCondiment
        ? (deltaGrams.isNegative ? -10.0 : 10.0)
        : deltaGrams;
    updatedItems[itemIndex] = current.withPortionGrams(
      (current.portionGrams + step).clamp(5.0, 1000.0),
    );
    _updateActiveMeal(_activeMeal.copyWith(items: updatedItems));
  }

  void _toggleCondimentPlacement(int itemIndex) {
    final updatedItems = List<FoodItem>.from(_activeMeal.items);
    final current = updatedItems[itemIndex];
    final next = current.condimentPlacement == CondimentPlacement.withinMeal
        ? CondimentPlacement.onTheSide
        : CondimentPlacement.withinMeal;
    updatedItems[itemIndex] = current.copyWith(condimentPlacement: next);
    _updateActiveMeal(_activeMeal.copyWith(items: updatedItems));
  }

  void _removeItem(int itemIndex) {
    final updatedItems = List<FoodItem>.from(_activeMeal.items)
      ..removeAt(itemIndex);
    _updateActiveMeal(_activeMeal.copyWith(items: updatedItems));
  }

  Future<void> _pickDeliveryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deliveryDate.isBefore(now) ? now : _deliveryDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _deliveryDate = picked);
    }
  }

  void _submitRequest() {
    _syncActiveMealMetaBeforeSwitch();
    if (!_formKey.currentState!.validate()) return;

    // Ensure every meal has at least one food item
    final emptyIndex = _meals.indexWhere((m) => m.items.isEmpty);
    if (emptyIndex != -1) {
      _selectMeal(emptyIndex);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Add at least one food item to "${_meals[emptyIndex].name}" (or remove that meal).',
          ),
        ),
      );
      return;
    }

    final store = MealPrepScope.read(context);
    final finalizedMeals = _meals
        .asMap()
        .entries
        .map(
          (e) => e.value.copyWith(
            id: e.value.id.startsWith('draft_')
                ? store.nextId('meal')
                : e.value.id,
          ),
        )
        .toList(growable: false);

    if (_isEditing) {
      store.reviseAndResubmit(
        requestId: widget.existingRequest!.id,
        title: _titleController.text,
        deliveryDate: _deliveryDate,
        deliveryWindow: _deliveryWindow,
        meals: finalizedMeals,
        targetMacros: _parsedActiveTargetMacros,
        dietaryTags: _dietaryTags,
        allergies: _allergiesController.text,
        prepInstructions: _instructionsController.text,
        recurrence: _recurrence,
        deliveryZone: _deliveryZone,
      );
    } else {
      store.submitRequest(
        title: _titleController.text,
        deliveryDate: _deliveryDate,
        deliveryWindow: _deliveryWindow,
        meals: finalizedMeals,
        targetMacros: _parsedActiveTargetMacros,
        dietaryTags: _dietaryTags,
        allergies: _allergiesController.text,
        prepInstructions: _instructionsController.text,
        recurrence: _recurrence,
        deliveryZone: _deliveryZone,
      );
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final activeMeal = _activeMeal;
    final target = _parsedActiveTargetMacros;
    final routedMatches = store.previewRouting(
      dietaryTags: _dietaryTags,
      mealCount: _totalBoxes,
      deliveryZone: _deliveryZone,
    );
    final priceEstimate = OfferPricingService.estimateMeals(_meals);
    final quickMatches = _quickAddController.text.trim().isEmpty
        ? const <FoodTemplate>[]
        : store.ingredientMaster.search(
            _quickAddController.text,
            limit: 5,
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Revise Meal Plan' : 'Build Custom Meals'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            // MULTI-MEAL SWITCHER STRIP
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Your Meals in This Request',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${_meals.length} meal${_meals.length == 1 ? '' : 's'} • $_totalBoxes boxes',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < _meals.length; i++) ...[
                    ChoiceChip(
                      label: Text(
                        'Meal ${i + 1} (${_meals[i].quantity}×)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _activeMealIndex
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                      ),
                      selected: i == _activeMealIndex,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surface,
                      showCheckmark: false,
                      onSelected: (_) => _selectMeal(i),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ActionChip(
                    avatar: const Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    label: const Text(
                      'Add Meal',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    backgroundColor: AppColors.primary.withAlpha(20),
                    side: BorderSide(color: AppColors.primary.withAlpha(100)),
                    onPressed: _addNewMeal,
                  ),
                ],
              ),
            ),

            if (_meals.length > 1) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.layers_outlined,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'All ${_meals.length} meals combined (1 box each): '
                        '${_combinedOneEachMacros.calories.round()} kcal • '
                        'P ${_combinedOneEachMacros.proteinGrams.round()}g '
                        'C ${_combinedOneEachMacros.carbsGrams.round()}g '
                        'F ${_combinedOneEachMacros.fatGrams.round()}g',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // LIVE MACROS FOR ACTIVE MEAL
            MacroSummaryCard(
              macros: activeMeal.perBoxMacros,
              targetMacros: target,
              title: '${activeMeal.name} Macros',
              subtitle:
                  '${activeMeal.items.length} food(s) • ${activeMeal.quantity} box${activeMeal.quantity == 1 ? '' : 'es'} of this meal',
            ),
            if (_useMacroTargets && activeMeal.items.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _autoBalanceActiveMeal,
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                  label: const Text('Auto-Balance This Meal to Hit Target'),
                ),
              ),
            ],
            const SizedBox(height: 14),

            // ACTIVE MEAL CONFIG + LINE-BY-LINE FOODS
            SurfaceCard(
              borderColor: AppColors.primary.withAlpha(70),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Editing Meal ${_activeMealIndex + 1} of ${_meals.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _duplicateActiveMeal,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Copy'),
                      ),
                      if (_meals.length > 1)
                        IconButton(
                          onPressed: _deleteActiveMeal,
                          tooltip: 'Remove this meal',
                          visualDensity: VisualDensity.compact,
                          color: AppColors.declined,
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _activeMealNameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Meal Name',
                      hintText: 'e.g., Breakfast — Oats & Eggs, Lunch — Chicken',
                    ),
                    onChanged: (val) => _updateActiveMeal(
                      activeMeal.copyWith(
                        name: val.trim().isEmpty
                            ? 'Meal ${_activeMealIndex + 1}'
                            : val,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['Breakfast', 'Lunch', 'Dinner', 'Snack']
                        .map(
                          (slot) => ActionChip(
                            label: Text(slot, style: const TextStyle(fontSize: 11.5)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              final label =
                                  'Meal ${_activeMealIndex + 1} — $slot';
                              _activeMealNameController.text = label;
                              _updateActiveMeal(
                                activeMeal.copyWith(name: label),
                              );
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Boxes for This Meal',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Separate container count for this meal',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        onPressed: activeMeal.quantity > 1
                            ? () => _updateActiveMeal(
                                  activeMeal.copyWith(
                                    quantity: activeMeal.quantity - 1,
                                  ),
                                )
                            : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '${activeMeal.quantity}',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton.outlined(
                        onPressed: activeMeal.quantity < 14
                            ? () => _updateActiveMeal(
                                  activeMeal.copyWith(
                                    quantity: activeMeal.quantity + 1,
                                  ),
                                )
                            : null,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _quickAddController,
                    decoration: InputDecoration(
                      hintText:
                          'Add food to Meal ${_activeMealIndex + 1} (e.g. Grilled Chicken)...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _quickAddController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _quickAddController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (quickMatches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: AppColors.primary.withAlpha(90)),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < quickMatches.length; i++) ...[
                            InkWell(
                              onTap: () => _quickAddFromMaster(quickMatches[i]),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            quickMatches[i].name,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Builder(
                                            builder: (_) {
                                              final tpl = quickMatches[i];
                                              final m = tpl.macrosForGrams(
                                                tpl.defaultPortionGrams,
                                              );
                                              return Text(
                                                '${tpl.defaultPortionGrams.round()}g • '
                                                '${m.calories.round()} kcal • '
                                                'P ${m.proteinGrams.round()}g '
                                                'C ${m.carbsGrams.round()}g '
                                                'F ${m.fatGrams.round()}g',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.add_circle_rounded,
                                      color: AppColors.primary,
                                      size: 21,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (i < quickMatches.length - 1) const Divider(),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _addFromCatalog,
                          icon: const Icon(
                            Icons.restaurant_menu_rounded,
                            size: 17,
                          ),
                          label: const Text('Browse Master'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _addCustomFood,
                          icon: const Icon(Icons.edit_note_rounded, size: 17),
                          label: const Text('Custom Food'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _addFromCatalog(
                        initialCategory: FoodCategory.sauceOrSeasoning,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                        side: BorderSide(
                          color: AppColors.secondary.withAlpha(120),
                        ),
                      ),
                      icon: const Icon(Icons.local_dining_rounded, size: 17),
                      label: const Text('Add Condiment (Mixed In / On the Side)'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (activeMeal.items.isEmpty)
              SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.lunch_dining_outlined,
                      size: 32,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No foods in ${activeMeal.name} yet',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Search the Ingredient Master above or tap Custom Food. Tap "+ Add Meal" anytime to build Breakfast, Lunch, Dinner separately.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  for (int i = 0; i < activeMeal.items.length; i++) ...[
                    FoodItemTile(
                      item: activeMeal.items[i],
                      onDecreasePortion: () => _adjustPortion(i, -25),
                      onIncreasePortion: () => _adjustPortion(i, 25),
                      onToggleCondimentPlacement: activeMeal.items[i].isCondiment
                          ? () => _toggleCondimentPlacement(i)
                          : null,
                      onRemove: () => _removeItem(i),
                    ),
                    if (i < activeMeal.items.length - 1)
                      const SizedBox(height: 10),
                  ],
                ],
              ),

            const SizedBox(height: 12),
            _KitchenAvailabilityBanner(
              matches: routedMatches,
              totalCount: store.kitchens.length,
              deliveryZone: _deliveryZone,
              priceEstimate: priceEstimate,
            ),
            const SizedBox(height: 18),

            // SECTION 2: Plan Title & Delivery Schedule
            const _SectionHeader(
              title: '2. Plan Title & Delivery Schedule',
              subtitle: 'Name the overall request and pick your delivery slot',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Meal Request Title',
                      hintText: 'e.g., Weekday Lean Cut 3-Meal Plan',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Please give your meal plan a title'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickDeliveryDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(AppFormatters.shortDate(_deliveryDate)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _deliveryZone,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'UAE Delivery Zone (Smart Kitchen Routing)',
                      prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                    ),
                    items: kUaeDeliveryZones
                        .map(
                          (zone) => DropdownMenuItem(
                            value: zone,
                            child: Text(
                              zone,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _deliveryZone = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _deliveryWindow,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Preferred Delivery Window',
                      prefixIcon: Icon(Icons.access_time_rounded, size: 18),
                    ),
                    items: kDeliveryWindows
                        .map(
                          (slot) => DropdownMenuItem(
                            value: slot,
                            child: Text(
                              slot,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _deliveryWindow = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<RecurrenceFrequency>(
                    initialValue: _recurrence,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Schedule Frequency',
                      prefixIcon: Icon(Icons.repeat_rounded, size: 18),
                    ),
                    items: RecurrenceFrequency.values
                        .map(
                          (freq) => DropdownMenuItem(
                            value: freq,
                            child: Text(
                              freq.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _recurrence = value);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // SECTION 3: Target Macros (Per Active Meal)
            _SectionHeader(
              title: '3. Target Macros (Meal ${_activeMealIndex + 1})',
              subtitle:
                  'Set desired protein, carbs, and fat for the active meal',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Include Target Macro Goals',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      target != null
                          ? 'Target: ${target.calories.round()} kcal / box'
                          : 'Kitchen will follow food weights only',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _useMacroTargets,
                    onChanged: (val) => setState(() => _useMacroTargets = val),
                  ),
                  if (_useMacroTargets) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _targetProteinController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Protein (g)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _targetCarbsController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Carbs (g)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _targetFatController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Fat (g)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // SECTION 4: Dietary Requirements & Notes
            const _SectionHeader(
              title: '4. Dietary Requirements & Notes',
              subtitle: 'Highlight allergies and prep instructions for kitchens',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: DietaryTag.values.map((tag) {
                      final selected = _dietaryTags.contains(tag);
                      return FilterChip(
                        label: Text(tag.label),
                        selected: selected,
                        onSelected: (isSelected) {
                          setState(() {
                            if (isSelected) {
                              _dietaryTags.add(tag);
                            } else {
                              _dietaryTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _allergiesController,
                    decoration: const InputDecoration(
                      labelText: 'Allergies (optional)',
                      hintText: 'e.g., Peanuts, Shellfish, Sesame',
                      prefixIcon: Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.pending,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _instructionsController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Kitchen Preparation Instructions',
                      hintText:
                          'e.g., Pack Lunch & Dinner in separate labeled containers, sauces on the side.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: FilledButton.icon(
            onPressed: _submitRequest,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text(
              _isEditing
                  ? 'Resubmit ${_meals.length} Meal${_meals.length == 1 ? '' : 's'} ($_totalBoxes Boxes)'
                  : 'Submit ${_meals.length} Meal${_meals.length == 1 ? '' : 's'} ($_totalBoxes Boxes)',
            ),
          ),
        ),
      ),
    );
  }
}

class _KitchenAvailabilityBanner extends StatelessWidget {
  const _KitchenAvailabilityBanner({
    required this.matches,
    required this.totalCount,
    required this.deliveryZone,
    required this.priceEstimate,
  });

  final List<RoutedKitchenMatch> matches;
  final int totalCount;
  final String deliveryZone;
  final OfferPriceEstimate priceEstimate;

  @override
  Widget build(BuildContext context) {
    final hasMatch = matches.isNotEmpty;
    final fg = hasMatch ? AppColors.accepted : AppColors.pending;
    final bg = hasMatch ? AppColors.acceptedBg : AppColors.pendingBg;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg.withAlpha(150),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasMatch ? Icons.hub_rounded : Icons.info_outline_rounded,
                size: 16,
                color: fg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasMatch
                      ? 'Smart Routing ($deliveryZone): Top ${matches.length} of $totalCount kitchens'
                      : 'No online kitchen matches every tag in $deliveryZone yet — order will still broadcast.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          if (priceEstimate.totalGrams > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Est. Kitchen Quote (${priceEstimate.totalBoxes} box${priceEstimate.totalBoxes == 1 ? '' : 'es'}, ${priceEstimate.totalGrams.round()}g): '
              '${AppFormatters.currency(priceEstimate.minFairTotal)} – ${AppFormatters.currency(priceEstimate.maxFairTotal)} '
              '(~${AppFormatters.currency(priceEstimate.averagePerBox)}/box)',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
          if (hasMatch) ...[
            const SizedBox(height: 6),
            for (final m in matches)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '• ${m.kitchen.name} (${m.score}% match) — ${m.reasons.take(2).join(' • ')}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
