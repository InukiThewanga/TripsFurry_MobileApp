import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:furry_trips_test/info_handler/app_info.dart';
import 'package:furry_trips_test/screens/car_info_Screen.dart';
import 'package:furry_trips_test/screens/registration_screen.dart';
import 'package:furry_trips_test/splash_screen/splash_screen.dart';
import 'package:furry_trips_test/utils/theme_manager.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    print('Firebase initialized successfully');
    runApp(const MyApp());
  } catch (e) {
    print('Firebase initialization error: $e');
    // Fallback UI
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Firebase initialization failed',
                  style: TextStyle(fontSize: 20),
                ),
                Text('Error: $e', style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 20),
                const Text('Please check your Firebase configuration'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AppInfo()),
        ChangeNotifierProvider(create: (context) => ThemeManager()),
      ],
      child: Consumer<ThemeManager>(
        builder: (context, themeManager, child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Furry Trips',
            theme: AppThemes.lightTheme,
            darkTheme: AppThemes.darkTheme,
            themeMode: themeManager.themeMode,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}

// Keep your MyHomePage and _MyHomePageState classes as they are
// They can be used after successful registration/login
