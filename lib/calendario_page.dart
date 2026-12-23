import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'comunes.dart';
import 'datos.dart';
import 'logica.dart';

class CalendarioPage extends StatefulWidget {
  const CalendarioPage({super.key});

  @override
  State<CalendarioPage> createState() => _CalendarioPageState();
}

class _CalendarioPageState extends State<CalendarioPage> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _sel = soloDia(DateTime.now());

  Future<void> _texto(
    String titulo,
    String actual,
    void Function(Dia, String) poner,
  ) async {
    final t = await pedirTexto(context, titulo, inicial: actual, lineas: 4);
    if (t == null) return;
    poner(almacen.editarDia(_sel), t.trim());
    almacen.guardar();
  }

  Future<void> _foto() async {
    const tipo = XTypeGroup(
      label: 'Imágenes',
      extensions: ['jpg', 'jpeg', 'png', 'webp'],
      mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
      uniformTypeIdentifiers: ['public.image'],
    );
    final f = await openFile(acceptedTypeGroups: [tipo]);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (bytes.length > 1500000) {
      if (mounted)
        mensaje(
          context,
          'Esa foto pesa más de 1.5 MB. Usa una más ligera (una captura sirve).',
        );
      return;
    }
    almacen.editarDia(_sel).fotos.add(base64Encode(bytes));
    almacen.guardar();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final dia = almacen.dia(_sel);
    final huecos = DateTime(_mes.year, _mes.month, 1).weekday - 1;
    final diasMes = DateTime(_mes.year, _mes.month + 1, 0).day;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Titulo(
                '${meses[_mes.month - 1]} ${_mes.year}',
                sub: 'Cronograma del profe',
              ),
            ),
            IconButton(
              tooltip: 'Mes anterior',
              onPressed: () =>
                  setState(() => _mes = DateTime(_mes.year, _mes.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Mes siguiente',
              onPressed: () =>
                  setState(() => _mes = DateTime(_mes.year, _mes.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final l in ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Center(
                child: Text(l, style: const TextStyle(color: Colors.white60)),
              ),
            for (var i = 0; i < huecos; i++) const SizedBox(),
            for (var n = 1; n <= diasMes; n++)
              _celda(DateTime(_mes.year, _mes.month, n), color),
          ],
        ),
        Etiqueta(
          '${nombresDia[_sel.weekday - 1]} ${_sel.day} de ${meses[_sel.month - 1]}',
        ),
        Card(
          child: ListTile(
            title: const Text('Rutina'),
            subtitle: Text(
              dia.rutina.isEmpty ? 'Toca para escribirla' : dia.rutina,
            ),
            onTap: () => _texto('Rutina', dia.rutina, (d, t) => d.rutina = t),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('Notas del día'),
            subtitle: Text(
              dia.notas.isEmpty ? 'Toca para escribirlas' : dia.notas,
            ),
            onTap: () => _texto('Notas', dia.notas, (d, t) => d.notas = t),
          ),
        ),
        if (dia.fotos.isNotEmpty)
          SizedBox(
            height: 110,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < dia.fotos.length; i++)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: InkWell(
                      onTap: () => _ver(i),
                      child: Image.memory(
                        base64Decode(dia.fotos[i]),
                        width: 100,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: _foto,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Agregar imagen'),
        ),
        TextButton(
          onPressed: dia.rutina.isEmpty
              ? null
              : () {
                  final otro = sumarDias(_sel, 7);
                  if (almacen.dia(otro).rutina.isNotEmpty) {
                    mensaje(context, 'Ese día ya tiene rutina.');
                    return;
                  }
                  almacen.editarDia(otro).rutina = dia.rutina;
                  almacen.guardar();
                  mensaje(context, 'Rutina copiada al ${fechaCorta(otro)}');
                },
          child: const Text('Repetir rutina la próxima semana'),
        ),
        SwitchListTile(
          title: const Text('Este día no hay clase'),
          subtitle: const Text('Se repone en las mensualidades vigentes'),
          value: dia.cancelado,
          onChanged: (v) {
            almacen.editarDia(_sel).cancelado = v;
            almacen.guardar();
          },
        ),
        if (almacen.alumnos.isNotEmpty && !dia.cancelado) ...[
          Etiqueta('Asistencia (${dia.asistentes.length})'),
          for (final a in almacen.alumnos)
            CheckboxListTile(
              title: Text(a.nombre),
              value: dia.asistentes.contains(a.id),
              onChanged: (v) {
                final d = almacen.editarDia(_sel);
                if (v == true) {
                  d.asistentes.add(a.id);
                } else {
                  d.asistentes.remove(a.id);
                }
                almacen.guardar();
              },
            ),
        ],
      ],
    );
  }

  Widget _celda(DateTime d, Color color) {
    final info = almacen.dia(d);
    final elegido = d == _sel;
    final conAlgo =
        info.rutina.isNotEmpty ||
        info.notas.isNotEmpty ||
        info.fotos.isNotEmpty;
    final sinClase = !almacen.diasClase.contains(d.weekday);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        onTap: () => setState(() => _sel = d),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: elegido ? color : (conAlgo ? Colors.white12 : null),
            border: info.cancelado
                ? Border.all(color: const Color(0xFFD9B25F), width: 2)
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            '${d.day}',
            style: TextStyle(
              color: sinClase && !elegido ? Colors.white38 : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  void _ver(int i) {
    final foto = base64Decode(almacen.dia(_sel).fotos[i]);
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: Image.memory(foto),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                almacen.editarDia(_sel).fotos.removeAt(i);
                almacen.guardar();
              },
              child: const Text('Quitar imagen'),
            ),
          ],
        ),
      ),
    );
  }
}
