// lib/models/person.dart

import 'package:hive/hive.dart';

part 'person.g.dart';

@HiveType(typeId: 0)
class Person extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  bool isSelected;

  // Random position on screen (0.0 – 1.0 relative values)
  @HiveField(3)
  final double posX;

  @HiveField(4)
  final double posY;

  // Star visual size (0.7 – 1.3)
  @HiveField(5)
  final double starScale;

  Person({
    required this.id,
    required this.name,
    this.isSelected = false,
    required this.posX,
    required this.posY,
    required this.starScale,
  });
}