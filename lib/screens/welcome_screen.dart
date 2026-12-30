import 'online_catalog.dart';
import 'package:flutter/material.dart';
import 'login_screen.dart';
import '../demo/demo_role_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  // Create a reusable laboratory card
  Widget labCard(String name, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 13,
          horizontal: 5,
        ),

        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: blush),
          borderRadius: BorderRadius.circular(16),
        ),

        child: Column(
          children: [

            CircleAvatar(
              radius: 19,
              backgroundColor: blush,

              child: Icon(
                icon,
                color: berry,
                size: 22,
              ),
            ),

            const SizedBox(height: 7),

            Text(
              name,
              textAlign: TextAlign.center,

              style: const TextStyle(
                color: plum,
                fontWeight: FontWeight.w600,
              ),
            ),

          ],
        ),
      ),
    );
  }

  // Main welcome banner
  Widget welcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: plum,
        borderRadius: BorderRadius.circular(24),
      ),

      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Row(
            children: [

              Expanded(
                child: Text(
                  'Your next idea\nstarts here.',

                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Icon(
                Icons.precision_manufacturing_outlined,
                color: blush,
                size: 45,
              ),

            ],
          ),

          SizedBox(height: 14),

          Text(
            'Choose your equipment and reserve a pickup time at your lab.',

            style: TextStyle(
              color: blush,
              height: 1.45,
              fontSize: 15,
            ),
          ),

        ],
      ),
    );
  }

  // Application name and logo
  Widget buildHeader() {
    return const Row(
      children: [

        CircleAvatar(
          radius: 23,
          backgroundColor: plum,

          child: Icon(
            Icons.inventory_2_outlined,
            color: blush,
          ),
        ),

        SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Text(
                'LabLend',

                style: TextStyle(
                  color: plum,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              Text(
                'University Equipment Hub',

                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                ),
              ),

            ],
          ),
        ),

      ],
    );
  }

  // Open the login screen
  Widget buildSignInButton(BuildContext context) {
    return FilledButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const LoginScreen(),
          ),
        );
      },

      child: const Row(
        children: [

          Expanded(
            child: Text('Sign In'),
          ),

          Icon(Icons.arrow_forward_rounded),

        ],
      ),
    );
  }

  // Display laboratory categories
  Widget buildLabs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [

        const Text(
          'Our labs',

          style: TextStyle(
            fontSize: 20,
            color: plum,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        Row(
          children: [

            labCard(
              'Electronics',
              Icons.memory_outlined,
            ),

            const SizedBox(width: 10),

            labCard(
              'Robotics',
              Icons.smart_toy_outlined,
            ),

          ],
        ),

        const SizedBox(height: 10),

        Row(
          children: [

            labCard(
              'Fabrication',
              Icons.handyman_outlined,
            ),

            const SizedBox(width: 10),

            labCard(
              'Media',
              Icons.videocam_outlined,
            ),

          ],
        ),

      ],
    );
  }

  // Open the offline role selection screen
  Widget buildOfflineDemo(BuildContext context) {
    return Material(
      color: blush,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,

      child: ListTile(
        leading: const Icon(
          Icons.wifi_off_rounded,
          color: berry,
        ),

        title: const Text(
          'Offline Demo',

          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: plum,
          ),
        ),

        subtitle: const Text(
          'Explore using sample data',

          style: TextStyle(
            color: muted,
          ),
        ),

        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: berry,
        ),

        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DemoRoleScreen(),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LabPage(
      children: [

        buildHeader(),

        const SizedBox(height: 20),

        welcomeBanner(),

        const SizedBox(height: 18),

        buildSignInButton(context),

        const AccountLink(),

        const SizedBox(height: 10),

        buildLabs(),
        OutlinedButton.icon(
          icon: const Icon(Icons.cloud_outlined),
          label: const Text("Browse online inventory"),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const OnlineCatalog()),
          ),
        ),

        const SizedBox(height: 18),

        buildOfflineDemo(context),

      ],
    );
  }
}