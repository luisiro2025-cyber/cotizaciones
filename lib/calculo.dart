import 'dart:math' as math;
import 'config.dart';

const double kLam = 5.95, kLamW = 0.30, kLamA = 1.785;
const double kPreOmega = 2.80, kPreVigueta = 2.80;

const Map<String, String> ubn = {
  'std': 'Estándar (resto del país)',
  'anzoategui': 'Anzoátegui',
  'sucre': 'Sucre',
  'bolivar': 'Bolívar',
  'monagas': 'Monagas',
  'maracaibo': 'Maracaibo',
};

final _re = RegExp(r'(\d+(?:[.,]\d+)?)\s*[xX×*]\s*(\d+(?:[.,]\d+)?)');
final _loc = RegExp(r'maracaibo|anzo[aá]tegui|sucre|bol[ií]var|monagas',
    caseSensitive: false);
final _numRe = RegExp(r'(\d+(?:[.,]\d+)?)');
final _quita = RegExp(r'\d+(?:[.,]\d+)?|m2|m²|metros?|cuadrados?|mts?',
    caseSensitive: false);
final _recortaRe = RegExp(r'^[ \t:\-,.]+|[ \t:\-,.]+$');

String _recorta(String s) => s.replaceAll(_recortaRe, '');
double r2(double x) => (x * 100).round() / 100;
double numParse(String s) => double.tryParse(s.replaceAll(',', '.')) ?? 0;

String waNum(String t) {
  var d = t.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';
  if (d.startsWith('00')) d = d.substring(2);
  if (d.isEmpty) return '';
  if (d[0] == '0') {
    d = '58${d.substring(1)}';
  } else if (d.length == 10) {
    d = '58$d';
  }
  return d;
}

String detectar(String t) {
  var s = t.toLowerCase();
  const m = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u'};
  m.forEach((k, v) => s = s.replaceAll(k, v));
  for (final k in ['maracaibo', 'anzoategui', 'sucre', 'bolivar', 'monagas']) {
    if (s.contains(k)) return k;
  }
  return 'std';
}

class Tarifa {
  final double mat, mo, lam, cor;
  const Tarifa(this.mat, this.mo, this.lam, this.cor);
}

Tarifa tarifa(String ub, double area) {
  if (ub == 'maracaibo') return const Tarifa(10.5, 4.5, 12, 6);
  if (ub != 'std') return const Tarifa(13, 8, 13, 8);
  final r = area < 50 ? 13.0 : 12.0;
  return Tarifa(r, 8, r, 8);
}

class Tira {
  final bool emp;
  final int s, t, k;
  final double L;
  Tira(this.emp, this.s, this.t, this.L, this.k);
}

Tira tira(double L, double W) {
  L = r2(L);
  final t = (W / kLamW - 1e-9).ceil();
  final k = (kLam / L + 1e-9).floor();
  if (k < 1) return Tira(true, t * (L / kLam - 1e-9).ceil(), t, L, 0);
  return Tira(false, (t / k).ceil(), t, L, k);
}

class _Amb {
  final String n;
  final double a, b;
  _Amb(this.n, this.a, this.b);
}

class _Glob {
  final String n;
  final double m2;
  _Glob(this.n, this.m2);
}

class Fila {
  final String nombre, medidas, desc;
  final double m2, per;
  final int laminas;
  Fila(this.nombre, this.medidas, this.m2, this.per, this.desc, this.laminas);
}

class Cot {
  final List<Fila> rows;
  final bool glob;
  final double area, per;
  final int base, corn, sin, add;
  final Tarifa t;
  final double mat, lad, cad, oma, vig, A, mo, B;
  final int om, vi, co, perf, torn;
  final String ub;
  Cot({
    required this.rows, required this.glob, required this.area, required this.per,
    required this.base, required this.corn, required this.sin, required this.add,
    required this.t, required this.mat, required this.lad, required this.cad,
    required this.oma, required this.vig, required this.A, required this.mo,
    required this.B, required this.om, required this.vi, required this.co,
    required this.perf, required this.torn, required this.ub,
  });
}

