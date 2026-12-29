/// Placeholder service for CSV stock register export.
/// Implement using `path_provider` and `share_plus`
/// in the reports/export milestone.
abstract interface class CsvExportService {
  Future<String> exportStockRegisterCsv();
}
