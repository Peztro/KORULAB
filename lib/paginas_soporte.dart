import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'servicio_bd.dart';
import 'modelos/imagen_perfil.dart';
import 'servicios/koru_controlador.dart';
import 'tema/preferencia_tema.dart';
import 'widgets/ajuste_biometria.dart';
import 'widgets/koru_mascota.dart';
import 'widgets/mascota_guia.dart';
import 'widgets/restablecer_contrasena.dart';
import 'tema/tema_korulab.dart';
import 'widgets/ui_koru.dart';
import 'modelos/modelos_curso.dart';
import 'cursos_docentes.dart' show decodeActivities;
import 'widgets/boton_inicio.dart';
import 'servicios/recordatorios.dart';
import 'paginas/pagina_bloqueados.dart';
import 'servicios/servicio_sonidos.dart';
import 'servicios/servicio_privacidad.dart';
import 'servicios/servicio_push.dart';
import 'servicios/servicio_institucion.dart';
import 'modelos/cuentas_por_colegio.dart';
import 'servicios/sesion_actual.dart';
import 'paginas/pagina_politica.dart';

part 'soporte/ajustes.dart';
part 'soporte/pqrs.dart';
part 'soporte/avisos.dart';
part 'soporte/roles.dart';
part 'soporte/lecciones_profe.dart';
part 'soporte/estudiantes.dart';

class _SupportLoadingIndicator extends StatelessWidget {
  const _SupportLoadingIndicator();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/koruicon.png',
            height: 80,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 16),
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(
              theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Cargando...',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
