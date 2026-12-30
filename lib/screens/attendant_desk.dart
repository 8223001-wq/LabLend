part of 'session.dart';

class AttendantDesk extends StatefulWidget {
  final Map<String,dynamic> data;
  final Future<void> Function() refresh;
  final Future<void> Function() logout;
  const AttendantDesk({super.key, required this.data, required this.refresh, required this.logout});
  @override
  State<AttendantDesk> createState() => _AttendantDeskState();
}

class _AttendantDeskState extends State<AttendantDesk> {
  static const plum = Color(0xff43243f);
  static const berry = Color(0xff803e63);
  static const red = Color(0xffad2337);
  static const labels = ['Today','Upcoming','Active','Returns','Overdue','Missed'];
  int section = 0;
  int filter = 0;
  bool busy = false;
  String search = '';

  Future<void> change(String action, Map<String,dynamic> row) async {
    final stock = action == 'stock';
    final title = stock ? 'Update total stock' : 'Confirm $action';
    String value = row['stock']?.toString() ?? '';
    final accepted = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, redraw) {
        final n = int.tryParse(value);
        final valid = !stock || (n != null && n >= 0 && n <= 2147483647 && value != row['stock'].toString());
        return AlertDialog(title: Text(title), scrollable: true,
          content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("${row['name']} · ${row['bay']}"),
            if (stock) ...[
              const SizedBox(height: 16),
              TextFormField(initialValue: value, autofocus: true, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Total units including loans',border: OutlineInputBorder()),
                onChanged: (s) => redraw(() => value = s.trim())),
            ] else ...[
              Text("${row['student']} · ID ${row['student_id']}"),
              Text("Quantity: ${row['quantity']}"),
              const SizedBox(height: 12),
              Text(action == 'pickup' ? 'Confirm only after handing over all units.' :
                'Confirm only after receiving all units back.'),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: valid ? () => Navigator.pop(ctx,true) : null,
                child: Text(stock ? 'Save stock' : 'Confirm')),
          ]);
      }));
    if (!mounted || accepted != true) { return; }
    setState(() => busy = true);
    String message;
    try {
      final result = await bookingRequest(action, {
        'id':row['id'].toString(),
        if (stock) 'stock':int.parse(value).toString(),
        if (stock) 'previous':row['stock'].toString(),
      });
      message = result['message'] as String;
    } catch (e) {
      message = e is StateError ? e.message : 'Connection interrupted. Check the latest status before retrying.';
    }
    if (!mounted) { return; }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    await widget.refresh();
    if (mounted) { setState(() => busy = false); }
  }

  Future<void> editInventory([Map<String,dynamic>? row]) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _InventoryEditor(data: widget.data, row: row)));
    if (!mounted || saved != true) { return; }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Inventory saved.')));
    await widget.refresh();
  }

  bool matches(Map<String,dynamic> r, int i) {
    final active = r['status'] == 'Active';
    final pastDue = r['late'] == true;
    return switch(i) {
      0 => !active && !pastDue && r['today'] == true,
      1 => !active && !pastDue,
      2 => active,
      3 => active && !pastDue,
      4 => active && pastDue,
      _ => !active && pastDue,
    };
  }

  Widget loan(Map<String,dynamic> r) {
    final active = r['status'] == 'Active';
    final pastDue = r['late'] == true;
    final ready = r['ready'] == true;
    final status = active ? (pastDue ? 'Overdue' : 'On loan') :
        (pastDue ? 'Missed pickup' : ready ? 'Ready for pickup' : 'Scheduled');
    return Card(color: Colors.white, margin: const EdgeInsets.only(bottom: 12),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(status,style: TextStyle(color: pastDue ? red : berry,fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text("${r['name']} × ${r['quantity']}",style: Theme.of(context).textTheme.titleLarge),
          Text("${r['lab']} · ${r['bay']}"),
          const Divider(),
          Text("${r['student']} · ID ${r['student_id']}"),
          Text("Pickup  ${r['local_start']}"),
          Text("Return  ${r['local_end']}",style: TextStyle(color: active && pastDue ? red : plum)),
          if (active || ready) ...[
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: busy ? null : () => change(active ? 'return' : 'pickup',r),
              icon: Icon(active ? Icons.assignment_return_outlined : Icons.check_circle_outline),
              label: Text(active ? 'Confirm return' : 'Confirm pickup')),
          ] else if (!pastDue) const Text('Refresh at pickup time to enable confirmation.'),
        ])));
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final labs = (data['labs'] as List).join(' · ');
    final rows = List<Map<String,dynamic>>.from(data['loans']);
    final stock = List<Map<String,dynamic>>.from(data['stock']);
    final counts = List.generate(labels.length,(i) => rows.where((r) => matches(r,i)).length);
    final chosen = filter == 0 && counts[0] == 0 && counts[1] > 0 && !picked ? 1 : filter;
    final inventory = section == 1;
    final list = (inventory ? stock : rows.where((r) => matches(r,chosen))).where((r) =>
      ['name','lab','bay','student','student_id'].any((k) => (r[k] ?? '').toString().toLowerCase().contains(search)));
    return Scaffold(backgroundColor: const Color(0xfffbf8f5),
      appBar: AppBar(title: const Text('Lab attendant',style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(onPressed: busy ? null : widget.refresh,icon: const Icon(Icons.refresh),tooltip: 'Refresh'),
          IconButton(onPressed: busy ? null : widget.logout,icon: const Icon(Icons.logout),tooltip: 'Sign out'),
        ]),
      bottomNavigationBar: NavigationBar(selectedIndex: section, onDestinationSelected: (i) {
        if (!busy) { setState(() { section = i; search = ''; }); }
      },destinations: const [
        NavigationDestination(icon: Icon(Icons.assignment_outlined),label: 'Loan desk'),
        NavigationDestination(icon: Icon(Icons.inventory_2_outlined),label: 'Inventory'),
      ]),
      body: SafeArea(child: RefreshIndicator(onRefresh: () async {
        if (!busy) { await widget.refresh(); }
      },child: ListView(physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),children: [
          Container(padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: plum,borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
              Text(data['name'],style: const TextStyle(color: Colors.white70)),
              Text(labs.isEmpty ? 'No lab assigned' : labs,
                style: const TextStyle(color: Colors.white,fontWeight: FontWeight.bold,fontSize: 23)),
              const SizedBox(height: 14),
              Text("${data['today']}  ·  Beirut time",style: const TextStyle(color: Colors.white70)),
              Text('${counts[0]} pickups today  ·  ${counts[4]} overdue',style: const TextStyle(color: Colors.white)),
            ])),
          if (busy) const LinearProgressIndicator(),
          const SizedBox(height: 18),
          Text(inventory ? 'Manage inventory' : 'Reservations and returns',style: Theme.of(context).textTheme.titleLarge),
          if (!inventory) ...[
            Wrap(spacing: 6,children: [
              for (int i=0;i<labels.length;i++) ChoiceChip(
                label: Text('${labels[i]}  ${counts[i]}',style: TextStyle(color: i==4 ? red : plum)),
                selected: chosen == i,showCheckmark: false,
                onSelected: (_) => setState(() { filter=i; picked=true; })),
            ]),
            Text(const ['Today’s pickups','All upcoming pickups','All active loans',
              'Pending returns within time','Overdue returns','Reservations past their pickup window'][chosen]),
          ] else ...[
            const Text('Total stock includes units currently on loan.'),
            if (data['bays'] is List)
              FilledButton.icon(onPressed: busy ? null : () => editInventory(),
                icon: const Icon(Icons.add), label: const Text('Add equipment')),
          ],
          const SizedBox(height: 12),
          TextField(key: ValueKey(section),onChanged: (v) => setState(() => search = v.toLowerCase().trim()),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search),border: const OutlineInputBorder(),
              hintText: inventory ? 'Equipment or bay' : 'Student, ID or equipment')),
          const SizedBox(height: 14),
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(20),child: Center(
            child: Text(inventory ? 'No matching equipment.' : 'No matching loans.'))),
          for (final r in list)
            if (!inventory) loan(r) else Card(color: Colors.white,child: ListTile(
              title: Text(r['name']),subtitle: Text("${r['lab']} · ${r['bay']}\nTotal units: ${r['stock']}\nTap for borrowing hours"),
              onTap: busy || r['hours'] == null ? null : () => editInventory(r),
              trailing: IconButton(icon: const Icon(Icons.edit_outlined),tooltip: 'Edit total stock',
                onPressed: busy ? null : () => change('stock',r)))),
        ]))));
  }

  bool picked = false;
}
