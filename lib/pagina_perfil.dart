import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException;

import 'modelos/imagen_perfil.dart';
import 'servicio_bd.dart';
import 'servicios/sesion_actual.dart';
import 'servicios/servicio_privacidad.dart';
import 'tema/tema_korulab.dart';
import 'widgets/ui_koru.dart';
import 'widgets/boton_inicio.dart';

class ProfilePage extends StatefulWidget {
  final String username;

  /// Se llama tras guardar. La foto y el nombre nuevos se publican además
  /// en [SesionActual], así que cualquier pantalla que la escuche se actualiza.
  final void Function(String displayName, String username)? onProfileChanged;

  const ProfilePage({super.key, required this.username, this.onProfileChanged});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _ageController = TextEditingController();
  final _birthYearController = TextEditingController();
  final _locationController = TextEditingController();
  final _occupationController = TextEditingController();
  final _bioController = TextEditingController();
  final _learningGoalController = TextEditingController();
  final _imagePicker = ImagePicker();

  late String _activeUsername;
  ImagenPerfil? _profilePhoto;
  ImagenPerfil? _banner;
  DateTime? _handleChangeAvailableAt;
  bool _canChangeHandle = false;
  bool _isAdmin = false;
  String _role = DBService.roleStudent;
  String? _gender;
  bool _isLoading = true;
  bool _loadError = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _activeUsername = DBService.normalizeUsername(widget.username);
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await DBService.getUserProfile(_activeUsername);
      if (!mounted) return;
      if (profile != null) {
        _usernameController.text = DBService.normalizeUsername(
          profile.username.isEmpty ? _activeUsername : profile.username,
        );
        _displayNameController.text = profile.displayName;
        _ageController.text = profile.age?.toString() ?? '';
        _birthYearController.text = profile.birthYear?.toString() ?? '';
        _locationController.text = profile.location;
        _occupationController.text = profile.occupation;
        _bioController.text = profile.bio;
        _learningGoalController.text = profile.learningGoal;
        _profilePhoto = profile.foto;
        _banner = profile.banner;
        _gender = profile.gender;
        _isAdmin = profile.esAdmin;
        _role = profile.role;
        final lastChange = profile.handleChangedAt;
        final accountCreated = profile.createdAt;
        final cooldownAnchor = lastChange ?? accountCreated;
        _handleChangeAvailableAt = cooldownAnchor?.add(
          const Duration(days: 60),
        );
        _canChangeHandle =
            _isAdmin ||
            _handleChangeAvailableAt == null ||
            !DateTime.now().isBefore(_handleChangeAvailableAt!);
      } else {
        _usernameController.text = _activeUsername;
        _canChangeHandle = true;
      }
      setState(() {
        _isLoading = false;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = true;
      });
    }
  }

  Future<void> _retryProfileLoad() async {
    setState(() {
      _isLoading = true;
      _loadError = false;
    });
    await _loadProfile();
  }

  Future<void> _pickPhoto() async {
    if (!ServicioPrivacidad.puedeSocializar.value) {
      _showMessage(textoSinAutorizacionAcudiente);
      return;
    }
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => _PhotoCropPage(image: bytes)),
      );
      if (cropped != null && mounted) {
        setState(() => _profilePhoto = ImagenPerfil.bytes(cropped));
        await _saveProfile();
      }
    } catch (_) {
      _showMessage('No se pudo abrir la galería. Inténtalo de nuevo.');
    }
  }

  Future<void> _pickBanner() async {
    if (!ServicioPrivacidad.puedeSocializar.value) {
      _showMessage(textoSinAutorizacionAcudiente);
      return;
    }
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
          builder: (_) => _PhotoCropPage(image: bytes, isBanner: true),
        ),
      );
      if (cropped != null && mounted) {
        setState(() => _banner = ImagenPerfil.bytes(cropped));
        await _saveProfile();
      }
    } catch (_) {
      _showMessage('No se pudo abrir la galería. Inténtalo de nuevo.');
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final currentUsername = _activeUsername;
    final newUsername = DBService.normalizeUsername(_usernameController.text);
    if (!DBService.isValidUsername(newUsername)) {
      _showMessage('El @usuario debe tener entre 3 y 20 caracteres válidos.');
      return;
    }
    if (newUsername != currentUsername && !_canChangeHandle) {
      _showMessage(
        'Podrás cambiar tu @usuario el ${_formatDate(_handleChangeAvailableAt!)}.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final saveResult = await DBService.saveUserProfile(
        username: currentUsername,
        newUsername: newUsername,
        displayName: _displayNameController.text.trim(),
        age: int.tryParse(_ageController.text),
        birthYear: int.tryParse(_birthYearController.text),
        location: _locationController.text.trim(),
        occupation: _occupationController.text.trim(),
        bio: _bioController.text.trim(),
        learningGoal: _learningGoalController.text.trim(),
        gender: _gender,
        banner: _banner,
        profilePhoto: _profilePhoto,
      );
      if (saveResult != null) {
        _showMessage(switch (saveResult) {
          'taken' => 'Ese @usuario ya está ocupado.',
          'cooldown' => 'Solo puedes cambiar tu @usuario una vez cada 60 días.',
          'admin_handle_locked' => 'El @usuario administrador está reservado.',
          'invalid' => 'El formato del @usuario no es válido.',
          _ => 'No se encontró la cuenta para guardar los cambios.',
        });
        return;
      }
      if (newUsername != currentUsername) {
        _activeUsername = newUsername;
        _usernameController.text = newUsername;
        _handleChangeAvailableAt = DateTime.now().add(const Duration(days: 60));
        _canChangeHandle = false;
      }
      // Las imágenes nuevas ya están en Storage: usa sus URLs a partir de ahora.
      final saved = SesionActual.instancia.perfil;
      if (mounted && saved != null && saved.username == newUsername) {
        setState(() {
          _profilePhoto = saved.foto;
          _banner = saved.banner;
        });
      }
      widget.onProfileChanged?.call(
        _displayNameController.text.trim(),
        newUsername,
      );
      _showMessage('Perfil guardado.');
    } catch (error, stack) {
      debugPrint('Error guardando el perfil: $error\n$stack');
      _showMessage(
        error is StorageException
            ? 'No se pudo subir la imagen: ${error.message}'
            : 'No se pudo guardar el perfil. Inténtalo de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'más adelante';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validateYear(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final year = int.tryParse(value);
    if (year == null || year < 1900 || year > DateTime.now().year) {
      return 'Introduce un año válido';
    }
    return null;
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _ageController.dispose();
    _birthYearController.dispose();
    _locationController.dispose();
    _occupationController.dispose();
    _bioController.dispose();
    _learningGoalController.dispose();
    super.dispose();
  }

  /// Opciones al tocar la foto o el banner: cambiar o quitar.
  Future<void> _showImageOptions({required bool banner}) async {
    final hasImage = banner ? _banner != null : _profilePhoto != null;
    if (!hasImage) {
      banner ? await _pickBanner() : await _pickPhoto();
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(banner ? 'Cambiar banner' : 'Cambiar foto'),
                onTap: () => Navigator.pop(sheetContext, 'change'),
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
                title: Text(banner ? 'Quitar banner' : 'Quitar foto'),
                onTap: () => Navigator.pop(sheetContext, 'remove'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'change') {
      banner ? await _pickBanner() : await _pickPhoto();
    } else {
      setState(() => banner ? _banner = null : _profilePhoto = null);
      await _saveProfile();
    }
  }

  Widget _section(
    ThemeData theme, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: context.koru.hoja),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData theme) {
    final koru = context.koru;
    final name = _displayNameController.text.trim().isEmpty
        ? '@$_activeUsername'
        : _displayNameController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 56),
              child: GestureDetector(
                // El botón de la cámara ya anuncia esta acción.
                excludeFromSemantics: true,
                onTap: _isSaving ? null : () => _showImageOptions(banner: true),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(KoruRadius.xl),
                  child: AspectRatio(
                    aspectRatio: 2.6,
                    child: _banner == null
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: koru.degradadoHero,
                            ),
                            child: Icon(
                              Icons.landscape_rounded,
                              size: 48,
                              color: koru.textoHero.withValues(alpha: 0.3),
                            ),
                          )
                        : Image(
                            image: _banner!.provider,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: koru.degradadoHero,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: IconButton.filledTonal(
                tooltip: _banner == null ? 'Añadir banner' : 'Cambiar banner',
                onPressed: _isSaving
                    ? null
                    : () => _showImageOptions(banner: true),
                icon: const Icon(Icons.photo_camera_rounded, size: 20),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 0,
              child: GestureDetector(
                onTap: _isSaving
                    ? null
                    : () => _showImageOptions(banner: false),
                child: _conEtiqueta(
                  'Cambiar foto de perfil',
                  Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: KoruAvatar(
                          image: _profilePhoto?.provider,
                          name: name.replaceFirst('@', ''),
                          radius: 44,
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: koru.hoja,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.colorScheme.surface,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.photo_camera_rounded,
                            size: 16,
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 124,
              right: 8,
              bottom: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  RoleBadge(_role),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi perfil'),
        actions: const [BotonInicio()],
      ),
      bottomNavigationBar: _isLoading || _loadError
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _saveProfile,
                  icon: _isSaving
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(_isSaving ? 'Guardando...' : 'Guardar cambios'),
                ),
              ),
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No se pudo cargar tu perfil.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _retryProfileLoad,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(theme),
                        _section(
                          theme,
                          title: 'Tu identidad',
                          icon: Icons.badge_rounded,
                          children: [
                            TextFormField(
                              controller: _usernameController,
                              enabled:
                                  !_isSaving && _canChangeHandle && !_isAdmin,
                              maxLength: 20,
                              validator: (value) =>
                                  DBService.isValidUsername(value ?? '')
                                  ? null
                                  : 'Usa de 3 a 20 letras, números, puntos o guion bajo.',
                              decoration: InputDecoration(
                                labelText: 'Usuario',
                                prefixText: '@',
                                prefixIcon: const Icon(
                                  Icons.alternate_email_rounded,
                                ),
                                helperText: _isAdmin
                                    ? 'Usuario reservado para la cuenta administradora.'
                                    : _canChangeHandle
                                    ? 'Puedes cambiarlo una vez cada 60 días.'
                                    : 'Podrás cambiarlo el ${_formatDate(_handleChangeAvailableAt)}.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            _textField(
                              controller: _displayNameController,
                              label: 'Nombre para mostrar',
                              icon: Icons.person_outline_rounded,
                              hint: _activeUsername,
                              maxLength: 60,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _section(
                          theme,
                          title: 'Sobre ti',
                          icon: Icons.person_rounded,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _textField(
                                    controller: _ageController,
                                    label: 'Edad',
                                    icon: Icons.cake_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return null;
                                      }
                                      final age = int.tryParse(value);
                                      if (age == null || age < 1 || age > 120) {
                                        return 'Edad no válida';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _textField(
                                    controller: _birthYearController,
                                    label: 'Año de nacimiento',
                                    icon: Icons.calendar_today_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: _validateYear,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _textField(
                              controller: _locationController,
                              label: 'Ciudad o país',
                              icon: Icons.location_on_outlined,
                              maxLength: 80,
                            ),
                            const SizedBox(height: 12),
                            _textField(
                              controller: _occupationController,
                              label: 'Ocupación o estudios',
                              icon: Icons.work_outline_rounded,
                              maxLength: 100,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _gender,
                              decoration: const InputDecoration(
                                labelText: 'Sexo',
                                prefixIcon: Icon(Icons.wc_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'male',
                                  child: Text('Masculino'),
                                ),
                                DropdownMenuItem(
                                  value: 'female',
                                  child: Text('Femenino'),
                                ),
                                DropdownMenuItem(
                                  value: 'non_binary',
                                  child: Text('No binario'),
                                ),
                                DropdownMenuItem(
                                  value: 'unspecified',
                                  child: Text('Prefiero no especificar'),
                                ),
                              ],
                              onChanged: (value) =>
                                  setState(() => _gender = value),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _section(
                          theme,
                          title: 'Tu aprendizaje',
                          icon: Icons.eco_rounded,
                          children: [
                            _textField(
                              controller: _learningGoalController,
                              label: 'Mi objetivo de aprendizaje',
                              icon: Icons.flag_outlined,
                              maxLength: 120,
                            ),
                            const SizedBox(height: 12),
                            _textField(
                              controller: _bioController,
                              label: 'Sobre mí',
                              icon: Icons.notes_rounded,
                              hint: 'Cuéntanos un poco sobre ti',
                              maxLines: 4,
                              maxLength: 400,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _PhotoCropPage extends StatefulWidget {
  final Uint8List image;
  final bool isBanner;
  const _PhotoCropPage({required this.image, this.isBanner = false});

  @override
  State<_PhotoCropPage> createState() => _PhotoCropPageState();
}

class _PhotoCropPageState extends State<_PhotoCropPage> {
  final _controller = CropController();
  bool _cropping = false;

  void _onCropped(CropResult result) {
    if (!mounted) return;
    switch (result) {
      case CropSuccess(:final croppedImage):
        Navigator.pop(context, croppedImage);
      case CropFailure():
        setState(() => _cropping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo recortar la foto.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        // Recorte siempre en negro, en cualquier tema.
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.isBanner
              ? 'Elige la parte del banner'
              : 'Elige la parte de la foto',
        ),
        actions: const [BotonInicio()],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Crop(
                image: widget.image,
                controller: _controller,
                onCropped: _onCropped,
                aspectRatio: widget.isBanner ? 3 : 1,
                withCircleUi: !widget.isBanner,
                baseColor: Colors.black,
                maskColor: Colors.black54,
                interactive: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                widget.isBanner
                    ? 'Mueve y ajusta el recuadro para elegir cómo se verá tu banner.'
                    : 'Mueve y ajusta el círculo para elegir cómo se verá tu foto.',
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _cropping
                      ? null
                      : () {
                          setState(() => _cropping = true);
                          _controller.crop();
                        },
                  icon: _cropping
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(
                    widget.isBanner ? 'Guardar banner' : 'Guardar foto',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hace que el lector de pantalla anuncie [child] como un botón con [texto].
Widget _conEtiqueta(String texto, Widget child) =>
    Semantics(button: true, label: texto, excludeSemantics: true, child: child);
