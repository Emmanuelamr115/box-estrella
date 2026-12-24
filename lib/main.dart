import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ajustes_page.dart';
import 'alumnos_page.dart';
import 'calendario_page.dart';
import 'datos.dart';
import 'presets_page.dart';
import 'sonidos.dart';
import 'timer_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await almacen.cargar();
  await prepararAudio();
  runApp(const BoxEstrella());
}

class BoxEstrella extends StatelessWidget {
  const BoxEstrella({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final color = Color(almacen.color);
      return MaterialApp(
        title: 'Club de Box Estrella',
        debugShowCheckedModeBanner: false,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme:
              ColorScheme.fromSeed(
                seedColor: color,
                brightness: Brightness.dark,
              ).copyWith(
                primary: color,
                onPrimary: Colors.white,
                surface: const Color(0xFF0B0B0C),
              ),
          scaffoldBackgroundColor: const Color(0xFF0B0B0C),
          cardTheme: const CardThemeData(color: Color(0xE618181B)),
        ),
        home: const Inicio(),
      );
    },
  );
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _pagina = 0;
  String? _fondoTexto;
  MemoryImage? _fondo;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      if (_fondoTexto != almacen.fondo) {
        _fondoTexto = almacen.fondo;
        _fondo = _fondoTexto == null
            ? null
            : MemoryImage(base64Decode(_fondoTexto!));
      }
      // El timer se mantiene vivo al cambiar de pestaña.
      final paginas = <Widget>[
        TimerPage(),
        _pagina == 1 ? PresetsPage() : const SizedBox(),
        _pagina == 2 ? CalendarioPage() : const SizedBox(),
        _pagina == 3 ? AlumnosPage() : const SizedBox(),
        _pagina == 4 ? AjustesPage() : const SizedBox(),
      ];
      return Scaffold(
        body: Container(
          decoration: _fondo == null
              ? null
              : BoxDecoration(
                  image: DecorationImage(
                    image: _fondo!,
                    fit: BoxFit.cover,
                    colorFilter: const ColorFilter.mode(
                      Colors.black54,
                      BlendMode.darken,
                    ),
                  ),
                ),
          child: SafeArea(
            child: Column(
              children: [
                if (almacen.aviso != null)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade900,
                    padding: const EdgeInsets.all(8),
                    child: Text(almacen.aviso!),
                  ),
                Expanded(
                  child: IndexedStack(index: _pagina, children: paginas),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _pagina,
          onDestinationSelected: (i) => setState(() => _pagina = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.timer), label: 'Timer'),
            NavigationDestination(icon: Icon(Icons.list_alt), label: 'Presets'),
            NavigationDestination(
              icon: Icon(Icons.calendar_month),
              label: 'Calendario',
            ),
            NavigationDestination(icon: Icon(Icons.people), label: 'Alumnos'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Ajustes'),
          ],
        ),
      );
    },
  );
}
