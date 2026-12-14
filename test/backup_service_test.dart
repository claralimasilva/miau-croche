import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/data/backup_service.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('versioned backup round-trips all records and image bytes', () {
    final source = CrochetBackup(
      createdAt: DateTime.utc(2026, 12, 8),
      data: CrochetAppData(
        stitches: 12,
        rows: 3,
        elapsedSeconds: 900,
        projects: [
          CrochetProject(
            id: 'p1',
            name: 'Bolsa',
            createdAt: DateTime.utc(2026, 12, 1),
            imagePaths: ['/local/photo.jpg'],
          ),
        ],
        recipes: [
          const CrochetRecipe(
            id: 'r1',
            title: 'Bolsa simples',
            materials: ['Fio'],
            imagePaths: ['/local/recipe.png'],
            isFavorite: true,
          ),
        ],
        counters: [
          const CrochetCounter(
            id: 'c1',
            name: 'Corpo',
            projectId: 'p1',
            stitches: 12,
            rows: 3,
            targetStitches: 50,
          ),
        ],
        sessions: [
          WorkSession(
            id: 's1',
            projectId: 'p1',
            startedAt: DateTime.utc(2026, 12, 8, 10),
            endedAt: DateTime.utc(2026, 12, 8, 10, 15),
            durationSeconds: 900,
          ),
        ],
      ),
      images: {
        '/local/photo.jpg': [1, 2, 3, 255],
      },
    );

    final restored = CrochetBackup.decode(source.encode());

    expect(restored.data.stitches, 12);
    expect(restored.data.rows, 3);
    expect(restored.data.elapsedSeconds, 900);
    expect(restored.data.projects.single.name, 'Bolsa');
    expect(restored.data.recipes.single.isFavorite, isTrue);
    expect(restored.data.counters.single.targetStitches, 50);
    expect(restored.data.sessions.single.durationSeconds, 900);
    expect(restored.images['/local/photo.jpg'], [1, 2, 3, 255]);
  });

  test('rejects invalid format, unsupported versions and corrupt images', () {
    expect(
      () => CrochetBackup.decode(jsonEncode({'format': 'other', 'version': 1})),
      throwsFormatException,
    );
    expect(
      () => CrochetBackup.decode(
        jsonEncode({'format': crochetBackupFormat, 'version': 99}),
      ),
      throwsFormatException,
    );
    final corrupt = {
      'format': crochetBackupFormat,
      'version': crochetBackupVersion,
      'createdAt': '2026-12-08T00:00:00Z',
      'data': {
        'stitches': 0,
        'rows': 0,
        'elapsedSeconds': 0,
        'projects': [],
        'recipes': [],
        'counters': [],
        'sessions': [],
      },
      'images': {'photo.jpg': 'not-base64%%%'},
    };
    expect(
      () => CrochetBackup.decode(jsonEncode(corrupt)),
      throwsFormatException,
    );
  });

  test('rejects incomplete or invalid data before restoration', () {
    final invalid = {
      'format': crochetBackupFormat,
      'version': crochetBackupVersion,
      'data': {
        'stitches': -1,
        'rows': 0,
        'elapsedSeconds': 0,
        'projects': [],
        'recipes': [],
        'counters': [],
        'sessions': [],
      },
    };
    expect(
      () => CrochetBackup.decode(jsonEncode(invalid)),
      throwsFormatException,
    );
  });

  test('repository restores all collections and scalar counters', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = LocalCrochetRepository();
    final data = CrochetAppData(
      stitches: 20,
      rows: 4,
      elapsedSeconds: 120,
      projects: [
        CrochetProject(
          id: 'p1',
          name: 'Cachecol',
          createdAt: DateTime.utc(2026, 12, 8),
        ),
      ],
      counters: const [
        CrochetCounter(id: 'c1', name: 'Pontos', stitches: 20, rows: 4),
      ],
    );

    await repository.replaceAll(data);
    final loaded = await repository.load();

    expect(loaded.stitches, 20);
    expect(loaded.rows, 4);
    expect(loaded.elapsedSeconds, 120);
    expect(loaded.projects.single.name, 'Cachecol');
    expect(loaded.counters.single.stitches, 20);
  });
}
