// NutriGym - Proyecto Integrador Etapa 3
// App móvil hecha con Flutter y Firebase (Authentication + Cloud Firestore).
// Funciones: registro/inicio de sesión, CRUD de comidas, CRUD de entrenamientos,
// resumen del día y perfil.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

const Color verde = Color(0xFF2E7D32);
const double metaCalorias = 2200;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const NutriGymApp());
}

// ---------------------------------------------------------------------------
// Utilidades
// ---------------------------------------------------------------------------

/// Muestra los números sin ".0" cuando son enteros (420.0 -> 420).
String formato(dynamic v) {
  if (v is num) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }
  return '$v';
}

/// Colección de Firestore del usuario que inició sesión:
/// users/{uid}/{nombre}. Cada persona solo ve sus propios datos.
CollectionReference<Map<String, dynamic>> coleccionDe(String nombre) {
  final uid = FirebaseAuth.instance.currentUser!.uid;
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection(nombre);
}

bool esHoy(dynamic fecha) {
  if (fecha is! Timestamp) return false;
  final d = fecha.toDate();
  final h = DateTime.now();
  return d.year == h.year && d.month == h.month && d.day == h.day;
}

double comoNumero(dynamic v) => v is num ? v.toDouble() : 0;

// ---------------------------------------------------------------------------
// Configuración de las dos listas (comidas y entrenamientos)
// ---------------------------------------------------------------------------

class Campo {
  final String clave;
  final String etiqueta;
  final String unidad;
  final bool numero;
  const Campo(this.clave, this.etiqueta, {this.unidad = '', this.numero = false});
}

class Config {
  final String coleccion;
  final String titulo;
  final String singular;
  final List<Campo> campos;
  const Config(this.coleccion, this.titulo, this.singular, this.campos);
}

const Config comidasCfg = Config('comidas', 'Comidas', 'comida', [
  Campo('nombre', 'Alimento'),
  Campo('calorias', 'Calorías', unidad: 'kcal', numero: true),
  Campo('proteinas', 'Proteínas', unidad: 'g', numero: true),
  Campo('carbohidratos', 'Carbohidratos', unidad: 'g', numero: true),
  Campo('grasas', 'Grasas', unidad: 'g', numero: true),
]);

const Config entrenosCfg =
    Config('entrenamientos', 'Entrenar', 'entrenamiento', [
  Campo('ejercicio', 'Ejercicio'),
  Campo('series', 'Series', numero: true),
  Campo('repeticiones', 'Repeticiones', numero: true),
  Campo('peso', 'Peso', unidad: 'kg', numero: true),
]);

// ---------------------------------------------------------------------------
// App y control de sesión
// ---------------------------------------------------------------------------

