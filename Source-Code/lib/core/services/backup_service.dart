/// Placeholder service for local JSON backup & restore.
/// Implement using `path_provider` and `share_plus`, adding a file picker
/// when the offline backup milestone implements restore.
abstract interface class BackupService {
  Future<String> exportToJsonFile();
  Future<void> restoreFromJsonFile(String filePath);
}
