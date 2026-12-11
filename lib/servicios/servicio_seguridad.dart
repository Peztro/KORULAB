import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modelos/chat.dart';
import '../modelos/imagen_perfil.dart';
import '../servicio_bd.dart';

/// Qué se reporta.
enum TipoReporte { mensaje, publicacion, respuesta, usuario }

/// Por qué se reporta.
enum MotivoReporte {
  acoso('acoso', 'Acoso o burlas'),
  inapropiado('inapropiado', 'Contenido inapropiado'),
  spam('spam', 'Spam o mensajes repetidos'),
  datosPersonales('datos_personales', 'Comparte datos personales'),
  otro('otro', 'Otro motivo');

  const MotivoReporte(this.clave, this.texto);
  final String clave;
  final String texto;

  static MotivoReporte desde(String clave) => MotivoReporte.values.firstWhere(
    (m) => m.clave == clave,
    orElse: () => MotivoReporte.otro,
  );
}

/// Un reporte, tal como lo ve quien modera.
@immutable
class ReporteModeracion {
  const ReporteModeracion({
    required this.id,
    required this.tipo,
    required this.objetoId,
    required this.contenido,
    required this.motivo,
    required this.detalle,
    required this.estado,
    required this.accion,
    required this.fecha,
    required this.reportante,
    required this.reportado,
    required this.reportadoNombre,
    required this.reportadoFoto,
    required this.vecesReportado,
    this.colegio,
  });

  final int id;
  final TipoReporte tipo;
  final int? objetoId;
  final String contenido;
  final MotivoReporte motivo;
  final String detalle;
  final String estado;
  final String? accion;
  final DateTime? fecha;
  final String reportante;
  final String reportado;
  final String reportadoNombre;

  /// Colegio de quien reportó (lo usa el equipo KORULAB, que ve todos).
  final String? colegio;
  final ImagenPerfil? reportadoFoto;

  /// Cuántas veces han reportado a esa persona en total.
  final int vecesReportado;

  factory ReporteModeracion.desdeFila(Map<String, dynamic> f) {
    String nombre(String? display, String? usuario) {
      final d = display?.trim() ?? '';
      return d.isNotEmpty ? d : '@${usuario ?? '?'}';
    }

    return ReporteModeracion(
      id: (f['id'] as num).toInt(),
      tipo: TipoReporte.values.byName(f['tipo'] as String),
      objetoId: (f['objeto_id'] as num?)?.toInt(),
      contenido: (f['contenido'] as String?) ?? '',
      motivo: MotivoReporte.desde(f['motivo'] as String? ?? 'otro'),
      detalle: (f['detalle'] as String?) ?? '',
      estado: f['estado'] as String? ?? 'pendiente',
      accion: f['accion'] as String?,
      fecha: DateTime.tryParse('${f['created_at']}')?.toLocal(),
      reportante: nombre(
        f['reportante_nombre'] as String?,
        f['reportante_usuario'] as String?,
      ),
      reportado: (f['reportado_usuario'] as String?) ?? '',
      reportadoNombre: nombre(
        f['reportado_nombre'] as String?,
        f['reportado_usuario'] as String?,
      ),
      reportadoFoto: ImagenPerfil.desde(f['reportado_foto']),
      vecesReportado: (f['veces_reportado'] as num?)?.toInt() ?? 1,
      colegio: f['colegio'] as String?,
    );
  }
}

/// Bloquear, reportar y moderar
/// (supabase/migrations/20261204000000_bloqueos_y_reportes.sql).
abstract final class ServicioSeguridad {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Usuarios que bloqueé (en minúsculas). Korublog los usa para ocultar
  /// sus publicaciones; escucha este aviso para redibujar al cambiar.
  static final bloqueados = ValueNotifier<Set<String>>({});

  static Future<List<Contacto>> misBloqueados() async {
    final filas = await _db.rpc('mis_bloqueados');
    final lista = [
      for (final f in (filas as List).cast<Map<String, dynamic>>())
        Contacto.desdeFila(f),
    ];
    bloqueados.value = {for (final c in lista) c.username.toLowerCase()};
    return lista;
  }

  /// Carga la lista de bloqueados sin hacer ruido si falla.
  static Future<void> cargarBloqueados() async {
    try {
      await misBloqueados();
    } catch (e) {
      debugPrint('No se pudieron cargar los bloqueados: $e');
    }
  }

  static bool estaBloqueado(String username) =>
      bloqueados.value.contains(DBService.normalizeUsername(username));

  /// Devuelve un texto para mostrar al usuario.
  static Future<String> bloquear(String username) async {
    final r = await _db.rpc(
      'bloquear_usuario',
      params: {'p_username': DBService.normalizeUsername(username)},
    );
    if (r == 'blocked') {
      bloqueados.value = {
        ...bloqueados.value,
        DBService.normalizeUsername(username),
      };
    }
    return switch (r) {
      'blocked' => 'Bloqueaste a @$username. Ya no podrán escribirse.',
      'staff' => 'No se puede bloquear a profes ni administradores.',
      'self' => 'No puedes bloquearte a ti mismo.',
      _ => 'No se encontró a @$username.',
    };
  }

  static Future<void> desbloquear(String username) async {
    await _db.rpc(
      'desbloquear_usuario',
      params: {'p_username': DBService.normalizeUsername(username)},
    );
    bloqueados.value = {...bloqueados.value}
      ..remove(DBService.normalizeUsername(username));
  }

  static Future<void> reportar({
    required TipoReporte tipo,
    required MotivoReporte motivo,
    int? objetoId,
    String? usuario,
    String? detalle,
  }) async {
    await _db.rpc(
      'reportar',
      params: {
        'p_tipo': tipo.name,
        'p_objeto_id': objetoId,
        'p_usuario': usuario,
        'p_motivo': motivo.clave,
        'p_detalle': detalle,
      },
    );
  }

  // --- Moderación (profes y admins) -----------------------------------

  static Future<List<ReporteModeracion>> reportes({
    String estado = 'pendiente',
  }) async {
    final filas = await _db.rpc(
      'reportes_moderacion',
      params: {'p_estado': estado},
    );
    return [
      for (final f in (filas as List).cast<Map<String, dynamic>>())
        ReporteModeracion.desdeFila(f),
    ];
  }

  static Future<int> pendientes() async {
    try {
      final n = await _db.rpc('reportes_pendientes');
      return (n as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// [accion]: 'eliminar' o 'descartar'.
  static Future<void> moderar(int reporte, String accion) => _db.rpc(
    'moderar_reporte',
    params: {'p_reporte': reporte, 'p_accion': accion},
  );
}
