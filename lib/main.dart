import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'almacen.dart';
import 'calculo.dart';
import 'config.dart';

void main() => runApp(const CotizacionesApp());

class CotizacionesApp extends StatelessWidget {
  const CotizacionesApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Cotizaciones',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFFCA4213),
        ),
        home: const Inicio(),
      );
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int tab = 0, vCalc = 0, vHist = 0;
  Guardada? abrir;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cotizaciones')),
      body: IndexedStack(index: tab, children: [
        PantallaCalculo(
          key: ValueKey('c$vCalc'),
          inicial: abrir,
          onGuardado: () => setState(() => vHist++),
        ),
        Historial(
          key: ValueKey('h$vHist'),
          onAbrir: (g) => setState(() {
            abrir = g;
            vCalc++;
            tab = 0;
          }),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calculate), label: 'Calcular'),
          NavigationDestination(icon: Icon(Icons.folder), label: 'Guardadas'),
        ],
      ),
    );
  }
}

class PantallaCalculo extends StatefulWidget {
  final Guardada? inicial;
  final VoidCallback onGuardado;
  const PantallaCalculo({super.key, this.inicial, required this.onGuardado});
  @override
  State<PantallaCalculo> createState() => _PantallaCalculoState();
}

class _PantallaCalculoState extends State<PantallaCalculo> {
  final cliente = TextEditingController();
  final tel = TextEditingController();
  final txt = TextEditingController();
  final om = TextEditingController(text: '0');
  final vi = TextEditingController(text: '0');
  final co = TextEditingController(text: '0');
  String ub = 'auto';
  Cot? r;
  int? id;
  bool invalido = false;

  @override
  void initState() {
    super.initState();
    final g = widget.inicial;
    if (g != null) {
      cliente.text = g.cliente;
      tel.text = g.tel;
      txt.text = g.txt;
      om.text = '${g.om}';
      vi.text = '${g.vi}';
      co.text = '${g.co}';
      ub = g.ub;
      id = g.id;
      _calc();
    }
  }

  int _n(TextEditingController c) => math.max(0, int.tryParse(c.text.trim()) ?? 0);

  void _calc() {
    if (txt.text.trim().isEmpty) {
      setState(() {
        r = null;
        invalido = false;
      });
      return;
    }
    final u = ub == 'auto' ? detectar(txt.text) : ub;
    final res = cotizar(txt.text, u, _n(om), _n(vi), _n(co));
    setState(() {
      r = res;
      invalido = res == null;
    });
  }

