// Imágenes del chat: miniatura, pantalla completa y vista previa al enviar.
part of '../pagina_mensajes.dart';

/// Imagen de un mensaje: se carga con un enlace temporal del bucket privado.
/// Al tocarla se abre a pantalla completa con zoom.
class _ImagenChat extends StatelessWidget {
  const _ImagenChat({required this.ruta});

  final String ruta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ancho = MediaQuery.sizeOf(context).width * 0.62;
    Widget caja(Widget hijo) => ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(width: ancho, height: ancho * 0.8, child: hijo),
    );
    final cargando = caja(
      ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    );
    final error = caja(
      ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.broken_image_rounded,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    return FutureBuilder<String>(
      future: ServicioChat.urlImagen(ruta),
      builder: (context, snapshot) {
        if (snapshot.hasError) return error;
        final url = snapshot.data;
        if (url == null) return cargando;
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => _ImagenCompleta(url: url)),
          ),
          child: Semantics(
            button: true,
            image: true,
            label: 'Imagen del chat. Toca para verla completa',
            child: Hero(
              tag: ruta,
              child: caja(
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progreso) =>
                      progreso == null ? child : cargando,
                  errorBuilder: (_, _, _) => error,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ImagenCompleta extends StatelessWidget {
  const _ImagenCompleta({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: const [BotonInicio()],
      ),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: Image.network(url, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Vista previa antes de enviar una imagen, con un texto opcional.
/// Devuelve el texto (puede ser vacío) o null si se cancela.
class _VistaPreviaImagen extends StatefulWidget {
  const _VistaPreviaImagen({required this.bytes, required this.textoInicial});

  final Uint8List bytes;
  final String textoInicial;

  @override
  State<_VistaPreviaImagen> createState() => _VistaPreviaImagenState();
}

class _VistaPreviaImagenState extends State<_VistaPreviaImagen> {
  late final _texto = TextEditingController(text: widget.textoInicial);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(KoruRadius.l),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.45,
              ),
              child: Image.memory(widget.bytes, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _texto,
            minLines: 1,
            maxLines: 3,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Añade un mensaje (opcional)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _texto.text),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Enviar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Botones sociales del perfil público
// ─────────────────────────────────────────────────────────────────────────
