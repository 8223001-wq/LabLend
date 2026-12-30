part of 'session.dart';

class _InventoryEditor extends StatefulWidget {
  const _InventoryEditor({required this.data, this.row});
  final Map<String,dynamic> data;
  final Map<String,dynamic>? row;
  @override
  State<_InventoryEditor> createState() => _InventoryEditorState();
}

class _InventoryEditorState extends State<_InventoryEditor> {
  static const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  late final List<String> hours;
  final selected = <int>{1,2,3,4,5};
  String name = '', spec = '', units = '', error = '';
  String? bay, category;
  bool saving = false;
  TimeOfDay start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay end = const TimeOfDay(hour: 16, minute: 0);

  @override
  void initState() {
    super.initState();
    hours = List<String>.from(widget.row?['hours'] ?? []);
  }

  String clock(TimeOfDay t) => "${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}";

  Future<void> pick(bool opening) async {
    final t = await showTimePicker(context: context, initialTime: opening ? start : end);
    if (!mounted || t == null) { return; }
    setState(() { if (opening) { start = t; } else { end = t; } });
  }

  void addHours() {
    final a = clock(start), b = clock(end);
    setState(() {
      if (selected.isEmpty || a.compareTo(b) >= 0) {
        error = 'Select days and a closing time after opening.'; return;
      }
      for (final h in hours) {
        if (selected.contains(int.parse(h[0])) && a.compareTo(h.substring(8)) < 0 &&
            b.compareTo(h.substring(2,7)) > 0) {
          error = 'Overlapping hours. Remove the old window first.'; return;
        }
      }
      hours.addAll(selected.map((d) => '$d $a-$b'));
      hours.sort();
      error = '';
    });
  }

  Future<void> save() async {
    final row = widget.row;
    if (hours.isEmpty || (row == null && (bay == null || category == null ||
        name.trim().isEmpty || spec.trim().isEmpty || (int.tryParse(units) ?? 0) < 1))) {
      setState(() => error = 'Complete the fields and add at least one time window.');
      return;
    }
    setState(() { saving = true; error = ''; });
    try {
      await bookingRequest(row == null ? 'add_item' : 'hours', {
        'id': row == null ? bay! : row['id'].toString(),
        'hours': hours.join(','),
        if (row == null) ...{'name':name.trim(),'spec':spec.trim(),'stock':units,'category':category!}
        else 'previous':(row['hours'] as List).join(','),
      });
      if (mounted) { Navigator.pop(context,true); }
    } catch (e) {
      if (mounted) {
        setState(() { saving = false; error = e is StateError ? e.message : 'Check your connection and refresh inventory.'; });
      }
    }
  }

  Widget choice(String key, String label, String? value, ValueChanged<String?> changed) {
    return InputDecorator(decoration: InputDecoration(labelText:label),
      child: DropdownButtonHideUnderline(child: DropdownButton<String>(
        isExpanded:true, value:value, hint:Text('Choose $label'),
        items:[for(final v in widget.data[key] as List)
          DropdownMenuItem<String>(value:v['id'].toString(),
            child:Text(key=='bays' ? "${v['lab']} · ${v['code']}" : v['name']))],
        onChanged:changed)));
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    return Scaffold(
      appBar: AppBar(title:Text(row == null ? 'Add equipment' : 'Borrowing hours')),
      body: AbsorbPointer(absorbing:saving, child:ListView(
        padding:const EdgeInsets.all(20), children:[
          if(row == null) ...[
            TextFormField(initialValue:name,decoration:const InputDecoration(labelText:'Equipment name'),onChanged:(v)=>name=v),
            choice('categories','Category',category,(v)=>setState(()=>category=v)),
            choice('bays','Lab and bay',bay,(v)=>setState(()=>bay=v)),
            TextFormField(initialValue:spec,decoration:const InputDecoration(labelText:'Specifications'),onChanged:(v)=>spec=v),
            TextFormField(initialValue:units,decoration:const InputDecoration(labelText:'Total units'),keyboardType:TextInputType.number,onChanged:(v)=>units=v),
          ] else Text("${row['name']} · ${row['bay']}",style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:20),
          Text('Weekly hours · Beirut',style:Theme.of(context).textTheme.titleMedium),
          const Text('Remove a window with × to replace it. Changes apply when saved.'),
          for(final h in hours)
            ListTile(title:Text('${days[int.parse(h[0])-1]}   ${h.substring(2)}'),
              trailing:IconButton(tooltip:'Remove window',icon:const Icon(Icons.close),
                onPressed:()=>setState(()=>hours.remove(h)))),
          const Divider(),
          Wrap(spacing:6,children:[for(int d=1;d<=7;d++)
            FilterChip(label:Text(days[d-1]),selected:selected.contains(d),
              onSelected:(yes)=>setState(() { if(yes){selected.add(d);}else{selected.remove(d);} }))]),
          Wrap(spacing:8,children:[
            OutlinedButton(onPressed:()=>pick(true),child:Text('Open ${clock(start)}')),
            OutlinedButton(onPressed:()=>pick(false),child:Text('Close ${clock(end)}')),
          ]),
          OutlinedButton.icon(onPressed:addHours,icon:const Icon(Icons.add),label:const Text('Add time window')),
          if(error.isNotEmpty) Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
          FilledButton(onPressed:saving ? null : save,child:Text(saving ? 'Saving…' : 'Save')),
        ])));
  }
}
