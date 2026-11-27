import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scale_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import '../ble/select_device_screen.dart';

class DietScreen extends ConsumerStatefulWidget {
  const DietScreen({super.key});

  @override
  ConsumerState<DietScreen> createState() => _DietScreenState();
}

class _DietScreenState extends ConsumerState<DietScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    final todayMeals = state.todayMeals;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final searchFill =
        isDark ? const Color(0x28FFFFFF) : Colors.white.withValues(alpha: 0.9);

    final totalCal = todayMeals.fold<double>(0, (sum, e) => sum + e.calories);
    final totalP = todayMeals.fold<double>(0, (sum, e) => sum + e.proteinG);
    final totalF = todayMeals.fold<double>(0, (sum, e) => sum + e.fatG);
    final totalC = todayMeals.fold<double>(0, (sum, e) => sum + e.carbsG);
    final remainingKcal = math.max(0, state.dailyCalorieGoal - totalCal.round());

    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredFoods = query.isEmpty
        ? const <FoodItem>[]
        : state.foods
            .where(
              (f) =>
                  f.name.toLowerCase().contains(query) ||
                  f.category.toLowerCase().contains(query),
            )
            .toList();

    return Scaffold(
      body: DashboardBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // Top search bar + [AI] quick add food (diet.jpeg)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: searchFill,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : ScaleColors.hairlineLight,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search,
                      size: 20,
                      color: ScaleColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search for food calories',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    if (query.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      ),
                    IconButton(
                      tooltip: 'Add custom food',
                      icon: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: ScaleColors.textMuted),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'AI',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      onPressed: () => _showAddCustomFoodDialog(context),
                    ),
                  ],
                ),
              ),
              if (query.isNotEmpty) ...[
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      if (filteredFoods.isEmpty)
                        ListTile(
                          title: Text('No match for "$query"'),
                          trailing: TextButton(
                            onPressed: () => _showAddCustomFoodDialog(context),
                            child: const Text('Add custom'),
                          ),
                        )
                      else
                        for (var i = 0; i < filteredFoods.length; i++) ...[
                          if (i > 0) const Divider(),
                          ListTile(
                            title: Text(filteredFoods[i].name),
                            subtitle: Text(
                              '${filteredFoods[i].caloriesPer100g.round()} kcal / 100g',
                            ),
                            trailing: const Icon(Icons.add_circle_outline),
                            onTap: () => _showFoodDetailSheet(
                              context,
                              filteredFoods[i],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              DashboardProfileBanner(
                profile: profile,
                hasPairedDevice: state.devices.isNotEmpty,
                onSwitchProfile: () => _showProfileSwitcher(context, state),
                onTapDevice: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SelectDeviceScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              // Water Card (diet.jpeg)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => _openWaterSheet(context, state),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: const [
                                Text(
                                  'Water',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: ScaleColors.textMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Current intake',
                              style: TextStyle(
                                color: ScaleColors.textMuted,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${state.waterIntakeMl}',
                                    style: const TextStyle(
                                      color: ScaleColors.primary,
                                    ),
                                  ),
                                  TextSpan(text: '/${state.dailyWaterGoalMl}'),
                                ],
                              ),
                              style: kTabularStyle.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 2,
                      ),
                      leading: const Icon(
                        Icons.library_books_outlined,
                        size: 20,
                        color: ScaleColors.textMuted,
                      ),
                      title: const Text('All records'),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: ScaleColors.textMuted,
                      ),
                      onTap: () => _openWaterSheet(context, state),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Diet Card with open arc gauge + +Breakfast / +Lunch / +Extra meal (diet.jpeg & diet1.jpeg)
              Card(
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => _editCalorieGoal(
                        context,
                        state.dailyCalorieGoal,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: const [
                                Text(
                                  'Diet',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: ScaleColors.textMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Current intake',
                                        style: TextStyle(
                                          color: ScaleColors.textMuted,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: '${totalCal.round()}',
                                              style: const TextStyle(
                                                color: ScaleColors.primary,
                                              ),
                                            ),
                                            TextSpan(
                                              text: '/${state.dailyCalorieGoal}',
                                            ),
                                          ],
                                        ),
                                        style: kTabularStyle.copyWith(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      const Text(
                                        'Can also be ingested',
                                        style: TextStyle(
                                          color: ScaleColors.textMuted,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            '$remainingKcal',
                                            style: kTabularStyle.copyWith(
                                              fontSize: 28,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Text(
                                            'kcal',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 118,
                                  height: 118,
                                  child: CustomPaint(
                                    painter: _DietArcGaugePainter(
                                      progress: (totalCal /
                                              math.max(
                                                1,
                                                state.dailyCalorieGoal,
                                              ))
                                          .clamp(0.0, 1.0),
                                      trackColor: isDark
                                          ? const Color(0xFF283149)
                                          : ScaleColors.primarySoft,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(),
                    _MealLogRow(
                      icon: Icons.egg_alt_outlined,
                      label: '+Breakfast',
                      onTap: () => _openMealPickerSheet(
                        context,
                        state.foods,
                        MealType.breakfast,
                      ),
                    ),
                    const Divider(),
                    _MealLogRow(
                      icon: Icons.lunch_dining_outlined,
                      label: '+Lunch',
                      onTap: () => _openMealPickerSheet(
                        context,
                        state.foods,
                        MealType.lunch,
                      ),
                    ),
                    const Divider(),
                    _MealLogRow(
                      icon: Icons.cake_outlined,
                      label: '+Extra meal',
                      onTap: () => _openMealPickerSheet(
                        context,
                        state.foods,
                        MealType.snack,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Calorie Summary Card (diet1.jpeg)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: const [
                              Text(
                                'Calorie',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: ScaleColors.textMuted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            todayMeals.isEmpty
                                ? '--'
                                : '${totalCal.round()} kcal',
                            style: kTabularStyle.copyWith(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    _MealLogRow(
                      icon: Icons.manage_search_rounded,
                      label: 'Nutritional analysis',
                      onTap: () => _openNutritionSheet(
                        context,
                        totalCal,
                        totalP,
                        totalF,
                        totalC,
                      ),
                    ),
                    const Divider(),
                    _MealLogRow(
                      icon: Icons.library_books_outlined,
                      label: 'All records',
                      onTap: () => _openTodayMealsSheet(context, todayMeals),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2x2 Macro Cards (diet1.jpeg)
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  _MacroStatusCard(
                    title: 'Calorie',
                    value: todayMeals.isEmpty ? '--' : '${totalCal.round()} kcal',
                    subValue: todayMeals.isEmpty
                        ? '--'
                        : '${((totalCal / state.dailyCalorieGoal) * 100).round()}%',
                    progress:
                        (totalCal / math.max(1, state.dailyCalorieGoal))
                            .clamp(0.0, 1.0),
                  ),
                  _MacroStatusCard(
                    title: 'Protein',
                    value: todayMeals.isEmpty
                        ? '--'
                        : '${totalP.toStringAsFixed(1)} g',
                    subValue: todayMeals.isEmpty ? '--' : 'Target 75g',
                    progress: (totalP / 75.0).clamp(0.0, 1.0),
                  ),
                  _MacroStatusCard(
                    title: 'Fat',
                    value: todayMeals.isEmpty
                        ? '--'
                        : '${totalF.toStringAsFixed(1)} g',
                    subValue: todayMeals.isEmpty ? '--' : 'Target 55g',
                    progress: (totalF / 55.0).clamp(0.0, 1.0),
                  ),
                  _MacroStatusCard(
                    title: 'Carbohydrate',
                    value: todayMeals.isEmpty
                        ? '--'
                        : '${totalC.toStringAsFixed(1)} g',
                    subValue: todayMeals.isEmpty ? '--' : 'Target 180g',
                    progress: (totalC / 180.0).clamp(0.0, 1.0),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openWaterSheet(BuildContext context, AppDataState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => Consumer(
        builder: (context, ref, _) {
          final current = ref.watch(
            appStateProvider.select((s) => s.waterIntakeMl),
          );
          final goal = ref.watch(
            appStateProvider.select((s) => s.dailyWaterGoalMl),
          );
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Water Intake',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$current / $goal ml',
                    style: kTabularStyle.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: ScaleColors.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => ref
                              .read(appStateProvider.notifier)
                              .addWaterMl(-250),
                          child: const Text('-250 ml'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => ref
                              .read(appStateProvider.notifier)
                              .addWaterMl(250),
                          child: const Text('+250 ml'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => ref
                              .read(appStateProvider.notifier)
                              .addWaterMl(500),
                          child: const Text('+500 ml'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _editCalorieGoal(BuildContext context, int currentGoal) async {
    final ctrl = TextEditingController(text: '$currentGoal');
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Daily Calorie Goal (kcal)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim());
              if (v != null) {
                ref.read(appStateProvider.notifier).setDailyCalorieGoal(v);
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openMealPickerSheet(
    BuildContext context,
    List<FoodItem> foods,
    MealType presetMeal,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add ${presetMeal.label}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: foods.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, idx) {
                      final f = foods[idx];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(f.name),
                        subtitle: Text('${f.caloriesPer100g.round()} kcal / 100g'),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          _showFoodDetailSheet(
                            this.context,
                            f,
                            initialMeal: presetMeal,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openNutritionSheet(
    BuildContext context,
    double totalCal,
    double totalP,
    double totalF,
    double totalC,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nutritional analysis',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text('Calories: ${totalCal.round()} kcal'),
              const SizedBox(height: 4),
              Text('Protein: ${totalP.toStringAsFixed(1)} g'),
              const SizedBox(height: 4),
              Text('Fat: ${totalF.toStringAsFixed(1)} g'),
              const SizedBox(height: 4),
              Text('Carbohydrate: ${totalC.toStringAsFixed(1)} g'),
            ],
          ),
        ),
      ),
    );
  }

  void _openTodayMealsSheet(BuildContext context, List<MealLogEntry> meals) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: meals.isEmpty
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: 12),
                    Text(
                      'All records',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No meals logged today.',
                      style: TextStyle(color: ScaleColors.textMuted),
                    ),
                    SizedBox(height: 16),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Today’s Meal Records',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final m in meals)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.foodName),
                        subtitle: Text(
                          '${m.mealType.label} • ${m.grams.round()} g • ${m.calories.round()} kcal',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            ref
                                .read(appStateProvider.notifier)
                                .deleteMealLog(m.id);
                            Navigator.pop(sheetCtx);
                          },
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  void _showFoodDetailSheet(
    BuildContext context,
    FoodItem food, {
    MealType initialMeal = MealType.lunch,
  }) {
    final gramsCtrl = TextEditingController(text: '100');
    var mealType = initialMeal;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                food.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${food.caloriesPer100g.round()} kcal / 100g • P ${food.proteinPer100g}g • F ${food.fatPer100g}g • C ${food.carbsPer100g}g',
                style: const TextStyle(
                  color: ScaleColors.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: gramsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Serving (g)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<MealType>(
                      initialValue: mealType,
                      decoration: const InputDecoration(
                        labelText: 'Meal',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final m in MealType.values)
                          DropdownMenuItem(value: m, child: Text(m.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => mealType = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final grams = double.tryParse(gramsCtrl.text.trim()) ?? 100;
                  if (grams <= 0) return;
                  ref.read(appStateProvider.notifier).logMeal(
                        food: food,
                        grams: grams,
                        mealType: mealType,
                      );
                  Navigator.pop(sheetCtx);
                },
                child: const Text('Log Food'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddCustomFoodDialog(BuildContext context) async {
    final created = await showDialog<FoodItem>(
      context: context,
      builder: (_) => const _AddCustomFoodDialog(),
    );
    if (created == null || !mounted) return;
    ref.read(appStateProvider.notifier).addCustomFood(created);
    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text('Saved "${created.name}" to Food Database'),
      ),
    );
    _showFoodDetailSheet(this.context, created);
  }

  void _showProfileSwitcher(BuildContext context, AppDataState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Switch Member',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final p in state.profiles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ProfileAvatar(
                    profile: p,
                    radius: 20,
                    filled: p.id == state.activeProfileId,
                  ),
                  title: Text(p.name),
                  onTap: () {
                    ref.read(appStateProvider.notifier).switchProfile(p.id);
                    Navigator.pop(sheetCtx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealLogRow extends StatelessWidget {
  const _MealLogRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, size: 20, color: ScaleColors.textMuted),
      title: Text(label, style: const TextStyle(fontSize: 15.5)),
      trailing: const Icon(
        Icons.chevron_right,
        size: 18,
        color: ScaleColors.textMuted,
      ),
      onTap: onTap,
    );
  }
}

class _MacroStatusCard extends StatelessWidget {
  const _MacroStatusCard({
    required this.title,
    required this.value,
    required this.subValue,
    required this.progress,
  });

  final String title;
  final String value;
  final String subValue;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: kTabularStyle.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              subValue,
              style: kTabularStyle.copyWith(
                color: ScaleColors.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: isDark
                    ? const Color(0xFF283149)
                    : ScaleColors.primarySoft,
                color: ScaleColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: ScaleColors.textMuted,
                fontSize: 14.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DietArcGaugePainter extends CustomPainter {
  const _DietArcGaugePainter({
    required this.progress,
    required this.trackColor,
  });

  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const startAngle = math.pi * 0.72;
    const sweepTotal = math.pi * 1.56;
    const stroke = 11.0;

    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width / 2 - stroke,
    );

    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );

    if (progress > 0) {
      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress,
        false,
        Paint()
          ..color = ScaleColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    final dotAngle = startAngle + sweepTotal * progress;
    final dotPos = Offset(
      rect.center.dx + rect.width / 2 * math.cos(dotAngle),
      rect.center.dy + rect.height / 2 * math.sin(dotAngle),
    );
    canvas.drawCircle(dotPos, 5.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _DietArcGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor;
}

class _AddCustomFoodDialog extends StatefulWidget {
  const _AddCustomFoodDialog();

  @override
  State<_AddCustomFoodDialog> createState() => _AddCustomFoodDialogState();
}

class _AddCustomFoodDialogState extends State<_AddCustomFoodDialog> {
  final _nameCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _pCtrl = TextEditingController(text: '0');
  final _fCtrl = TextEditingController(text: '0');
  final _cCtrl = TextEditingController(text: '0');
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _calCtrl.dispose();
    _pCtrl.dispose();
    _fCtrl.dispose();
    _cCtrl.dispose();
    super.dispose();
  }

  double _num(TextEditingController ctrl) =>
      double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0;

  void _save() {
    final name = _nameCtrl.text.trim();
    final cal = _num(_calCtrl);
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a food name.');
      return;
    }
    if (cal <= 0) {
      setState(() => _error = 'Please enter calories greater than 0.');
      return;
    }
    Navigator.pop(
      context,
      FoodItem(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        caloriesPer100g: cal,
        proteinPer100g: _num(_pCtrl),
        fatPer100g: _num(_fCtrl),
        carbsPer100g: _num(_cCtrl),
        category: 'Custom',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Custom Food (per 100g)'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Food name'),
            ),
            TextField(
              controller: _calCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Calories (kcal)'),
            ),
            TextField(
              controller: _pCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Protein (g)'),
            ),
            TextField(
              controller: _fCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Fat (g)'),
            ),
            TextField(
              controller: _cCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Carbohydrate (g)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: ScaleColors.statusHigh,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
