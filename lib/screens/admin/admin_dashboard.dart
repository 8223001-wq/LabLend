import 'package:flutter/material.dart';
import '../../demo/demo_data.dart';
import '../login_screen.dart';

typedef _Record = Map<String, dynamic>;

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String page = 'Overview';
  String status = 'All';
  String search = '';
  int? labId;
  DateTimeRange? dates;
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  String labName(_Record item) =>
      DemoData.labs.firstWhere((lab) => lab['id'] == item['labId'])['name'];

  String hours(_Record item) {
    String hour(int value) => '${value.toString().padLeft(2, '0')}:00';
    return '${hour(item['openingHour'])} – ${hour(item['closingHour'])}';
  }

  List<_Record> get results {
    final rows = DemoData.loans.where((loan) {
      final item = DemoData.getEquipment(loan['equipmentId']);
      final student = DemoData.getStudent(loan['studentId']);
      if (labId != null && item['labId'] != labId) return false;
      if (status != 'All' && loan['status'] != status) return false;
      final range = dates;
      if (range != null) {
        final day = DateUtils.dateOnly(loan['pickup']);
        if (day.isBefore(range.start) || day.isAfter(range.end)) return false;
      }
      final fields = [student['name'], student['studentId'], item['name'], item['bay']];
      return fields.join(' ').toLowerCase().contains(search);
    }).toList();
    rows.sort((a, b) => (b['pickup'] as DateTime).compareTo(a['pickup']));
    return rows;
  }

  Future<void> chooseDates() async {
    final years = [DateTime.now().year, for (final row in DemoData.loans)
      (row['pickup'] as DateTime).year]..sort();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(years.first),
      lastDate: DateTime(years.last, 12, 31),
      initialDateRange: dates,
      helpText: 'Select pickup dates',
    );
    if (mounted && range != null) setState(() => dates = range);
  }

  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(title, style: const TextStyle(
      fontSize: 19, fontWeight: FontWeight.bold, color: plum,
    )),
  );

  Widget entry(IconData icon, String title, String detail) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: blush),
    ),
    child: ListTile(
      leading: Icon(icon, color: berry),
      title: Text(title, style: const TextStyle(color: plum, fontWeight: FontWeight.bold)),
      subtitle: Text(detail, style: const TextStyle(color: muted, height: 1.5)),
    ),
  );

  Widget choices(List<String> labels, String current, ValueChanged<String> select) {
    return Wrap(spacing: 8, children: [
      for (final label in labels)
        ChoiceChip(
          label: Text(label),
          selected: current == label,
          selectedColor: blush,
          onSelected: (_) => setState(() => select(label)),
        ),
    ]);
  }

  Widget chart(String title, List<_Record> rows, String key) {
    final counts = <int, int>{};
    for (final row in rows) {
      final int id = row[key];
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final ranked = counts.keys.toList()..sort((a, b) {
      final order = counts[b]!.compareTo(counts[a]!);
      return order == 0 ? a.compareTo(b) : order;
    });
    String label(int id) {
      if (key == 'studentId') return DemoData.getStudent(id)['name'];
      final item = DemoData.getEquipment(id);
      return "${item['name']} · ${item['bay']}";
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading(title),
      for (final id in ranked.take(5)) ...[
        Row(children: [
          Expanded(child: Text(label(id))),
          Text('${counts[id]}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: counts[id]! / counts[ranked.first]!,
          color: berry, backgroundColor: blush, minHeight: 8,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 14),
      ],
    ]);
  }

  List<Widget> overview() {
    final units = DemoData.equipment.fold<int>(
      0, (sum, item) => sum + (item['quantity'] as int),
    );
    int count(String state) =>
        DemoData.loans.where((row) => row['status'] == state).length;
    return [
      heading('Across all labs'),
      entry(Icons.inventory_2_outlined, '${DemoData.equipment.length} equipment types',
          '$units total units across ${DemoData.labs.length} labs'),
      entry(Icons.people_outline, '${DemoData.students.length} students',
          '${DemoData.attendants.length} lab attendants'),
      entry(Icons.event_note, '${DemoData.loans.length} loan records',
          "${count('Upcoming')} upcoming · ${count('Active')} active · ${count('Returned')} returned"),
      heading('Borrowing activity'),
      const Text('Counts include active and returned loans. Upcoming reservations are excluded.',
          style: TextStyle(color: muted)),
      ...activity(),
    ];
  }

  List<Widget> activity() {
    final borrowed = DemoData.loans.where((loan) =>
    loan['status'] == 'Active' || loan['status'] == 'Returned').toList();
    if (borrowed.isEmpty) return [heading('No pickups yet')];
    return [
      chart('Most borrowed equipment', borrowed, 'equipmentId'),
      chart('Top borrowers', borrowed, 'studentId'),
    ];
  }

  List<Widget> inventory() {
    final widgets = <Widget>[];
    for (final lab in DemoData.labs) {
      final items = DemoData.equipment.where((item) => item['labId'] == lab['id']);
      widgets.add(heading(lab['name']));
      widgets.add(Text("Capacity: ${lab['capacity']} simultaneous units\n"
          "${items.length} equipment types", style: const TextStyle(color: muted)));
      widgets.add(const SizedBox(height: 10));
      for (final item in items) {
        final person = DemoData.getAttendant(item['attendantId']);
        widgets.add(entry(Icons.inventory_2_outlined, item['name'],
            "${item['category']} · Bay ${item['bay']}\n"
                "${item['quantity']} units total · ${hours(item)}\n${person['name']}"));
      }
    }
    return widgets;
  }

  List<Widget> people() => [
    heading('Lab attendants'),
    for (final person in DemoData.attendants)
      entry(Icons.badge_outlined, person['name'], person['lab']),
    heading('Students'),
    for (final student in DemoData.students)
      entry(Icons.school_outlined, student['name'], "Student ID: ${student['studentId']}"),
  ];

  Widget loanCard(_Record loan) {
    final item = DemoData.getEquipment(loan['equipmentId']);
    final student = DemoData.getStudent(loan['studentId']);
    final date = MaterialLocalizations.of(context).formatMediumDate;
    String time(DateTime moment) => TimeOfDay.fromDateTime(moment).format(context);
    return entry(Icons.event_note, "${item['name']} · ${loan['status']}",
        "${student['name']} · ${student['studentId']}\n"
            "${labName(item)} · ${item['bay']}\n"
            "${date(loan['pickup'])} · Units: ${loan['quantity']}\n"
            "${time(loan['pickup'])} – ${time(loan['return'])}");
  }

  List<Widget> history() {
    final rows = results;
    final date = MaterialLocalizations.of(context).formatShortDate;
    final range = dates;
    return [
      heading('Loan history'),
      TextField(
        controller: query,
        onChanged: (text) => setState(() => search = text.trim().toLowerCase()),
        decoration: const InputDecoration(
          labelText: 'Student, ID, equipment or bay',
          prefixIcon: Icon(Icons.search), border: OutlineInputBorder(),
        ),
      ),
      DropdownButton<int>(
        isExpanded: true,
        value: labId,
        hint: const Text('All labs'),
        items: [
          const DropdownMenuItem<int>(value: null, child: Text('All labs')),
          for (final lab in DemoData.labs)
            DropdownMenuItem<int>(value: lab['id'], child: Text(lab['name'])),
        ],
        onChanged: (id) => setState(() => labId = id),
      ),
      choices(['All', 'Upcoming', 'Active', 'Returned'], status, (s) => status = s),
      OutlinedButton.icon(
        onPressed: chooseDates,
        icon: const Icon(Icons.date_range),
        label: Text(range == null ? 'All pickup dates' :
        '${date(range.start)} – ${date(range.end)}'),
      ),
      TextButton(onPressed: () {
        query.clear();
        setState(() {
          labId = null;
          dates = null;
          search = '';
          status = 'All';
        });
      }, child: const Text('Clear filters')),
      heading(rows.isEmpty ? 'No matching loans' : 'Loan records (${rows.length})'),
      for (final row in rows) loanCard(row),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LabPage(children: [
      const Row(children: [
        BackButton(color: plum),
        Expanded(child: Text('Admin · Offline Demo', style: TextStyle(
          color: plum, fontSize: 18, fontWeight: FontWeight.bold,
        ))),
      ]),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Administrator', style: TextStyle(color: blush)),
          const SizedBox(height: 6),
          Text(DemoData.admin['name'], style: const TextStyle(
            color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold,
          )),
        ]),
      ),
      choices(['Overview', 'Inventory', 'People', 'Loans'], page, (s) => page = s),
      if (page == 'Overview') ...overview(),
      if (page == 'Inventory') ...inventory(),
      if (page == 'People') ...people(),
      if (page == 'Loans') ...history(),
    ]);
  }
}

