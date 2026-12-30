part of 'session.dart';

Future<Map<String,dynamic>> bookingRequest(String action, Map<String,String> fields) async {
  final token = await vault.read(key: 'session');
  if (token == null) { throw StateError('Please sign in again.'); }
  return api(action, {...fields, 'token': token});
}

String bookingError(Object e) => e is StateError ? e.message :
    'Connection interrupted. Check My loans before trying again.';

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  DateTime day = DateUtils.addDaysToDate(DateTime.now(), 1);
  TimeOfDay pickup = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay due = const TimeOfDay(hour: 10, minute: 0);
  String query = '';
  String? error;
  bool busy = false;
  List<Map<String,dynamic>> items = [];
  Map<String,dynamic> free = {};

  String get date => day.toIso8601String().split('T').first;
  String clock(TimeOfDay time) =>
      "${time.hour.toString().padLeft(2,'0')}:${time.minute.toString().padLeft(2,'0')}";
  Map<String,String> get times => {
    'start':'$date ${clock(pickup)}', 'end':'$date ${clock(due)}',
  };

  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> choose(String field) async {
    if (field == 'Date') {
      final now = DateTime.now();
      final result = await showDatePicker(context: context, initialDate: day.isBefore(DateUtils.dateOnly(now)) ? now : day,
          firstDate: DateUtils.dateOnly(now), lastDate: DateTime(now.year+5));
      if (!mounted || result == null) { return; }
      day = result;
    } else {
      final result = await showTimePicker(context: context,
          initialTime: field == 'Pickup' ? pickup : due);
      if (!mounted || result == null) { return; }
      if (field == 'Pickup') { pickup = result; } else { due = result; }
    }
    setState(() { free = {}; error = null; });
  }

  Future<void> check() async {
    setState(() { busy = true; error = null; free = {}; });
    try {
      items = await loadInventory();
      if (!mounted) { return; }
      final response = await bookingRequest('availability', times);
      free = response['free'] as Map<String,dynamic>;
    } catch (e) {
      error = bookingError(e);
    } finally {
      if (mounted) { setState(() => busy = false); }
    }
  }

  Future<void> reserve(Map<String,dynamic> item, int max) async {
    int count = 1;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: Text(item['name']),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("${item['lab']} · ${item['bay']}\n$date · Beirut time\n${clock(pickup)} – ${clock(due)}"),
          const SizedBox(height: 12),
          const Text('Quantity'),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: count > 1 ? () => update(() => count--) : null,
              icon: const Icon(Icons.remove), tooltip: 'Decrease'),
            Text('$count'),
            IconButton(onPressed: count < max ? () => update(() => count++) : null,
              icon: const Icon(Icons.add), tooltip: 'Increase'),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Confirm reservation')),
        ],
      )));
    if (!mounted || confirmed != true) { return; }
    setState(() => busy = true);
    try {
      final result = await bookingRequest('reserve', {...times,
        'id':item['id'].toString(), 'quantity':count.toString()});
      if (mounted) { Navigator.pop(context,result['message'] as String); }
    } catch (e) {
      if (!mounted) { return; }
      setState(() { busy = false; free = {}; error = bookingError(e); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error!)));
    }
  }

  Widget picker(String label, String value) => OutlinedButton(
    onPressed: busy ? null : () => choose(label), child: Text('$label  $value'));

  Widget equipment(Map<String,dynamic> item) {
    final n = free[item['id'].toString()] as int?;
    final status = n == null ? 'Check availability' : n < 0 ? 'Closed' : '$n available';
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    return Card(child: ExpansionTile(
      key: ValueKey(item['id']),
      title: Text(item['name']),
      subtitle: Text("${item['lab']} · ${item['bay']}\n$status · ${item['stock']} total"),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      childrenPadding: const EdgeInsets.fromLTRB(16,0,16,16),
      children: [
        if (n != null && n > 0) FilledButton.icon(
          onPressed: busy ? null : () => reserve(item,n),
          icon: const Icon(Icons.event_available), label: const Text('Reserve')),
        Text(item['category']),
        Text(item['description'] ?? ''),
        Text(item['specifications'] ?? ''),
        const Divider(),
        for (final w in item['windows'] as List)
          Text("${days[int.parse(w['weekday_iso'].toString())-1]}   ${w['opens'].substring(0,5)} – ${w['closes'].substring(0,5)}"),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((item) => ['name','lab','category','bay']
      .any((key) => item[key].toString().toLowerCase().contains(query)));
    return Scaffold(
      appBar: AppBar(title: const Text('Reserve equipment')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16),children: [
        const Text('Choose pickup and return on the same day, in Beirut time.'),
        Wrap(spacing: 8, children: [
          picker('Date',date), picker('Pickup',clock(pickup)), picker('Return',clock(due)),
        ]),
        FilledButton(onPressed: busy ? null : check, child: const Text('Check availability')),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!,style: TextStyle(color: Theme.of(context).colorScheme.error)),
        TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search),
          labelText: 'Equipment, category, lab or bay'),
          onChanged: (s) => setState(() => query = s.trim().toLowerCase())),
        const SizedBox(height: 12),
        if (visible.isEmpty && !busy && error == null) const Text('No matching equipment.'),
        for (final item in visible) equipment(item),
      ])),
    );
  }
}
