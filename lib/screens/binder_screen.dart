import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../photos.dart';

/// Binder tab: recipes, manuals, warranties and other reference entries.
class BinderScreen extends StatefulWidget {
  const BinderScreen({super.key, required this.state});
  final AppState state;

  @override
  State<BinderScreen> createState() => _BinderScreenState();
}

class _BinderScreenState extends State<BinderScreen> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final list = state.binder
            .where((e) => _category == null || e.category == _category)
            .toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Binder')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'binder-fab',
            onPressed: () => _snap(context),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Snap page'),
          ),
          body: ListView(children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                ),
                for (final c in binderCategories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(c),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Nothing here yet. Tap "Snap page" to photograph a recipe, manual '
                  'or warranty card, then type in the details. You can also '
                  'add an entry without a photo.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            for (final e in list)
              ListTile(
                leading: photoThumb(state.binderCovers[e.id], fallback: Icons.menu_book_outlined),
                title: Text(e.title),
                subtitle: Text(e.category),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => BinderDetailScreen(state: state, entryId: e.id!))),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.note_add_outlined),
                  label: const Text('Add without a photo'),
                  onPressed: () => _open(context, null),
                ),
              ),
            ),
            const SizedBox(height: 72),
          ]),
        );
      },
    );
  }

  Future<void> _snap(BuildContext context) async {
    final file = await pickPhoto(context);
    if (file == null || !context.mounted) return;
    await _open(context, file);
  }

  Future<void> _open(BuildContext context, String? photo) async {
    final state = widget.state;
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => BinderEditScreen(
          state: state, newPhoto: photo, category: _category ?? 'Recipes'),
    ));
    if (id != null && context.mounted) {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => BinderDetailScreen(state: state, entryId: id)));
    }
  }
}

class BinderEditScreen extends StatefulWidget {
  const BinderEditScreen(
      {super.key, required this.state, this.entry, this.newPhoto, this.category = 'Recipes'});
  final AppState state;
  final BinderEntry? entry;
  final String? newPhoto;
  final String category;

  @override
  State<BinderEditScreen> createState() => _BinderEditScreenState();
}

class _BinderEditScreenState extends State<BinderEditScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title, _body;
  late String _category;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.entry?.title ?? '');
    _body = TextEditingController(text: widget.entry?.body ?? '');
    _category = widget.entry?.category ?? widget.category;
    if (!binderCategories.contains(_category)) _category = 'Other';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = widget.state;
    final e = widget.entry;
    final id = await state.db.saveBinder(BinderEntry(
      id: e?.id,
      uid: e?.uid ?? newUid(),
      title: _title.text.trim(),
      category: _category,
      body: _body.text.trim(),
    ));
    if (widget.newPhoto != null) await state.db.addPhoto('binder', id, widget.newPhoto!);
    await state.load();
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _category == 'Recipes';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry == null ? 'New binder entry' : 'Edit entry'),
        actions: [TextButton(onPressed: _save, child: const Text('Save')), const SizedBox(width: 8)],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.newPhoto != null) ...[
            Center(child: photoThumb(widget.newPhoto, size: 220)),
            const SizedBox(height: 16),
          ],
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Section'),
            items: [for (final c in binderCategories) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
                labelText: 'Title', hintText: recipe ? "e.g. Grandma's apple pie" : null),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give it a title' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _body,
            minLines: 10,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: recipe ? 'Ingredients and steps' : 'Details',
              hintText: recipe
                  ? 'Ingredients\n- 2 cups flour\n...\n\nSteps\n1. Preheat oven to 350°F\n...'
                  : 'Anything you want to be able to search for later',
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

class BinderDetailScreen extends StatelessWidget {
  const BinderDetailScreen({super.key, required this.state, required this.entryId});
  final AppState state;
  final int entryId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final e = state.binderById(entryId);
        if (e == null) return const Scaffold();
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(e.category),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<int>(
                    fullscreenDialog: true,
                    builder: (_) => BinderEditScreen(state: state, entry: e))),
              ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text(e.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            PhotoStrip(state: state, ownerType: 'binder', ownerId: entryId),
            const SizedBox(height: 16),
            if (e.body.isNotEmpty) SelectableText(e.body, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete entry'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Delete ${e.title}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await state.deleteBinder(entryId);
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
            ),
          ]),
        );
      },
    );
  }
}
