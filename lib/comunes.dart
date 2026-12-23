import 'package:flutter/material.dart';

import 'logica.dart';

const meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
const nombresDia = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

String fechaCorta(DateTime d) =>
    '${d.day} ${meses[d.month - 1].substring(0, 3)} ${d.year}';

String pesos(double v) =>
    '\$${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';

double? leerMonto(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  return (v == null || v < 0 || !v.isFinite) ? null : v;
}

void mensaje(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

Future<String?> pedirTexto(
  BuildContext context,
  String titulo, {
  String inicial = '',
  bool numero = false,
  int lineas = 1,
}) {
  final c = TextEditingController(text: inicial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: TextField(
        controller: c,
        autofocus: true,
        minLines: lineas,
        maxLines: lineas == 1 ? 1 : 10,
        keyboardType: numero
            ? const TextInputType.numberWithOptions(decimal: true)
            : (lineas > 1 ? TextInputType.multiline : TextInputType.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, c.text),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}

Future<bool> confirmar(BuildContext context, String pregunta) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(pregunta),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sí'),
        ),
      ],
    ),
  );
  return r ?? false;
}

class Titulo extends StatelessWidget {
  final String texto;
  final String? sub;
  const Titulo(this.texto, {super.key, this.sub});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          texto.toUpperCase(),
          style: const TextStyle(fontFamily: 'Oswald', fontSize: 30),
        ),
        if (sub != null)
          Text(
            sub!,
            style: const TextStyle(
              color: Color(0xFFD9B25F),
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    ),
  );
}

class Etiqueta extends StatelessWidget {
  final String texto;
  const Etiqueta(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
    child: Text(
      texto.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        letterSpacing: 2,
        fontWeight: FontWeight.bold,
        color: Colors.white60,
      ),
    ),
  );
}

/// Fila para elegir una duración con botones − y +, o tocando el número.
class Duracion extends StatelessWidget {
  final String titulo;
  final int segundos;
  final int minimo;
  final int paso;
  final ValueChanged<int> alCambiar;
  const Duracion(
    this.titulo,
    this.segundos,
    this.alCambiar, {
    super.key,
    this.minimo = 0,
    this.paso = 5,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(titulo)),
      IconButton(
        tooltip: 'Menos',
        onPressed: () =>
            alCambiar((segundos - paso).clamp(minimo, 3600).toInt()),
        icon: const Icon(Icons.remove_circle_outline),
      ),
      TextButton(
        onPressed: () async {
          final t = await pedirTexto(
            context,
            '$titulo (min:seg)',
            inicial: reloj(segundos),
          );
          if (t == null) return;
          final p = t.split(':');
          final v = p.length == 2
              ? (int.tryParse(p[0]) ?? -1) * 60 + (int.tryParse(p[1]) ?? -1)
              : int.tryParse(t) ?? -1;
          if (v >= minimo && v <= 3600) alCambiar(v);
        },
        child: Text(
          reloj(segundos),
          style: const TextStyle(
            fontSize: 18,
            fontFamily: 'Oswald',
            color: Colors.white,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Más',
        onPressed: () =>
            alCambiar((segundos + paso).clamp(minimo, 3600).toInt()),
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
}
