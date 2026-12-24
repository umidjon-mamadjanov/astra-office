import 'package:flutter/material.dart';

class AstraOfficeApp extends StatelessWidget {
  const AstraOfficeApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF183A5A);

    return MaterialApp(
      title: 'Astra Office',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF101820),
      ),
      home: const _OfficeHomePage(),
    );
  }
}

class _OfficeHomePage extends StatelessWidget {
  const _OfficeHomePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Astra Office'),
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.apartment_rounded, size: 56),
              SizedBox(height: 16),
              Text(
                'Your virtual office starts here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 8),
              Text(
                'Connect one AI provider to activate your team.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
