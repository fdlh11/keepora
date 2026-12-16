class MaintenanceTypes {
  static List<String> parse(Map<String, dynamic> data) {
    final rawList = data['maintenanceTypes'];
    if (rawList is List) {
      final cleaned = rawList
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return parseString(
      (data['maintenanceType'] ?? 'Perawatan').toString(),
    );
  }

  static List<String> parseString(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return ['Perawatan'];
    final split = trimmed
        .split('&')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (split.isEmpty) return ['Perawatan'];
    return split;
  }

  static List<String> clean(List<String> types) {
    final cleaned = types
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return ['Perawatan'];
    return cleaned;
  }

  static List<String> resolve({
    List<String>? types,
    String? fallback,
  }) {
    if (types != null) {
      final cleaned = types
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return parseString(fallback ?? 'Perawatan');
  }

  static String format(List<String> types) {
    return clean(types).join(' & ');
  }
}
