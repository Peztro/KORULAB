# Documentos de protección de datos

> ⚠️ **Son borradores.** Antes de usarlos con estudiantes reales, el colegio
> (o un abogado) debe revisarlos, completar los datos entre corchetes y
> confirmar que se ajustan a sus procesos. No reemplazan asesoría legal.

| Documento | Para qué | Dónde se usa |
|---|---|---|
| [Política de tratamiento de datos](../../assets/legal/politica_tratamiento_datos.md) | Documento completo: responsable, datos, finalidades, derechos, plazos. | La app la muestra al registrarse y en *Ajustes → Privacidad*. También debe publicarse en una página web (Google Play pide el enlace). |
| [Autorización para acudientes](autorizacion_acudientes.md) | Autorización previa, expresa e informada del padre, madre o acudiente. | Matrícula o formulario digital. Luego un profe o administrador la registra en la app. |
| [Aviso de privacidad](aviso_privacidad.md) | Resumen corto de la política. | Carteleras, sitio web del colegio, comunicaciones a familias. |

## Datos por completar

Busca los corchetes en los tres archivos:

- `[NOMBRE DEL COLEGIO]`, `[NIT]`, `[DIRECCIÓN]`, `[CIUDAD]`, `[TELÉFONO]`
- `[CORREO DE CONTACTO]`: el canal para consultas y reclamos de datos personales.
- `[ENLACE PÚBLICO A LA POLÍTICA]`: dónde quedará publicada en internet.
- `[NÚMERO]` de días que tardan en borrarse los respaldos.
- `[FECHA DE PUBLICACIÓN]`

## Si cambias la política

La política está en `assets/legal/politica_tratamiento_datos.md` y su
versión en `lib/servicios/servicio_privacidad.dart` (`versionPolitica`).

1. Edita el texto y cambia la línea "Versión …" del inicio.
2. Cambia `versionPolitica` a la nueva fecha.
3. Publica una versión nueva de la app.

Al abrir la app, cada persona verá la política nueva y tendrá que
aceptarla. Cada aceptación queda guardada con su versión y fecha (tabla
`consentimientos`).

## Autorización del acudiente en la app

- Un profe o administrador entra a *Perfiles de estudiantes → (estudiante)*
  y activa **Autorización del acudiente recibida**.
- Cada institución decide. Mientras no lo exija, la app funciona igual para todos. Para
  **exigirla** (sin autorización: sin chats ni fotos), un administrador
  ejecuta en el SQL Editor de Supabase:

  ```sql
  update public.instituciones set exigir_autorizacion_acudiente = true
  where id = 1;  -- el id de la institución
  ```

  Conviene activarlo **después** de registrar las autorizaciones que ya
  se tengan, para no cortarle los chats a nadie de repente.

## Otras obligaciones a revisar con el colegio

- **Registro Nacional de Bases de Datos (RNBD)** ante la Superintendencia de
  Industria y Comercio: verificar si al colegio le aplica.
- Si quien opera la app técnicamente no es el colegio, firmar un
  **contrato de transmisión de datos** entre el colegio (responsable) y el
  operador (encargado).
- Designar quién atiende las consultas y reclamos de datos dentro de los
  plazos legales (10 y 15 días hábiles).