class NutriGymApp extends StatelessWidget {
  const NutriGymApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriGym',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: verde),
        appBarTheme: const AppBarTheme(
          backgroundColor: verde,
          foregroundColor: Colors.white,
        ),
      ),
      // Si hay sesión abierta muestra la app; si no, la pantalla de acceso.
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return snap.hasData ? const HomePage() : const AuthPage();
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pantalla 1: Inicio de sesión y registro
// ---------------------------------------------------------------------------

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _esRegistro = false;
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  String _mensaje(String codigo) {
    switch (codigo) {
      case 'invalid-email':
        return 'El correo no es válido.';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres.';
      case 'email-already-in-use':
        return 'Ya existe una cuenta con ese correo.';
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Correo o contraseña incorrectos.';
      default:
        return 'Ocurrió un error. Intenta de nuevo.';
    }
  }

  Future<void> _enviar() async {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Escribe tu correo y tu contraseña.');
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      if (_esRegistro) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: pass);
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: pass);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _mensaje(e.code));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CircleAvatar(
                  radius: 40,
                  backgroundColor: verde,
                  child: Text('N',
                      style: TextStyle(
                          fontSize: 40,
                          color: Colors.white,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 12),
                const Text('NutriGym',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 28,
                        color: verde,
                        fontWeight: FontWeight.bold)),
                const Text('Tu comida y tu entrenamiento en un solo lugar',
                    textAlign: TextAlign.center),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Correo', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Contraseña', border: OutlineInputBorder()),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _cargando ? null : _enviar,
                  child: Text(_cargando
                      ? 'Espera...'
                      : (_esRegistro ? 'Crear cuenta' : 'Iniciar sesión')),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _esRegistro = !_esRegistro;
                    _error = null;
                  }),
                  child: Text(_esRegistro
                      ? 'Ya tengo cuenta. Iniciar sesión'
                      : 'No tengo cuenta. Crear una'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pantalla principal con barra de navegación inferior
// ---------------------------------------------------------------------------

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _indice = 0;

  final List<Widget> _paginas = const [
    ResumenPage(),
    RegistroPage(cfg: comidasCfg),
    RegistroPage(cfg: entrenosCfg),
    PerfilPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _indice, children: _paginas),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: (i) => setState(() => _indice = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
          NavigationDestination(
              icon: Icon(Icons.restaurant_outlined), label: 'Comidas'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center), label: 'Entrenar'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Perfil'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pantalla 2: Resumen del día (lee los datos de Firestore)
// ---------------------------------------------------------------------------

class ResumenPage extends StatelessWidget {
  const ResumenPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hoy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: coleccionDe('comidas').snapshots(),
            builder: (context, snap) {
              double kcal = 0, prot = 0, carb = 0, gras = 0;
              if (snap.hasData) {
                for (final d in snap.data!.docs) {
                  final x = d.data();
                  if (esHoy(x['fecha'])) {
                    kcal += comoNumero(x['calorias']);
                    prot += comoNumero(x['proteinas']);
                    carb += comoNumero(x['carbohidratos']);
                    gras += comoNumero(x['grasas']);
                  }
                }
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Calorías de hoy',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(
                        '${formato(kcal)} / ${formato(metaCalorias)} kcal',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                                fontWeight: FontWeight.bold, color: verde),
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (kcal / metaCalorias).clamp(0.0, 1.0).toDouble(),
                        minHeight: 10,
                      ),
                      const SizedBox(height: 12),
                      Text('Proteínas: ${formato(prot)} g'),
                      Text('Carbohidratos: ${formato(carb)} g'),
                      Text('Grasas: ${formato(gras)} g'),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: coleccionDe('entrenamientos').snapshots(),
            builder: (context, snap) {
              int n = 0;
              if (snap.hasData) {
                for (final d in snap.data!.docs) {
                  if (esHoy(d.data()['fecha'])) n++;
                }
              }
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.fitness_center, color: verde),
                  title: const Text('Ejercicios registrados hoy'),
                  trailing: Text('$n',
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pantallas 3 y 4: Lista con CRUD (sirve para comidas y para entrenamientos)
//   C = botón + (agregar)        R = lista en tiempo real (leer)
//   U = tocar un registro (editar)   D = ícono de bote de basura (borrar)
// ---------------------------------------------------------------------------

class RegistroPage extends StatelessWidget {
  final Config cfg;
  const RegistroPage({super.key, required this.cfg});

  String _subtitulo(Map<String, dynamic> datos) {
    final partes = <String>[];
    for (final c in cfg.campos.skip(1)) {
      partes.add('${c.etiqueta} ${formato(datos[c.clave])}${c.unidad.isEmpty ? '' : ' ${c.unidad}'}');
    }
    return partes.join(' · ');
  }

  void _abrirFormulario(BuildContext context,
      {QueryDocumentSnapshot<Map<String, dynamic>>? doc}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _Formulario(cfg: cfg, doc: doc),
      ),
    );
  }

  Future<void> _borrar(
      BuildContext context, DocumentReference<Map<String, dynamic>> ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar registro?'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (ok == true) {
      await ref.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(cfg.titulo)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _abrirFormulario(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: coleccionDe(cfg.coleccion)
            .orderBy('fecha', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
                child: Text('Aún no hay registros. Toca + para agregar.'));
          }
          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (context, i) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final d = docs[i];
              final datos = d.data();
              return ListTile(
                title: Text('${datos[cfg.campos.first.clave]}'),
                subtitle: Text(_subtitulo(datos)),
                onTap: () => _abrirFormulario(context, doc: d),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _borrar(context, d.reference),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Formulario extends StatefulWidget {
  final Config cfg;
  final QueryDocumentSnapshot<Map<String, dynamic>>? doc;
  const _Formulario({required this.cfg, this.doc});

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _llave = GlobalKey<FormState>();
  final Map<String, TextEditingController> _ctrl = {};
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final datos = widget.doc?.data();
    for (final c in widget.cfg.campos) {
      _ctrl[c.clave] = TextEditingController(
          text: datos == null ? '' : formato(datos[c.clave]));
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_llave.currentState!.validate()) return;
    setState(() => _guardando = true);
    final datos = <String, dynamic>{};
    for (final c in widget.cfg.campos) {
      final texto = _ctrl[c.clave]!.text.trim();
      datos[c.clave] =
          c.numero ? double.parse(texto.replaceAll(',', '.')) : texto;
    }
    try {
      if (widget.doc == null) {
        datos['fecha'] = Timestamp.now();
        await coleccionDe(widget.cfg.coleccion).add(datos); // CREATE
      } else {
        await widget.doc!.reference.update(datos); // UPDATE
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.doc != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Form(
        key: _llave,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editando
                    ? 'Editar ${widget.cfg.singular}'
                    : 'Agregar ${widget.cfg.singular}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              for (final c in widget.cfg.campos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _ctrl[c.clave],
                    keyboardType: c.numero
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: c.unidad.isEmpty
                          ? c.etiqueta
                          : '${c.etiqueta} (${c.unidad})',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Campo obligatorio';
                      if (c.numero) {
                        final n = double.tryParse(t.replaceAll(',', '.'));
                        if (n == null) return 'Escribe un número';
                        if (n < 0) return 'No puede ser negativo';
                      }
                      return null;
                    },
                  ),
                ),
              FilledButton(
                onPressed: _guardando ? null : _guardar,
                child: Text(_guardando ? 'Guardando...' : 'Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pantalla 5: Perfil
// ---------------------------------------------------------------------------

class PerfilPage extends StatelessWidget {
  const PerfilPage({super.key});

  @override
  Widget build(BuildContext context) {
    final correo = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            const CircleAvatar(
              radius: 44,
              backgroundColor: verde,
              child: Icon(Icons.person, size: 48, color: Colors.white),
            ),
            const SizedBox(height: 12),
            Text(correo,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
