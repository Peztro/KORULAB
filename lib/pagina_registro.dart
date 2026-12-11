import 'package:material_ui/material_ui.dart';
import 'widgets/auth_layout.dart';
import 'servicio_bd.dart';
import 'paginas/pagina_politica.dart';
import 'servicios/servicio_privacidad.dart';
import 'servicios/servicio_institucion.dart';
import 'modelos/datos_personales.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _codigoController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _aceptaPolitica = false;
  DateTime? _nacimiento;
  String? _genero;

  Future<void> _elegirNacimiento() async {
    final fecha = await elegirFechaNacimiento(context, inicial: _nacimiento);
    if (fecha != null) setState(() => _nacimiento = fecha);
  }

  Future<void> _register() async {
    final username = DBService.normalizeUsername(_usernameController.text);
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    // Validaciones
    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      _showSnackBar('Por favor completa todos los campos');
      return;
    }

    if (!DBService.isValidUsername(username)) {
      _showSnackBar(
        'El @usuario debe tener entre 3 y 20 caracteres: letras, números, punto o guion bajo.',
      );
      return;
    }

    if (!email.contains('@')) {
      _showSnackBar('Por favor ingresa un email válido');
      return;
    }

    if (password.length < 6) {
      _showSnackBar('La contraseña debe tener al menos 6 caracteres');
      return;
    }

    if (password != confirmPassword) {
      _showSnackBar('Las contraseñas no coinciden');
      return;
    }

    if (_nacimiento == null) {
      _showSnackBar('Elige tu fecha de nacimiento');
      return;
    }
    if (!edadValida(_nacimiento!)) {
      _showSnackBar('Revisa tu fecha de nacimiento');
      return;
    }
    if (_genero == null) {
      _showSnackBar('Elige tu género');
      return;
    }

    if (!_aceptaPolitica) {
      _showSnackBar('Debes aceptar la Política de tratamiento de datos');
      return;
    }

    final codigo = ServicioInstitucion.normalizarCodigo(_codigoController.text);
    if (codigo.length != 8) {
      _showSnackBar('Escribe el código de tu grupo (8 letras y números)');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // El código debe llevar a un grupo; se confirma antes de crear la cuenta.
      final destino = await ServicioInstitucion.validarCodigo(codigo);
      if (destino == null) {
        _showSnackBar(
          'Ese código no existe o ya no está activo. Pídeselo a tu profe.',
        );
        return;
      }
      if (!await _confirmarGrupo(destino.grupo, destino.institucion)) return;

      // Verificar si el usuario ya existe
      final usernameExists = await DBService.usernameExists(username);
      if (usernameExists) {
        _showSnackBar('Ese @usuario ya está ocupado');
        setState(() => _isLoading = false);
        return;
      }

      final emailExists = await DBService.emailExists(email);
      if (emailExists) {
        _showSnackBar('El email ya está registrado');
        setState(() => _isLoading = false);
        return;
      }

      // Registrar usuario
      final success = await DBService.registerUser(
        username: username,
        email: email,
        password: password,
        codigoGrupo: codigo,
        fechaNacimiento: _nacimiento,
        genero: _genero,
      );

      if (success) {
        await ServicioPrivacidad.recordarAceptacionAlRegistrarse(username);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('¡Registro exitoso! Inicia sesión')),
        );
      } else {
        _showSnackBar('Error al registrar el usuario');
      }
    } catch (e) {
      _showSnackBar(e is StateError ? e.message : 'Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _confirmarGrupo(String grupo, String institucion) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.groups_rounded),
        title: const Text('¿Es tu grupo?'),
        content: Text('Vas a entrar a $grupo en $institucion.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sí, continuar'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _codigoController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration passwordDecoration(
      String label,
      bool obscured,
      VoidCallback toggle,
    ) {
      return InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: obscured ? 'Mostrar contraseña' : 'Ocultar contraseña',
          icon: Icon(
            obscured
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
          onPressed: toggle,
        ),
      );
    }

    return AuthLayout(
      showBack: true,
      title: 'Crea tu cuenta',
      subtitle: 'Únete a Korulab y empieza tu racha verde.',
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _codigoController,
              enabled: !_isLoading,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Código de tu grupo',
                hintText: 'ABCD-EF23',
                helperText: 'Te lo da tu profe.',
                prefixIcon: Icon(Icons.groups_rounded),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _usernameController,
              enabled: !_isLoading,
              autofillHints: const [AutofillHints.newUsername],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Usuario',
                hintText: 'eco_explorador',
                helperText: '3 a 20 letras, números, punto o guion bajo.',
                prefixText: '@',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 14),
            // La edad sale de la fecha y no se puede cambiar después.
            InkWell(
              onTap: _isLoading ? null : _elegirNacimiento,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Fecha de nacimiento',
                  helperText: _nacimiento == null
                      ? 'Con ella se calcula tu edad. No se puede cambiar después.'
                      : 'Tienes ${edadEn(_nacimiento!)} años. No se puede cambiar después.',
                  prefixIcon: const Icon(Icons.cake_outlined),
                  enabled: !_isLoading,
                ),
                child: Text(
                  _nacimiento == null
                      ? 'Elegir fecha'
                      : fechaLarga(_nacimiento!),
                ),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _genero,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Género',
                helperText: 'Lo puedes cambiar cuando quieras en tu perfil.',
                prefixIcon: Icon(Icons.wc_outlined),
              ),
              items: [
                for (final e in opcionesGenero.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: _isLoading ? null : (v) => setState(() => _genero = v),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _emailController,
              enabled: !_isLoading,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Correo',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              enabled: !_isLoading,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: passwordDecoration(
                'Contraseña',
                _obscurePassword,
                () => setState(() => _obscurePassword = !_obscurePassword),
              ).copyWith(helperText: 'Mínimo 6 caracteres.'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _confirmPasswordController,
              enabled: !_isLoading,
              obscureText: _obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _isLoading ? null : _register(),
              decoration: passwordDecoration(
                'Confirmar contraseña',
                _obscureConfirmPassword,
                () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _CasillaPolitica(
              aceptada: _aceptaPolitica,
              habilitada: !_isLoading,
              onCambio: (v) => setState(() => _aceptaPolitica = v),
            ),
            const SizedBox(height: 16),
            LoadingButton(
              label: 'Crear cuenta',
              icon: Icons.arrow_forward_rounded,
              loading: _isLoading,
              onPressed: _register,
            ),
            const SizedBox(height: 12),
            AuthSwitchLink(
              question: '¿Ya tienes cuenta?',
              action: 'Inicia sesión',
              onTap: _isLoading ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Casilla obligatoria para aceptar la Política de tratamiento de datos.
class _CasillaPolitica extends StatelessWidget {
  const _CasillaPolitica({
    required this.aceptada,
    required this.habilitada,
    required this.onCambio,
  });

  final bool aceptada;
  final bool habilitada;
  final ValueChanged<bool> onCambio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: aceptada,
          onChanged: habilitada ? (v) => onCambio(v ?? false) : null,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Leí y acepto la Política de tratamiento de datos. Si soy '
                  'menor de edad, mi acudiente también la conoce.',
                  style: theme.textTheme.bodySmall,
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PaginaPolitica()),
                  ),
                  child: const Text('Leer la política'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
