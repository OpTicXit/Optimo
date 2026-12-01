import 'dart:convert';

import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../domain/ajustes.dart';
import '../domain/entidades.dart';
import '../domain/servicios.dart';

/// Historial y ajustes guardados con Hive. Nada sale del teléfono.
class AlmacenLocal {
  AlmacenLocal._(this._historial, this._ajustes);
  final Box<String> _historial;
  final Box<String> _ajustes;

  static Future<AlmacenLocal> abrir() async {
    await Hive.initFlutter('optimo');
    return AlmacenLocal._(await Hive.openBox<String>('historial'), await Hive.openBox<String>('ajustes'));
  }

  RepositorioHistorial get historial => _HistorialHive(_historial);
  RepositorioAjustes get ajustes => _AjustesHive(_ajustes);
}

class _HistorialHive implements RepositorioHistorial {
  _HistorialHive(this._box);
  final Box<String> _box;

  @override
  List<RegistroLimpieza> todos() {
    final out = <RegistroLimpieza>[];
    for (final s in _box.values) {
      try {
        out.add(RegistroLimpieza.fromJson(jsonDecode(s) as Map<String, Object?>));
      } on Object {
        // registro dañado
      }
    }
    out.sort((a, b) => b.fecha.compareTo(a.fecha));
    return out;
  }

  @override
  Future<void> agregar(RegistroLimpieza r) => _box.add(jsonEncode(r.toJson()));

  @override
  Future<void> borrarTodo() => _box.clear();
}

class _AjustesHive implements RepositorioAjustes {
  _AjustesHive(this._box);
  final Box<String> _box;

  @override
  Ajustes leer() {
    final s = _box.get('ajustes');
    if (s == null) return const Ajustes();
    try {
      return Ajustes.fromJson(jsonDecode(s) as Map<String, Object?>);
    } on Object {
      return const Ajustes();
    }
  }

  @override
  Future<void> guardar(Ajustes a) => _box.put('ajustes', jsonEncode(a.toJson()));
}

class HistorialEnMemoria implements RepositorioHistorial {
  HistorialEnMemoria([List<RegistroLimpieza> iniciales = const []]) : _l = [...iniciales];
  final List<RegistroLimpieza> _l;
  @override
  List<RegistroLimpieza> todos() => [..._l]..sort((a, b) => b.fecha.compareTo(a.fecha));
  @override
  Future<void> agregar(RegistroLimpieza r) async => _l.add(r);
  @override
  Future<void> borrarTodo() async => _l.clear();
}
