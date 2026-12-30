import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'online_catalog.dart';

part 'booking.dart';
part 'attendant_desk.dart';
part 'student_loans.dart';
part 'inventory_editor.dart';
part 'admin_directory.dart';

const vault = FlutterSecureStorage();
final signedIn = ValueNotifier<int>(0);

Future<Map<String,dynamic>> api(String action, Map<String,String> data) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.postUrl(Uri.https('lablend.wasmer.app','/',{'action':action}));
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(data));
    final response = await req.close().timeout(const Duration(seconds: 20));
    final json = jsonDecode(await response.transform(utf8.decoder).join()
        .timeout(const Duration(seconds: 10))) as Map<String,dynamic>;
    if (response.statusCode == 401 && action == 'session') { return {'expired':true}; }
    if (response.statusCode != 200 || json['message'] == null) {
      throw StateError(json['message'] ?? 'Login service unavailable. Check the backend update.');
    }
    return json;
  } finally {
    client.close(force:true);
  }
}

class SessionGate extends StatefulWidget {
  final Widget welcome;
  const SessionGate({super.key, required this.welcome});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> with WidgetsBindingObserver {
  Timer? expiry;
  Map<String,dynamic>? user;
  String? error;
  bool loading = true;
  int revision = 0;

  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    signedIn.addListener(load);
    load();
  }

  @override
  void dispose(){
    expiry?.cancel();
    signedIn.removeListener(load);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if (state == AppLifecycleState.resumed && user != null && !loading) { load(); }
  }

  Future<void> load() async {
    final ticket = ++revision;
    setState(() {loading=true; error=null;});
    try {
      final token = await vault.read(key:'session');
      if (!mounted || ticket != revision) { return; }
      if (token == null) {user=null; return;}
      final data = await api('session',{'token':token});
      if (!mounted || ticket != revision) { return; }
      if (data['expired']==true || data['remaining']==0) {
        await logout();
        return;
      }
      expiry?.cancel();
      expiry=Timer(Duration(seconds:data['remaining'] as int),logout);
      user=data;
    } catch (_) {
      if (mounted && ticket == revision) { error='Could not verify your session.'; }
    } finally {
      if (mounted && ticket == revision) { setState(() => loading=false); }
    }
  }

  Future<void> logout() async {
    ++revision;
    expiry?.cancel();
    Navigator.of(context).popUntil((r)=>r.isFirst);
    setState(() {loading=true; user=null; error=null;});
    try {
      final token=await vault.read(key:'session');
      await vault.delete(key:'session');
      if (token!=null) {
        try {
          await api('logout',{'token':token});
        } catch (_) {
          if (mounted) { ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Signed out locally. Server revocation unconfirmed.'))); }
        }
      }
    } catch (_) {
      error='Could not clear saved login. Please retry signing out.';
    } finally {
      if (mounted) { setState(() => loading=false); }
    }
  }

  Future<void> browse() async {
    final student = user?['role'] == 1;
    final result = await Navigator.push<String>(context,
      MaterialPageRoute<String>(builder: (_) => student ? const BookingPage() : const OnlineCatalog()));
    if (!mounted || !student || user == null) { return; }
    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
    }
    await load();
  }

  Future<void> cancelLoan(Map<String,dynamic> loan) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) =>
      AlertDialog(title: const Text('Cancel reservation?'),
        content: Text("${loan['name']} · ${loan['local_start']}"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Cancel reservation')),
        ]));
    if (!mounted || confirmed != true) { return; }
    setState(() => loading = true);
    String message;
    try {
      final result = await bookingRequest('cancel', {'id':loan['id'].toString()});
      message = result['message'];
    } catch (e) {
      message = bookingError(e);
    }
    if (!mounted) { return; }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    await load();
  }

  @override
  Widget build(BuildContext context){
    if (loading && user?['role'] != 2) { return const Scaffold(body:Center(child:CircularProgressIndicator())); }
    if (error!=null) { return Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(error!), FilledButton(onPressed:load,child:const Text('Retry')),
      TextButton(onPressed:logout,child:const Text('Sign out')),
    ]))); }
    final data=user;
    if(data==null) { return widget.welcome; }
    if (data['role'] == 2 && data['stock'] != null) { return AttendantDesk(data: data, refresh: load, logout: logout); }
    if (data['role'] == 3) { return _AdminDirectory(data:data, refresh:load, logout:logout); }
    final title = switch(data['role']){
      1=>'Student', 2=>'Lab attendant', 3=>'Administrator', _=>'Account'
    };
    final loans=data['loans'] as List;
    return Scaffold(
      backgroundColor:const Color(0xFFFBF8F5),
      appBar:AppBar(title:Text('$title dashboard'),actions:[
        IconButton(onPressed:logout,icon:const Icon(Icons.logout),tooltip:'Sign out'),
      ]),
      body:RefreshIndicator(onRefresh:load,child:ListView(
        physics:const AlwaysScrollableScrollPhysics(),
        padding:const EdgeInsets.all(20),children:[
          Container(padding:const EdgeInsets.all(24),
            decoration:BoxDecoration(color:const Color(0xFF43243F),borderRadius:BorderRadius.circular(22)),
            child:Text("Welcome, ${data['name']}",style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.bold))),
          const SizedBox(height:20),
          FilledButton.icon(onPressed:browse,
            icon:const Icon(Icons.inventory_2_outlined),label:const Text('Browse equipment')),
          if(data["role"]==1 && data["history"] is List) _StudentHistory(rows:data["history"] as List),
          const SizedBox(height:24),
          Text(switch(data['role']){1=>'My loans',2=>'Loans in my labs',_=>'Campus loans'},
            style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:12),
          if(loans.isEmpty) const Text('No upcoming or active loans.'),
          for(final loan in loans) Card(child:Column(children:[
            ListTile(
              title:Text("${loan['name']} × ${loan['quantity']}"),
              subtitle:Text("${loan['status']} · ${loan['bay']} · Beirut time\nPickup ${loan['local_start']}\nDue ${loan['local_end']}")),
            if(data['role']==1 && loan['can_cancel']==true)
              TextButton(onPressed:()=>cancelLoan(loan),child:const Text('Cancel reservation')),
          ])),
        ])),
    );
  }
}
