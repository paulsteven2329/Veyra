import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef Json = Map<String, dynamic>;

class LocalDatabase extends GeneratedDatabase {
  LocalDatabase(super.executor);
  factory LocalDatabase.device() => LocalDatabase(
    LazyDatabase(() async {
      final directory = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
        File(p.join(directory.path, 'veyra.sqlite')),
      );
    }),
  );
  @override
  int get schemaVersion => 2;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE records (kind TEXT NOT NULL,id TEXT NOT NULL,parent TEXT NOT NULL,stamp TEXT NOT NULL,data TEXT NOT NULL,PRIMARY KEY(kind,id))',
      );
      await _index();
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) await _index();
    },
  );
  Future<void> _index() => customStatement(
    'CREATE INDEX IF NOT EXISTS records_lookup ON records(kind,parent,stamp DESC)',
  );
  Future<void> put(
    String kind,
    String id,
    Json value, {
    String parent = '',
    DateTime? date,
  }) async {
    await customStatement('INSERT OR REPLACE INTO records VALUES (?,?,?,?,?)', [
      kind,
      id,
      parent,
      date?.toUtc().toIso8601String() ?? '',
      jsonEncode(value),
    ]);
    notifyUpdates({TableUpdate(kind)});
  }

  Future<Json?> getOne(String kind, String id) async {
    final row = await customSelect(
      'SELECT data FROM records WHERE kind=? AND id=?',
      variables: [Variable(kind), Variable(id)],
    ).getSingleOrNull();
    return row == null ? null : jsonDecode(row.read<String>('data')) as Json;
  }

  Future<List<Json>> rows(
    String kind, {
    String? parent,
    int limit = 100000,
  }) async {
    final result = await customSelect(
      'SELECT data FROM records WHERE kind=? ${parent == null ? "" : "AND parent=?"} ORDER BY stamp DESC,id LIMIT ?',
      variables: [
        Variable(kind),
        if (parent != null) Variable(parent),
        Variable(limit),
      ],
    ).get();
    return result
        .map((r) => jsonDecode(r.read<String>('data')) as Json)
        .toList();
  }

  Stream<List<Json>> watch(String kind, {String? parent, int limit = 100000}) =>
      Stream<String>.multi((sink) {
        final sub = tableUpdates(TableUpdateQuery.onTableName(kind))
            .listen((_) => sink.add(kind));
        sink.add(kind);
        sink.onCancel = sub.cancel;
      }).asyncMap((_) => rows(kind, parent: parent, limit: limit));
  Future<void> remove(String kind, {String? id, String? parent}) async {
    await customStatement(
      'DELETE FROM records WHERE kind=? ${id == null ? "" : "AND id=?"} ${parent == null ? "" : "AND parent=?"}',
      [kind, ?id, ?parent],
    );
    notifyUpdates({TableUpdate(kind)});
  }
}
