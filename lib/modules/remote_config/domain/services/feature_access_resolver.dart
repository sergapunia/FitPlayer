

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
