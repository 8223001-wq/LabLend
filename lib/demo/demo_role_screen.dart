import '../screens/admin/admin_dashboard.dart';
import '../screens/attendant/attendant_dashboard.dart';
import 'package:flutter/material.dart';
import '../screens/login_screen.dart';
import '../screens/student/student_dashboard.dart';
import 'demo_data.dart';

class DemoRoleScreen extends StatelessWidget {
  const DemoRoleScreen({super.key});

  Widget roleCard(String role, String name, String description,
      IconData icon, VoidCallback open) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: blush),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        leading: CircleAvatar(backgroundColor: blush, child: Icon(icon, color: berry)),
        title: Text(role, style: const TextStyle(
            color: plum, fontWeight: FontWeight.bold, fontSize: 18)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: berry, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text(description, style: const TextStyle(color: muted)),
        ]),
        trailing: const Icon(Icons.chevron_right, color: berry),
        onTap: open,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student = DemoData.getStudent(1);
    final attendant = DemoData.getAttendant(1);
    return LabPage(children: [
      const Row(children: [
        BackButton(color: plum),
        Expanded(child: Text('Offline Demo', style: TextStyle(
            color: plum, fontSize: 22, fontWeight: FontWeight.bold))),
      ]),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 20),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(24)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.wifi_off_rounded, color: blush, size: 38),
          SizedBox(height: 16),
          Text('Explore LabLend', style: TextStyle(
              fontSize: 26, color: Colors.white, fontWeight: FontWeight.bold)),
          SizedBox(height: 10),
          Text('Choose a role to explore the equipment borrowing system using sample data.',
              style: TextStyle(color: blush, fontSize: 15, height: 1.5)),
        ]),
      ),
      const Text('Choose your role', style: TextStyle(
          color: plum, fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      roleCard('Student', student['name'], 'Browse equipment and manage loans.',
          Icons.school_outlined, () {
            Navigator.push(context, MaterialPageRoute(
              builder: (_) => StudentDashboard(studentId: student['id']),
            ));
          }),
      roleCard('Lab Attendant', attendant['name'], 'Manage inventory, pickups and returns.',
          Icons.inventory_2_outlined, () {
            Navigator.push(context, MaterialPageRoute(
              builder: (_) => AttendantDashboard(attendantId: attendant['id']),
            ));
          }),
      roleCard('Administrator', DemoData.admin['name'], 'View labs, people, loans and analytics.',
          Icons.admin_panel_settings_outlined, () {
            Navigator.push(context, MaterialPageRoute(
              builder: (_) => const AdminDashboard(),
            ));
          }),
      const Text('Sample data only. Changes reset when the app restarts.',
          style: TextStyle(color: muted)),
    ]);
  }
}
