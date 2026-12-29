/// Placeholder service for local JSON backup & restore.
/// Implement using `path_provider`, `share_plus`, and `file_picker`
/// in the offline backup milestone.
abstract interface class BackupService {
  Future<String> exportToJsonFile();
  Future<void> restoreFromJsonFile(String filePath);
}
