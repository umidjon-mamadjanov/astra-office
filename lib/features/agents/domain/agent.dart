class Agent {
  const Agent({
    required this.id,
    required this.companyId,
    required this.name,
    required this.role,
    required this.instructions,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String companyId;
  final String name;
  final String role;
  final String instructions;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
}
