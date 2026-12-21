// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/attachment_store.dart';

/// Permit user-initiated links without allowing credentials or custom schemes.
Uri? safeCrochetWebReference(String value) {
  final trimmed = value.trim();
  if (RegExp(r'[\x00-\x20\x7f\\]').hasMatch(trimmed)) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

bool _isVideoReference(Uri uri) {
  final host = uri.host.toLowerCase();
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host == 'vimeo.com' ||
      host.endsWith('.vimeo.com');
}

bool _imageExtension(String path) => const {
  '.png',
  '.jpg',
  '.jpeg',
  '.webp',
  '.gif',
  '.bmp',
  '.heic',
  '.heif',
  '.avif',
}.contains(safeAttachmentExtension(path));

List<Widget> crochetAttachmentTiles(
  Iterable<String> references,
  AttachmentStore store,
  ValueChanged<String>? onReference,
) {
  final refs = references
      .map((value) => value.trim())
      .where((r) => r.isNotEmpty)
      .toSet();
  return [
    for (final (index, ref) in refs.indexed)
      _attachmentTile(ref, 'Foto ${index + 1}', store, onReference),
  ];
}

Widget _attachmentTile(
  String ref,
  String label,
  AttachmentStore store,
  ValueChanged<String>? onReference,
) {
  final uri = safeCrochetWebReference(ref);
  if (uri != null) {
    final video = _isVideoReference(uri);
    if (!video && _imageExtension(uri.path)) {
      return _Photo(
        key: ValueKey(ref),
        reference: ref,
        label: label,
        store: store,
        onReference: onReference,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(video ? Icons.play_circle_outline : Icons.link),
      title: Text(video ? 'Abrir link de vídeo anexado' : 'Abrir link anexado'),
      subtitle: Text(uri.host),
      onTap: onReference == null ? null : () => onReference(uri.toString()),
    );
  }
  if (Uri.tryParse(ref)?.hasScheme == true && !ref.startsWith('miau-local:')) {
    return Text('$label indisponível.');
  }
  return _Photo(key: ValueKey(ref), reference: ref, label: label, store: store);
}

/// Preview a photo without navigating to a transient browser object URL.
class WebAttachmentGallery extends StatelessWidget {
  const WebAttachmentGallery({
    required this.controller,
    required this.store,
    this.onReference,
    super.key,
  });

  final TextEditingController controller;
  final AttachmentStore store;
  final ValueChanged<String>? onReference;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) {
        final refs = value.text
            .split('\n')
            .map((line) => line.trim())
            .where((ref) => ref.isNotEmpty)
            .toList(growable: false);
        if (refs.isEmpty) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Fotos anexadas'),
                content: SizedBox(
                  width: 420,
                  height: 360,
                  child: ListView(
                    children: crochetAttachmentTiles(refs, store, onReference),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Fechar'),
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Ver fotos anexadas'),
          ),
        );
      },
    );
  }
}

class _Photo extends StatefulWidget {
  const _Photo({
    super.key,
    required this.reference,
    required this.label,
    required this.store,
    this.onReference,
  });

  final String reference;
  final String label;
  final AttachmentStore store;
  final ValueChanged<String>? onReference;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late final _remote = safeCrochetWebReference(widget.reference);
  late final _bytes = _remote == null
      ? widget.store.read(widget.reference, maxBytes: 10 * 1024 * 1024)
      : null;

  Widget get _unavailable {
    final remote = _remote;
    return remote != null && widget.onReference != null
        ? TextButton(
            onPressed: () => widget.onReference!(remote.toString()),
            child: const Text('Abrir imagem no navegador'),
          )
        : Text('${widget.label} indisponível.');
  }

  void _openPreview(Widget image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 650,
          height: 500,
          child: Column(
            children: [
              ListTile(
                title: Text(widget.label),
                trailing: IconButton(
                  tooltip: 'Fechar foto',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ),
              Expanded(
                child: InteractiveViewer(child: Center(child: image)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photo(Widget Function(double?) buildImage) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      buildImage(160),
      TextButton.icon(
        onPressed: () => _openPreview(buildImage(null)),
        icon: const Icon(Icons.zoom_in_outlined),
        label: Text('Ampliar ${widget.label.toLowerCase()}'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final remote = _remote;
    if (remote != null) {
      return _photo(
        (height) => Image.network(
          remote.toString(),
          height: height,
          fit: BoxFit.contain,
          semanticLabel: widget.label,
          errorBuilder: (_, _, _) => _unavailable,
        ),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        final bytes = snapshot.data;
        if (bytes == null) return _unavailable;
        return _photo(
          (height) => Image.memory(
            bytes,
            height: height,
            fit: BoxFit.contain,
            semanticLabel: widget.label,
            errorBuilder: (_, _, _) => _unavailable,
          ),
        );
      },
    );
  }
}
