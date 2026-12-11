import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'modelos/imagen_perfil.dart';
import 'modelos/perfil.dart';
import 'modelos/datos_personales.dart';
import 'servicios/koru_controlador.dart';
import 'servicios/servicio_biometrico.dart';
import 'servicios/sesion_actual.dart';
import 'servicios/servicio_institucion.dart';
import 'servicios/recordatorios.dart';
import 'servicios/servicio_push.dart';

/// Acceso a datos de Korulab sobre Supabase (Auth + Postgres).
/// El esquema y las políticas de seguridad están en supabase/schema.sql.
class DBService {
  static const String supabaseUrl = 'https://rnsxdjmywwweqkrxasjg.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_y2fjGIPrGY1pWWg_e9Ochg_39qsjK9t';

  static const String userTable = 'profiles';
  static const String discussionTable = 'discussion_spaces';
  static const String replyTable = 'discussion_replies';
  static const String supportRequestTable = 'support_requests';
  static const String messageTable = 'messages';
  static const String teacherLessonTable = 'teacher_lessons';
  static const String teacherCourseTable = 'teacher_courses';
  static const String ecoJournalEntryTable = 'eco_journal_entries';
  static const String ecoJournalPhotoTable = 'eco_journal_photos';
  static const String progressTable = 'user_progress';
  static const String adminUsername = 'koruadm';
  static const String adminDisplayName = 'KORUADMIN';
  static const String koruColUsername = 'korucol';
  static const String koruColDisplayName = 'KoruCol';
  static const String roleAdmin = Rol.admin;
  static const String roleTeacher = Rol.profesor;
  static const String roleStudent = Rol.estudiante;

  /// Bucket público de Storage con fotos de perfil y banners.
  /// Cada usuario solo puede escribir en su carpeta `<user id>/`.
  static const String profileImagesBucket = 'profile-images';

