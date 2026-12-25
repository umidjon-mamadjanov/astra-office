class ProviderConnection {
  const ProviderConnection({
    required this.id,
    required this.displayName,
    required this.adapterType,
    required this.baseUrl,
    required this.secretRef,
    required this.modelProfileId,
    required this.modelDisplayName,
    required this.modelId,
    required this.enabled,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final String adapterType;
  final String baseUrl;
  final String secretRef;
  final String modelProfileId;
  final String modelDisplayName;
  final String modelId;
  final bool enabled;
  final DateTime createdAt;
}
