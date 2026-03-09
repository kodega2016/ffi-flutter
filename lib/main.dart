import 'package:flutter/material.dart';
import 'native_add.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final result = nativeAdd(3, 7);   // Direct synchronous call!
    return MaterialApp(
      home: Scaffold(
        body: Center(child: Text('3 + 7 = $result')),
      ),
    );
  }
}
