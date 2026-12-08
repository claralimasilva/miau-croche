class CrochetProject {
  const CrochetProject({
    required this.id,
    required this.name,
    required this.createdAt,
    this.description = '',
    this.recipeId,
    this.status = 'Em andamento',
    this.startedAt,
    this.targetDate,
    this.completedAt,
    this.imagePaths = const [],
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final String description;
  final String? recipeId;
  final String status;
  final DateTime? startedAt;
  final DateTime? targetDate;
  final DateTime? completedAt;
  final List<String> imagePaths;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'description': description,
        'recipeId': recipeId,
        'status': status,
        'startedAt': startedAt?.toIso8601String(),
        'targetDate': targetDate?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'imagePaths': imagePaths,
      };

  factory CrochetProject.fromJson(Map<String, dynamic> json) =>
      CrochetProject(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        description: json['description'] as String? ?? '',
        recipeId: json['recipeId'] as String?,
        status: json['status'] as String? ?? 'Em andamento',
        startedAt: _date(json['startedAt']),
        targetDate: _date(json['targetDate']),
        completedAt: _date(json['completedAt']),
        imagePaths: _strings(json['imagePaths']),
      );
}

class CrochetRecipe {
  const CrochetRecipe({
    required this.id,
    required this.title,
    this.description = '',
    this.materials = const [],
    this.yarn = '',
    this.yarnQuantity = '',
    this.hook = '',
    this.gauge = '',
    this.instructions = const [],
    this.imagePaths = const [],
    this.isFavorite = false,
  });

  final String id;
  final String title;
  final String description;
  final List<String> materials;
  final String yarn;
  final String yarnQuantity;
  final String hook;
  final String gauge;
  final List<String> instructions;
  final List<String> imagePaths;
  final bool isFavorite;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'materials': materials,
        'yarn': yarn,
        'yarnQuantity': yarnQuantity,
        'hook': hook,
        'gauge': gauge,
        'instructions': instructions,
        'imagePaths': imagePaths,
        'isFavorite': isFavorite,
      };

  factory CrochetRecipe.fromJson(Map<String, dynamic> json) => CrochetRecipe(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        materials: _strings(json['materials']),
        yarn: json['yarn'] as String? ?? '',
        yarnQuantity: json['yarnQuantity'] as String? ?? '',
        hook: json['hook'] as String? ?? '',
        gauge: json['gauge'] as String? ?? '',
        instructions: _strings(json['instructions']),
        imagePaths: _strings(json['imagePaths']),
        isFavorite: json['isFavorite'] as bool? ?? false,
      );
}

class CrochetCounter {
  const CrochetCounter({required this.id, required this.name, this.projectId, this.stitches = 0, this.rows = 0, this.targetStitches, this.targetRows});
  final String id;
  final String name;
  final String? projectId;
  final int stitches;
  final int rows;
  final int? targetStitches;
  final int? targetRows;

  CrochetCounter copyWith({String? name, int? stitches, int? rows, int? targetStitches, int? targetRows, bool clearTargetStitches = false, bool clearTargetRows = false}) => CrochetCounter(
    id: id, name: name ?? this.name, projectId: projectId,
    stitches: stitches ?? this.stitches, rows: rows ?? this.rows,
    targetStitches: clearTargetStitches ? null : targetStitches ?? this.targetStitches,
    targetRows: clearTargetRows ? null : targetRows ?? this.targetRows,
  );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'projectId': projectId, 'stitches': stitches, 'rows': rows, 'targetStitches': targetStitches, 'targetRows': targetRows};
  factory CrochetCounter.fromJson(Map<String, dynamic> json) => CrochetCounter(id: json['id'] as String, name: json['name'] as String, projectId: json['projectId'] as String?, stitches: json['stitches'] as int? ?? 0, rows: json['rows'] as int? ?? 0, targetStitches: json['targetStitches'] as int?, targetRows: json['targetRows'] as int?);
}

class WorkSession {
  const WorkSession({required this.id, required this.startedAt, required this.durationSeconds, this.projectId, this.endedAt});
  final String id;
  final String? projectId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  Map<String, Object?> toJson() => {'id': id, 'projectId': projectId, 'startedAt': startedAt.toIso8601String(), 'endedAt': endedAt?.toIso8601String(), 'durationSeconds': durationSeconds};
  factory WorkSession.fromJson(Map<String, dynamic> json) => WorkSession(id: json['id'] as String, projectId: json['projectId'] as String?, startedAt: DateTime.parse(json['startedAt'] as String), endedAt: json['endedAt'] == null ? null : DateTime.parse(json['endedAt'] as String), durationSeconds: json['durationSeconds'] as int? ?? 0);
}

DateTime? _date(Object? value) =>
    value is String && value.isNotEmpty ? DateTime.tryParse(value) : null;

List<String> _strings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];
