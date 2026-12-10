import 'package:material_ui/material_ui.dart';
import '../servicio_bd.dart';
import 'imagen_perfil.dart';
import '../pagina_perfil_publico.dart';

class DiscussionReply {
  final int? id;
  final String author;
  final String authorHandle;
  final String authorRole;
  final ImagenPerfil? authorPhoto;
  final String message;
  final DateTime createdAt;

  DiscussionReply({
    this.id,
    required this.author,
    this.authorHandle = '',
    this.authorRole = DBService.roleStudent,
    this.authorPhoto,
    required this.message,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class DiscussionSpace {
  final int? id;
  String title;
  String description;
  final bool isPinned;
  final String author;
  final String authorHandle;
  final String authorRole;
  final ImagenPerfil? authorPhoto;
  final DateTime createdAt;
  final List<DiscussionReply> replies;

  DiscussionSpace({
    this.id,
    required this.title,
    required this.description,
    this.isPinned = false,
    required this.author,
    this.authorHandle = '',
    this.authorRole = DBService.roleStudent,
    this.authorPhoto,
    DateTime? createdAt,
    List<DiscussionReply>? replies,
  }) : createdAt = createdAt ?? DateTime.now(),
       replies = replies ?? [];
}

// Abre el perfil público de un autor de Korublog al tocar su foto.
void openPublicProfile(
  BuildContext context, {
  required String handle,
  required String name,
  ImagenPerfil? photo,
}) {
  if (handle.isEmpty) return;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PublicProfilePage(
        username: handle,
        fallbackName: name,
        fallbackPhoto: photo,
      ),
    ),
  );
}

// ─────────────────────────────────────────────
//  PÁGINAS PRINCIPALES
// ─────────────────────────────────────────────
