// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/attachment_store.dart';
import '../../domain/models.dart';
import '../centered_app_page.dart';
import 'web_attachment_gallery.dart';

export 'web_attachment_gallery.dart' show safeCrochetWebReference;

class CrochetDetailsUnavailable extends StatelessWidget {
  const CrochetDetailsUnavailable({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(label)),
    body: const Center(child: Text('Este item não está mais disponível.')),
  );
}

class CrochetProjectDetails extends StatelessWidget {
  const CrochetProjectDetails({
    required this.project,
    required this.store,
    required this.onEdit,
    required this.onCounter,
    required this.onReference,
    this.recipe,
    this.onRecipe,
    super.key,
  });

  final CrochetProject project;
  final CrochetRecipe? recipe;
  final AttachmentStore store;
  final VoidCallback onEdit;
  final VoidCallback onCounter;
  final ValueChanged<String> onReference;
  final VoidCallback? onRecipe;

  @override
  Widget build(BuildContext context) {
    final video = safeCrochetWebReference(project.videoUrl ?? '');
    final pdf = project.pdfPath?.trim();
    final format = DateFormat('dd/MM/yyyy');
    final refs = [
      for (final ref in project.imagePaths)
        if (video == null || ref.trim() != video.toString()) ref,
    ];
    return _DetailsPage(
      label: 'Projeto',
      title: project.name,
      onEdit: onEdit,
      children: [
        Text(project.status, style: Theme.of(context).textTheme.titleMedium),
        if (project.description.trim().isNotEmpty)
          SelectableText(project.description),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            Text('Criado em: ${format.format(project.createdAt)}'),
            if (project.startedAt case final date?)
              Text('Início: ${format.format(date)}'),
            if (project.targetDate case final date?)
              Text('Prazo: ${format.format(date)}'),
            if (project.completedAt case final date?)
              Text('Concluído em: ${format.format(date)}'),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: onCounter,
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Abrir no contador'),
          ),
        ),
        _Section(
          title: 'Receita vinculada',
          children: [
            if (recipe case final linked?)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(linked.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: onRecipe,
              )
            else
              const Text('Sem receita vinculada'),
          ],
        ),
        if (project.videoUrl?.trim().isNotEmpty == true ||
            (pdf != null && pdf.isNotEmpty) ||
            refs.isNotEmpty)
          _Section(
            title: 'Anexos do projeto',
            children: [
              if (video != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.play_circle_outline),
                  title: const Text('Abrir vídeo'),
                  subtitle: Text(video.host),
                  onTap: () => onReference(video.toString()),
                )
              else if (project.videoUrl?.trim().isNotEmpty == true)
                const Text('Link de vídeo indisponível.'),
              if (pdf != null && pdf.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: const Text('Abrir PDF'),
                  onTap: () => onReference(pdf),
                ),
              ...crochetAttachmentTiles(refs, store, onReference),
            ],
          ),
      ],
    );
  }
}

class CrochetRecipeDetails extends StatelessWidget {
  const CrochetRecipeDetails({
    required this.recipe,
    required this.store,
    required this.onEdit,
    required this.onReference,
    super.key,
  });

  final CrochetRecipe recipe;
  final AttachmentStore store;
  final VoidCallback onEdit;
  final ValueChanged<String> onReference;

  @override
  Widget build(BuildContext context) => _DetailsPage(
    label: 'Receita',
    title: recipe.title,
    onEdit: onEdit,
    children: [
      if (recipe.isFavorite) const Text('Receita favorita'),
      if (recipe.description.trim().isNotEmpty)
        SelectableText(recipe.description),
      if ([
        recipe.yarn,
        recipe.yarnQuantity,
        recipe.hook,
        recipe.gauge,
      ].any((value) => value.trim().isNotEmpty))
        _Section(
          title: 'Fio, agulha e medidas',
          children: [
            if (recipe.yarn.isNotEmpty) Text('Fio: ${recipe.yarn}'),
            if (recipe.yarnQuantity.isNotEmpty)
              Text('Quantidade: ${recipe.yarnQuantity}'),
            if (recipe.hook.isNotEmpty) Text('Agulha: ${recipe.hook}'),
            if (recipe.gauge.isNotEmpty) Text('Amostra: ${recipe.gauge}'),
          ],
        ),
      if (recipe.materials.isNotEmpty)
        _Section(
          title: 'Materiais',
          children: [for (final item in recipe.materials) Text('• $item')],
        ),
      if (recipe.instructions.isNotEmpty)
        _Section(
          title: 'Passo a passo',
          children: [
            for (final (index, step) in recipe.instructions.indexed)
              SelectableText('${index + 1}. $step'),
          ],
        ),
      if (recipe.imagePaths.isNotEmpty)
        _Section(
          title: 'Anexos da receita',
          children: crochetAttachmentTiles(
            recipe.imagePaths,
            store,
            onReference,
          ),
        ),
    ],
  );
}

class _DetailsPage extends StatelessWidget {
  const _DetailsPage({
    required this.label,
    required this.title,
    required this.onEdit,
    required this.children,
  });

  final String label;
  final String title;
  final VoidCallback onEdit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(label),
      actions: [
        TextButton.icon(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar'),
        ),
      ],
    ),
    body: SafeArea(
      child: CenteredAppPage(
        width: 720,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            for (final child in children) ...[
              const SizedBox(height: 12),
              child,
            ],
          ],
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final child in children) ...[const SizedBox(height: 8), child],
        ],
      ),
    ),
  );
}
