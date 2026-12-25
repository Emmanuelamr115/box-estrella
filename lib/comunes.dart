import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/gestures.dart';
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
          final v = await elegirTiempo(context, titulo, segundos);
          if (v != null) alCambiar(v.clamp(minimo, 3600).toInt());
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

/// Ruedas de minutos y segundos, como en los cronómetros de gimnasio.
Future<int?> elegirTiempo(BuildContext context, String titulo, int segundos) {
  var min = segundos ~/ 60;
  var seg = segundos % 60;
  final cMin = FixedExtentScrollController(initialItem: min);
  final cSeg = FixedExtentScrollController(initialItem: seg);

  Widget rueda(
    String nombre,
    FixedExtentScrollController c,
    int total,
    bool dosCifras,
    ValueChanged<int> alCambiar,
  ) => Expanded(
    child: Column(
      children: [
        Text(nombre, style: const TextStyle(color: Colors.white60)),
        SizedBox(
          height: 200,
          child: CupertinoPicker(
            scrollController: c,
            itemExtent: 44,
            looping: true,
            useMagnifier: true,
            magnification: 1.15,
            onSelectedItemChanged: (i) => alCambiar(i % total),
            children: [
              for (var i = 0; i < total; i++)
                Center(
                  child: Text(
                    dosCifras ? '$i'.padLeft(2, '0') : '$i',
                    style: const TextStyle(
                      fontFamily: 'Oswald',
                      fontSize: 26,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 300,
        // Permite girar las ruedas también arrastrando con el ratón.
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: Row(
            children: [
              rueda('minuto', cMin, 61, false, (v) => min = v),
              rueda('segundo', cSeg, 60, true, (v) => seg = v),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, min * 60 + seg),
          child: const Text('Aceptar'),
        ),
      ],
    ),
  );
}