Cot? cotizar(String txt, String ub, int om, int vi, int co) {
  final amb = <_Amb>[];
  final glob = <_Glob>[];
  var n = 0;
  for (final raw in txt.split(RegExp(r'\r\n|\n|\r|;'))) {
    final ln = raw.trim();
    if (ln.isEmpty) continue;
    final mm = _re.allMatches(ln).toList();
    if (mm.isNotEmpty) {
      final lab = _recorta(ln.replaceAll(_re, '').replaceAll(_loc, ''));
      for (final m in mm) {
        n++;
        amb.add(_Amb(
          lab.isEmpty ? 'Ambiente $n' : (mm.length > 1 ? '$lab $n' : lab),
          numParse(m.group(1)!),
          numParse(m.group(2)!),
        ));
      }
    } else {
      final m = _numRe.firstMatch(ln);
      if (m != null && numParse(m.group(1)!) > 0) {
        final lab = _recorta(ln.replaceAll(_loc, '').replaceAll(_quita, ''));
        glob.add(_Glob(lab.isEmpty ? 'Área global' : lab, numParse(m.group(1)!)));
      }
    }
  }
  if (amb.isEmpty && glob.isEmpty) return null;

  double area = 0, per = 0;
  int sin = 0;
  final rows = <Fila>[];
  for (final r in amb) {
    if (r.a <= 0 || r.b <= 0) continue;
    final o1 = tira(r.a, r.b), o2 = tira(r.b, r.a);
    var c = (o1.emp ? 1 : 0).compareTo(o2.emp ? 1 : 0);
    if (c == 0) c = o1.s.compareTo(o2.s);
    final b = c <= 0 ? o1 : o2;
    final ar = r.a * r.b, pe = 2 * (r.a + r.b);
    area += ar;
    per += pe;
    sin += b.s;
    rows.add(Fila(
      r.n,
      '${fmtN(r.a)} x ${fmtN(r.b)} m',
      ar,
      pe,
      b.emp
          ? '⚠ Lado mayor a 5.95 m: requiere empate (perfil H)'
          : 'Tiras de ${fmtN(b.L)} m · ${b.t} tiras · ${b.k} corte(s) por lámina',
      b.s,
    ));
  }
  for (final g in glob) {
    final ar = g.m2, pe = 4 * math.sqrt(ar);
    area += ar;
    per += pe;
    final l = (ar / kLamA - 1e-9).ceil();
    sin += l;
    rows.add(Fila(g.n, 'Global (perímetro estimado)', ar, pe, 'Kit base exacto', l));
  }
  if (area <= 0) return null;

  final base = (area / kLamA - 1e-9).ceil();
  final corn = (per / 5.95 - 1e-9).ceil();
  final add = math.max(0, sin - base) + (glob.isNotEmpty ? 5 : 0);
  final t = tarifa(ub, area);
  final mat = r2(area * t.mat);
  final lad = r2(add * t.lam);
  final cad = r2(co * t.cor);
  final oma = r2(om * kPreOmega);
  final vig = r2(vi * kPreVigueta);
  final A = mat + lad + cad + oma + vig;
  final mo = r2(area * t.mo);
  return Cot(
    rows: rows, glob: glob.isNotEmpty, area: area, per: per, base: base,
    corn: corn, sin: sin, add: add, t: t, mat: mat, lad: lad, cad: cad,
    oma: oma, vig: vig, A: A, mo: mo, B: A + mo, om: om, vi: vi, co: co,
    perf: (area * 0.5 - 1e-9).ceil(), torn: (area * 16 - 1e-9).ceil(), ub: ub,
  );
}

// ---------- formato ----------
String f(double v) {
  final s = v.toStringAsFixed(2).split('.');
  final neg = s[0].startsWith('-');
  final ip = neg ? s[0].substring(1) : s[0];
  final buf = StringBuffer();
  for (var i = 0; i < ip.length; i++) {
    if (i > 0 && (ip.length - i) % 3 == 0) buf.write(',');
    buf.write(ip[i]);
  }
  return '${neg ? '-' : ''}$buf.${s[1]}';
}

String fmtN(double v) {
  var s = v.toString();
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return s;
}

String codigo(int id) => 'COT-${id.toString().padLeft(4, '0')}';

String fechaHoy() {
  final d = DateTime.now();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String mensajeWa(Cot R, String cliente, int? id) {
  final pc = (double x) => '\$${f(x * 0.6)} + \$${f(x * 0.4)}';
  final m = StringBuffer();
  m.write('*$empresa $empresaFull*\n📝 *Presupuesto${id != null ? ' ${codigo(id)}' : ''}*\n');
  if (cliente.isNotEmpty) m.write('Cliente: $cliente\n');
  m.write('Fecha: ${fechaHoy()}\nTarifa: ${ubn[R.ub]}\n\n📐 Área total: ${f(R.area)} m²\n');
  for (final x in R.rows) {
    m.write('• ${x.nombre} (${x.medidas}) → ${x.laminas} láminas\n');
  }
  m.write('\n🔹 Kit base: ${R.base} láminas + ${R.corn} cornisas\n🔹 Láminas sin empates: ${R.sin}');
  if (R.add > 0) m.write(' (adicionales: ${R.add})');
  m.write('\n');
  if (R.co > 0) m.write('🔹 Cornisas adicionales: ${R.co}\n');
  if (R.om > 0) m.write('🔹 Omegas adicionales: ${R.om}\n');
  if (R.vi > 0) m.write('🔹 Viguetas adicionales: ${R.vi}\n');
  m.write('\n📦 *Material a entregar:*\n'
      '• Láminas PVC: ${R.base + R.add}\n'
      '• Cornisas 5.95 m: ${R.corn + R.co}\n'
      '• Omegas: ${R.perf + R.om}\n'
      '• Viguetas: ${R.perf + R.vi}\n'
      '• Ángulos: ${R.perf}\n'
      '• Tornillos: ${R.torn}\n');
  m.write('\n💰 *Opción 1 · Solo materiales:* \$${f(R.A)}\n'
      '💰 *Opción 2 · Materiales + instalación:* \$${f(R.B)}\n'
      '🎁 Obsequio en la opción 2: instalación de puntos de luz y cableado interno.\n\n'
      '💳 *Forma de pago:* 60% de anticipo al recibir materiales en obra e iniciar, '
      'y 40% de saldo al culminar la instalación.\n'
      '• Opción 1: ${pc(R.A)}\n• Opción 2: ${pc(R.B)}');
  if (telefonoEmpresa.isNotEmpty) m.write('\n\n📞 $telefonoEmpresa');
  return m.toString();
}
