import 'package:flutter/material.dart';
import 'package:opennutritracker/core/data/dbo/intake_dbo.dart';
import 'package:opennutritracker/core/data/repository/day_journal_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/utils/id_generator.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Asks for a name and adds [intakes] to the catalogue under it.
Future<void> saveSectionAsMeal(
  BuildContext context,
  List<IntakeEntity> intakes,
) async {
  final s = S.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final items = intakes.map(IntakeDBO.fromIntakeEntity).toList();
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const _NameDialog(),
  );
  if (name == null || name.isEmpty) return;
  await locator<DayJournalRepository>().saveMeal(
    SavedMeal(id: IdGenerator.getUniqueID(), name: name, items: items),
  );
  messenger.showSnackBar(SnackBar(content: Text(s.savedMealSavedSnackbar)));
}

/// Shows the catalogue and logs the chosen meal into [type] on [day].
Future<void> addSavedMeal(
  BuildContext context, {
  required IntakeTypeEntity type,
  required DateTime day,
}) async {
  // Taken before the sheet opens: the list that called this can be gone by
  // the time a meal is picked.
  final navigatorContext = Navigator.of(context).context;
  final meal = await showModalBottomSheet<SavedMeal>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _SavedMealsSheet(),
  );
  if (meal == null || !navigatorContext.mounted) return;
  final bloc = locator<MealDetailBloc>();
  for (final item in meal.items) {
    if (!navigatorContext.mounted) return;
    await bloc.addIntake(
      navigatorContext,
      item.unit,
      item.amount.toString(),
      type,
      MealEntity.fromMealDBO(item.meal),
      day,
    );
  }
  locator<HomeBloc>().add(const LoadItemsEvent());
  locator<DiaryBloc>().add(const LoadDiaryYearEvent());
  locator<CalendarDayBloc>().add(RefreshCalendarDayEvent());
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.saveMealAction),
      content: Semantics(
        identifier: 'saved-meal-name',
        child: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(labelText: s.savedMealNameLabel),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.dialogCancelLabel),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(_controller.text.trim()),
          child: Text(s.evaluationSaveAction),
        ),
      ],
    );
  }
}

class _SavedMealsSheet extends StatefulWidget {
  const _SavedMealsSheet();

  @override
  State<_SavedMealsSheet> createState() => _SavedMealsSheetState();
}

class _SavedMealsSheetState extends State<_SavedMealsSheet> {
  final _repository = locator<DayJournalRepository>();

  @override
  Widget build(BuildContext context) {
    final meals = _repository.savedMeals();
    if (meals.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(S.of(context).savedMealsEmptyLabel),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      itemCount: meals.length,
      itemBuilder: (context, index) {
        final meal = meals[index];
        final kcal = meal.items
            .map(IntakeEntity.fromIntakeDBO)
            .fold(0.0, (sum, item) => sum + item.totalKcal);
        return ListTile(
          title: Text(meal.name),
          subtitle: Text(
            '${kcal.round()} kcal · '
            '${meal.items.map((i) => i.meal.name ?? '?').join(', ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => Navigator.of(context).pop(meal),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            onPressed: () async {
              await _repository.deleteMeal(meal.id);
              if (mounted) setState(() {});
            },
          ),
        );
      },
    );
  }
}
