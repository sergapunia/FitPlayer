class ContentRootFolderResolver {
  const ContentRootFolderResolver();

  String resolve({
    required bool isExamination,
    required bool isRu,
    String fullContentFolder = 'LM2',
    String reviewContentFolder = 'LM',
  }) {
    if (!isExamination) return fullContentFolder;
    return isRu ? fullContentFolder : reviewContentFolder;
  }
}
