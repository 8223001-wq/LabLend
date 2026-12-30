part of 'session.dart';

class _AdminDirectory extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function() refresh;
  final Future<void> Function() logout;
  const _AdminDirectory({required this.data, required this.refresh, required this.logout});

  @override
  State<_AdminDirectory> createState() => _AdminDirectoryState();
}

class _AdminDirectoryState extends State<_AdminDirectory> {
  int page = 0;
  String query = '';
  static const headings = ['Lab attendants', 'Equipment directory', 'Loan history', 'Usage analytics'];

  final filters = <String,String>{};
  DateTimeRange? range;
  String day(DateTime d) => d.toIso8601String().substring(0,10);

  bool includes(Map<String,dynamic> r) {
    if (page != 2) { return true; }
    for (final f in filters.entries) {
      if (r[f.key] != f.value) { return false; }
    }
    final dates = range;
    if (dates == null) { return true; }
    final pickup = r['local_start'].toString().substring(0,10);
    return pickup.compareTo(day(dates.start)) >= 0 && pickup.compareTo(day(dates.end)) <= 0;
  }

  Future<void> pickDates() async {
    final dates = await showDateRangePicker(context:context, firstDate:DateTime(1900),
      lastDate:DateTime(2200,12,31), initialDateRange:range, helpText:'Pickup dates · Beirut');
    if (mounted && dates != null) { setState(() => range = dates); }
  }

  Widget filterMenu(String field, String label, List<Map<String,dynamic>> rows) {
    final values = rows.map((r)=>r[field].toString()).toSet().toList()..sort();
    return PopupMenuButton<String>(
      onSelected:(v)=>setState(() {
        if (v.isEmpty) { filters.remove(field); } else { filters[field]=v; }
      }),
      itemBuilder:(_)=>[
        PopupMenuItem(value:'', child:Text('Any ${label.toLowerCase()}')),
        for(final v in values) PopupMenuItem(value:v, child:Text(v)),
      ],
      child:Chip(label:Text(filters[field] ?? label), avatar:const Icon(Icons.expand_more,size:18)),
    );
  }

  bool pickupsOnly = false;

