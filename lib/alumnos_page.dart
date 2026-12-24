import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'comunes.dart';
import 'datos.dart';
import 'logica.dart';

class Estado {
  final DateTime? fin; // último día pagado
  final bool semanal; // su último pago fue por semana
  final int clases;
  final double deuda;
  Estado(this.fin, this.clases, this.deuda, {this.semanal = false});

  bool get vencida => fin != null && fin!.isBefore(soloDia(DateTime.now()));
  bool get porVencer =>
      fin != null && !vencida && clases <= (semanal ? 1 : 3);
}

DateTime finDe(Cargo c) => finConReposicion(
  deClave(c.fecha),
  almacen.diasClase,
  almacen.cancelados,
  periodo: c.periodo,
  cantidad: c.cantidad,
);

Estado estadoDe(Alumno a) {
  final mens = a.cargos.where((c) => c.mensualidad).toList()
    ..sort((x, y) => x.fecha.compareTo(y.fecha));
  final deuda = totalDeuda(a.cargos);
  if (mens.isEmpty) return Estado(null, 0, deuda);
  // Si ya se cobró otro periodo por adelantado, se suman las clases.
  var clases = 0;
  for (final c in mens) {
    clases += clasesRestantes(
      DateTime.now(),
      deClave(c.fecha),
      finDe(c),
      almacen.diasClase,
      almacen.cancelados,
    );
  }
  final fin = mens.map(finDe).reduce((x, y) => x.isAfter(y) ? x : y);
  return Estado(fin, clases, deuda, semanal: mens.last.periodo == 'semana');
}

(String, Color) resumen(Estado e) {
  if (e.deuda > 0) return ('Debe ${pesos(e.deuda)}', const Color(0xFFFF6B60));
  if (e.fin == null) return ('Sin pago de clases', Colors.white60);
  if (e.vencida) return ('Vencida', const Color(0xFFFF6B60));
  if (e.porVencer)
    return ('Quedan ${e.clases} clases', const Color(0xFFD9B25F));
  return ('Quedan ${e.clases} clases', const Color(0xFF7FD18B));
}

class AlumnosPage extends StatelessWidget {
  const AlumnosPage({super.key});

  Future<void> _nuevo(BuildContext context) async {
    final n = await pedirTexto(context, 'Nombre del alumno');
    if (n == null || n.trim().isEmpty) return;
    almacen.alumnos.add(
      Alumno(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        nombre: n.trim(),
      ),
    );
    almacen.guardar();
  }

  @override
  Widget build(BuildContext context) {
    final deudaTotal = almacen.alumnos.fold(
      0.0,
      (s, a) => s + totalDeuda(a.cargos),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Titulo(
          'Alumnos',
          sub:
              '${almacen.alumnos.length} ${almacen.alumnos.length == 1 ? 'alumno' : 'alumnos'} · por cobrar ${pesos(deudaTotal)}',
        ),
        for (final a in almacen.alumnos)
          Builder(
            builder: (context) {
              final (texto, color) = resumen(estadoDe(a));
              return Card(
                child: ListTile(
                  title: Text(a.nombre),
                  trailing: Text(
                    texto,
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => FichaAlumno(a.id)),
                  ),
                ),
              );
            },
          ),
        FilledButton.icon(
          onPressed: () => _nuevo(context),
          icon: const Icon(Icons.person_add),
          label: const Text('Agregar alumno'),
        ),
      ],
    );
  }
}

class FichaAlumno extends StatelessWidget {
  final String id;
  const FichaAlumno(this.id, {super.key});

  static const productos = [
    'Vendas',
    'Agua',
    'Bucal',
    'Guantes',
    'Sudadera',
    'Playera',
    'Otro',
  ];

