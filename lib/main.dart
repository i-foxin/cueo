import 'package:flutter/material.dart';
import 'app_model.dart';
import 'studio.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CueoApp());
}

class CueoApp extends StatefulWidget {
  const CueoApp({super.key, this.model});

  /// A model that is already loaded; the app loads its own otherwise.
  final AppModel? model;
  @override
  State<CueoApp> createState() => _CueoAppState();
}

class _CueoAppState extends State<CueoApp> {
  late final model = widget.model ?? AppModel();

  @override
  void initState() {
    super.initState();
    if (widget.model == null) model.load();
  }

  @override
  void dispose() {
    if (widget.model == null) model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cueo Teleprompter',
      theme: cueTheme(),
      home: Studio(model: model));
}
