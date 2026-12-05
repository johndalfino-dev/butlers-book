import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../photos.dart';

/// Inventory tab: rooms, each with its locations and items.
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final counts = <int, int>{};
        for (final i in state.items) {
          counts[i.roomId] = (counts[i.roomId] ?? 0) + 1;
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('Inventory'),
            actions: [
              IconButton(
                tooltip: 'Add room',
                icon: const Icon(Icons.add_home_outlined),
                onPressed: () => editRoom(context, state, null),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'inv-fab',
            onPressed: () => snapItem(context, state),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Snap item'),
          ),
          body: ListView(children: [
            for (final r in state.rooms)
              ListTile(
                leading: CircleAvatar(child: Text(r.code, style: const TextStyle(fontSize: 11))),
                title: Text(r.name),
                subtitle: Text('${counts[r.id] ?? 0} items'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => RoomScreen(state: state, roomId: r.id!))),
              ),
            const SizedBox(height: 88),
          ]),
        );
      },
    );
  }
}

/// Takes a photo, then opens a new item form with it.
Future<void> snapItem(BuildContext context, AppState state, {int? roomId, int? locationId}) async {
  final file = await pickPhoto(context);
  if (file == null || !context.mounted) return;
  final id = await Navigator.of(context).push<int>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ItemEditScreen(
        state: state, newPhoto: file, roomId: roomId, locationId: locationId),
  ));
  if (id != null && context.mounted) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ItemDetailScreen(state: state, itemId: id)));
  }
}

Future<void> editRoom(BuildContext context, AppState state, Room? room) async {
  final name = TextEditingController(text: room?.name ?? '');
  final code = TextEditingController(text: room?.code ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(room == null ? 'Add room' : 'Edit room'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Room name'),
        ),
        TextField(
          controller: code,
          enabled: room == null,
          textCapitalization: TextCapitalization.characters,
          maxLength: 3,
          decoration: const InputDecoration(
              labelText: 'Code (3 letters, used in item IDs)', hintText: 'e.g. GAR'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ],
    ),
  );
  if (ok != true) return;
  final n = name.text.trim();
  var c = code.text.trim().toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
  if (n.isEmpty) return;
  if (c.isEmpty) {
    c = n.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    c = c.length >= 3 ? c.substring(0, 3) : c.padRight(3, 'X');
  }
  if (room == null && state.rooms.any((r) => r.code == c)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('The code $c is already used by another room.')));
    }
    return;
  }
  await state.saveRoom(Room(
      id: room?.id, uid: room?.uid ?? newUid(), name: n, code: room?.code ?? c, sort: room?.sort ?? 0));
}

class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key, required this.state, required this.roomId});
  final AppState state;
  final int roomId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final room = state.roomById(roomId);
        if (room == null) return const Scaffold();
        final locs = state.locations.where((l) => l.roomId == roomId).toList();
        final items = state.items.where((i) => i.roomId == roomId).toList();
        Widget itemTile(Item i) => ListTile(
              leading: photoThumb(state.itemCovers[i.id], fallback: Icons.inventory_2_outlined),
              title: Text(i.name),
              subtitle: Text(i.quantity > 1 ? '${i.code} · ×${i.quantity}' : i.code),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ItemDetailScreen(state: state, itemId: i.id!))),
            );
        final unplaced = items.where((i) => i.locationId == null).toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(room.name),
            actions: [
              IconButton(
                tooltip: 'Rename room',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => editRoom(context, state, room),
              ),
              IconButton(
                tooltip: 'Add storage location',
                icon: const Icon(Icons.create_new_folder_outlined),
                onPressed: () async {
                  final name = await askText(context, 'New storage location',
                      'e.g. Pantry, top shelf');
                  if (name != null) await state.addLocation(room, name);
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'room-fab',
            onPressed: () => snapItem(context, state, roomId: roomId),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Snap item'),
          ),
          body: ListView(children: [
            if (items.isEmpty && locs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Nothing here yet. Tap "Snap item" to photograph something, '
                  'or the folder icon to add a storage location like a closet or shelf.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final l in locs) ...[
              _header(context, '${l.name}  ·  ${l.code}'),
              ...items.where((i) => i.locationId == l.id).map(itemTile),
              if (!items.any((i) => i.locationId == l.id))
                const ListTile(dense: true, title: Text('No items yet')),
            ],
            if (unplaced.isNotEmpty) ...[
              if (locs.isNotEmpty) _header(context, 'Elsewhere in the room'),
              ...unplaced.map(itemTile),
            ],
            const SizedBox(height: 88),
          ]),
        );
      },
    );
  }

  Widget _header(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

Future<String?> askText(BuildContext context, String title, String hint) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
      ],
    ),
  );
  final t = c.text.trim();
  return ok == true && t.isNotEmpty ? t : null;
}

class ItemEditScreen extends StatefulWidget {
  const ItemEditScreen(
      {super.key, required this.state, this.item, this.newPhoto, this.roomId, this.locationId});
  final AppState state;
  final Item? item;
  final String? newPhoto;
  final int? roomId;
  final int? locationId;

  @override
  State<ItemEditScreen> createState() => _ItemEditScreenState();
}

