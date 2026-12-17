class SavedFileResult {
  const SavedFileResult({
    required this.displayLocation,
    this.uri,
    this.path,
  });

  final String displayLocation;
  final String? uri;
  final String? path;
}
