// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'sign_in_screen.dart';

// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});

//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }

// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();

//     Timer(const Duration(seconds: 3), () {
//       if (mounted) {
//         Navigator.of(context).pushReplacement(
//           MaterialPageRoute(builder: (_) => const SignInScreen()),
//         );
//       }
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Container(
//         alignment: Alignment.center,
//         padding: const EdgeInsets.only(top: 150),
//         child: const Text(
//           'FitPlayer!',
//           style: TextStyle(fontSize: 35, fontWeight: FontWeight.bold),
//         ),
//       ),
//     );
//   }
// }
