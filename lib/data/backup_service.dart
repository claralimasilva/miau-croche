import 'dart:convert';

import '../domain/models.dart';
import 'crochet_repository.dart';

const crochetBackupFormat = 'miau-croche-backup';
const crochetBackupVersion = 1;

class CrochetBackup {
  const CrochetBackup({
    required this.data,
    required this.createdAt,
    this.images = const {},
    this.preferences = const {},
  });

  final CrochetAppData data;
  final DateTime createdAt;
  final Map<String, List<int>> images;
  final Map<String, Object?> preferences;

  int get imageCount => images.length;

  Map<String, Object?> toJson() => {
        'format': crochetBackupFormat,
        'version': crochetBackupVersion,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'data': {
          'stitches': data.stitches,
          'rows': data.rows,
          'elapsedSeconds': data.elapsedSeconds,
          'projects': data.projects.map((item) => item.toJson()).toList(),
          'recipes': data.recipes.map((item) => item.toJson()).toList(),
          'counters': data.counters.map((item) => item.toJson()).toList(),
          'sessions': data.sessions.map((item) => item.toJson()).toList(),
        },
        'preferences': preferences,
        'images': images.map((path, bytes) => MapEntry(path, base64Encode(bytes))),
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory CrochetBackup.decode(String source) {
    if (source.length > 100 * 1024 * 1024) {
      throw const FormatException('O arquivo excede o limite de 100 MB.');
    }
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != crochetBackupFormat) {
      throw const FormatException('Este arquivo não é um backup do Miau Crochê.');
    }
    final version = decoded['version'];
    if (version != crochetBackupVersion) {
      throw FormatException('Versão de backup não compatível: $version.');
    }
    final rawData = decoded['data'];
    if (rawData is! Map<String, dynamic>) {
      throw const FormatException('O backup não contém dados válidos.');
    }
    List<T> readList<T>(String key, T Function(Map<String, dynamic>) parser) {
      final value = rawData[key];
      if (value is! List) {
        throw FormatException('A seção "$key" está ausente ou inválida.');
      }
      return value.map((item) {
        if (item is! Map<String, dynamic>) {
          throw FormatException('Há um registro inválido em "$key".');
        }
        return parser(item);
      }).toList();
    }

    final imagesRaw = decoded['images'] ?? <String, dynamic>{};
    if (imagesRaw is! Map<String, dynamic>) {
      throw const FormatException('A seção de imagens é inválida.');
    }
    final images = <String, List<int>>{};
    for (final entry in imagesRaw.entries) {
      if (entry.value is! String) {
        throw const FormatException('Um arquivo de imagem está inválido.');
      }
      try {
        images[entry.key] = base64Decode(entry.value as String);
      } on FormatException {
        throw const FormatException('Um arquivo de imagem está corrompido.');
      }
    }
    final preferencesRaw = decoded['preferences'];
    if (preferencesRaw != null && preferencesRaw is! Map<String, dynamic>) {
      throw const FormatException('As preferências do backup são inválidas.');
    }
    return CrochetBackup(
      createdAt: DateTime.tryParse(decoded['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      data: CrochetAppData(
        stitches: _readInt(rawData, 'stitches'),
        rows: _readInt(rawData, 'rows'),
        elapsedSeconds: _readInt(rawData, 'elapsedSeconds'),
        projects: readList('projects', CrochetProject.fromJson),
        recipes: readList('recipes', CrochetRecipe.fromJson),
        counters: readList('counters', CrochetCounter.fromJson),
        sessions: readList('sessions', WorkSession.fromJson),
      ),
      images: images,
      preferences: (preferencesRaw as Map<String, dynamic>?)?.cast<String, Object?>() ??
          const {},
    );
  }
}

int _readInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) {
    throw FormatException('O campo "$key" possui um valor inválido.');
  }
  return value;
}
