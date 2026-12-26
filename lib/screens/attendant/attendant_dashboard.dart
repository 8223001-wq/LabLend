import 'package:flutter/material.dart';
import '../../demo/demo_data.dart';
import '../login_screen.dart';

typedef DemoRow = Map<String, dynamic>;

class AttendantDashboard extends StatefulWidget {
  final int attendantId;
  const AttendantDashboard({super.key, required this.attendantId});

  @override
  State<AttendantDashboard> createState() => _AttendantDashboardState();
}

class _AttendantDashboardState extends State<AttendantDashboard> {
  String tab = 'Inventory';
  DemoRow get person => DemoData.getAttendant(widget.attendantId);
  DemoRow get lab => DemoData.labs.firstWhere((l) => l['name'] == person['lab']);
  List<DemoRow> get items => DemoData.equipment.where((item) =>
  item['attendantId'] == widget.attendantId && item['labId'] == lab['id']).toList();

  List<DemoRow> get bookings {
    final ids = items.map((item) => item['id']).toSet();
    final rows = DemoData.loans.where((l) => ids.contains(l['equipmentId'])).toList();
    rows.sort((a, b) => (a['pickup'] as DateTime).compareTo(b['pickup']));
    return rows;
  }

  String hour(int h) => '${h.toString().padLeft(2, '0')}:00';