  Widget ranking(String title, String caption, Map<String,int> counts, Color color) {
    final sorted = counts.entries.toList()..sort((a,b) {
      final byCount = b.value.compareTo(a.value);
      return byCount == 0 ? a.key.compareTo(b.key) : byCount;
    });
    return Card(color: Colors.white, margin:const EdgeInsets.only(bottom:16),
      child:Padding(padding:const EdgeInsets.all(18),child:Column(
        crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(title,style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:4),
          Text(caption),
          if(sorted.isEmpty) const Padding(padding:EdgeInsets.only(top:16),
            child:Text('No qualifying records yet.')),
          for(final entry in sorted.take(5)) ...[
            const SizedBox(height:18),
            Row(children:[
              Expanded(child:Text(entry.key,style:const TextStyle(fontWeight:FontWeight.w600))),
              const SizedBox(width:12),
              Text(entry.value.toString(),style:TextStyle(color:color,fontWeight:FontWeight.bold,fontSize:18)),
            ]),
            const SizedBox(height:7),
            ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(
              value:entry.value / sorted.first.value, minHeight:12,
              backgroundColor:const Color(0xffeee8ed),color:color,
              semanticsLabel:entry.key,semanticsValue:entry.value.toString())),
          ],
        ])));
  }

  Widget analytics(List<Map<String,dynamic>> rows) {
    final borrowers = <String,int>{};
    final demand = <String,int>{};
    for(final r in rows) {
      if(r['status']=='Cancelled') { continue; }
      final collected = r['collected'] != null;
      if(collected) {
        final student = "${r['student']} · ${r['student_id']}";
        borrowers[student] = (borrowers[student] ?? 0) + 1;
      }
      if(!pickupsOnly || collected) {
        final item = "${r['name']} · ${r['lab']} · ${r['bay']}";
        demand[item] = (demand[item] ?? 0) + int.parse(r['quantity'].toString());
      }
    }
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('All dates · Top 5 in each chart'),
      const SizedBox(height:12),
      ranking('Top borrowers','Loans picked up per student',borrowers,const Color(0xff803e63)),
      Wrap(spacing:8,children:[
        ChoiceChip(label:const Text('Requested'),selected:!pickupsOnly,
          onSelected:(_)=>setState(()=>pickupsOnly=false)),
        ChoiceChip(label:const Text('Picked up'),selected:pickupsOnly,
          onSelected:(_)=>setState(()=>pickupsOnly=true)),
      ]),
      const SizedBox(height:8),
      ranking('Top equipment',pickupsOnly ? 'Units picked up' :
        'Units requested, including missed pickups and excluding cancellations',
        demand,const Color(0xff226c68)),
    ]);
  }

  Widget card(Map<String, dynamic> r) {
    if (page == 0) {
      final labs = (r['labs'] as List).join(' · ');
      return Card(child: ListTile(
        leading: const Icon(Icons.badge_outlined),
        title: Text(r['name']),
        subtitle: Text(labs.isEmpty ? 'No lab assigned' : labs),
        trailing: Text(r['enabled'] == true ? 'Enabled' : 'Disabled'),
      ));
    }
    if (page == 1) {
      final hours = r['hours'] as List;
      return Card(child: ExpansionTile(
        title: Text(r['name']),
        subtitle: Text("${r['category']} · ${r['lab']} · ${r['bay']}\nTotal units: ${r['stock']}"),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          const Text('Weekly hours · Beirut', style: TextStyle(fontWeight: FontWeight.bold)),
          if (hours.isEmpty) const Text('No hours assigned'),
          for (final hour in hours) Text(hour),
        ],
      ));
    }
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text("#${r['id']} · ${r['status']}",style:TextStyle(fontWeight:FontWeight.bold,
          color:['Missed','Overdue'].contains(r['status']) ? Colors.red.shade800 : const Color(0xff803e63))),
        Text("${r['name']} × ${r['quantity']}",style:Theme.of(context).textTheme.titleMedium),
        Text("${r['category']} · ${r['lab']} · ${r['bay']}"),
        const Divider(),
        Text("${r['student']} · ID ${r['student_id']}"),
        const SizedBox(height:6),
        const Text('Beirut time'),
        Text("Scheduled pickup  ${r['local_start']}"),
        Text("Due  ${r['local_end']}"),
        if(r['collected']!=null) Text("Picked up  ${r['collected']}"),
        if(r['returned']!=null) Text("Returned  ${r['returned']}"),
      ])));
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data['ledger'] == null || data['attendants'] == null || data['equipment'] == null) {
      return Scaffold(appBar: AppBar(title: const Text('Administrator'),
        actions: [IconButton(onPressed: widget.logout, icon: const Icon(Icons.logout))]),
        body: Center(child: TextButton(onPressed: widget.refresh,
          child: const Text('Deploy the admin API, then tap to retry'))));
    }
    final key = ['attendants','equipment','ledger','ledger'][page];
    final rows = List<Map<String,dynamic>>.from(data[key] as List);
    final matches = rows.where((r) => includes(r) && r.values.join(' ').toLowerCase().contains(query)).toList();
    return Scaffold(
      backgroundColor: const Color(0xfffbf8f5),
      appBar: AppBar(title: const Text('Administrator'), actions: [
        IconButton(tooltip:'Refresh', onPressed:widget.refresh, icon:const Icon(Icons.refresh)),
        IconButton(tooltip:'Sign out', onPressed:widget.logout, icon:const Icon(Icons.logout)),
      ]),
      bottomNavigationBar: NavigationBar(selectedIndex:page,
        onDestinationSelected:(i) => setState(() { page=i; query=''; }),
        destinations: const [
          NavigationDestination(icon:Icon(Icons.badge_outlined), label:'Attendants'),
          NavigationDestination(icon:Icon(Icons.inventory_2_outlined), label:'Equipment'),
          NavigationDestination(icon:Icon(Icons.receipt_long_outlined), label:'Loans'),
          NavigationDestination(icon:Icon(Icons.bar_chart), label:'Charts'),
        ]),
      body: RefreshIndicator(onRefresh:widget.refresh, child:ListView(
        key:ValueKey(page), physics:const AlwaysScrollableScrollPhysics(),
        padding:const EdgeInsets.all(16), children:[
          Container(padding:const EdgeInsets.all(20),
            decoration:BoxDecoration(color:const Color(0xff43243f),borderRadius:BorderRadius.circular(20)),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(data['name'],style:const TextStyle(color:Colors.white70)),
              const SizedBox(height:8),
              Text(headings[page],style:const TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.bold)),
              const SizedBox(height:8),
              Text("${(data['attendants'] as List).length} ${(data['attendants'] as List).length == 1 ? 'attendant' : 'attendants'} · ${(data['equipment'] as List).length} equipment types",
                style:const TextStyle(color:Colors.white)),
            ])),
          const SizedBox(height:16),
          if(page==3) analytics(rows) else ...[
          TextField(onChanged:(s)=>setState(()=>query=s.trim().toLowerCase()),
            decoration:InputDecoration(prefixIcon:const Icon(Icons.search),border:const OutlineInputBorder(),
              hintText:['Name or lab','Item, category, lab or bay','Student, ID or item'][page])),
          const SizedBox(height:12),
          if(page==2) ...[
            Wrap(spacing:8,children:[
              filterMenu('status','Status',rows),
              filterMenu('category','Category',rows),
              filterMenu('lab','Lab',rows),
              filterMenu('bay','Bay',rows),
            ]),
            OutlinedButton.icon(onPressed:pickDates,icon:const Icon(Icons.date_range),
              label:Text(range==null ? 'Pickup dates · All' : "${day(range!.start)} – ${day(range!.end)}")),
            Row(children:[
              Expanded(child:Text('${matches.length} of ${rows.length} loans')),
              TextButton(onPressed:()=>setState(() { filters.clear(); range=null; }),child:const Text('Reset filters')),
            ]),
          ],
          if(matches.isEmpty) const Text('No matching records.'),
          for(final r in matches) card(r),
          ],
        ])),
    );
  }
}
