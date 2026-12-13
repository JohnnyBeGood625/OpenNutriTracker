import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:opennutritracker/core/data/dbo/intake_dbo.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';

/// The user's own verdict on a day: a 0-10 rating and free text.
class DayEvaluation {
  final int? rating;
  final String text;

  const DayEvaluation({this.rating, this.text = ''});

  bool get isEmpty => rating == null && text.trim().isEmpty;

  Map<String, dynamic> toJson() => {'rating': rating, 'text': text};

  factory DayEvaluation.fromJson(Map<String, dynamic> json) {
    final rating = (json['rating'] as num?)?.toInt();
    return DayEvaluation(
      rating: rating == null ? null : rating.clamp(0, 10).toInt(),
      text: (json['text'] as String?) ?? '',
    );
  }
}

/// A logged meal section saved under a name, to be logged again later.
class SavedMeal {
  final String id;
  final String name;
  final List<IntakeDBO> items;

  const SavedMeal({required this.id, required this.name, required this.items});

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'items': items.map((item) => item.toJson()).toList(),
  };

  factory SavedMeal.fromJson(Map<String, dynamic> json) => SavedMeal(
    id: json['id'] as String,
    name: json['name'] as String,
    items: (json['items'] as List)
        .map((item) => IntakeDBO.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

/// Day evaluations (keyed `yyyy-MM-dd`) and saved meals of the active
/// profile. Both are stored as JSON strings, so they need no Hive adapter.
class DayJournalRepository {
  final HiveDBProvider _db;

  DayJournalRepository(this._db);

  Listenable listenable() => _db.dayJournalBox.listenable();

  DayEvaluation? evaluation(String dayKey) {
    final raw = _db.dayJournalBox.get(dayKey);
    if (raw == null) return null;
    return DayEvaluation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Map<String, DayEvaluation> allEvaluations() => {
    for (final key in _db.dayJournalBox.keys.cast<String>())
      key: evaluation(key)!,
  };

  Future<void> saveEvaluation(String dayKey, DayEvaluation value) async {
    if (value.isEmpty) {
      await _db.dayJournalBox.delete(dayKey);
    } else {
      await _db.dayJournalBox.put(dayKey, jsonEncode(value.toJson()));
    }
  }

  List<SavedMeal> savedMeals() =>
      _db.savedMealBox.values
          .map(
            (raw) =>
                SavedMeal.fromJson(jsonDecode(raw) as Map<String, dynamic>),
          )
          .toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );

  Future<void> saveMeal(SavedMeal meal) =>
      _db.savedMealBox.put(meal.id, jsonEncode(meal.toJson()));

  Future<void> deleteMeal(String id) => _db.savedMealBox.delete(id);
}
