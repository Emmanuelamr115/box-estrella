import 'package:flutter/material.dart';

import 'comunes.dart';
import 'logica.dart';

/// Teclado tipo calculadora para capturar dinero. Si se le pasa [debe],
/// muestra en vivo el cambio y lo que queda pendiente.
Future<double?> tecladoDinero(
  BuildContext context, {
  required String titulo,
  double inicial = 0,
  double? debe,
  String boton = 'Aceptar',
  String cancelar = 'Cancelar',
}) => showModalBottomSheet<double>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _Teclado(titulo, inicial, debe, boton, cancelar),
);

class _Teclado extends StatefulWidget {
  final String titulo;
  final double inicial;
  final double? debe;
  final String boton;
  final String cancelar;
  const _Teclado(
    this.titulo,
    this.inicial,
    this.debe,
    this.boton,
    this.cancelar,
  );

  @override
  State<_Teclado> createState() => _TecladoState();
}

class _TecladoState extends State<_Teclado> {
  late String _texto = widget.inicial > 0
      ? pesos(widget.inicial).substring(1)
      : '';
  late bool _sugerido = widget.inicial > 0; // la primera tecla lo reemplaza

  double get _valor => double.tryParse(_texto) ?? 0;

  void _tecla(String t) => setState(() {
    if (t == '⌫') {
      if (_texto.isNotEmpty) _texto = _texto.substring(0, _texto.length - 1);
      _sugerido = false;
      return;
    }
    var base = _sugerido ? '' : _texto;
    _sugerido = false;
    if (t == '.') {
      if (!base.contains('.')) base = base.isEmpty ? '0.' : '$base.';
    } else {
      final punto = base.indexOf('.');
      final centavosLlenos = punto >= 0 && base.length - punto > 2;
      final muyGrande = punto < 0 && base.length >= 6;
      if (!centavosLlenos && !muyGrande) base = base == '0' ? t : '$base$t';
    }
    _texto = base;
  });

  Widget _renglon(String nombre, double v, Color color) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(nombre, style: const TextStyle(fontSize: 16)),
      Text(
        pesos(v),
        style: TextStyle(fontSize: 20, fontFamily: 'Oswald', color: color),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final debe = widget.debe;
    final diferencia = ((_valor - (debe ?? 0)) * 100).round() / 100;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.titulo, textAlign: TextAlign.center),
            Text(
              '\$${_texto.isEmpty ? '0' : _texto}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Oswald', fontSize: 48),
            ),
            if (debe != null) ...[
              _renglon('Debe', debe, Colors.white),
              _renglon(
                'Cambio que le das',
                diferencia > 0 ? diferencia : 0,
                const Color(0xFFD9B25F),
              ),
              _renglon(
                'Queda debiendo',
                diferencia < 0 ? -diferencia : 0,
                diferencia < 0
                    ? const Color(0xFFFF6B60)
                    : const Color(0xFF7FD18B),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final v in <double>[debe, 50, 100, 200, 500, 1000])
                    ActionChip(
                      label: Text(v == debe ? 'Justo ${pesos(v)}' : pesos(v)),
                      onPressed: () => setState(() {
                        _texto = pesos(v).substring(1);
                        _sugerido = true;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            for (final fila in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['.', '0', '⌫'],
            ])
              Row(
                children: [
                  for (final t in fila)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: () => _tecla(t),
                          child: Text(t, style: const TextStyle(fontSize: 24)),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _valor > 0
                  ? () => Navigator.pop(context, _valor)
                  : null,
              child: Text(widget.boton),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(widget.cancelar),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que se va a cobrar por clases.
class Periodo {
  final String periodo; // 'semana' o 'mes'
  final int cantidad;
  final double precio;
  const Periodo(this.periodo, this.cantidad, this.precio);
}

Future<Periodo?> elegirPeriodo(
  BuildContext context, {
  required double porSemana,
  required double porMes,
}) {
  var periodo = 'mes';
  var cantidad = 1;
  double? precioEscrito;
  return showModalBottomSheet<Periodo>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, cambiar) {
        final semanal = periodo == 'semana';
        final precio =
            precioEscrito ?? (semanal ? porSemana : porMes) * cantidad;
        final unidad = semanal
            ? (cantidad == 1 ? 'semana' : 'semanas')
            : (cantidad == 1 ? 'mes' : 'meses');
        void poner(int n) => cambiar(() {
          cantidad = n;
          precioEscrito = null;
        });
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'semana', label: Text('Por semana')),
                    ButtonSegment(value: 'mes', label: Text('Por mes')),
                  ],
                  selected: {periodo},
                  onSelectionChanged: (s) => cambiar(() {
                    periodo = s.first;
                    precioEscrito = null;
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Menos',
                      onPressed: cantidad > 1
                          ? () => poner(cantidad - 1)
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 160,
                      child: Text(
                        '$cantidad $unidad',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Oswald',
                          fontSize: 28,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Más',
                      onPressed: cantidad < 52
                          ? () => poner(cantidad + 1)
                          : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () async {
                    final v = await tecladoDinero(
                      context,
                      titulo: 'Precio total',
                      inicial: precio,
                    );
                    if (v != null) cambiar(() => precioEscrito = v);
                  },
                  child: Text('Precio: ${pesos(precio)}  ✎'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    Periodo(periodo, cantidad, precio),
                  ),
                  child: const Text('Continuar'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Comprobante que aparece al recibir dinero (y queda en el historial).
Future<void> mostrarRecibo(BuildContext context, Pago p) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Pago guardado'),
    content: Text(
      'El alumno dio: ${pesos(p.dio)}\n'
      'Le diste de cambio: ${pesos(p.cambio)}\n'
      'Se abonó: ${pesos(p.abonado)}\n'
      'Resta: ${pesos(p.resta)}',
      style: const TextStyle(fontSize: 18, height: 1.6),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Listo'),
      ),
    ],
  ),
);

String fechaHora(String iso) {
  final d = DateTime.parse(iso);
  return '${fechaCorta(d)} · ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}