  Future<void> edit([DemoRow? item]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute<bool>(
      builder: (_) => _ItemForm(item: item, lab: lab, attendant: person),
    ));
    if (!mounted || saved != true) return;
    setState(() {});
    showNotice(context, item == null ? 'Equipment added.' : 'Changes saved.');
  }

  Future<void> changeStatus(DemoRow loan) async {
    final collecting = loan['status'] == 'Upcoming';
    final item = DemoData.getEquipment(loan['equipmentId']);
    final student = DemoData.getStudent(loan['studentId']);
    final action = collecting ? 'pickup' : 'return';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: ivory,
        title: Text('Simulate $action?'),
        content: Text("${student['name']} · ${item['name']}\n\n"
            "This changes the sample loan in My Loans. The demo lets you act at the scheduled time without waiting."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: berry),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text('Confirm $action'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    if (collecting) {
      final active = DemoData.loans.where((l) => l['status'] == 'Active');
      if (active.any((l) => l['studentId'] == loan['studentId'])) {
        showNotice(context, 'Return the student’s active loan first.');
        return;
      }
      int used = 0;
      int labUsed = 0;
      for (final l in active) {
        final units = l['quantity'] as int;
        if (l['equipmentId'] == item['id']) used += units;
        if (DemoData.getEquipment(l['equipmentId'])['labId'] == lab['id']) {
          labUsed += units;
        }
      }
      final wanted = loan['quantity'] as int;
      if (used + wanted > item['quantity'] || labUsed + wanted > lab['capacity']) {
        showNotice(context, 'Stock or lab capacity is already in use.');
        return;
      }
    }
    setState(() {
      tab = collecting ? 'Active' : 'Returned';
      loan['status'] = tab;
    });
    showNotice(context, 'Demo $action recorded.');
  }

  Widget inventoryCard(DemoRow item) {
    return Card(
      color: Colors.white,
      child: ListTile(
        title: Text(item['name']),
        subtitle: Text("Bay ${item['bay']} · ${item['quantity']} units total\n"
            "${hour(item['openingHour'])} – ${hour(item['closingHour'])}"),
        trailing: const Icon(Icons.edit_outlined, color: berry),
        onTap: () => edit(item),
      ),
    );
  }

  Widget loanCard(DemoRow loan) {
    final item = DemoData.getEquipment(loan['equipmentId']);
    final student = DemoData.getStudent(loan['studentId']);
    final start = loan['pickup'] as DateTime;
    final end = loan['return'] as DateTime;
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          Text("${student['name']} · ${student['studentId']}"),
          Text("Bay ${item['bay']} · Units: ${loan['quantity']}"),
          const SizedBox(height: 8),
          Text(MaterialLocalizations.of(context).formatMediumDate(start)),
          Text('${TimeOfDay.fromDateTime(start).format(context)} – ${TimeOfDay.fromDateTime(end).format(context)}'),
          if (tab != 'Returned') ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => changeStatus(loan),
              child: Text(tab == 'Upcoming' ? 'Simulate pickup' : 'Simulate return'),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = bookings.where((l) => l['status'] == tab);
    return LabPage(children: [
      const Row(children: [
        BackButton(color: plum),
        Expanded(child: Text('Attendant · Offline Demo',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      ]),
      Container(
        padding: const EdgeInsets.all(20),
        margin: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lab['name'], style: const TextStyle(
              fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text("${person['name']} · ${items.length} equipment types",
              style: const TextStyle(color: blush)),
        ]),
      ),
      Wrap(spacing: 8, children: [
        for (final label in ['Inventory', 'Upcoming', 'Active', 'Returned'])
          ChoiceChip(
            label: Text(label),
            selectedColor: blush,
            selected: tab == label,
            onSelected: (_) => setState(() => tab = label),
          ),
      ]),
      const SizedBox(height: 14),
      if (tab == 'Inventory') ...[
        FilledButton.icon(onPressed: () => edit(), icon: const Icon(Icons.add),
            label: const Text('Add equipment')),
        const SizedBox(height: 10),
        for (final item in items) inventoryCard(item),
      ] else ...[
        if (rows.isEmpty) const Text('No loans in this section.'),
        for (final loan in rows) loanCard(loan),
      ],
    ]);
  }
}

// Each demo item has one daily opening window, in whole hours.
class _ItemForm extends StatefulWidget {
  final DemoRow? item;
  final DemoRow lab;
  final DemoRow attendant;
  const _ItemForm({required this.item, required this.lab, required this.attendant});

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  final form = GlobalKey<FormState>();
  late final DemoRow draft;
  String error = '';

  @override
  void initState() {
    super.initState();
    draft = {
      'category': DemoData.categories.first,
      'quantity': 1, 'openingHour': 8, 'closingHour': 16,
      ...?widget.item,
    };
  }

  // A new peak is only possible when another reservation starts.
  String? conflict(int stock, int opens, int closes) {
    final held = DemoData.loans.where((l) =>
    l['equipmentId'] == draft['id'] &&
        (l['status'] == 'Upcoming' || l['status'] == 'Active')).toList();
    for (final loan in held) {
      final start = loan['pickup'] as DateTime;
      final end = loan['return'] as DateTime;
      final first = DateTime(start.year, start.month, start.day, opens);
      final last = DateTime(start.year, start.month, start.day, closes);
      if (start.isBefore(first) || end.isAfter(last)) {
        return "These hours exclude loan #${loan['id']}. Keep its full time window.";
      }
      int needed = 0;
      for (final other in held) {
        if (!start.isBefore(other['pickup']) && start.isBefore(other['return'])) {
          needed += other['quantity'] as int;
        }
      }
      if (stock < needed) return 'Existing loans require at least $needed units.';
    }
    return null;
  }

  void save() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final opens = draft['openingHour'] as int;
    final closes = draft['closingHour'] as int;
    final stock = draft['quantity'] as int;
    if (opens >= closes) {
      setState(() => error = 'Closing hour must be after opening hour.');
      return;
    }
    final problem = conflict(stock, opens, closes);
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    if (widget.item == null) {
      final bay = draft['bay'].toString().toUpperCase();
      if (DemoData.equipment.any((e) => e['labId'] == widget.lab['id'] &&
          e['bay'].toString().toUpperCase() == bay)) {
        setState(() => error = 'Choose a free bay in this lab.');
        return;
      }
      int id = 1;
      while (DemoData.equipment.any((e) => e['id'] == id)) {
        id++;
      }
      draft.addAll({'id': id, 'bay': bay, 'labId': widget.lab['id'],
        'attendantId': widget.attendant['id']});
      DemoData.equipment.add(draft);
    } else {
      widget.item!.addAll(draft);
    }
    Navigator.pop(context, true);
  }

  Widget field(String key, String label, {int? min, int? max}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        initialValue: draft[key]?.toString() ?? '',
        keyboardType: min == null ? TextInputType.text : TextInputType.number,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (text.isEmpty) return 'Required';
          if (min != null) {
            final number = int.tryParse(text);
            if (number == null || number < min || (max != null && number > max)) {
              return 'Enter a whole number in range.';
            }
          }
          return null;
        },
        onSaved: (value) {
          final text = value!.trim();
          draft[key] = min == null ? text : int.parse(text);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LabPage(children: [
      Row(children: [
        const BackButton(),
        Expanded(child: Text(widget.item?['name'] ?? 'New equipment',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
      ]),
      Text(widget.lab['name'], style: const TextStyle(color: berry)),
      const SizedBox(height: 20),
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.item == null) ...[
          field('name', 'Equipment name'),
          DropdownButtonFormField<String>(
            initialValue: draft['category'],
            decoration: const InputDecoration(labelText: 'Category'),
            items: [for (final c in DemoData.categories) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (value) => draft['category'] = value,
          ),
          const SizedBox(height: 16),
          field('bay', 'Bay code'),
          field('description', 'Description'),
          field('specifications', 'Specifications'),
        ],
        field('quantity', 'Total units (0 or more)', min: 0),
        field('openingHour', 'Opening hour (0–23)', min: 0, max: 23),
        field('closingHour', 'Closing hour (1–24)', min: 1, max: 24),
        if (error.isNotEmpty) Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(error, style: const TextStyle(color: Color(0xFF982638))),
        ),
        FilledButton(onPressed: save, child: const Text('Save equipment')),
      ])),
    ]);
  }
}

