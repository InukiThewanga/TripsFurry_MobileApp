import 'package:flutter/material.dart';
import 'package:furry_trips_test/tabPages/driver_home_tab.dart';
import 'package:furry_trips_test/tabPages/earnings_tab.dart';
import 'package:furry_trips_test/tabPages/driver_profile_tab.dart';
import 'package:furry_trips_test/tabPages/driver_ratings_tab.dart';

class DriverMainScreen extends StatefulWidget {
  const DriverMainScreen({super.key});

  @override
  State<DriverMainScreen> createState() => _DriverMainScreenState();
}

class _DriverMainScreenState extends State<DriverMainScreen>
    with SingleTickerProviderStateMixin {
  late TabController tabController; // Use 'late' for guaranteed initialization
  int selectedIndex = 0;

  void onItemClicked(int index) {
    setState(() {
      selectedIndex = index;
      tabController.index = selectedIndex;
    });
  }

  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 4, vsync: this);
    // Add listener to sync tab changes
    tabController.addListener(() {
      if (tabController.index != selectedIndex) {
        setState(() {
          selectedIndex = tabController.index;
        });
      }
    });
  }

  @override
  void dispose() {
    tabController
        .dispose(); // Dispose of the controller to prevent memory leaks
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TabBarView(
        physics: const NeverScrollableScrollPhysics(),
        controller: tabController,
        children: const [
          DriverHomeTab(), // Placeholder for HomeTabPage
          EarningsTabPage(), // Earnings tab to show trip history and earnings
          DriverRatingsTab(), // Ratings and reviews tab
          DriverProfileTab(), // Driver profile tab with home and pet theme
        ],
      ),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          bottomNavigationBarTheme: Theme.of(context).bottomNavigationBarTheme,
        ),
        child: BottomNavigationBar(
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
            BottomNavigationBarItem(
              icon: Icon(Icons.credit_card),
              label: "Earnings",
            ),
            BottomNavigationBarItem(icon: Icon(Icons.star), label: "Ratings"),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: "Account"),
          ],
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: const TextStyle(fontSize: 14),
          showSelectedLabels: true,
          currentIndex: selectedIndex,
          onTap: onItemClicked,
        ),
      ),
    );
  }
}

// Placeholder classes for the tab pages (replace with your actual implementations)
class HomeTabPage extends StatelessWidget {
  const HomeTabPage({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Home Tab Content'));
  }
}

class RatingTabPage extends StatelessWidget {
  const RatingTabPage({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Ratings Tab Content'));
  }
}

class ProfileTabPage extends StatelessWidget {
  const ProfileTabPage({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Profile Tab Content'));
  }
}