  static Future<void> init() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
    _watchSessionRefresh();
  }

  static SupabaseClient get _db => Supabase.instance.client;

  // ─────────────────────────────────────────────
  //  Utilidades
  // ─────────────────────────────────────────────

  static String normalizeUsername(String username) {
    return username.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
  }

  static bool isValidUsername(String username) {
    return RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(normalizeUsername(username));
  }

  static Uint8List? _decodePhoto(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    try {
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }

  // Los timestamps llegan en UTC; la app los espera en hora local.
  static String? _localTimestamp(dynamic value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal().toIso8601String();
  }

  static Map<String, dynamic> _withLocalDate(Map<String, dynamic> row) {
    final copy = Map<String, dynamic>.from(row);
    if (copy['created_at'] != null) {
      copy['created_at'] = _localTimestamp(copy['created_at']);
    }
    if (copy['resolved_at'] != null) {
      copy['resolved_at'] = _localTimestamp(copy['resolved_at']);
    }
    return copy;
  }

  static List<Map<String, dynamic>> _rows(dynamic data) {
    return [
      for (final row in (data as List)) Map<String, dynamic>.from(row as Map),
    ];
  }

  static Map<String, dynamic> _profileRow(Map<String, dynamic> raw) {
    final row = Map<String, dynamic>.from(raw);
    final private = row.remove('profile_private');
    if (private is Map) {
      row['email'] = private['email'];
    } else if (private is List && private.isNotEmpty) {
      row['email'] = (private.first as Map)['email'];
    }
    return row;
  }

  static Future<Map<String, String>> _displayNames(
    Iterable<String> usernames,
  ) async {
    final names = usernames.toSet().toList();
    if (names.isEmpty) return {};
    final rows = _rows(
      await _db
          .from('public_profiles')
          .select('username, display_name')
          .inFilter('username', names),
    );
    return {
      for (final row in rows)
        row['username'] as String: (row['display_name'] as String?) ?? '',
    };
  }

  // ─────────────────────────────────────────────
  //  Perfiles y roles
  // ─────────────────────────────────────────────

  static Future<Perfil?> getUserProfile(String username) async {
    final handle = normalizeUsername(username);
    final rows = _rows(
      await _db
          .from(userTable)
          .select('*, profile_private(email)')
          .eq('username', handle)
          .limit(1),
    );
    if (rows.isEmpty) return null;
    final row = _profileRow(rows.first);
    if (row['email'] == null && handle == _cachedUsername) {
      row['email'] = _db.auth.currentUser?.email;
    }
    final perfil = Perfil.desdeFila(row);
    if (perfil.id != null && perfil.id == _db.auth.currentUser?.id) {
      SesionActual.instancia.actualizar(perfil);
    }
    return perfil;
  }

  static Future<Perfil?> getUser(String username) async {
    try {
      return await getUserProfile(username);
    } catch (e) {
      debugPrint('Error obteniendo usuario: $e');
      return null;
    }
  }

  static Future<bool> usernameExists(String username) async {
    final available = await _db.rpc(
      'username_available',
      params: {'p_username': normalizeUsername(username)},
    );
    return available != true;
  }

  // El correo se valida en el registro; Supabase rechaza los duplicados.
  static Future<bool> emailExists(String email) async => false;

  static String? _cachedUsername;
  static final Map<String, ({String role, DateTime at})> _roleCache = {};

  static Future<String> _roleOf(String username) async {
    final handle = normalizeUsername(username);
    final cached = _roleCache[handle];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(seconds: 20)) {
      return cached.role;
    }
    final rows = _rows(
      await _db.from(userTable).select('role').eq('username', handle).limit(1),
    );
    final role = rows.isEmpty ? roleStudent : rows.first['role'] as String;
    _roleCache[handle] = (role: role, at: DateTime.now());
    return role;
  }

  static Future<bool> isAdmin(String username) async =>
      await _roleOf(username) == roleAdmin;

  static Future<bool> isTeacher(String username) async =>
      await _roleOf(username) == roleTeacher;

  /// Marca como vista la guía de Koru. true solo si es la primera vez
  /// para esta cuenta.
  static Future<bool> marcarGuiaKoruVista() async =>
      await _db.rpc('marcar_guia_koru') == true;

  /// Pone al día la edad de la sesión con su fecha de nacimiento.
  static Future<void> ponerEdadAlDia() async {
    try {
      await _db.rpc('mi_edad_al_dia');
    } catch (_) {
      // Sin conexión: se hace la próxima vez.
    }
  }

  static Future<bool> canModerateDiscussions(String username) async {
    if (ServicioInstitucion.esSuperadmin) return true;
    final role = await _roleOf(username);
    return role == roleAdmin || role == roleTeacher;
  }

  /// Administrador del colegio o del equipo KORULAB (superadmin, que puede
  /// tener otro rol: korucol es "estudiante"). [username] es la sesión.
  static Future<bool> _administra(String username) async =>
      ServicioInstitucion.esSuperadmin || await isAdmin(username);

  static Future<bool> canTeachLessons(String username) =>
      canModerateDiscussions(username);

  static Future<String> getUserRole(String username) => _roleOf(username);

  static String roleLabel(String? role) {
    return switch (role) {
      roleAdmin => 'Administrador',
      roleTeacher => 'Profesor',
      _ => 'Estudiante',
    };
  }

  static Future<String?> saveUserProfile({
    required String username,
    required String newUsername,
    required String displayName,
    DateTime? fechaNacimiento,
    required String location,
    required String occupation,
    required String bio,
    required String learningGoal,
    String? gender,
    required ImagenPerfil? banner,
    required ImagenPerfil? profilePhoto,
  }) async {
    final oldUsername = normalizeUsername(username);
    final normalizedNewUsername = normalizeUsername(newUsername);
    if (!isValidUsername(normalizedNewUsername)) return 'invalid';
    final userId = _db.auth.currentUser?.id;
    if (userId == null) return 'not_found';

    if (oldUsername != normalizedNewUsername) {
      final result = await _db.rpc(
        'change_username',
        params: {'new_name': normalizedNewUsername},
      );
      if (result != null) return result as String;
      await _migrateUserPreferences(oldUsername, normalizedNewUsername);
      _cachedUsername = normalizedNewUsername;
      _roleCache.remove(oldUsername);
    }

    final photoUrl = await _storeProfileImage(userId, 'avatar', profilePhoto);
    final bannerUrl = await _storeProfileImage(userId, 'banner', banner);

    await _db
        .from(userTable)
        .update({
          'display_name': displayName,
          // La edad la calcula la base con la fecha, que solo se pone una
          // vez (las cuentas de antes no la tenían).
          if (fechaNacimiento != null)
            'fecha_nacimiento': fechaIso(fechaNacimiento),
          'location': location,
          'occupation': occupation,
          'bio': bio,
          'learning_goal': learningGoal,
          'gender': gender,
          'banner': bannerUrl,
          'profile_photo': photoUrl,
        })
        .eq('id', userId);
    unawaited(
      rememberCurrentAccount(
        displayName: displayName,
        profilePhoto: ImagenPerfil.desde(photoUrl),
      ),
    );
    try {
      await getUserProfile(normalizedNewUsername);
    } catch (e) {
      debugPrint('No se pudo refrescar el perfil guardado: $e');
    }
    return null;
  }

  /// Sube la imagen a Storage si es nueva y devuelve la URL que se guarda
  /// en `profiles`. Si se quitó la imagen, borra el archivo y devuelve null.
  static Future<String?> _storeProfileImage(
    String userId,
    String name,
    ImagenPerfil? image,
  ) async {
    final path = '$userId/$name';
    final bucket = _db.storage.from(profileImagesBucket);
    if (image == null) {
      try {
        await bucket.remove([path]);
      } catch (e) {
        debugPrint('No se pudo borrar $path de Storage: $e');
      }
      return null;
    }
    if (!image.pendienteDeSubir) return image.url;

    final bytes = image.bytes!;
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: ImagenPerfil.tipoMime(bytes),
        upsert: true,
      ),
    );
    // El parámetro v evita que la app muestre la imagen anterior en caché.
    final version = DateTime.now().millisecondsSinceEpoch;
    return '${bucket.getPublicUrl(path)}?v=$version';
  }

  static Future<List<Map<String, dynamic>>> getUsersForRoleManagement(
    String adminUsername,
  ) async {
    if (!await _administra(adminUsername)) {
      throw StateError('Solo los administradores pueden asignar roles.');
    }
    final rows = _rows(
      await _db
          .from(userTable)
          .select(
            'id, username, display_name, role, institucion_id, superadmin',
          )
          .order('username'),
    );
    final users = rows.map(_profileRow).toList();
    users.sort((a, b) {
      String key(Map<String, dynamic> u) =>
          (((u['display_name'] as String?)?.trim().isNotEmpty ?? false)
                  ? u['display_name'] as String
                  : u['username'] as String)
              .toLowerCase();
      return key(a).compareTo(key(b));
    });
    return users;
  }

  static Future<bool> updateUserRole({
    required String adminUsername,
    required String targetUsername,
    required String role,
  }) async {
    if (!await _administra(adminUsername) ||
        ![roleAdmin, roleTeacher, roleStudent].contains(role)) {
      return false;
    }
    final normalizedAdmin = normalizeUsername(adminUsername);
    final normalizedTarget = normalizeUsername(targetUsername);
    if (normalizedTarget == normalizedAdmin ||
        normalizedTarget == adminUsername ||
        normalizedTarget == koruColUsername) {
      return false;
    }
    final updated = _rows(
      await _db
          .from(userTable)
          .update({'role': role})
          .eq('username', normalizedTarget)
          .select('id'),
    );
    _roleCache.remove(normalizedTarget);
    return updated.isNotEmpty;
  }

  static Future<void> deleteManagedAccount({
    required String adminUsername,
    required String targetUsername,
  }) async {
    if (!await _administra(adminUsername)) {
      throw StateError('Solo los administradores pueden eliminar cuentas.');
    }
    final normalizedTarget = normalizeUsername(targetUsername);
    if (normalizedTarget.isEmpty ||
        normalizedTarget == normalizeUsername(adminUsername) ||
        normalizedTarget == normalizeUsername(DBService.adminUsername) ||
        normalizedTarget == koruColUsername) {
      throw StateError('No se puede eliminar esta cuenta.');
    }
    final deletedUserId = await _db.rpc(
      'admin_delete_user',
      params: {'p_username': normalizedTarget},
    );
    if (deletedUserId is! String || deletedUserId.isEmpty) {
      throw StateError('Supabase no confirmó la eliminación de la cuenta.');
    }
    _roleCache.remove(normalizedTarget);
    await forgetAccount(deletedUserId);
    final preferences = await SharedPreferences.getInstance();
    for (final prefix in _progressPrefixes) {
      await preferences.remove('$prefix$normalizedTarget');
    }
  }

  // ─────────────────────────────────────────────
  //  Progreso (sincronizado con la nube)
  // ─────────────────────────────────────────────

  static const List<String> _progressPrefixes = [
    'korulab_course_progress_',
    'korulab_eko_stars_',
    'korulab_correct_answers_',
    'korulab_total_answers_',
    'korulab_completed_lessons_',
    'korulab_daily_streak_',
    'korulab_hint_credits_',
    'korulab_streak_protectors_',
    'korulab_star_multipliers_',
    'korulab_second_chances_',
    'korulab_last_lesson_',
    'korulab_eco_challenges_',
  ];

  static Future<void> _migrateUserPreferences(
    String oldUsername,
    String newUsername,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    for (final prefix in _progressPrefixes) {
      final oldKey = '$prefix$oldUsername';
      final value = preferences.get(oldKey);
      if (value == null) continue;
      final newKey = '$prefix$newUsername';
      if (value is String) {
        await preferences.setString(newKey, value);
      } else if (value is int) {
        await preferences.setInt(newKey, value);
      } else if (value is List<String>) {
        await preferences.setStringList(newKey, value);
      }
      await preferences.remove(oldKey);
    }
  }

  /// Sube el progreso local del usuario a la nube.
  static Future<void> pushProgress(String username) async {
    try {
      final handle = normalizeUsername(username);
      final preferences = await SharedPreferences.getInstance();
      final data = <String, dynamic>{};
      for (final prefix in _progressPrefixes) {
        final value = preferences.get('$prefix$handle');
        if (value != null) data[prefix] = value;
      }
      await _db.from(progressTable).upsert({
        'username': handle,
        'data': data,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('No se pudo sincronizar el progreso: $e');
    }
  }

  /// Descarga el progreso de la nube; si no hay, sube el local.
  static Future<void> pullProgress(String username) async {
    try {
      final handle = normalizeUsername(username);
      final rows = _rows(
        await _db
            .from(progressTable)
            .select('data')
            .eq('username', handle)
            .limit(1),
      );
      if (rows.isEmpty) {
        await pushProgress(handle);
        return;
      }
      final data = Map<String, dynamic>.from(rows.first['data'] as Map);
      final preferences = await SharedPreferences.getInstance();
      for (final prefix in _progressPrefixes) {
        final value = data[prefix];
        final key = '$prefix$handle';
        if (value is String) {
          await preferences.setString(key, value);
        } else if (value is int) {
          await preferences.setInt(key, value);
        } else if (value is List) {
          await preferences.setStringList(key, value.cast<String>());
        } else {
          await preferences.remove(key);
        }
      }
    } catch (e) {
      debugPrint('No se pudo descargar el progreso: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getStudentLearningProfiles(
    String requesterUsername,
  ) async {
    if (!await canTeachLessons(requesterUsername)) {
      throw StateError(
        'Solo profesores y administradores pueden ver estudiantes.',
      );
    }
    final users = _rows(
      await _db
          .from(userTable)
          .select(
            'username, display_name, age, birth_year, location, occupation, '
            'bio, learning_goal, profile_photo, role',
          )
          .eq('role', roleStudent),
    ).map(_profileRow).toList();
    users.sort((a, b) {
      String key(Map<String, dynamic> u) =>
          (((u['display_name'] as String?)?.trim().isNotEmpty ?? false)
                  ? u['display_name'] as String
                  : u['username'] as String)
              .toLowerCase();
      return key(a).compareTo(key(b));
    });

    final progressRows = users.isEmpty
        ? <Map<String, dynamic>>[]
        : _rows(
            await _db.from(progressTable).select('username, data').inFilter(
              'username',
              [for (final u in users) u['username'] as String],
            ),
          );
    final progress = {
      for (final row in progressRows)
        row['username'] as String: Map<String, dynamic>.from(
          row['data'] as Map,
        ),
    };

    return users.map((user) {
      final data = progress[user['username'] as String] ?? const {};
      final correct = data['korulab_correct_answers_'] as int? ?? 0;
      final total = data['korulab_total_answers_'] as int? ?? 0;
      final completedIds =
          ((data['korulab_course_progress_'] as List?) ?? const [])
              .cast<String>();
      return {
        ...user,
        'profile_photo': ImagenPerfil.desde(user['profile_photo']),
        'completed_lessons': completedIds.length,
        'completed_ids': completedIds,
        'daily_streak': data['korulab_daily_streak_'] as int? ?? 0,
        'accuracy_percent': total == 0 ? 0 : correct * 100 ~/ total,
      };
    }).toList();
  }

  /// Perfil visible para cualquier usuario; devuelve null si no existe.
  static Future<PerfilPublico?> getPublicProfile(String username) async {
    final data = await _db.rpc(
      'get_public_profile',
      params: {'p_username': normalizeUsername(username)},
    );
    if (data is! Map) return null;
    return PerfilPublico.desdeFila(Map<String, dynamic>.from(data));
  }

  /// Publicaciones y respuestas de un usuario, legibles por todos.
  static Future<Map<String, List<Map<String, dynamic>>>> getPublicActivity(
    String username,
  ) async {
    final handle = normalizeUsername(username);
    final posts = _rows(
      await _db
          .from(discussionTable)
          .select('id, title, description, created_at')
          .eq('author_handle', handle)
          .order('created_at', ascending: false)
          .limit(30),
    ).map(_withLocalDate).toList();
    final replies = _rows(
      await _db
          .from(replyTable)
          .select('id, message, created_at, discussion_id')
          .eq('author_handle', handle)
          .order('created_at', ascending: false)
          .limit(30),
    );
    final titles = <int, String>{};
    final ids = {for (final r in replies) r['discussion_id'] as int};
    if (ids.isNotEmpty) {
      for (final row in _rows(
        await _db
            .from(discussionTable)
            .select('id, title')
            .inFilter('id', ids.toList()),
      )) {
        titles[row['id'] as int] = row['title'] as String;
      }
    }
    return {
      'posts': posts,
      'replies': [
        for (final reply in replies)
          {
            ..._withLocalDate(reply),
            'discussion_title': titles[reply['discussion_id'] as int],
          },
      ],
    };
  }

  static Future<Map<String, List<Map<String, dynamic>>>>
  getStudentCommunityActivity(
    String requesterUsername,
    String studentUsername,
  ) async {
    if (!await canTeachLessons(requesterUsername)) {
      throw StateError(
        'Solo profesores y administradores pueden ver estudiantes.',
      );
    }
    final handle = normalizeUsername(studentUsername);
    final posts = _rows(
      await _db
          .from(discussionTable)
          .select('id, title, description, created_at')
          .eq('author_handle', handle)
          .order('created_at', ascending: false),
    ).map(_withLocalDate).toList();
    final replies = _rows(
      await _db
          .from(replyTable)
          .select('id, message, created_at, discussion_id')
          .eq('author_handle', handle)
          .order('created_at', ascending: false),
    );
    final titles = <int, String>{};
    final discussionIds = {for (final r in replies) r['discussion_id'] as int};
    if (discussionIds.isNotEmpty) {
      for (final row in _rows(
        await _db
            .from(discussionTable)
            .select('id, title')
            .inFilter('id', discussionIds.toList()),
      )) {
        titles[row['id'] as int] = row['title'] as String;
      }
    }
    return {
      'posts': posts,
      'replies': [
        for (final reply in replies)
          {
            ..._withLocalDate(reply),
            'discussion_title': titles[reply['discussion_id'] as int],
          },
      ],
    };
  }

  // ─────────────────────────────────────────────
  //  Diario ecológico
  // ─────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getEcoJournalEntries({
    required String username,
    required String challengeId,
  }) async {
    final entries = _rows(
      await _db
          .from(ecoJournalEntryTable)
          .select()
          .eq('username', normalizeUsername(username))
          .eq('challenge_id', challengeId)
          .order('created_at', ascending: false)
          .order('id', ascending: false),
    );
    if (entries.isEmpty) return entries;

    final photos = _rows(
      await _db
          .from(ecoJournalPhotoTable)
          .select('entry_id, photo')
          .inFilter('entry_id', [for (final e in entries) e['id'] as int])
          .order('id'),
    );
    final photosByEntry = <int, List<Uint8List>>{};
    for (final photo in photos) {
      final bytes = _decodePhoto(photo['photo']);
      if (bytes == null) continue;
      photosByEntry.putIfAbsent(photo['entry_id'] as int, () => []).add(bytes);
    }
    return [
      for (final entry in entries)
        {
          ..._withLocalDate(entry),
          'photos': photosByEntry[entry['id'] as int] ?? <Uint8List>[],
        },
    ];
  }

  /// Cuántas entradas tiene el diario ecológico de [username].
  static Future<int> countEcoJournalEntries(String username) async {
    final rows = _rows(
      await _db
          .from(ecoJournalEntryTable)
          .select('id')
          .eq('username', normalizeUsername(username)),
    );
    return rows.length;
  }

  static Future<void> addEcoJournalEntry({
    required String username,
    required String challengeId,
    required String note,
    required List<Uint8List> photos,
  }) async {
    final inserted = await _db
        .from(ecoJournalEntryTable)
        .insert({
          'username': normalizeUsername(username),
          'challenge_id': challengeId,
          'note': note.trim(),
          'created_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
    final entryId = inserted['id'] as int;
    if (photos.isEmpty) return;
    try {
      await _db.from(ecoJournalPhotoTable).insert([
        for (final photo in photos)
          {'entry_id': entryId, 'photo': base64Encode(photo)},
      ]);
    } catch (_) {
      await _db.from(ecoJournalEntryTable).delete().eq('id', entryId);
      rethrow;
    }
  }

  static Future<void> deleteEcoJournalEntry({
    required int entryId,
    required String username,
  }) async {
    await _db
        .from(ecoJournalEntryTable)
        .delete()
        .eq('id', entryId)
        .eq('username', normalizeUsername(username));
  }

  // ─────────────────────────────────────────────
  //  Cursos de profesores
  // ─────────────────────────────────────────────

  static Future<bool> _canManageCourseId(String username, int courseId) async {
    final rows = _rows(
      await _db.from(teacherCourseTable).select().eq('id', courseId).limit(1),
    );
    return rows.isNotEmpty && await canManageCourse(username, rows.first);
  }

  static Future<bool> canManageCourse(
    String username,
    Map<String, dynamic> course,
  ) => canManageLesson(username, course);

  static Future<int> createTeacherCourse({
    required String teacherUsername,
    required String title,
    required String subtitle,
    required String activitiesJson,
  }) async {
    if (!await isTeacher(teacherUsername)) {
      throw StateError('Solo los profesores pueden crear cursos.');
    }
    final row = await _db
        .from(teacherCourseTable)
        .insert({
          'teacher_username': normalizeUsername(teacherUsername),
          'title': title.trim(),
          'subtitle': subtitle.trim(),
          'activities': activitiesJson,
        })
        .select('id')
        .single();
    return row['id'] as int;
  }

  static Future<void> ensureTeacherCourses({
    required String teacherUsername,
    required List<Map<String, String>> courses,
  }) async {
    final username = normalizeUsername(teacherUsername);
    if (!await isTeacher(username)) {
      throw StateError('La cuenta indicada no tiene rol de profesor.');
    }
    final existingTitles = _rows(
      await _db
          .from(teacherCourseTable)
          .select('title')
          .eq('teacher_username', username),
    ).map((row) => row['title'] as String).toSet();
    if (courses.any((course) => existingTitles.contains(course['title']))) {
      return;
    }
    await _db.from(teacherCourseTable).insert([
      for (final course in courses)
        {
          'teacher_username': username,
          'title': course['title']!,
          'subtitle': course['subtitle']!,
          'activities': course['activities']!,
        },
    ]);
  }

  static Future<List<Map<String, dynamic>>> getTeacherCourses() async {
    final rows = _rows(
      await _db
          .from(teacherCourseTable)
          .select()
          .order('created_at', ascending: true),
    );
    final names = await _displayNames([
      for (final r in rows) r['teacher_username'] as String,
    ]);
    return [
      for (final row in rows)
        {
          ..._withLocalDate(row),
          'teacher_name': names[row['teacher_username']],
        },
    ];
  }

  static Future<bool> updateTeacherCourse({
    required String requesterUsername,
    required int courseId,
    required String title,
    required String subtitle,
    required String activitiesJson,
  }) async {
    if (!await _canManageCourseId(requesterUsername, courseId)) return false;
    final updated = _rows(
      await _db
          .from(teacherCourseTable)
          .update({
            'title': title.trim(),
            'subtitle': subtitle.trim(),
            'activities': activitiesJson,
          })
          .eq('id', courseId)
          .select('id'),
    );
    return updated.isNotEmpty;
  }

  static Future<bool> deleteTeacherCourse({
    required String requesterUsername,
    required int courseId,
  }) async {
    if (!await _canManageCourseId(requesterUsername, courseId)) return false;
    final deleted = _rows(
      await _db
          .from(teacherCourseTable)
          .delete()
          .eq('id', courseId)
          .select('id'),
    );
    return deleted.isNotEmpty;
  }

  // ─────────────────────────────────────────────
  //  Lecciones de profesores
  // ─────────────────────────────────────────────

  static const String lessonDestinationKoruclases = 'koruclases';
  static const String lessonDestinationKorucol = 'korucol';

  static String _validDestination(String destination) =>
      destination == lessonDestinationKorucol
      ? lessonDestinationKorucol
      : lessonDestinationKoruclases;

  static Future<int> createTeacherLesson({
    required String teacherUsername,
    required String title,
    required String summary,
    required String content,
    String destination = lessonDestinationKoruclases,
  }) async {
    if (!await isTeacher(teacherUsername)) {
      throw StateError('Solo los profesores pueden crear lecciones.');
    }
    final row = await _db
        .from(teacherLessonTable)
        .insert({
          'teacher_username': normalizeUsername(teacherUsername),
          'title': title.trim(),
          'summary': summary.trim(),
          'content': content.trim(),
          'destination': _validDestination(destination),
        })
        .select('id')
        .single();
    return row['id'] as int;
  }

  static Future<List<Map<String, dynamic>>> getTeacherLessons({
    String? destination,
  }) async {
    var query = _db.from(teacherLessonTable).select();
    if (destination != null) {
      query = query.eq('destination', _validDestination(destination));
    }
    final rows = _rows(await query.order('created_at', ascending: false));
    final names = await _displayNames([
      for (final r in rows) r['teacher_username'] as String,
    ]);
    return [
      for (final row in rows)
        {
          ..._withLocalDate(row),
          'teacher_name': names[row['teacher_username']],
        },
    ];
  }

  // Los administradores gestionan todo; los profesores solo lo suyo.
  static Future<bool> canManageLesson(
    String username,
    Map<String, dynamic> lesson,
  ) async {
    final role = await _roleOf(username);
    if (role == roleAdmin) return true;
    return role == roleTeacher &&
        normalizeUsername(lesson['teacher_username'] as String) ==
            normalizeUsername(username);
  }

  static Future<bool> _canManageLessonId(String username, int lessonId) async {
    final rows = _rows(
      await _db.from(teacherLessonTable).select().eq('id', lessonId).limit(1),
    );
    return rows.isNotEmpty && await canManageLesson(username, rows.first);
  }

  static Future<bool> updateTeacherLesson({
    required String requesterUsername,
    required int lessonId,
    required String title,
    required String summary,
    required String content,
    required String destination,
  }) async {
    if (!await _canManageLessonId(requesterUsername, lessonId)) return false;
    final updated = _rows(
      await _db
          .from(teacherLessonTable)
          .update({
            'title': title.trim(),
            'summary': summary.trim(),
            'content': content.trim(),
            'destination': _validDestination(destination),
          })
          .eq('id', lessonId)
          .select('id'),
    );
    return updated.isNotEmpty;
  }

  static Future<bool> deleteTeacherLesson({
    required String requesterUsername,
    required int lessonId,
  }) async {
    if (!await _canManageLessonId(requesterUsername, lessonId)) return false;
    final deleted = _rows(
      await _db
          .from(teacherLessonTable)
          .delete()
          .eq('id', lessonId)
          .select('id'),
    );
    return deleted.isNotEmpty;
  }

  // ─────────────────────────────────────────────
  //  PQRS
  // ─────────────────────────────────────────────

  static Future<void> createSupportRequest({
    required String username,
    required String displayName,
    required String email,
    required String category,
    required String subject,
    required String message,
  }) async {
    final handle = normalizeUsername(username);
    await _db.from(supportRequestTable).insert({
      'username': handle,
      'display_name': displayName,
      'author_handle': handle,
      'email': email,
      'category': category,
      'subject': subject,
      'message': message,
      // El curso en el que está el estudiante: su PQRS llega primero a los
      // profes de ese curso. La base decide a quién llega.
      'grupo_id': ?ServicioInstitucion.cursoActual.value?.id,
    });
  }

  /// PQRS que me toca atender (profe: las de sus cursos; equipo KORULAB:
  /// las escaladas y las que llegan directo) y las que escalé. Cada una
  /// trae `rol_autor`, `colegio`, `curso`, `escalada_por_nombre`,
  /// `nota_escalado`, `nivel` y `puedo_atender`.
  static Future<List<Map<String, dynamic>>> getSupportRequests(
    String adminUsername,
  ) async {
    final datos = await _db.rpc('pqrs_bandeja');
    return [
      for (final fila in datos as List)
        _withLocalDate(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  /// El profe pasa la PQRS al equipo KORULAB con una nota.
  static Future<void> escalarPqrs(int requestId, String nota) async {
    try {
      await _db.rpc(
        'escalar_pqrs',
        params: {'p_request_id': requestId, 'p_nota': nota.trim()},
      );
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<void> updateSupportRequestStatus({
    required String adminUsername,
    required int requestId,
    required String status,
    String? resolutionMessage,
  }) async {
    // Quién puede (el profe del curso o el equipo KORULAB) lo decide la base.
    if (!['Pendiente', 'En revisión', 'Resuelta'].contains(status)) {
      throw ArgumentError.value(status, 'status', 'Estado no válido');
    }
    if (status == 'Resuelta' &&
        (resolutionMessage == null || resolutionMessage.trim().length < 10)) {
      throw ArgumentError.value(
        resolutionMessage,
        'resolutionMessage',
        'Describe la resolución con al menos 10 caracteres.',
      );
    }
    await _db.rpc(
      'update_support_request_status',
      params: {
        'p_request_id': requestId,
        'p_status': status,
        'p_resolution_message': resolutionMessage?.trim(),
      },
    );
  }

  static Future<bool> canSendBroadcastMessages(String username) async =>
      ServicioInstitucion.esSuperadmin ||
      await canModerateDiscussions(username);

  static Future<List<Map<String, dynamic>>> getMessages(String username) async {
    final handle = normalizeUsername(username);
    final rows = _rows(
      await _db
          .from(messageTable)
          .select(
            'id, sender_username, recipient_username, title, message, kind, support_request_id, created_at',
          )
          .or('recipient_username.eq.$handle,recipient_username.eq.*')
          .order('created_at', ascending: false),
    );
    return rows.map(_withLocalDate).toList();
  }

  static Future<void> sendBroadcastMessage({
    required String senderUsername,
    required String title,
    required String message,
    int? institucion,
  }) async {
    if (!await canSendBroadcastMessages(senderUsername)) {
      throw StateError(
        'Solo administradores y profesores pueden enviar mensajes a todos.',
      );
    }
    final subject = title.trim();
    final body = message.trim();
    if (subject.isEmpty || body.isEmpty) {
      throw ArgumentError('El asunto y el mensaje son obligatorios.');
    }
    await _db.from(messageTable).insert({
      'sender_username': normalizeUsername(senderUsername),
      'recipient_username': '*',
      'title': subject,
      'message': body,
      'kind': 'general',
      // Solo cuenta para el superadmin; a los demás la base les pone el suyo.
      'institucion_id': ?institucion,
    });
  }

  // ─────────────────────────────────────────────
  //  Comunidad
  // ─────────────────────────────────────────────

  /// Publicaciones del Korublog. Cada quien ve el de su colegio; el equipo
  /// KORULAB pasa [institucion] para ver el de un colegio.
  static Future<List<Map<String, dynamic>>> getDiscussionSpaces({
    int? institucion,
  }) async {
    var consulta = _db.from(discussionTable).select();
    var respuestas = _db.from(replyTable).select();
    if (institucion != null) {
      consulta = consulta.eq('institucion_id', institucion);
      respuestas = respuestas.eq('institucion_id', institucion);
    }
    final spaces = _rows(
      await consulta
          .order('is_pinned', ascending: false)
          .order('created_at', ascending: false),
    );
    final replies = _rows(
      await respuestas.order('created_at', ascending: true),
    );

    final handles = {
      for (final s in spaces)
        (s['author_handle'] as String? ?? '').toLowerCase(),
      for (final r in replies)
        (r['author_handle'] as String? ?? '').toLowerCase(),
    }..remove('');
    final profiles = <String, Map<String, dynamic>>{};
    if (handles.isNotEmpty) {
      for (final p in _rows(
        await _db
            .from('public_profiles')
            .select('username, display_name, profile_photo, role')
            .inFilter('username', handles.toList()),
      )) {
        profiles[p['username'] as String] = p;
      }
    }

    Map<String, dynamic> withAuthor(Map<String, dynamic> row) {
      final handle = (row['author_handle'] as String? ?? '').toLowerCase();
      final profile = profiles[handle];
      final isSystem = handle == koruColUsername || handle == adminUsername;
      return {
        ..._withLocalDate(row),
        if ((profile?['display_name'] as String?)?.trim().isNotEmpty ?? false)
          'author': (profile!['display_name'] as String).trim(),
        'author_photo': ImagenPerfil.desde(profile?['profile_photo']),
        'author_role': profile?['role'] ?? (isSystem ? roleAdmin : roleStudent),
      };
    }

    final repliesBySpace = <int, List<Map<String, dynamic>>>{};
    for (final reply in replies) {
      repliesBySpace
          .putIfAbsent(reply['discussion_id'] as int, () => [])
          .add(withAuthor(reply));
    }
    return [
      for (final space in spaces)
        {
          ...withAuthor(space),
          'replies':
              repliesBySpace[space['id'] as int] ?? <Map<String, dynamic>>[],
        },
    ];
  }

  static Future<bool> setDiscussionPinned({
    required String adminUsername,
    required int discussionId,
    required bool isPinned,
  }) async {
    if (!await _administra(adminUsername)) {
      throw StateError('Solo los administradores pueden fijar discusiones.');
    }
    final result = await _db.rpc(
      'set_discussion_pinned',
      params: {'p_discussion_id': discussionId, 'p_is_pinned': isPinned},
    );
    return result == true;
  }

  static Future<int> createDiscussionSpace({
    required String title,
    required String description,
    required String author,
    String authorHandle = '',
    int? institucion,
  }) async {
    final row = await _db
        .from(discussionTable)
        .insert({
          'title': title,
          'description': description,
          'author': author,
          'author_handle': authorHandle,
          // Solo cuenta para el equipo KORULAB (elige el colegio).
          'institucion_id': ?institucion,
        })
        .select('id')
        .single();
    return row['id'] as int;
  }

  static Future<bool> _canEditAuthored(
    String table,
    int id,
    String requesterUsername,
  ) async {
    final rows = _rows(
      await _db.from(table).select('author_handle').eq('id', id).limit(1),
    );
    if (rows.isEmpty) return false;
    if (await canModerateDiscussions(requesterUsername)) return true;
    return normalizeUsername(rows.first['author_handle'] as String? ?? '') ==
        normalizeUsername(requesterUsername);
  }

  static Future<bool> updateDiscussionSpace({
    required int discussionId,
    required String requesterUsername,
    required String title,
    required String description,
  }) async {
    if (!await _canEditAuthored(
      discussionTable,
      discussionId,
      requesterUsername,
    )) {
      return false;
    }
    final updated = _rows(
      await _db
          .from(discussionTable)
          .update({'title': title.trim(), 'description': description.trim()})
          .eq('id', discussionId)
          .select('id'),
    );
    return updated.isNotEmpty;
  }

  static Future<bool> deleteDiscussionSpace({
    required int discussionId,
    required String requesterUsername,
  }) async {
    if (!await _canEditAuthored(
      discussionTable,
      discussionId,
      requesterUsername,
    )) {
      return false;
    }
    final deleted = _rows(
      await _db
          .from(discussionTable)
          .delete()
          .eq('id', discussionId)
          .select('id'),
    );
    return deleted.isNotEmpty;
  }

  static Future<bool> updateDiscussionReply({
    required int replyId,
    required String requesterUsername,
    required String message,
  }) async {
    if (!await _canEditAuthored(replyTable, replyId, requesterUsername)) {
      return false;
    }
    final updated = _rows(
      await _db
          .from(replyTable)
          .update({'message': message.trim()})
          .eq('id', replyId)
          .select('id'),
    );
    return updated.isNotEmpty;
  }

  static Future<bool> deleteDiscussionReply({
    required int replyId,
    required String requesterUsername,
  }) async {
    if (!await _canEditAuthored(replyTable, replyId, requesterUsername)) {
      return false;
    }
    final deleted = _rows(
      await _db.from(replyTable).delete().eq('id', replyId).select('id'),
    );
    return deleted.isNotEmpty;
  }

  static Future<int> addDiscussionReply({
    required int discussionId,
    required String author,
    required String message,
    String authorHandle = '',
  }) async {
    final row = await _db
        .from(replyTable)
        .insert({
          'discussion_id': discussionId,
          'author': author,
          'author_handle': authorHandle,
          'message': message,
        })
        .select('id')
        .single();
    return row['id'] as int;
  }

  // ─────────────────────────────────────────────
  //  Autenticación
  // ─────────────────────────────────────────────

  static Future<bool> registerUser({
    required String username,
    required String email,
    required String password,
    String? codigoGrupo,
    DateTime? fechaNacimiento,
    String? genero,
  }) async {
    final normalizedUsername = normalizeUsername(username);
    if (!isValidUsername(normalizedUsername) ||
        normalizedUsername == adminUsername ||
        normalizedUsername == koruColUsername) {
      return false;
    }
    try {
      final response = await _db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'username': normalizedUsername,
          // La base de datos la pone en la institución y el grupo del código.
          if (codigoGrupo != null && codigoGrupo.isNotEmpty)
            'codigo_grupo': codigoGrupo,
          // La base calcula la edad con la fecha.
          if (fechaNacimiento != null)
            'fecha_nacimiento': fechaIso(fechaNacimiento),
          'gender': ?genero,
        },
      );
      // Con "Confirm email" activo, un correo repetido devuelve identities vacío.
      if (response.user?.identities?.isEmpty ?? false) {
        throw StateError('El email ya está registrado');
      }
      if (response.session != null) await _db.auth.signOut();
      return response.user != null;
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('already')) {
        throw StateError('El email ya está registrado');
      }
      throw StateError(e.message);
    }
  }

  static Future<bool> validateLogin({
    required String username,
    required String password,
  }) async {
    final handle = normalizeUsername(username);
    final email = await _db.rpc('login_email', params: {'p_username': handle});
    if (email is! String || email.isEmpty) return false;
    try {
      await _db.auth.signInWithPassword(email: email, password: password);
      _cachedUsername = handle;
      BiometricAuthService.marcarVerificado();
      return true;
    } on AuthException {
      return false;
    }
  }

  static Future<bool> changeOwnPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  }) async {
    final email = _db.auth.currentUser?.email;
    if (email == null) return false;
    try {
      await _db.auth.signInWithPassword(
        email: email,
        password: currentPassword,
      );
    } on AuthException {
      return false;
    }
    await establecerNuevaContrasena(newPassword);
    return true;
  }

  /// True si la cuenta tiene una contraseña temporal (la restableció un
  /// profesor o admin) y debe crear una propia antes de seguir.
  static bool get debeCambiarContrasena =>
      _db.auth.currentUser?.userMetadata?['must_change_password'] == true;

  /// Guarda la nueva contraseña y, en la misma operación, quita la marca de
  /// contraseña temporal.
  static Future<void> establecerNuevaContrasena(String nueva) async {
    await _db.auth.updateUser(
      UserAttributes(password: nueva, data: {'must_change_password': false}),
    );
  }

  /// Restablece la contraseña de [username] mediante la Edge Function.
  /// Profesores: solo estudiantes. Admins: estudiantes y profesores.
  /// Si [contrasena] es null se genera una aleatoria. Devuelve la contraseña
  /// que quedó puesta, para entregársela a la persona.
  static Future<String> resetPassword(
    String requesterUsername,
    String username, {
    String? contrasena,
  }) async {
    if (!ServicioInstitucion.esSuperadmin &&
        !await canModerateDiscussions(requesterUsername)) {
      throw StateError(
        'Solo profesores y administradores pueden restablecer contraseñas.',
      );
    }
    try {
      final response = await _db.functions.invoke(
        'reset-student-password',
        body: {
          'username': normalizeUsername(username),
          'password': ?contrasena,
        },
      );
      final data = response.data;
      if (data is Map && data['password'] is String) {
        return data['password'] as String;
      }
      throw StateError('Respuesta inesperada del servidor.');
    } on FunctionException catch (e) {
      final details = e.details;
      debugPrint('reset-student-password falló (${e.status}): $details');
      if (details is Map && details['error'] != null) {
        throw StateError(details['error'].toString());
      }
      if (e.status == 404) {
        throw StateError(
          'La función "reset-student-password" no está desplegada en '
          'Supabase.',
        );
      }
      final mensaje = details is Map ? details['message'] : details;
      throw StateError(
        'La función de restablecimiento falló (código ${e.status})'
        '${mensaje == null ? '' : ': $mensaje'}',
      );
    }
  }

  // ── Recuperar contraseña por correo ─────────────────────────────────────

  /// Envía un código de recuperación al correo de la cuenta. Acepta
  /// @usuario o correo. Devuelve el correo al que se envió.
  static Future<String> enviarCodigoRecuperacion(String usuarioOCorreo) async {
    final texto = usuarioOCorreo.trim();
    String? email;
    if (texto.contains('@') && !texto.startsWith('@')) {
      email = texto.toLowerCase();
    } else {
      final resultado = await _db.rpc(
        'login_email',
        params: {'p_username': normalizeUsername(texto)},
      );
      if (resultado is String && resultado.isNotEmpty) email = resultado;
    }
    if (email == null) {
      throw StateError('No encontramos una cuenta con ese usuario.');
    }
    try {
      await _db.auth.resetPasswordForEmail(email);
    } on AuthException catch (e) {
      throw StateError(
        e.statusCode == '429'
            ? 'Se enviaron demasiados correos. Espera unos minutos.'
            : 'No se pudo enviar el correo: ${e.message}',
      );
    }
    return email;
  }

  /// Comprueba el [codigo] recibido en [email], inicia sesión y guarda la
  /// [nueva] contraseña. Devuelve el @usuario de la cuenta.
  static Future<String> restablecerConCodigo({
    required String email,
    required String codigo,
    required String nueva,
  }) async {
    try {
      await _db.auth.verifyOTP(
        email: email,
        token: codigo.trim(),
        type: OtpType.recovery,
      );
    } on AuthException {
      throw StateError('El código no es válido o ya caducó.');
    }
    await establecerNuevaContrasena(nueva);
    // Demostró su identidad con el código del correo.
    BiometricAuthService.marcarVerificado();
    _cachedUsername = null;
    final username = await getSessionUsername();
    if (username == null) {
      throw StateError('No se encontró el perfil de la cuenta.');
    }
    await saveSession(username);
    return username;
  }

  // ─────────────────────────────────────────────
  //  Sesión
  // ─────────────────────────────────────────────

  static Future<bool> saveSession(String username) async {
    _cachedUsername = normalizeUsername(username);
    Perfil? profile;
    try {
      profile = await getUserProfile(username);
    } catch (e) {
      debugPrint('No se pudo cargar el perfil al iniciar sesión: $e');
    }
    await rememberCurrentAccount(
      displayName: profile?.displayName,
      profilePhoto: profile?.foto,
    );
    return true;
  }

  // ─────────────────────────────────────────────
  //  Cuentas guardadas (cambio rápido entre sesiones)
  // ─────────────────────────────────────────────

  static const String _savedAccountsKey = 'korulab_saved_accounts';
  static const String _lastUsedAccountKey = 'korulab_last_used_account';
  static Future<void> _accountsQueue = Future.value();

  // Serializa las escrituras para que una renovación de token no pise un guardado.
  static Future<void> _mutateSavedAccounts(
    void Function(Map<String, dynamic> accounts) mutate,
  ) {
    final next = _accountsQueue.then((_) async {
      final preferences = await SharedPreferences.getInstance();
      final accounts = await _decodeSavedAccounts(preferences);
      mutate(accounts);
      await preferences.setString(_savedAccountsKey, jsonEncode(accounts));
    });
    _accountsQueue = next.catchError((_) {});
    return next;
  }

  static Future<Map<String, dynamic>> _decodeSavedAccounts(
    SharedPreferences preferences,
  ) async {
    final raw = preferences.getString(_savedAccountsKey);
    if (raw == null) return <String, dynamic>{};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<Map<String, dynamic>> _readSavedAccounts() async {
    await _accountsQueue;
    return _decodeSavedAccounts(await SharedPreferences.getInstance());
  }

  // Los tokens se rotan al renovarse: mantiene al día la copia guardada.
  static void _watchSessionRefresh() {
    _db.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session == null) return;
      if (data.event != AuthChangeEvent.tokenRefreshed &&
          data.event != AuthChangeEvent.signedIn &&
          data.event != AuthChangeEvent.userUpdated) {
        return;
      }
      final sessionJson = jsonEncode(session.toJson());
      unawaited(
        _mutateSavedAccounts((accounts) {
          final entry = accounts[session.user.id];
          if (entry is Map) {
            accounts[session.user.id] = {...entry, 'session': sessionJson};
          }
        }),
      );
    });
  }

  static Future<void> rememberCurrentAccount({
    String? displayName,
    ImagenPerfil? profilePhoto,
  }) async {
    final session = _db.auth.currentSession;
    final username = _cachedUsername;
    if (session == null || username == null) return;
    final sessionJson = jsonEncode(session.toJson());

    // Guardar como última cuenta usada
    await _saveLastUsedAccount(session.user.id, username);

    await _mutateSavedAccounts((accounts) {
      final previous = accounts[session.user.id];
      final previousName = previous is Map
          ? previous['display_name'] as String?
          : null;
      final previousPhoto = previous is Map
          ? previous['profile_photo'] as String?
          : null;
      accounts[session.user.id] = {
        'username': username,
        'display_name': displayName ?? previousName ?? '',
        // Se guarda la URL; las fotos antiguas sin subir quedan en base64.
        'profile_photo': switch (profilePhoto) {
          null => previousPhoto,
          ImagenPerfil(:final String url) => url,
          ImagenPerfil(:final bytes) => base64Encode(bytes!),
        },
        'session': sessionJson,
      };
    });
  }

  // Guardar la última cuenta usada
  static Future<void> _saveLastUsedAccount(
    String userId,
    String username,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastUsedAccountKey, '$userId|$username');
  }

  // Obtener la última cuenta usada
  static Future<Map<String, String>?> getLastUsedAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final lastUsed = prefs.getString(_lastUsedAccountKey);
    if (lastUsed == null) return null;
    final parts = lastUsed.split('|');
    if (parts.length != 2) return null;
    return {'userId': parts[0], 'username': parts[1]};
  }

  static Future<List<CuentaGuardada>> getSavedAccounts() async {
    final accounts = await _readSavedAccounts();
    final currentId = _db.auth.currentUser?.id;
    final usernames = [
      for (final entry in accounts.values)
        if (entry is Map && entry['username'] is String)
          normalizeUsername(entry['username'] as String),
    ];
    final photos = <String, ImagenPerfil?>{};
    if (usernames.isNotEmpty) {
      try {
        for (final profile in _rows(
          await _db
              .from('public_profiles')
              .select('username, profile_photo')
              .inFilter('username', usernames),
        )) {
          photos[normalizeUsername(profile['username'] as String)] =
              ImagenPerfil.desde(profile['profile_photo']);
        }
      } catch (e) {
        debugPrint('No se pudieron actualizar las fotos de las cuentas: $e');
      }
    }
    final list = [
      for (final MapEntry(key: id, value: entry) in accounts.entries)
        if (entry is Map)
          CuentaGuardada(
            id: id,
            username: entry['username'] as String? ?? '',
            displayName: entry['display_name'] as String? ?? '',
            foto:
                photos[normalizeUsername(entry['username'] as String? ?? '')] ??
                ImagenPerfil.desde(entry['profile_photo']),
            esActual: id == currentId,
          ),
    ];
    list.sort((a, b) {
      if (a.esActual != b.esActual) return a.esActual ? -1 : 1;
      return a.username.compareTo(b.username);
    });
    return list;
  }

  static Future<void> forgetAccount(String userId) =>
      _mutateSavedAccounts((accounts) => accounts.remove(userId));

  // Cambia a una cuenta guardada y devuelve su nombre de usuario.
  static Future<String> switchAccount(String userId) async {
    final accounts = await _readSavedAccounts();
    final entry = accounts[userId];
    if (entry is! Map) {
      throw StateError('Esta cuenta ya no está guardada.');
    }
    final savedName = entry['username'] as String? ?? '';
    if (_db.auth.currentUser?.id == userId && _cachedUsername != null) {
      return _cachedUsername!;
    }

    await rememberCurrentAccount();
    final previousSession = _db.auth.currentSession;
    try {
      await _db.auth.recoverSession(entry['session'] as String);
    } catch (_) {
      await forgetAccount(userId);
      // Si la sesión guardada falló, intenta conservar la cuenta actual.
      if (_db.auth.currentSession == null && previousSession != null) {
        try {
          await _db.auth.recoverSession(jsonEncode(previousSession.toJson()));
        } catch (_) {}
      }
      throw StateError(
        'La sesión de @$savedName expiró. Inicia sesión de nuevo.',
      );
    }
    _roleCache.clear();
    _cachedUsername = null;
    SesionActual.instancia.limpiar();
    KoruControlador.instancia.reiniciar();
    // La huella de la cuenta anterior no vale para esta: si la nueva la
    // tiene activada, el inicio la pedirá.
    BiometricAuthService.olvidarVerificacion();
    final username = await getSessionUsername() ?? normalizeUsername(savedName);
    _cachedUsername = username;
    return username;
  }

  static Future<String?> getSessionUsername() async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    if (_cachedUsername != null) return _cachedUsername;
    try {
      final rows = _rows(
        await _db.from(userTable).select('username').eq('id', user.id).limit(1),
      );
      _cachedUsername = rows.isEmpty ? null : rows.first['username'] as String;
    } catch (e) {
      debugPrint('Error obteniendo sesión: $e');
    }
    return _cachedUsername;
  }

  static Future<bool> hasActiveSession() async =>
      _db.auth.currentSession != null;

  static Future<bool> logout() async {
    try {
      final userId = _db.auth.currentUser?.id;
      // Antes de cerrar la sesión: que este teléfono deje de recibir las
      // notificaciones de la cuenta.
      await ServicioPush.olvidar();
      await Recordatorios.cancelarTodos();
      if (userId != null) await forgetAccount(userId);
      await _db.auth.signOut();
      _cachedUsername = null;
      _roleCache.clear();
      SesionActual.instancia.limpiar();
      ServicioInstitucion.limpiar();
      KoruControlador.instancia.reiniciar();
      BiometricAuthService.olvidarVerificacion();
      return true;
    } catch (e) {
      debugPrint('Error cerrando sesión: $e');
      return false;
    }
  }

  // Obtener la próxima cuenta a usar después de logout
  static Future<String?> getNextAccountAfterLogout() async {
    final lastUsed = await getLastUsedAccount();
    if (lastUsed == null) return null;

    final accounts = await getSavedAccounts();
    // Buscar cuenta que no sea la actual
    for (final account in accounts) {
      if (account.id != lastUsed['userId'] && account.username.isNotEmpty) {
        return account.username;
      }
    }

    // Si solo hay una cuenta (la que se cerró), retornar null
    return null;
  }
}
