class ScannedMedicine {
  final String name;
  final String? dosage;
  final String? packaging;

  const ScannedMedicine({required this.name, this.dosage, this.packaging});

  String get displayName {
    final parts = <String>[name];
    if (dosage != null && dosage!.isNotEmpty) parts.add(dosage!);
    return parts.join(' ');
  }

  ScannedMedicine copyWith({String? name, String? dosage, String? packaging}) {
    return ScannedMedicine(
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      packaging: packaging ?? this.packaging,
    );
  }
}

class PrescriptionScan {
  final List<ScannedMedicine> medicines;
  final double confidence;

  const PrescriptionScan({required this.medicines, required this.confidence});

  bool get isEmpty => medicines.isEmpty;
}
