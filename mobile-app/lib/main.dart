import 'package:flutter/material.dart';

void main(){
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar:AppBar(
          title: const Text("Invoice scanner"),
          backgroundColor: Colors.indigo,),
        body: Center(
          child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              margin: const EdgeInsets.all(20.0),
              padding: const EdgeInsets.all(20.0),
              color: Colors.purple.shade500,
              height: MediaQuery.of(context).size.height * 0.3,
              width: MediaQuery.of(context).size.width * 0.4,
              alignment: Alignment.center,
              child: const Text("Hope it works")
            ),
            const SizedBox(height: 20.0),

            ElevatedButton(
              onPressed: (){
                print("Scanning");
              }, 
              child: const Text("scan invoice")),

            const Icon(Icons.camera_alt, size: 50, color: Colors.indigo),
          ]
        )
        )
      )
    );
  }
}