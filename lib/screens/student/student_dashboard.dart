import 'package:flutter/material.dart';
import '../../demo/demo_data.dart';
import '../login_screen.dart';

typedef RecordMap = Map<String, dynamic>;

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key, required this.studentId});
  final int studentId;

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  DateTime day = DemoData.getDate(1, 0);
  TimeOfDay pickup = const TimeOfDay(hour: 11, minute: 0);
  TimeOfDay due = const TimeOfDay(hour: 12, minute: 0);
  String category = 'All categories';
  String labName = 'All labs';
  String search = '';
  bool myLoans = false;

  DateTime at(TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  DateTime get start => at(pickup);
  DateTime get end => at(due);
  List<RecordMap> get loans => DemoData.getStudentLoans(widget.studentId);

  String date(DateTime value) =>
      MaterialLocalizations.of(context).formatMediumDate(value);

  String time(DateTime value) => TimeOfDay.fromDateTime(value).format(context);

  // A loan ending at 11 allows another pickup at exactly 11.
  bool overlaps(RecordMap loan) {
    return loan['status'] != 'Returned' &&
        loan['status'] != 'Cancelled' &&
        start.isBefore(loan['return']) &&
        end.isAfter(loan['pickup']);
  }

  String? windowProblem() {
    if (!end.isAfter(start)) return 'Choose a return time after pickup.';
    if (!start.isAfter(DateTime.now())) return 'Choose a future pickup.';
    if (loans.any(overlaps)) return 'You already have a loan during this time. Check My Loans.';
    return null;
  }

  // Count concurrent units at pickup and at each later reservation start.
  // Two separate bookings inside a longer window may use the same unit.
  int peakUnits(Iterable<RecordMap> bookings) {
    final times = <DateTime>[start];
    for (final loan in bookings) {
      final from = loan['pickup'] as DateTime;
      if (from.isAfter(start)) times.add(from);
    }
    int peak = 0;
    for (final t in times) {
      int count = 0;
      for (final loan in bookings) {
        if (!t.isBefore(loan['pickup']) && t.isBefore(loan['return'])) {
          count += loan['quantity'] as int;
        }
      }
      if (count > peak) peak = count;
    }
    return peak;
  }

  int available(RecordMap item) {
    if (start.isBefore(dayAt(item['openingHour'])) ||
        end.isAfter(dayAt(item['closingHour']))) {
      return 0;
    }

    final lab = DemoData.getLab(item['labId']);
    final busy = DemoData.loans.where(overlaps).toList();
    final sameItem = busy.where((l) => l['equipmentId'] == item['id']);
    final sameLab = busy.where((l) =>
    DemoData.getEquipment(l['equipmentId'])['labId'] == item['labId']);
    final stock = (item['quantity'] as int) - peakUnits(sameItem);
    final space = (lab['capacity'] as int) - peakUnits(sameLab);
    return stock < space ? stock : space;
  }

  DateTime dayAt(int hour) => DateTime(day.year, day.month, day.day, hour);

  bool matches(RecordMap item) {
    final lab = DemoData.getLab(item['labId']);
    final text = "${item['name']} ${item['specifications']} ${item['bay']}";
    return (category == 'All categories' || category == item['category']) &&
        (labName == 'All labs' || labName == lab['name']) &&
        text.toLowerCase().contains(search) && available(item) > 0;
  }

  Future<void> chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final result = await showDatePicker(
      context: context,
      initialDate: day.isBefore(today) ? today : day,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (mounted && result != null) setState(() => day = result);
  }

  Future<void> chooseTime(bool isPickup) async {
    final result = await showTimePicker(
      context: context,
      initialTime: isPickup ? pickup : due,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (isPickup) {
        pickup = result;
      } else {
        due = result;
      }
    });
  }

  Future<void> details(RecordMap item) async {
    final lab = DemoData.getLab(item['labId']);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: ivory,
        scrollable: true,
        title: Text(item['name']),
        content: Text(
          "${item['description']}\n\n${item['specifications']}\n\n"
              "${lab['name']} · Bay ${item['bay']}\n"
              "Open ${time(dayAt(item['openingHour']))} – ${time(dayAt(item['closingHour']))}\n"
              "${available(item)} units available\n\n"
              "${date(day)}\n${time(start)} – ${time(end)}\n\n"
              "Reserve one unit in the offline demo?",
          style: const TextStyle(height: 1.45, color: plum),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: berry),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Reserve 1 unit'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final problem = windowProblem();
    if (problem != null || available(item) < 1) {
      setState(() {});
      showNotice(context, problem ?? 'No units left for this time.');
      return;
    }
    int nextId = 1;
    for (final loan in DemoData.loans) {
      final id = loan['id'] as int;
      if (id >= nextId) nextId = id + 1;
    }
    DemoData.loans.add({
      'id': nextId, 'studentId': widget.studentId,
      'equipmentId': item['id'], 'quantity': 1,
      'pickup': start, 'return': end, 'status': 'Upcoming',
    });
    setState(() => myLoans = true);
    showNotice(context, 'Demo reservation added to My Loans.');
  }

  Widget filter(String value, List<String> options, ValueChanged<String> change) {
    return DropdownButton<String>(
      isExpanded: true,
      value: value,
      items: [
        for (final option in options)
          DropdownMenuItem(value: option, child: Text(option)),
      ],
      onChanged: (choice) {
        if (choice != null) setState(() => change(choice));
      },
    );
  }

  List<Widget> catalog() {
    final problem = windowProblem();
    final results = problem == null
        ? DemoData.equipment.where(matches).toList()
        : <RecordMap>[];
    return [
      TextField(
        onChanged: (value) => setState(() => search = value.trim().toLowerCase()),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search), hintText: 'Equipment, specs or bay',
          filled: true, fillColor: Colors.white, border: OutlineInputBorder(),
        ),
      ),
      filter(category, ['All categories', ...DemoData.categories], (v) => category = v),
      filter(labName, ['All labs', for (final lab in DemoData.labs) lab['name'] as String],
              (v) => labName = v),
      OutlinedButton.icon(
        onPressed: chooseDate, icon: const Icon(Icons.calendar_month),
        label: Text(date(day)),
      ),
      Wrap(alignment: WrapAlignment.spaceBetween, children: [
        TextButton(onPressed: () => chooseTime(true), child: Text('Pickup · ${time(start)}')),
        TextButton(onPressed: () => chooseTime(false), child: Text('Return · ${time(end)}')),
      ]),
      const SizedBox(height: 10),
      Text(problem ?? (results.isEmpty ? 'No matches. Try another time or filter.'
          : '${results.length} equipment types available'),
          style: const TextStyle(color: plum, fontWeight: FontWeight.bold)),
      for (final item in results)
        Card(
          color: Colors.white,
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            title: Text(item['name']),
            subtitle: Text("${DemoData.getLab(item['labId'])['name']} · ${item['bay']}\n"
                "${available(item)} available"),
            trailing: const Icon(Icons.chevron_right, color: berry),
            onTap: () => details(item),
          ),
        ),
    ];
  }

  List<Widget> history() {
    final records = loans..sort((a, b) =>
        (b['pickup'] as DateTime).compareTo(a['pickup']));
    return [
      if (records.isEmpty) const Text('No loans yet.'),
      for (final loan in records)
        Card(
          color: Colors.white,
          child: ListTile(
            title: Text(DemoData.getEquipment(loan['equipmentId'])['name']),
            subtitle: Text("${loan['status']} · ${date(loan['pickup'])}\n"
                "${time(loan['pickup'])} – ${time(loan['return'])}"),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final name = DemoData.getStudent(widget.studentId)['name'] as String;
    return LabPage(children: [
      const Row(children: [
        BackButton(color: plum),
        Expanded(child: Text('Student · Offline Demo', style: TextStyle(
            color: plum, fontSize: 18, fontWeight: FontWeight.bold))),
      ]),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("Welcome, ${name.split(' ').first}", style: const TextStyle(
              color: Colors.white, fontSize: 25, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Sample loans reset when the app restarts.',
              style: TextStyle(color: blush)),
        ]),
      ),
      Wrap(spacing: 10, children: [
        ChoiceChip(label: const Text('Equipment'), selected: !myLoans,
            onSelected: (_) => setState(() => myLoans = false)),
        ChoiceChip(label: Text('My Loans (${loans.length})'), selected: myLoans,
            onSelected: (_) => setState(() {
              myLoans = true;
              search = '';
            })),
      ]),
      const SizedBox(height: 14),
      if (myLoans) ...history() else ...catalog(),
    ]);
  }
}