class _ItemEditScreenState extends State<ItemEditScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _qty, _notes, _purchase, _price, _warranty;
  int? _roomId;
  int? _locationId;

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _name = TextEditingController(text: i?.name ?? '');
    _qty = TextEditingController(text: '${i?.quantity ?? 1}');
    _notes = TextEditingController(text: i?.notes ?? '');
    _purchase = TextEditingController(text: i?.purchaseDate ?? '');
    _price = TextEditingController(text: i?.price ?? '');
    _warranty = TextEditingController(text: i?.warrantyEnd ?? '');
    _roomId = i?.roomId ?? widget.roomId;
    _locationId = i?.locationId ?? widget.locationId;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = widget.state;
    final room = state.roomById(_roomId)!;
    final base = widget.item;
    final item = Item(
      id: base?.id,
      uid: base?.uid ?? newUid(),
      code: base?.code ?? await state.db.nextItemCode(room),
      name: _name.text.trim(),
      roomId: room.id!,
      locationId: _locationId,
      quantity: int.tryParse(_qty.text.trim()) ?? 1,
      notes: _notes.text.trim(),
      purchaseDate: _purchase.text.trim(),
      price: _price.text.trim(),
      warrantyEnd: _warranty.text.trim(),
    );
    final id = await state.db.saveItem(item);
    if (widget.newPhoto != null) await state.db.addPhoto('item', id, widget.newPhoto!);
    await state.load();
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final locs = state.locations.where((l) => l.roomId == _roomId).toList();
    if (_locationId != null && !locs.any((l) => l.id == _locationId)) _locationId = null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? 'New item' : 'Edit ${widget.item!.code}'),
        actions: [TextButton(onPressed: _save, child: const Text('Save')), const SizedBox(width: 8)],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.newPhoto != null)
            Center(child: photoThumb(widget.newPhoto, size: 200)),
          if (widget.newPhoto != null) const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'What is it?'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give it a name' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: _roomId,
            decoration: const InputDecoration(labelText: 'Room'),
            items: [
              for (final r in state.rooms)
                DropdownMenuItem(value: r.id, child: Text('${r.name} (${r.code})')),
            ],
            validator: (v) => v == null ? 'Pick a room' : null,
            onChanged: (v) => setState(() => _roomId = v),
          ),
          const SizedBox(height: 12),
          if (_roomId != null)
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  key: ValueKey('loc-$_roomId-${locs.length}'),
                  isExpanded: true,
                  initialValue: _locationId,
                  decoration: const InputDecoration(labelText: 'Storage location (optional)'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('None')),
                    for (final l in locs) DropdownMenuItem<int?>(value: l.id, child: Text(l.name)),
                  ],
                  onChanged: (v) => setState(() => _locationId = v),
                ),
              ),
              IconButton(
                tooltip: 'New location',
                icon: const Icon(Icons.add),
                onPressed: () async {
                  final name = await askText(context, 'New storage location', 'e.g. Hall closet');
                  if (name == null) return;
                  final id = await state.addLocation(state.roomById(_roomId)!, name);
                  setState(() => _locationId = id);
                },
              ),
            ]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _qty,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantity'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            minLines: 3,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Notes', hintText: 'Brand, model, size, where it came from...'),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _purchase, decoration: const InputDecoration(labelText: 'Purchase date')),
          const SizedBox(height: 12),
          TextFormField(controller: _price, decoration: const InputDecoration(labelText: 'Price')),
          const SizedBox(height: 12),
          TextFormField(controller: _warranty, decoration: const InputDecoration(labelText: 'Warranty ends')),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({super.key, required this.state, required this.itemId});
  final AppState state;
  final int itemId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final item = state.itemById(itemId);
        if (item == null) return const Scaffold();
        final room = state.roomById(item.roomId);
        final loc = state.locationById(item.locationId);
        final theme = Theme.of(context);
        Widget field(String label, String value) => value.isEmpty
            ? const SizedBox.shrink()
            : ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label, style: theme.textTheme.labelMedium),
                subtitle: SelectableText(value, style: theme.textTheme.bodyLarge),
              );
        return Scaffold(
          appBar: AppBar(
            title: Text(item.code),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<int>(
                    fullscreenDialog: true,
                    builder: (_) => ItemEditScreen(state: state, item: item))),
              ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            PhotoStrip(state: state, ownerType: 'item', ownerId: itemId),
            const SizedBox(height: 16),
            Text(item.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Chip(avatar: const Icon(Icons.tag, size: 18), label: Text(item.code)),
              if (room != null)
                Chip(avatar: const Icon(Icons.meeting_room_outlined, size: 18), label: Text(room.name)),
              if (loc != null)
                Chip(avatar: const Icon(Icons.shelves, size: 18), label: Text(loc.name)),
              if (item.quantity > 1) Chip(label: Text('Qty ${item.quantity}')),
            ]),
            const SizedBox(height: 8),
            field('Notes', item.notes),
            field('Purchase date', item.purchaseDate),
            field('Price', item.price),
            field('Warranty ends', item.warrantyEnd),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete item'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Delete ${item.name}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await state.deleteItem(itemId);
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
