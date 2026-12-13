import 'package:opennutritracker/core/data/repository/day_journal_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/tracked_day_entity.dart';
import 'package:opennutritracker/core/domain/entity/user_activity_entity.dart';
import 'package:opennutritracker/core/domain/entity/user_entity.dart';
import 'package:opennutritracker/core/utils/extensions.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';

typedef _Nutrient = ({
  String label,
  String unit,
  double? Function(MealNutrimentsEntity) per100,
});

final List<_Nutrient> _nutrients = [
  (label: 'Protein', unit: 'g', per100: (n) => n.proteins100),
  (label: 'Carbohydrates', unit: 'g', per100: (n) => n.carbohydrates100),
  (label: 'Fat', unit: 'g', per100: (n) => n.fat100),
  (label: 'Saturated fat', unit: 'g', per100: (n) => n.saturatedFat100),
  (label: 'Monounsaturated fat', unit: 'g', per100: (n) => n.monounsaturatedFat100),
  (label: 'Polyunsaturated fat', unit: 'g', per100: (n) => n.polyunsaturatedFat100),
  (label: 'Sugars', unit: 'g', per100: (n) => n.sugars100),
  (label: 'Fibre', unit: 'g', per100: (n) => n.fiber100),
  (label: 'Cholesterol', unit: 'mg', per100: (n) => n.cholesterol100),
  (label: 'Sodium', unit: 'mg', per100: (n) => n.sodium100),
  (label: 'Potassium', unit: 'mg', per100: (n) => n.potassium100),
  (label: 'Magnesium', unit: 'mg', per100: (n) => n.magnesium100),
  (label: 'Calcium', unit: 'mg', per100: (n) => n.calcium100),
  (label: 'Iron', unit: 'mg', per100: (n) => n.iron100),
  (label: 'Zinc', unit: 'mg', per100: (n) => n.zinc100),
  (label: 'Phosphorus', unit: 'mg', per100: (n) => n.phosphorus100),
  (label: 'Vitamin A', unit: 'µg', per100: (n) => n.vitaminA100),
  (label: 'Vitamin C', unit: 'mg', per100: (n) => n.vitaminC100),
  (label: 'Vitamin D', unit: 'µg', per100: (n) => n.vitaminD100),
  (label: 'Vitamin B6', unit: 'mg', per100: (n) => n.vitaminB6100),
  (label: 'Vitamin B12', unit: 'µg', per100: (n) => n.vitaminB12100),
  (label: 'Niacin (B3)', unit: 'mg', per100: (n) => n.niacin100),
];

const _instructions = '''
Please evaluate my day of eating, using the data below. Include:
1. A rating of the whole day from 0 to 10 (a whole number).
2. A short commentary.
3. Macronutrients and micronutrients, including how much of each vitamin I got.
4. Supplement suggestions to cover today's shortfalls.
5. Recommendations for tomorrow.

Rules: many foods in my app lack micronutrient data, so a low total may be a gap in the data rather than a shortage. Each total says for how many entries the value is known. Estimate what is missing from typical values for that food, mark estimates as estimates, and say when something is unknown. Vitamins E, K, B1, B2, folate, iodine and selenium are not tracked at all.
Answer in plain text without tables, because I paste it into a text box. Start with "Rating: N/10".''';

/// Plain-text report of one day, to be shared with Claude.
String buildDayReport({
  required DateTime day,
  required Map<String, List<IntakeEntity>> meals,
  required List<UserActivityEntity> activities,
  required String Function(UserActivityEntity) activityName,
  TrackedDayEntity? trackedDay,
  UserEntity? user,
  List<TrackedDayEntity> previousDays = const [],
  Map<String, DayEvaluation> evaluations = const {},
}) {
  String number(double value) =>
      value >= 100 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);

  final out = StringBuffer()
    ..writeln(_instructions)
    ..writeln()
    ..writeln('DATE: ${day.toParsedDay()}');

  if (user != null) {
    out.writeln(
      'ME: age ${user.age}, sex ${user.gender.name}, '
      '${number(user.heightCM)} cm, ${number(user.weightKG)} kg, '
      'weight goal ${user.goal.name}, activity level ${user.pal.name}',
    );
  }
  if (trackedDay != null) {
    String goal(double? value) => value == null ? '?' : number(value);
    out.writeln(
      'DAILY GOALS: ${number(trackedDay.calorieGoal)} kcal, '
      'protein ${goal(trackedDay.proteinGoal)} g, '
      'carbohydrates ${goal(trackedDay.carbsGoal)} g, '
      'fat ${goal(trackedDay.fatGoal)} g',
    );
  }

  final all = <IntakeEntity>[];
  for (final entry in meals.entries) {
    out
      ..writeln()
      ..writeln('${entry.key.toUpperCase()}:');
    if (entry.value.isEmpty) out.writeln('- nothing logged');
    for (final intake in entry.value) {
      all.add(intake);
      final brand = intake.meal.brands;
      out.writeln(
        '- ${intake.meal.name ?? 'unnamed food'}'
        '${brand == null || brand.isEmpty ? '' : ' ($brand)'}: '
        '${number(intake.amount)} ${intake.unit}, '
        '${number(intake.totalKcal)} kcal',
      );
    }
  }

  out
    ..writeln()
    ..writeln('TOTALS: ${number(all.fold(0.0, (s, i) => s + i.totalKcal))} kcal');
  for (final nutrient in _nutrients) {
    var total = 0.0;
    var known = 0;
    for (final intake in all) {
      final value = nutrient.per100(intake.meal.nutriments);
      if (value == null) continue;
      known++;
      total += intake.amount * value / 100;
    }
    out.writeln(
      known == 0
          ? '- ${nutrient.label}: no data'
          : '- ${nutrient.label}: ${number(total)} ${nutrient.unit} '
                '(known for $known of ${all.length} entries)',
    );
  }

  if (activities.isNotEmpty) {
    out
      ..writeln()
      ..writeln('ACTIVITY:');
    for (final activity in activities) {
      out.writeln(
        '- ${activityName(activity)}: ${number(activity.duration)} min, '
        '${number(activity.burnedKcal)} kcal',
      );
    }
  }

  if (previousDays.isNotEmpty) {
    out
      ..writeln()
      ..writeln('PREVIOUS DAYS (context):');
    for (final previous in previousDays) {
      final rating = evaluations[previous.day.toParsedDay()]?.rating;
      out.writeln(
        '- ${previous.day.toParsedDay()}: '
        '${number(previous.caloriesTracked)} of '
        '${number(previous.calorieGoal)} kcal'
        '${rating == null ? '' : ', rated $rating/10'}',
      );
    }
  }
  return out.toString();
}
