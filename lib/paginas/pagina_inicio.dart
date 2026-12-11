import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;
import '../servicio_bd.dart';
import '../modelos/imagen_perfil.dart';
import '../modelos/perfil.dart';
import '../servicios/servicio_chat.dart';
import '../servicios/recordatorios.dart';
import '../servicios/servicio_push.dart';
import '../servicios/servicio_seguridad.dart';
import '../servicios/sesion_actual.dart';
import '../paginas/pagina_diverkoru.dart';
import '../paginas/pagina_mensajes.dart';
import '../paginas/pagina_moderacion.dart';
import '../paginas/pagina_nueva_contrasena.dart';
import '../paginas/pagina_politica.dart';
import '../servicios/servicio_privacidad.dart';
import '../servicios/servicio_institucion.dart';
import '../paginas/pagina_grupos.dart';
import '../paginas/pagina_elegir_curso.dart';
import '../paginas/pagina_panel_korulab.dart';
import '../tema/tema_korulab.dart';
import '../widgets/aviso_reciente.dart';
import '../widgets/ui_koru.dart';
import '../modelos/modelos_discusion.dart';
import '../servicio_notificaciones.dart';
import '../paginas/pagina_discusion.dart';
import '../paginas/pagina_login.dart';
import '../paginas/pagina_tienda.dart';
import '../paginas/pagina_ruta_eko.dart';
import '../pagina_perfil.dart';
import '../servicios/estadisticas_progreso.dart';
import '../paginas_soporte.dart';
import '../widgets/selector_cuentas.dart';
import '../cursos_docentes.dart';
import '../widgets/tarjeta_progreso.dart';
import '../widgets/mascota_flotante.dart';
import '../widgets/mascota_guia.dart';
import '../servicios/koru_controlador.dart';
import '../servicios/servicio_biometrico.dart';
import '../widgets/boton_chats.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/explora_inicio.dart';
import '../paginas/pagina_tareas.dart';
import '../paginas/pagina_panel_curso.dart';
import '../servicios/servicio_logros.dart';

part 'inicio/inicio_tableros.dart';
part 'inicio/inicio_korublog.dart';
part 'inicio/inicio_menu.dart';

// Página principal del usuario - muestra lecciones, actividades especiales y progreso
class HomePage extends StatefulWidget {
  final String username;
  const HomePage({super.key, required this.username});

  @override
  State<HomePage> createState() => _HomePageState();
}

