
class DemoData {

  // Sample student information
  static final List<Map<String, dynamic>> students = [
    {
      'id': 1,
      'name': 'Zainab Maatouk',
      'studentId': '20260001',
      'email': 'zainab@example.com',
    },
    {
      'id': 2,
      'name': 'Ali Hassan',
      'studentId': '20260002',
      'email': 'ali@example.com',
    },
    {
      'id': 3,
      'name': 'Sara Ahmad',
      'studentId': '20260003',
      'email': 'sara@example.com',
    },
  ];

  // Sample laboratory attendants
  static final List<Map<String, dynamic>> attendants = [
    {
      'id': 1,
      'name': 'Rami Khalil',
      'lab': 'Electronics Lab',
    },
    {
      'id': 2,
      'name': 'Maya Salem',
      'lab': 'Robotics Lab',
    },
    {
      'id': 3,
      'name': 'Karim Abbas',
      'lab': 'Fabrication Lab',
    },
    {
      'id': 4,
      'name': 'Lara Hassan',
      'lab': 'Media Lab',
    },
  ];

  // Sample administrator
  static final Map<String, dynamic> admin = {
    'id': 1,
    'name': 'Nour Ibrahim',
    'role': 'Admin',
  };

  // Equipment categories
  static const List<String> categories = [
    'Electronics',
    'Robotics',
    'Fabrication',
    'Media',
  ];

  // Laboratory information
  static final List<Map<String, dynamic>> labs = [
    {
      'id': 1,
      'name': 'Electronics Lab',
      'capacity': 10,
    },
    {
      'id': 2,
      'name': 'Robotics Lab',
      'capacity': 8,
    },
    {
      'id': 3,
      'name': 'Fabrication Lab',
      'capacity': 6,
    },
    {
      'id': 4,
      'name': 'Media Lab',
      'capacity': 10,
    },
  ];

  // Equipment inventory
  static final List<Map<String, dynamic>> equipment = [
    {
      'id': 1,
      'name': 'Arduino Uno',
      'category': 'Electronics',
      'labId': 1,
      'attendantId': 1,
      'bay': 'E-01',
      'quantity': 5,
      'description': 'Microcontroller board for electronics projects.',
      'specifications': 'ATmega328P, 5V, 14 digital pins',
      'openingHour': 8,
      'closingHour': 16,
    },
    {
      'id': 2,
      'name': 'Digital Multimeter',
      'category': 'Electronics',
      'labId': 1,
      'attendantId': 1,
      'bay': 'E-02',
      'quantity': 4,
      'description': 'Measures voltage, current and resistance.',
      'specifications': 'Digital LCD, AC/DC measurement',
      'openingHour': 8,
      'closingHour': 16,
    },
    {
      'id': 3,
      'name': 'Robotic Arm',
      'category': 'Robotics',
      'labId': 2,
      'attendantId': 2,
      'bay': 'R-01',
      'quantity': 3,
      'description': 'Programmable robotic arm for automation projects.',
      'specifications': '4-axis movement, servo motors',
      'openingHour': 9,
      'closingHour': 17,
    },
    {
      'id': 4,
      'name': 'Robot Car Kit',
      'category': 'Robotics',
      'labId': 2,
      'attendantId': 2,
      'bay': 'R-02',
      'quantity': 4,
      'description': 'Educational kit for building mobile robots.',
      'specifications': 'Ultrasonic sensor, four motors',
      'openingHour': 9,
      'closingHour': 17,
    },
    {
      'id': 5,
      'name': '3D Printer',
      'category': 'Fabrication',
      'labId': 3,
      'attendantId': 3,
      'bay': 'F-01',
      'quantity': 2,
      'description': 'Creates physical prototypes from digital models.',
      'specifications': 'FDM printing, PLA material',
      'openingHour': 8,
      'closingHour': 15,
    },
    {
      'id': 6,
      'name': 'Digital Caliper',
      'category': 'Fabrication',
      'labId': 3,
      'attendantId': 3,
      'bay': 'F-02',
      'quantity': 4,
      'description': 'Precision measuring tool for prototypes.',
      'specifications': '150 mm range, digital display',
      'openingHour': 8,
      'closingHour': 15,
    },
    {
      'id': 7,
      'name': 'Digital Camera',
      'category': 'Media',
      'labId': 4,
      'attendantId': 4,
      'bay': 'M-01',
      'quantity': 3,
      'description': 'Camera for photography and video projects.',
      'specifications': '24 MP, Full HD recording',
      'openingHour': 9,
      'closingHour': 18,
    },
    {
      'id': 8,
      'name': 'USB Microphone',
      'category': 'Media',
      'labId': 4,
      'attendantId': 4,
      'bay': 'M-02',
      'quantity': 5,
      'description': 'Microphone for podcasts and audio recording.',
      'specifications': 'USB connection, cardioid pattern',
      'openingHour': 9,
      'closingHour': 18,
    },
  ];

  // Generate sample dates based on the current day
  static DateTime getDate(int days, int hour) {
    final today = DateTime.now();

    return DateTime(
      today.year,
      today.month,
      today.day + days,
      hour,
    );
  }

  // Sample loan records
  static final List<Map<String, dynamic>> loans = [
    {
      'id': 1,
      'studentId': 1,
      'equipmentId': 1,
      'quantity': 1,
      'pickup': getDate(1, 9),
      'return': getDate(1, 11),
      'status': 'Upcoming',
    },
    {
      'id': 2,
      'studentId': 2,
      'equipmentId': 3,
      'quantity': 1,
      'pickup': getDate(1, 10),
      'return': getDate(1, 12),
      'status': 'Upcoming',
    },
    {
      'id': 3,
      'studentId': 1,
      'equipmentId': 7,
      'quantity': 1,
      'pickup': getDate(-2, 10),
      'return': getDate(-2, 13),
      'status': 'Returned',
    },
    {
      'id': 4,
      'studentId': 3,
      'equipmentId': 5,
      'quantity': 1,
      'pickup': getDate(-3, 9),
      'return': getDate(-3, 12),
      'status': 'Returned',
    },
    {
      'id': 5,
      'studentId': 1,
      'equipmentId': 1,
      'quantity': 1,
      'pickup': getDate(-5, 10),
      'return': getDate(-5, 12),
      'status': 'Returned',
    },
  ];

  // Find the equipment using its ID
  static Map<String, dynamic> getEquipment(int id) {
    return equipment.firstWhere(
          (item) => item['id'] == id,
    );
  }

  // Find the laboratory using its ID
  static Map<String, dynamic> getLab(int id) {
    return labs.firstWhere(
          (lab) => lab['id'] == id,
    );
  }

  // Find the student using the internal ID
  static Map<String, dynamic> getStudent(int id) {
    return students.firstWhere(
          (student) => student['id'] == id,
    );
  }

  // Find the attendant using the internal ID
  static Map<String, dynamic> getAttendant(int id) {
    return attendants.firstWhere(
          (attendant) => attendant['id'] == id,
    );
  }

  // Return equipment belonging to one category
  static List<Map<String, dynamic>> filterByCategory(
      String category,
      ) {
    return equipment.where(
          (item) => item['category'] == category,
    ).toList();
  }

  // Return the loans belonging to one student
  static List<Map<String, dynamic>> getStudentLoans(
      int studentId,
      ) {
    return loans.where(
          (loan) => loan['studentId'] == studentId,
    ).toList();
  }
}