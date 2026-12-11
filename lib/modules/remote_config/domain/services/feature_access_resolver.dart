/// Полный доступ (премиум, оплаты, загрузки, LM2) vs review-режим для не РФ.
///
/// Правила:
/// - `is_examination = false` → полный доступ всем (РФ и не РФ).
/// - `is_examination = true` → полный доступ только РФ; не РФ — урезанный режим.
class FeatureAccessResolver {
  const FeatureAccessResolver();

  bool isFullAccess({
    required bool isExamination,
    required bool isRu,
  }) {
    if (!isExamination) return true;
    return isRu;
  }
}
