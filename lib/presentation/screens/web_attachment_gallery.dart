// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/attachment_store.dart';

/// Preview a photo without navigating to a transient browser object URL.
class WebAttachmentGallery extends StatelessWidget {
  const WebAttachmentGallery({
    required this.controller,
    required this.store,
    super.key,
  });

  final TextEditingController controller;
  final AttachmentStore store;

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
                  child: ListView.builder(
                    itemCount: refs.length,
                    itemBuilder: (_, index) => _Photo(
                      reference: refs[index],
                      label: 'Foto ${index + 1}',
                      store: store,
                    ),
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
    required this.reference,
    required this.label,
    required this.store,
  });

  final String reference;
  final String label;
  final AttachmentStore store;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late final _isRemote = isRemoteAttachment(widget.reference);
  late final _bytes = _isRemote ? null : widget.store.read(widget.reference);

  Widget get _unavailable => Text('${widget.label} indisponível.');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _isRemote
          ? Image.network(
              widget.reference,
              height: 160,
              fit: BoxFit.contain,
              semanticLabel: widget.label,
              errorBuilder: (_, _, _) => _unavailable,
            )
          : FutureBuilder<Uint8List?>(
              future: _bytes,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                final bytes = snapshot.data;
                if (bytes == null) return _unavailable;
                return Image.memory(
                  bytes,
                  height: 160,
                  fit: BoxFit.contain,
                  semanticLabel: widget.label,
                  errorBuilder: (_, _, _) => _unavailable,
                );
              },
            ),
    );
  }
}