  Future<void> _mensualidad(BuildContext context, Alumno a) async {
    final periodo = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Por semana'),
              onTap: () => Navigator.pop(context, 'semana'),
            ),
            ListTile(
              title: const Text('Por mes'),
              onTap: () => Navigator.pop(context, 'mes'),
            ),
          ],
        ),
      ),
    );
    if (periodo == null || !context.mounted) return;
    final semanal = periodo == 'semana';
    final unidades = semanal ? 'semanas' : 'meses';
    final c = await pedirTexto(
      context,
      '¿Cuántas ${semanal ? 'semanas' : 'mensualidades'} paga?',
      inicial: '1',
      numero: true,
    );
    if (c == null || !context.mounted) return;
    final cantidad = int.tryParse(c.trim());
    if (cantidad == null || cantidad < 1 || cantidad > 52) {
      mensaje(context, 'Escribe un número de $unidades entre 1 y 52.');
      return;
    }
    final unitario = semanal ? almacen.cuotaSemana : almacen.cuota;
    final concepto = cantidad > 1
        ? '$cantidad $unidades'
        : (semanal ? 'Semana' : 'Mensualidad');
    final t = await pedirTexto(
      context,
      'Precio total ($concepto)',
      inicial: (unitario * cantidad).toStringAsFixed(0),
      numero: true,
    );
    if (t == null) return;
    final precio = leerMonto(t);
    if (precio == null) return;

    // Propone empezar al día siguiente del periodo anterior, si sigue vigente.
    final e = estadoDe(a);
    final hoy = soloDia(DateTime.now());
    final sugerido = e.fin != null && !e.fin!.isBefore(hoy)
        ? sumarDias(e.fin!, 1)
        : hoy;
    if (!context.mounted) return;
    final inicio = await showDatePicker(
      context: context,
      helpText: '¿Desde qué día cuenta?',
      initialDate: sugerido,
      firstDate: DateTime(2025),
      lastDate: DateTime(2040),
    );
    if (inicio == null) return;
    // Se recuerda el precio por unidad solo cuando se cobra una: si se cobran
    // varias puede ser con descuento.
    if (cantidad == 1) {
      if (semanal) {
        almacen.cuotaSemana = precio;
      } else {
        almacen.cuota = precio;
      }
    }
    a.cargos.add(
      Cargo(
        concepto: concepto,
        precio: precio,
        fecha: clave(inicio),
        mensualidad: true,
        periodo: periodo,
        cantidad: cantidad,
      ),
    );
    almacen.guardar();
  }

  Future<void> _venta(BuildContext context, Alumno a) async {
    var concepto = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final p in productos)
              ListTile(title: Text(p), onTap: () => Navigator.pop(context, p)),
          ],
        ),
      ),
    );
    if (concepto == null || !context.mounted) return;
    if (concepto == 'Otro') {
      concepto = await pedirTexto(context, '¿Qué se vendió?');
      if (concepto == null || concepto.trim().isEmpty || !context.mounted)
        return;
    }
    final t = await pedirTexto(context, 'Precio de $concepto', numero: true);
    if (t == null) return;
    final precio = leerMonto(t);
    if (precio == null || precio == 0) return;
    a.cargos.add(
      Cargo(
        concepto: concepto.trim(),
        precio: precio,
        fecha: clave(DateTime.now()),
      ),
    );
    almacen.guardar();
  }

  Future<void> _pago(BuildContext context, Alumno a) async {
    final deuda = totalDeuda(a.cargos);
    final t = await pedirTexto(
      context,
      '¿Cuánto entrega? (debe ${pesos(deuda)})',
      numero: true,
    );
    if (t == null) return;
    final recibido = leerMonto(t);
    if (recibido == null || recibido == 0) return;
    final cambio = aplicarPago(a.cargos, recibido);
    almacen.guardar();
    if (!context.mounted) return;
    final falta = totalDeuda(a.cargos);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          cambio > 0 ? 'Dar cambio: ${pesos(cambio)}' : 'Pago registrado',
        ),
        content: Text(
          falta > 0 ? 'Todavía debe ${pesos(falta)}.' : 'Quedó sin adeudo.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  Future<void> _whatsapp(BuildContext context, Alumno a) async {
    var tel = a.telefono.replaceAll(RegExp(r'\D'), '');
    if (tel.length == 10) tel = '52$tel'; // México
    if (tel.length < 11) {
      mensaje(context, 'Primero escribe su teléfono (10 dígitos).');
      return;
    }
    final e = estadoDe(a);
    var texto = 'Hola ${a.nombre}, te escribimos de Club de Box Estrella. ';
    if (e.deuda > 0)
      texto += 'Tienes un saldo pendiente de ${pesos(e.deuda)}. ';
    if (e.fin != null) {
      texto += e.vencida
          ? 'Tu pago de clases venció el ${fechaCorta(e.fin!)}.'
          : 'Tu pago de clases vence el ${fechaCorta(e.fin!)}.';
    }
    final ok = await launchUrl(
      Uri.https('wa.me', '/$tel', {'text': texto}),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) mensaje(context, 'No se pudo abrir WhatsApp.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final i = almacen.alumnos.indexWhere((x) => x.id == id);
      if (i < 0) return const Scaffold();
      final a = almacen.alumnos[i];
      final e = estadoDe(a);
      final (texto, color) = resumen(e);
      final asistencias = almacen.dias.values
          .where((d) => d.asistentes.contains(id))
          .length;
      final cargos = [...a.cargos]..sort((x, y) => y.fecha.compareTo(x.fecha));

      return Scaffold(
        appBar: AppBar(title: Text(a.nombre)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              texto,
              style: TextStyle(
                fontFamily: 'Oswald',
                fontSize: 28,
                color: color,
              ),
            ),
            if (e.fin != null)
              Text(
                'Pagado hasta el ${fechaCorta(e.fin!)} · quedan ${e.clases} clases',
              ),
            Text('Asistencias registradas: $asistencias'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => _pago(context, a),
              child: const Text('Registrar pago'),
            ),
            OutlinedButton(
              onPressed: () => _mensualidad(context, a),
              child: const Text('+ Cobrar semana o mes'),
            ),
            OutlinedButton(
              onPressed: () => _venta(context, a),
              child: const Text('+ Venta (vendas, agua, guantes...)'),
            ),
            OutlinedButton.icon(
              onPressed: () => _whatsapp(context, a),
              icon: const Icon(Icons.chat),
              label: const Text('Recordar por WhatsApp'),
            ),
            ListTile(
              title: const Text('Teléfono'),
              subtitle: Text(
                a.telefono.isEmpty ? 'Toca para agregarlo' : a.telefono,
              ),
              onTap: () async {
                final t = await pedirTexto(
                  context,
                  'Teléfono (10 dígitos)',
                  inicial: a.telefono,
                );
                if (t == null) return;
                a.telefono = t.trim();
                almacen.guardar();
              },
            ),
            const Etiqueta('Movimientos'),
            for (final c in cargos)
              Card(
                child: ListTile(
                  title: Text('${c.concepto} · ${pesos(c.precio)}'),
                  subtitle: Text(
                    c.mensualidad
                        ? '${fechaCorta(deClave(c.fecha))} al ${fechaCorta(finDe(c))}'
                        : fechaCorta(deClave(c.fecha)),
                  ),
                  trailing: Text(
                    c.debe > 0 ? 'Debe ${pesos(c.debe)}' : 'Pagado',
                  ),
                  onLongPress: () async {
                    if (!await confirmar(
                      context,
                      '¿Borrar "${c.concepto}" de ${pesos(c.precio)}?',
                    ))
                      return;
                    a.cargos.remove(c);
                    almacen.guardar();
                  },
                ),
              ),
            if (cargos.isNotEmpty)
              const Text(
                'Deja presionado un movimiento para borrarlo.',
                style: TextStyle(color: Colors.white60),
              ),
            TextButton(
              onPressed: () async {
                if (!await confirmar(
                  context,
                  '¿Borrar a ${a.nombre} y todo su historial?',
                ))
                  return;
                if (!context.mounted) return;
                Navigator.pop(context);
                almacen.alumnos.removeWhere((x) => x.id == id);
                almacen.guardar();
              },
              child: const Text('Borrar alumno'),
            ),
          ],
        ),
      );
    },
  );
}