// Estado de la página principal - gestiona navegación entre secciones y contenido dinámico
class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  /// Tras este tiempo fuera de la app, al volver se pide la huella otra vez.
  static const _tiempoParaBloquear = Duration(minutes: 1);

  /// Cuándo salió la app a segundo plano (null si está a la vista).
  DateTime? _salioEn;

  /// Pantalla de bloqueo mientras se verifica la huella al volver.
  bool _bloqueada = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.hidden) {
      // Abrir la ventana de la huella también pausa la app: no cuenta.
      if (!BiometricAuthService.verificando) _salioEn ??= DateTime.now();
    } else if (estado == AppLifecycleState.resumed) {
      final salio = _salioEn;
      _salioEn = null;
      if (salio != null &&
          DateTime.now().difference(salio) >= _tiempoParaBloquear) {
        unawaited(_bloquearYVerificar());
      }
    }
  }

  /// Si la cuenta tiene la huella activada, tapa la app y la pide.
  Future<void> _bloquearYVerificar() async {
    final activada = await BiometricAuthService.isBiometricEnabled(
      _currentUsername,
    );
    final disponible = await BiometricAuthService.isBiometricAvailable();
    if (!activada || !disponible || !mounted) return;
    BiometricAuthService.olvidarVerificacion();
    setState(() => _bloqueada = true);
    await _pedirHuellaAlVolver();
  }

  Future<void> _pedirHuellaAlVolver() async {
    final ok = await BiometricAuthService.authenticate(
      reason: 'Verifica tu identidad para volver a Korulab',
    );
    if (!mounted) return;
    if (ok) setState(() => _bloqueada = false);
  }

  Widget _pantallaBloqueo(ThemeData theme) {
    final koru = context.koru;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: koru.degradadoHero),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_rounded, size: 56, color: koru.textoHero),
                  const SizedBox(height: 16),
                  Text(
                    'Korulab está bloqueado',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: koru.textoHero,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Verifica tu identidad para seguir.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: koru.textoHero.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: koru.textoHero,
                      foregroundColor: koru.hoja,
                      minimumSize: const Size(220, 52),
                    ),
                    onPressed: _pedirHuellaAlVolver,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('Desbloquear'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: koru.textoHero,
                    ),
                    onPressed: () async {
                      await DBService.logout();
                      if (!mounted) return;
                      Navigator.of(
                        context,
                      ).pushNamedAndRemoveUntil('/login', (_) => false);
                    },
                    child: const Text('Entrar con contraseña'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;
  DateTime? _lastBackPress;
  late String _currentUsername;
  // Foto, banner, nombre y género salen del perfil compartido en
  // SesionActual: si se editan en otra pantalla, esta se redibuja sola.
  Perfil? get _perfil => SesionActual.instancia.perfil;
  String get _displayName => _perfil?.displayName ?? '';
  String? get _gender => _perfil?.gender;
  ImagenPerfil? get _profilePhoto => _perfil?.foto;
  ImagenPerfil? get _banner => _perfil?.banner;
  String _userRole = DBService.roleStudent;
  bool _isAdmin = false;

  /// Equipo KORULAB: colegio cuyo Korublog está viendo y la lista.
  int? _colegioKorublog;
  List<ColegioResumen> _colegiosKorublog = [];

  /// Fija, modera y borra en el Korublog (coordinador o equipo KORULAB).
  bool get _moderaKorublog => _isAdmin || ServicioInstitucion.esSuperadmin;
  bool _isTeacher = false;
  final List<DiscussionSpace> _discussionSpaces = [
    DiscussionSpace(
      title: 'Ideas para cuidar el planeta',
      description: 'Comparte acciones sencillas que podemos aplicar cada día.',
      author: DBService.koruColDisplayName,
      authorHandle: DBService.koruColUsername,
      authorRole: DBService.roleAdmin,
      replies: [
        DiscussionReply(
          author: DBService.koruColDisplayName,
          authorHandle: DBService.koruColUsername,
          authorRole: DBService.roleAdmin,
          message: '¡Todas las ideas son bienvenidas!',
        ),
      ],
    ),
    DiscussionSpace(
      title: 'Preguntas sobre las lecciones',
      description: 'Ayuda a otros usuarios y resuelve tus dudas.',
      author: DBService.koruColDisplayName,
      authorHandle: DBService.koruColUsername,
      authorRole: DBService.roleAdmin,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentUsername = DBService.normalizeUsername(widget.username);
    SesionActual.instancia.addListener(_onSesionChanged);
    pedidoVolverAlInicio.addListener(_irAPrimeraPestana);
    _loadDiscussionSpaces();
    _loadKorucolNotes();
    _loadRole();
    _loadProfilePhoto();
    _loadUserProgress();
    _cargarPendientesMensajes();
    // La edad cambia en cada cumpleaños.
    unawaited(DBService.ponerEdadAlDia());
    _canalMensajes = ServicioChat.escuchar(
      'inicio-$_currentUsername',
      (_) => _cargarPendientesMensajes(),
    );
    WidgetsBinding.instance.addObserver(this);
    _controlesDeEntrada();
    unawaited(NotificationService.startListening(_currentUsername));
    // Este teléfono recibirá las notificaciones aunque la app esté cerrada.
    unawaited(ServicioPush.registrar());
    unawaited(ServicioSeguridad.cargarBloqueados());
    progressStats.addListener(_alCambiarProgreso);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final canal = _canalMensajes;
    if (canal != null) unawaited(ServicioChat.dejarDeEscuchar(canal));
    SesionActual.instancia.removeListener(_onSesionChanged);
    pedidoVolverAlInicio.removeListener(_irAPrimeraPestana);
    progressStats.removeListener(_alCambiarProgreso);
    _logrosTimer?.cancel();
    unawaited(NotificationService.stopListening(onlyFor: _currentUsername));
    super.dispose();
  }

  Future<void> _loadUserProgress() async {
    final activatedProtectors = await progressStats.loadCourseProgress(
      _currentUsername,
    );
    if (!mounted || activatedProtectors == 0) return;
    final protectorLabel = activatedProtectors == 1
        ? 'protector de racha'
        : 'protectores de racha';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Se activaron automáticamente $activatedProtectors $protectorLabel.',
        ),
      ),
    );
  }

  void _onSesionChanged() {
    if (mounted) setState(() {});
  }

  /// Carga el perfil propio; DBService lo publica en SesionActual.
  Future<void> _loadProfilePhoto() async {
    final profile = await DBService.getUserProfile(_currentUsername);
    if (!mounted) return;
    setState(() {
      if (profile != null) {
        _currentUsername = DBService.normalizeUsername(profile.username);
      }
      final role = profile?.role ?? DBService.roleStudent;
      _userRole = role;
      _role = role;
      _isRoleLoaded = true;
      _roleLoadError = null;
      _isAdmin = role == DBService.roleAdmin;
      _isTeacher = role == DBService.roleTeacher;
    });
    _alCambiarProgreso();
    unawaited(_cargarReportesPendientes());
  }

  String get _greeting => switch (_gender) {
    'female' => 'Bienvenida',
    'male' => 'Bienvenido',
    _ => 'Bienvenidx',
  };

  String get _currentDisplayName =>
      _displayName.trim().isEmpty ? _currentUsername : _displayName.trim();

  void _cambiarColegioKorublog(int? id) {
    if (id == null || id == _colegioKorublog) return;
    setState(() {
      _colegioKorublog = id;
      _discussionSpaces.clear();
    });
    _loadDiscussionSpaces();
  }

  Future<void> _loadDiscussionSpaces() async {
    // El equipo KORULAB ve el Korublog de un colegio a la vez.
    if (ServicioInstitucion.esSuperadmin) {
      if (_colegiosKorublog.isEmpty) {
        final colegios = await ServicioInstitucion.colegios();
        if (!mounted) return;
        setState(() {
          _colegiosKorublog = colegios;
          _colegioKorublog ??= colegios.isEmpty ? null : colegios.first.id;
        });
      }
      if (_colegioKorublog == null) {
        if (mounted) setState(_discussionSpaces.clear);
        return;
      }
    }
    final storedSpaces = await DBService.getDiscussionSpaces(
      institucion: ServicioInstitucion.esSuperadmin ? _colegioKorublog : null,
    );

    final loadedSpaces = storedSpaces.map((space) {
      final replies = (space['replies'] as List<Map<String, dynamic>>)
          .map(
            (reply) => DiscussionReply(
              id: reply['id'] as int?,
              author: reply['author'] as String,
              authorHandle: reply['author_handle'] as String? ?? '',
              authorRole:
                  reply['author_role'] as String? ?? DBService.roleStudent,
              authorPhoto: reply['author_photo'] as ImagenPerfil?,
              message: reply['message'] as String,
              createdAt: DateTime.tryParse(
                reply['created_at'] as String? ?? '',
              ),
            ),
          )
          .toList();
      return DiscussionSpace(
        id: space['id'] as int,
        title: space['title'] as String,
        description: space['description'] as String,
        isPinned: space['is_pinned'] as bool? ?? false,
        author: space['author'] as String,
        authorHandle: space['author_handle'] as String? ?? '',
        authorRole: space['author_role'] as String? ?? DBService.roleStudent,
        authorPhoto: space['author_photo'] as ImagenPerfil?,
        replies: replies,
      );
    }).toList();

    if (mounted) {
      setState(() {
        _discussionSpaces
          ..clear()
          ..addAll(loadedSpaces);
      });
    }
  }

  /// Lo último que se usó para programar los recordatorios (racha y si ya
  /// estudió hoy); si cambia, se reprograman.
  (int, bool)? _recordatoriosPara;

  /// Programa los recordatorios de racha y sugerencias (solo estudiantes).
  void _alCambiarProgreso() {
    if (!_isRoleLoaded || !progressStats.isCourseProgressLoaded) return;
    if (_role != DBService.roleStudent) {
      if (_recordatoriosPara != null) return;
      _recordatoriosPara = (-1, false);
      unawaited(Recordatorios.cancelarTodos());
      return;
    }
    _programarLogros();
    final ahora = (progressStats.dailyStreak, progressStats.estudioHoy);
    if (ahora == _recordatoriosPara) return;
    _recordatoriosPara = ahora;
    unawaited(Recordatorios.actualizar());
  }

  Timer? _logrosTimer;
  bool _logrosRemotosRevisados = false;

  /// Revisa los logros poco después de un cambio de progreso (agrupa los
  /// cambios seguidos). La primera vez también consulta el servidor.
  void _programarLogros() {
    _logrosTimer?.cancel();
    _logrosTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      final remoto = !_logrosRemotosRevisados;
      _logrosRemotosRevisados = true;
      unawaited(revisarLogros(context, _currentUsername, remoto: remoto));
    });
  }

  /// El botón de casa de otras pantallas pide volver a la primera pestaña.
  void _irAPrimeraPestana() {
    if (mounted && _selectedIndex != 0) _onItemTapped(0);
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 1 && _role != DBService.roleAdmin) _loadKorucolNotes();
  }

  List<Map<String, dynamic>> _korucolNotes = [];

  Future<void> _loadKorucolNotes() async {
    try {
      final notes = await loadManageableLessons(
        _currentUsername,
        DBService.lessonDestinationKorucol,
      );
      if (mounted) setState(() => _korucolNotes = notes);
    } catch (_) {}
  }

  void _openRewardShop() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RewardShopPage(username: _currentUsername),
      ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(username: _currentUsername),
      ),
    );
  }

  void _openProfilePage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilePage(
          username: _currentUsername,
          onProfileChanged: _onProfileChanged,
        ),
      ),
    );
  }

  String _role = DBService.roleStudent;
  bool _isRoleLoaded = false;
  String? _roleLoadError;

  Future<void> _loadRole() async {
    try {
      final role = await DBService.getUserRole(_currentUsername);
      if (!mounted) return;
      if (role != _role || !_isRoleLoaded || _roleLoadError != null) {
        setState(() {
          if (role != _role) _selectedIndex = 0;
          _role = role;
          _userRole = role;
          _isAdmin = role == DBService.roleAdmin;
          _isTeacher = role == DBService.roleTeacher;
          _isRoleLoaded = true;
          _roleLoadError = null;
        });
        _recordatoriosPara = null;
        _alCambiarProgreso();
        unawaited(_cargarReportesPendientes());
        if (role == DBService.roleStudent) unawaited(_bienvenidaDeKoru());
      }
    } catch (error) {
      debugPrint('No se pudo cargar el rol de la cuenta: $error');
      if (mounted) {
        setState(() => _roleLoadError = 'No se pudo verificar tu rol.');
      }
    }
  }

  /// Al entrar: huella (si está activada) y, si la contraseña es temporal,
  /// obligar a crear una propia.
  /// Se completa cuando terminan los pasos obligatorios de la entrada
  /// (grupo, política, contraseña). Con true, ya se puede mostrar la guía de
  /// Koru; con false no (por ejemplo, el inicio se volvió a abrir al unirse
  /// a un grupo y allá se mostrará).
  final _entradaLista = Completer<bool>();

  Future<void> _controlesDeEntrada() async {
    var seguir = false;
    try {
      seguir = await _pasosDeEntrada();
    } finally {
      if (!_entradaLista.isCompleted) _entradaLista.complete(seguir && mounted);
    }
  }

  Future<bool> _pasosDeEntrada() async {
    await _checkBiometricOnEntry();
    if (!mounted) return false;
    // Sin institución todavía: primero tiene que unirse a su grupo. Después
    // se vuelve a abrir el inicio para cargar todo con su colegio.
    final tieneInstitucion = await _revisarInstitucion();
    if (!mounted || !tieneInstitucion) return false;
    // Política de tratamiento de datos: hay que aceptar la versión actual.
    final acepto = await ServicioPrivacidad.revisarAlEntrar(_currentUsername);
    if (!mounted) return false;
    if (!acepto) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return false;
      final aceptada = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const PaginaPolitica(paraAceptar: true),
        ),
      );
      // Si cerró sesión desde la política, no hay nada más que mostrar.
      if (!mounted || aceptada != true) return false;
    }
    if (DBService.debeCambiarContrasena) {
      // Espera a que termine de pintarse el inicio antes de navegar.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return false;
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const NuevaContrasenaPage(),
        ),
      );
      if (!mounted) return false;
    }
    await _elegirCursoAlEntrar();
    return mounted;
  }

  /// Estudiante con varios cursos: lo primero es elegir en cuál entra.
  /// Con uno solo, ese queda de una vez.
  Future<void> _elegirCursoAlEntrar() async {
    if (ServicioInstitucion.esSuperadmin) return;
    try {
      final rol = await DBService.getUserRole(_currentUsername);
      if (rol != DBService.roleStudent) return;
      final cursos = await ServicioInstitucion.misCursos();
      await ServicioInstitucion.recuperarCurso(_currentUsername, cursos);
      if (cursos.length < 2 || !mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await Navigator.of(context).push<Grupo>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              PaginaElegirCurso(username: _currentUsername, obligatorio: true),
        ),
      );
    } catch (e) {
      // Sin conexión no se bloquea la entrada: se queda el último curso.
      debugPrint('No se pudo elegir el curso: $e');
    }
  }

  Future<void> _cambiarCurso() => Navigator.of(context).push<Grupo>(
    MaterialPageRoute(
      builder: (_) => PaginaElegirCurso(username: _currentUsername),
    ),
  );

  /// Guía de la primera vez y saludo de Koru, después de la entrada.
  Future<void> _bienvenidaDeKoru() async {
    if (!await _entradaLista.future || !mounted) return;
    // La guía es para estudiantes; korucol tiene ese rol pero es del equipo.
    if (ServicioInstitucion.esSuperadmin) return;
    await MascotaGuia.mostrarSiEsPrimeraVez(context, _currentUsername);
    if (mounted) _saludoDeKoru();
  }

  Future<void> _checkBiometricOnEntry() async {
    // Ya se verificó al abrir la app (pantalla de carga o login con huella).
    if (BiometricAuthService.verificadoEnEstaApertura) return;
    final biometricEnabled = await BiometricAuthService.isBiometricEnabled(
      _currentUsername,
    );
    final biometricAvailable =
        await BiometricAuthService.isBiometricAvailable();

    if (biometricEnabled && biometricAvailable && mounted) {
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Verifica tu identidad para acceder a Korulab',
      );

      if (!authenticated && mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  void _openSupportReview() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SupportReviewPage(adminUsername: _currentUsername),
      ),
    );
  }

  void _openRoleManagement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoleManagementPage(adminUsername: _currentUsername),
      ),
    );
  }

  void _openStudentProfiles() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            StudentProfilesPage(requesterUsername: _currentUsername),
      ),
    );
  }

  // Solicitudes de amistad y mensajes sin leer, para el contador del menú.
  int _pendientesMensajes = 0;

  final _avisoKey = GlobalKey<AvisoRecienteState>();

  Widget _avisoReciente() => AvisoReciente(
    key: _avisoKey,
    username: _currentUsername,
    onVerTodos: () => _abrirMensajes(pestana: 2),
  );

  Future<void> _publicarAviso() async {
    final enviado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => BroadcastMessagePage(senderUsername: _currentUsername),
      ),
    );
    if (!mounted || enviado != true) return;
    unawaited(_avisoKey.currentState?.recargar());
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Aviso publicado.')));
  }

  /// Solicitudes de amistad recibidas (punto en la foto de la barra).
  int _solicitudesAmistad = 0;

  /// Cuántos chats tienen mensajes sin leer (globo del botón de mensajes).
  int _chatsSinLeer = 0;

  /// Reportes por revisar (solo profes y admins).
  int _reportesPendientes = 0;

  Future<void> _cargarReportesPendientes() async {
    if (_role != DBService.roleTeacher &&
        _role != DBService.roleAdmin &&
        !ServicioInstitucion.esSuperadmin) {
      return;
    }
    final n = await ServicioSeguridad.pendientes();
    if (mounted) setState(() => _reportesPendientes = n);
  }

  /// Devuelve false si tuvo que pedir el código del grupo (en ese caso el
  /// inicio se vuelve a abrir al unirse).
  Future<bool> _revisarInstitucion() async {
    try {
      if (await ServicioInstitucion.cargar()) {
        // Puede ser del equipo KORULAB: cambia la consola y los reportes.
        if (mounted) setState(() {});
        unawaited(_cargarReportesPendientes());
        if (ServicioInstitucion.esSuperadmin) {
          unawaited(_loadDiscussionSpaces());
        }
        return true;
      }
    } catch (e) {
      // Sin conexión no se bloquea: se revisa la próxima vez.
      debugPrint('No se pudo cargar la institución: $e');
      return true;
    }
    if (!mounted) return false;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return false;
    final unido = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const PaginaUnirseGrupo(),
      ),
    );
    if (unido == true && mounted) {
      unawaited(
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/home',
          (_) => false,
          arguments: _currentUsername,
        ),
      );
    }
    return false;
  }

  Future<void> _abrirGrupos() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PaginaGrupos(
        puedeAdministrar:
            _role == DBService.roleAdmin || ServicioInstitucion.esSuperadmin,
      ),
    ),
  );

  Future<void> _abrirPanelKorulab() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PaginaPanelKorulab()),
  );

  Future<void> _abrirModeracion() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ModeracionPage()),
    );
    unawaited(_cargarReportesPendientes());
  }

  /// Escucha mensajes y amistades para mantener los contadores al día.
  RealtimeChannel? _canalMensajes;

  Future<void> _cargarPendientesMensajes() async {
    final p = await ServicioChat.pendientes();
    var chatsSinLeer = 0;
    try {
      final chats = await ServicioChat.misConversaciones();
      chatsSinLeer = chats.where((c) => c.noLeidos > 0).length;
    } catch (e) {
      debugPrint('No se pudieron contar los chats sin leer: $e');
    }
    if (!mounted) return;
    final antes = _chatsSinLeer;
    final primeraVez = !_chatsContados;
    _chatsContados = true;
    setState(() {
      _pendientesMensajes = p.solicitudes + p.noLeidos;
      _solicitudesAmistad = p.solicitudes;
      _chatsSinLeer = chatsSinLeer;
    });
    if (chatsSinLeer > antes) _avisarMensajesConKoru(chatsSinLeer, primeraVez);
  }

  /// Ya se contaron los chats sin leer al menos una vez.
  bool _chatsContados = false;

  /// Koru avisa de los mensajes sin leer; tocar su globo abre los chats.
  /// Al abrir la app espera a que termine el saludo.
  void _avisarMensajesConKoru(int chats, bool primeraVez) {
    if (_role != DBService.roleStudent) return;
    final nombre = _currentDisplayName.trim().split(RegExp(r'\s+')).first;
    Future.delayed(Duration(seconds: primeraVez ? 8 : 0), () {
      if (!mounted) return;
      unawaited(
        KoruControlador.instancia.reaccionar(
          EventoKoru.mensajeNuevo,
          datos: {
            'chats': chats == 1 ? '1 chat' : '$chats chats',
            'nombre': nombre.startsWith('@') ? '' : nombre,
          },
          importante: true,
        ),
      );
    });
  }

  Future<void> _openMessages() => _abrirMensajes();

  Future<void> _abrirMensajes({int pestana = 0}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MensajesPage(username: _currentUsername, pestana: pestana),
      ),
    );
    unawaited(_cargarPendientesMensajes());
    unawaited(_avisoKey.currentState?.recargar());
  }

  Future<void> _openCreateCourse() async {
    int? nueva;
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherCourseEditorPage(
          username: _currentUsername,
          alCrear: (id) => nueva = id,
        ),
      ),
    );
    if (!mounted || created != true) return;
    // Justo al publicarla, ofrece asignarla a uno o varios cursos.
    final asignar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.assignment_rounded),
        title: const Text('Unidad publicada en Ruta Eko'),
        content: const Text(
          '¿Quieres asignarla ya como tarea a uno o varios de tus cursos?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Asignar a cursos'),
          ),
        ],
      ),
    );
    if (asignar != true || !mounted) return;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EditorTarea(username: _currentUsername, unidadInicial: nueva),
      ),
    );
  }

  Future<void> _openCreateLesson() async {
    await _openLessonEditor();
  }

  Future<void> _openCreateKorucolContent() async {
    await _openLessonEditor(
      initialDestination: DBService.lessonDestinationKorucol,
    );
  }

  Future<void> _openLessonEditor({String? initialDestination}) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateTeacherLessonPage(
          teacherUsername: _currentUsername,
          initialDestination:
              initialDestination ?? DBService.lessonDestinationKoruclases,
        ),
      ),
    );
    if (!mounted || created != true) return;
    await _loadKorucolNotes();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('La lección se publicó.')));
  }

  Future<void> _openSupportPage() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SupportRequestPage(
          username: _currentUsername,
          displayName: _currentDisplayName,
        ),
      ),
    );
    if (!mounted || sent != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tu PQRS se envió correctamente.')),
    );
  }

  Future<void> _showAccountSwitcher() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await DBService.rememberCurrentAccount(
      displayName: _displayName,
      profilePhoto: _profilePhoto,
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => AccountSwitcherSheet(
        onSwitch: (account) async {
          Navigator.pop(sheetContext);
          try {
            final username = await DBService.switchAccount(account.id);
            navigator.pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => HomePage(username: username)),
              (_) => false,
            );
          } catch (error) {
            final text = error is StateError ? error.message : '$error';
            messenger.showSnackBar(SnackBar(content: Text(text)));
          }
        },
        onAdd: () {
          Navigator.pop(sheetContext);
          navigator.push(
            MaterialPageRoute(
              builder: (_) => const LoginPage(addAccount: true),
            ),
          );
        },
      ),
    );
  }

  void _onProfileChanged(String displayName, String username) {
    setState(() => _currentUsername = username);
    unawaited(_loadProfilePhoto());
    unawaited(progressStats.loadCourseProgress(username));
    _loadDiscussionSpaces();
    _loadKorucolNotes();
    _loadRole();
  }

  @override
  Widget build(BuildContext context) {
    // Al volver tras un rato fuera, la app queda tapada hasta verificar.
    if (_bloqueada) return _pantallaBloqueo(Theme.of(context));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        final last = _lastBackPress;
        if (last != null && now.difference(last) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _lastBackPress = now;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Pulsa atrás otra vez para salir'),
              duration: Duration(seconds: 2),
            ),
          );
      },
      child: _buildScaffold(context),
    );
  }

  /// Añade a Koru en la esquina inferior derecha cuando [mostrar] es true.
  Widget _conKoru(bool mostrar, Widget contenido) {
    if (!mostrar || !_isRoleLoaded) return contenido;
    return Stack(
      children: [
        Positioned.fill(child: contenido),
        Positioned(
          right: 16,
          bottom: 16,
          child: MascotaFlotante(
            acciones: {EventoKoru.mensajeNuevo: _openMessages},
          ),
        ),
      ],
    );
  }

  void _saludoDeKoru() {
    final nombre = _currentDisplayName.trim().split(RegExp(r'\s+')).first;
    unawaited(
      KoruControlador.instancia.reaccionar(
        EventoKoru.bienvenida,
        datos: {'nombre': nombre.startsWith('@') ? '' : nombre},
      ),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final isAdmin = _role == DBService.roleAdmin;
    final isTeacher = _role == DBService.roleTeacher;
    // El equipo KORULAB no es de ningún colegio: su consola y el Korublog
    // del colegio que elija (como el coordinador).
    final superadmin = ServicioInstitucion.esSuperadmin;
    final isStudent = _role == DBService.roleStudent && !superadmin;
    final destinations = isAdmin || superadmin
        ? const [
            NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings),
              label: 'Consola',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum),
              label: 'Korublog',
            ),
          ]
        : [
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.dashboard_outlined),
              label: isTeacher ? 'Panel' : 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.video_library_outlined),
              selectedIcon: Icon(Icons.video_library),
              label: 'Ekonsejos',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_esports_outlined),
              selectedIcon: Icon(Icons.sports_esports),
              label: 'DiverKoru',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum),
              label: 'Korublog',
            ),
          ];
    return Scaffold(
      key: _scaffoldKey,
      onDrawerChanged: (open) {
        if (!open) return;
        _loadRole();
        _cargarPendientesMensajes();
        _cargarReportesPendientes();
      },
      backgroundColor: theme.colorScheme.surface,
      drawer: _buildDrawer(theme),
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            tooltip: 'Abrir menú de perfil',
            onPressed: _isRoleLoaded
                ? () => _scaffoldKey.currentState?.openDrawer()
                : null,
            // Punto verde si hay solicitudes de amistad pendientes.
            icon: Badge(
              isLabelVisible: _solicitudesAmistad > 0,
              smallSize: 10,
              backgroundColor: context.koru.hoja,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.primary,
                    width: 2,
                  ),
                ),
                child: KoruAvatar(
                  image: _profilePhoto?.provider,
                  name: _currentDisplayName,
                  radius: 15,
                ),
              ),
            ),
          ),
        ),
        title: Image.asset(
          theme.brightness == Brightness.dark
              ? 'assets/images/korualt.png'
              : 'assets/images/korulogo.png',
          height: 30,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        actions: [
          // La racha ya se ve en la tarjeta de bienvenida; aquí quedan
          // las ekostrellas (abren la tienda) y los chats.
          if (_isRoleLoaded && isStudent)
            ListenableBuilder(
              listenable: progressStats,
              builder: (context, _) => InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _openRewardShop,
                child: StatPill(
                  icon: Icons.star_rounded,
                  value: '${progressStats.ekostrellas}',
                  color: context.koru.oro,
                  tooltip:
                      '${progressStats.ekostrellas} ekostrellas · Abrir tienda',
                ),
              ),
            ),
          if (_isRoleLoaded) ...[
            const SizedBox(width: 10),
            BotonChats(sinLeer: _chatsSinLeer, onTap: _openMessages),
          ],
          const SizedBox(width: 12),
        ],
      ),
      body: _conKoru(
        isStudent && _selectedIndex == 0,
        !_isRoleLoaded
            ? Center(
                child: _roleLoadError == null
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_roleLoadError!),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _loadRole,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
              )
            : superadmin
            ? _selectedIndex == 0
                  ? _buildConsolaKorulab(theme)
                  : _buildKorublogSection(theme)
            : isAdmin
            ? _selectedIndex == 0
                  ? _buildAdminDashboard(theme)
                  : _buildKorublogSection(theme)
            : _selectedIndex == 0
            ? _role == DBService.roleTeacher
                  ? _buildTeacherDashboard(theme)
                  : _buildLessonsSection(theme)
            : _selectedIndex == 1
            ? _buildKorucolSection(theme)
            : _selectedIndex == 2
            ? DiverKoruSection(username: _currentUsername)
            : _buildKorublogSection(theme),
      ),
      bottomNavigationBar: _isRoleLoaded
          ? NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onItemTapped,
              destinations: destinations,
            )
          : null,
    );
  }
}

// ─────────────────────────────────────────────
//  PROGRESS CARD
// ─────────────────────────────────────────────
// ─────────────────────────────────────────────
//  WIDGETS Y COMPONENTES
// ─────────────────────────────────────────────
