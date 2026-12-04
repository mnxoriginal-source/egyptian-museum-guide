import 'package:flutter/foundation.dart';

import '../../../app/localization/app_strings.dart';
import '../../../shared/models/artifact.dart';

enum AchievementRule { visitedCount, visitedCategory, visitedAll, journeysCompleted }

@immutable
class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.rule,
    this.threshold = 1,
    this.categoryId,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final AchievementRule rule;
  final int threshold;
  final String? categoryId;

  String name(AppStrings s) => s.pick(nameEn, nameAr);
  String description(AppStrings s) => s.pick(descriptionEn, descriptionAr);
}

/// Mirrors the rows seeded into `public.achievements` by migration 20261203000000,
/// and the five badges of the original web prototype.
const achievementDefinitions = <AchievementDef>[
  AchievementDef(id: 'first-discovery', nameEn: 'First Discovery', nameAr: 'أول اكتشاف', descriptionEn: 'View your first artifact.', descriptionAr: 'شاهد أول أثر.', rule: AchievementRule.visitedCount),
  AchievementDef(id: 'pharaoh-explorer', nameEn: 'Pharaoh Explorer', nameAr: 'مستكشف الفراعنة', descriptionEn: 'View an artifact from the Pharaohs collection.', descriptionAr: 'شاهد أثراً من مجموعة الفراعنة.', rule: AchievementRule.visitedCategory, categoryId: 'pharaohs'),
  AchievementDef(id: 'treasure-hunter', nameEn: 'Treasure Hunter', nameAr: 'صائد الكنوز', descriptionEn: 'View an artifact from the Treasures collection.', descriptionAr: 'شاهد أثراً من مجموعة الكنوز.', rule: AchievementRule.visitedCategory, categoryId: 'treasures'),
  AchievementDef(id: 'gods-explorer', nameEn: 'Ancient Gods Explorer', nameAr: 'مستكشف الآلهة القديمة', descriptionEn: 'View an artifact from the Gods collection.', descriptionAr: 'شاهد أثراً من مجموعة الآلهة.', rule: AchievementRule.visitedCategory, categoryId: 'gods'),
  AchievementDef(id: 'tomb-seeker', nameEn: 'Tomb Seeker', nameAr: 'باحث المقابر', descriptionEn: 'View an artifact from the Tombs collection.', descriptionAr: 'شاهد أثراً من مجموعة المقابر.', rule: AchievementRule.visitedCategory, categoryId: 'tombs'),
  AchievementDef(id: 'journey-complete', nameEn: 'Journey Complete', nameAr: 'رحلة مكتملة', descriptionEn: 'Finish a suggested journey.', descriptionAr: 'أكمل رحلة مقترحة.', rule: AchievementRule.journeysCompleted),
  AchievementDef(id: 'museum-explorer', nameEn: 'Museum Explorer', nameAr: 'مستكشف المتحف', descriptionEn: 'View every artifact in the guide.', descriptionAr: 'شاهد كل آثار الدليل.', rule: AchievementRule.visitedAll),
];

/// Returns the ids of unlocked achievements.
Set<String> evaluateAchievements({
  required Set<String> visitedIds,
  required List<Artifact> catalog,
  required int journeysCompleted,
  List<AchievementDef> definitions = achievementDefinitions,
}) {
  final byId = {for (final a in catalog) a.id: a};
  final visitedInCatalog = visitedIds.where(byId.containsKey).toSet();
  final unlocked = <String>{};
  for (final def in definitions) {
    final ok = switch (def.rule) {
      AchievementRule.visitedCount => visitedInCatalog.length >= def.threshold,
      AchievementRule.visitedCategory =>
        visitedInCatalog.where((id) => byId[id]!.categoryId == def.categoryId).length >= def.threshold,
      AchievementRule.visitedAll => catalog.isNotEmpty && visitedInCatalog.length == catalog.length,
      AchievementRule.journeysCompleted => journeysCompleted >= def.threshold,
    };
    if (ok) unlocked.add(def.id);
  }
  return unlocked;
}
