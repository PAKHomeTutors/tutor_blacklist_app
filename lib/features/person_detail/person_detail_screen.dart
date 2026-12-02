import 'package:flutter/material.dart';

class PersonDetailScreen extends StatelessWidget {
  final int personId;
  const PersonDetailScreen({super.key, required this.personId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile Detail')),
      body: Center(
        child: Text('Person #$personId — coming in Step 4'),
      ),
    );
  }
}