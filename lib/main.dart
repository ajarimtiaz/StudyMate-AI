import 'database_helper.dart';
import 'package:flutter/material.dart';
import 'bank_ease.dart';
import 'stock_lite.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await DatabaseHelper.init();

  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: HomeScreen(),
  ));
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int screen = 0;

  void goHome() {
    setState(() => screen = 0);
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: screen,
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('016'),
            backgroundColor: Colors.blue.shade100,
          ),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () {
                    setState(() => screen = 1);
                  },
                  child: const Text('BankEase'),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    setState(() => screen = 2);
                  },
                  child: const Text('StockLite'),
                ),
              ],
            ),
          ),
        ),
        BankEase(onBack: goHome),
        StockLite(onBack: goHome),
      ],
    );
  }
}