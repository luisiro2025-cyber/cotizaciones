import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class Guardada {
  int id;
  String fecha, cliente, tel, ub, txt;
  int om, vi, co;
  double area, totalA, totalB;
  Guardada({
    this.id = 0, required this.fecha, required this.cliente, required this.tel,
    required this.ub, required this.txt, required this.om, required this.vi,
    required this.co, required this.area, required this.totalA, required this.totalB,
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'fecha': fecha, 'cliente': cliente, 'tel': tel, 'ub': ub,
        'txt': txt, 'om': om, 'vi': vi, 'co': co, 'area': area,
        'totalA': totalA, 'totalB': totalB,
      };

  factory Guardada.fromJson(Map<String, dynamic> j) => Guardada(
        id: j['id'], fecha: j['fecha'], cliente: j['cliente'], tel: j['tel'],
        ub: j['ub'], txt: j['txt'], om: j['om'], vi: j['vi'], co: j['co'],
        area: (j['area'] as num).toDouble(),
        totalA: (j['totalA'] as num).toDouble(),
        totalB: (j['totalB'] as num).toDouble(),
      );
}

class Almacen {
  static const _k = 'cotizaciones';

  static Future<List<Guardada>> todas() async {
    final p = await SharedPreferences.getInstance();
    final l = (p.getStringList(_k) ?? [])
        .map((s) => Guardada.fromJson(jsonDecode(s)))
        .toList();
    l.sort((a, b) => b.id.compareTo(a.id));
    return l;
  }

  static Future<void> _set(List<Guardada> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, l.map((g) => jsonEncode(g.toJson())).toList());
  }

  static Future<int> guardar(Guardada g) async {
    final l = await todas();
    g.id = l.isEmpty ? 1 : l.first.id + 1;
    l.add(g);
    await _set(l);
    return g.id;
  }

  static Future<void> borrar(int id) async {
    final l = await todas();
    l.removeWhere((g) => g.id == id);
    await _set(l);
  }
}
