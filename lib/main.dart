import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const TomatoApp());
}

class TomatoApp extends StatelessWidget {
  const TomatoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TomatoHome(),
    );
  }
}

class TomatoHome extends StatefulWidget {
  const TomatoHome({super.key});

  @override
  State<TomatoHome> createState() => _TomatoHomeState();
}

class _TomatoHomeState extends State<TomatoHome> {
  Interpreter? _interpreter;
  bool _modelLoaded = false;

  String _result = "Loading model...";
  File? _imageFile;

  final List<String> classNames = ["overripe", "ripe", "unripe"];

  @override
  void initState() {
    super.initState();
    _loadModel();
  }

  /// Load TFLite model
  Future<void> _loadModel() async {
    try {
      // Copy asset to temporary file
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/modelB.tflite');
      
      final data = await rootBundle.load('assets/modelB.tflite');
      final bytes = data.buffer.asUint8List();
      await file.writeAsBytes(bytes);
      
      print('Model file size: ${bytes.length} bytes');
      print('Model path: ${file.path}');
      
      // Load interpreter from file
      _interpreter = await Interpreter.fromFile(file);
      
      setState(() {
        _modelLoaded = true;
        _result = "Model loaded. Pick an image.";
      });
      print('Model loaded successfully!');
    } catch (e) {
      print('Error loading model: $e');
      setState(() {
        _result = "Failed to load model: $e";
      });
    }
  }

  /// Pick image from gallery and run inference
  Future<void> _pickImageAndPredict() async {
    if (!_modelLoaded || _interpreter == null) {
      setState(() {
        _result = "Model not ready yet...";
      });
      return;
    }

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    final bytes = await file.readAsBytes();

    final decoded = img.decodeImage(bytes);
    if (decoded == null) return;

    final resized = img.copyResize(decoded, width: 224, height: 224);

    var input = List.generate(
      1,
      (_) => List.generate(
        224,
        (y) => List.generate(
          224,
          (x) {
            final pixel = resized.getPixel(x, y);
            return [
              (pixel.r / 127.5) - 1.0,
              (pixel.g / 127.5) - 1.0,
              (pixel.b / 127.5) - 1.0,
            ];
          },
        ),
      ),
    );

    var output = List.generate(1, (_) => List.filled(3, 0.0));

    _interpreter!.run(input, output);

    final probs = output[0];
    final predIndex =
        probs.indexOf(probs.reduce((a, b) => a > b ? a : b));

    setState(() {
      _imageFile = file;
      _result =
          "Prediction: ${classNames[predIndex]}\n\n"
          "Probabilities:\n"
          "Overripe: ${probs[0].toStringAsFixed(3)}\n"
          "Ripe: ${probs[1].toStringAsFixed(3)}\n"
          "Unripe: ${probs[2].toStringAsFixed(3)}";
    });
  }

  @override
  void dispose() {
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Tomato Ripeness (Model B)"),
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_imageFile != null)
                Image.file(_imageFile!, height: 250),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _modelLoaded ? _pickImageAndPredict : null,
                child: const Text("Pick Tomato Image"),
              ),
              const SizedBox(height: 20),
              Text(
                _result,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}