  Future<void> _guardar() async {
    _calc();
    final R = r;
    if (R == null) return;
    final nid = await Almacen.guardar(Guardada(
      fecha: fechaHoy(),
      cliente: cliente.text.trim(),
      tel: tel.text.trim(),
      ub: ub,
      txt: txt.text,
      om: R.om,
      vi: R.vi,
      co: R.co,
      area: r2(R.area),
      totalA: R.A,
      totalB: R.B,
    ));
    setState(() => id = nid);
    widget.onGuardado();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Guardada como ${codigo(nid)}')));
    }
  }

  Future<void> _whatsapp(Cot R) async {
    final m = mensajeWa(R, cliente.text.trim(), id);
    final uri = Uri.parse('https://wa.me/${waNum(tel.text)}?text=${Uri.encodeComponent(m)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copiar(Cot R) async {
    await Clipboard.setData(ClipboardData(text: mensajeWa(R, cliente.text.trim(), id)));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Presupuesto copiado')));
    }
  }

  Widget _campo(String l, TextEditingController c, {bool numero = false, TextInputType? tipo}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: tipo ?? (numero ? TextInputType.number : TextInputType.text),
          decoration: InputDecoration(labelText: l, border: const OutlineInputBorder()),
        ),
      );

  Widget _card(String t, String v, String s) => SizedBox(
        width: 165,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              Text(v, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              Text(s, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          ),
        ),
      );

  Widget _tabla(List<String> cols, List<List<String>> filas) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 18,
          columns: [for (final c in cols) DataColumn(label: Text(c))],
          rows: [
            for (final fl in filas)
              DataRow(cells: [for (final c in fl) DataCell(Text(c))])
          ],
        ),
      );

  Widget _resultado(Cot R) {
    final t = R.t;
    final precios = <List<String>>[
      ['1', 'Materiales base: ${R.base} láminas + ${R.corn} cornisas (${f(R.area)} m²)',
        '\$${f(t.mat)}/m²', f(R.mat)],
      if (R.add > 0) ['${R.add}', 'Láminas adicionales (sin empates)', '\$${f(t.lam)}', f(R.lad)],
      if (R.co > 0) ['${R.co}', 'Cornisas adicionales', '\$${f(t.cor)}', f(R.cad)],
      if (R.om > 0) ['${R.om}', 'Omegas adicionales', '\$${f(kPreOmega)}', f(R.oma)],
      if (R.vi > 0) ['${R.vi}', 'Viguetas adicionales', '\$${f(kPreVigueta)}', f(R.vig)],
      ['', 'OPCIÓN 1 · SOLO MATERIALES', '', '\$${f(R.A)}'],
      ['1', 'Mano de obra / instalación (${f(R.area)} m²)', '\$${f(t.mo)}/m²', f(R.mo)],
      ['', 'OPCIÓN 2 · MATERIALES + INSTALACIÓN', '', '\$${f(R.B)}'],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(height: 28),
      Text(
        'Presupuesto ${id != null ? codigo(id!) : ''} · ${cliente.text.trim()}',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      Text('${tel.text.trim()} · ${fechaHoy()} · Tarifa: ${ubn[R.ub]}',
          style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _card('Área total', '${f(R.area)} m²', 'Perímetro ${f(R.per)} m'),
        _card('Kit base', '${R.base} láminas · ${R.corn} cornisas', 'Lámina 5.95×0.30 m'),
        _card('Láminas sin empates', '${R.sin}',
            'Adicionales: ${R.add}${R.glob ? ' (incl. 5 por cortes)' : ''}'),
        _card('Total con instalación', '\$${f(R.B)}', 'Solo materiales \$${f(R.A)}'),
      ]),
      const SizedBox(height: 8),
      _tabla(
        ['Ambiente', 'Medidas', 'm²', 'Perímetro', 'Sentido de instalación', 'Láminas'],
        [for (final x in R.rows) [x.nombre, x.medidas, f(x.m2), f(x.per), x.desc, '${x.laminas}']],
      ),
      const SizedBox(height: 14),
      const Text('📦 Material a entregar',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      _tabla(['Material', 'Cálculo', 'Cantidad'], [
        ['Láminas PVC (5.95×0.30)', 'Base ${R.base} + adic. ${R.add}', '${R.base + R.add}'],
        ['Cornisas (5.95 m)',
          '${f(R.per)} ÷ 5.95${R.co > 0 ? ' + ${R.co} adic.' : ''}', '${R.corn + R.co}'],
        ['Omegas', '${f(R.area)} m² × 0.50${R.om > 0 ? ' + ${R.om} adic.' : ''}', '${R.perf + R.om}'],
        ['Viguetas', '${f(R.area)} m² × 0.50${R.vi > 0 ? ' + ${R.vi} adic.' : ''}', '${R.perf + R.vi}'],
        ['Ángulos', '${f(R.area)} m² × 0.50', '${R.perf}'],
        ['Tornillos', '${f(R.area)} m² × 16', '${R.torn}'],
      ]),
      const SizedBox(height: 14),
      _tabla(['Cant.', 'Descripción', 'Precio', 'Total USD'], precios),
      const SizedBox(height: 14),
      _tabla(['Forma de pago', 'Opción 1', 'Opción 2'], [
        ['60% anticipo / 40% saldo', '\$${f(R.A * 0.6)} / \$${f(R.A * 0.4)}',
          '\$${f(R.B * 0.6)} / \$${f(R.B * 0.4)}'],
      ]),
      const Padding(
        padding: EdgeInsets.only(top: 10),
        child: Text('🎁 Obsequio incluido en la Opción 2: instalación de puntos de luz y cableado interno.'),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
          onPressed: () => _whatsapp(R),
          icon: const Icon(Icons.send),
          label: const Text('Enviar por WhatsApp'),
        ),
        OutlinedButton.icon(
          onPressed: () => _copiar(R),
          icon: const Icon(Icons.copy),
          label: const Text('Copiar texto'),
        ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      _campo('Cliente', cliente),
      _campo('Teléfono', tel, tipo: TextInputType.phone),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          value: ub,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ubicación', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: 'auto', child: Text('Detectar del texto (si no, estándar)')),
            for (final e in ubn.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => ub = v ?? 'auto'),
        ),
      ),
      Row(children: [
        Expanded(child: _campo('Omegas adic.', om, numero: true)),
        const SizedBox(width: 8),
        Expanded(child: _campo('Viguetas adic.', vi, numero: true)),
        const SizedBox(width: 8),
        Expanded(child: _campo('Cornisas adic.', co, numero: true)),
      ]),
      TextField(
        controller: txt,
        minLines: 4,
        maxLines: 8,
        decoration: const InputDecoration(
          labelText: 'Medidas, ambientes o metros cuadrados',
          hintText: '4x4,3 2,90x4\nSala 5x3,5\n70 metros cuadrados Maracaibo',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
              onPressed: _calc, icon: const Icon(Icons.calculate), label: const Text('Calcular')),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.tonalIcon(
              onPressed: _guardar, icon: const Icon(Icons.save), label: const Text('Calcular y guardar')),
        ),
      ]),
      if (invalido)
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text('No encontré medidas válidas. Usa el formato 4x4,3 o un metraje como 70 m2.',
              style: TextStyle(color: Colors.redAccent)),
        ),
      if (r != null) _resultado(r!),
      const SizedBox(height: 30),
    ]);
  }
}

class Historial extends StatefulWidget {
  final void Function(Guardada) onAbrir;
  const Historial({super.key, required this.onAbrir});
  @override
  State<Historial> createState() => _HistorialState();
}

class _HistorialState extends State<Historial> {
  late Future<List<Guardada>> fut = Almacen.todas();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Guardada>>(
      future: fut,
      builder: (c, s) {
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final l = s.data!;
        if (l.isEmpty) return const Center(child: Text('Aún no hay cotizaciones guardadas'));
        return ListView.separated(
          itemCount: l.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (c, i) {
            final g = l[i];
            return ListTile(
              title: Text('${codigo(g.id)} · ${g.cliente.isEmpty ? 'Sin cliente' : g.cliente}'),
              subtitle: Text(
                  '${g.fecha} · ${g.area} m²\nMateriales \$${f(g.totalA)} · Con instalación \$${f(g.totalB)}'),
              isThreeLine: true,
              onTap: () => widget.onAbrir(g),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text('¿Borrar ${codigo(g.id)}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
                        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sí')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await Almacen.borrar(g.id);
                    setState(() => fut = Almacen.todas());
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}
