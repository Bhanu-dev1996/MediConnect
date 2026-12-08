enum HealthMetricType {
  heartRate('Heart Rate', 'bpm'),
  bloodPressure('Blood Pressure', 'mmHg'),
  weight('Weight', 'kg'),
  bloodOxygen('Blood Oxygen', '%'),
  temperature('Temperature', '°C'),
  glucose('Blood Glucose', 'mg/dL');

  const HealthMetricType(this.label, this.defaultUnit);
  final String label;
  final String defaultUnit;
}

class HealthReading {
  const HealthReading({
    required this.id,
    required this.patientId,
    required this.metricType,
    required this.value,
    this.secondaryValue,
    required this.unit,
    this.source = 'self_reported',
    this.measurementContext,
    this.notes,
    required this.measuredAt,
  });

  final String id;
  final String patientId;
  final HealthMetricType metricType;
  final double value;
  final double? secondaryValue;
  final String unit;
  final String source;
  final String? measurementContext;
  final String? notes;
  final DateTime measuredAt;

  String get formattedValue {
    if (metricType == HealthMetricType.bloodPressure && secondaryValue != null) {
      return '${value.round()}/${secondaryValue!.round()}';
    }
    if (value == value.roundToDouble()) {
      return '${value.round()}';
    }
    return value.toStringAsFixed(1);
  }

  HealthReading copyWith({
    double? value,
    double? secondaryValue,
    String? measurementContext,
    String? notes,
    DateTime? measuredAt,
  }) {
    return HealthReading(
      id: id,
      patientId: patientId,
      metricType: metricType,
      value: value ?? this.value,
      secondaryValue: secondaryValue ?? this.secondaryValue,
      unit: unit,
      source: source,
      measurementContext: measurementContext ?? this.measurementContext,
      notes: notes ?? this.notes,
      measuredAt: measuredAt ?? this.measuredAt,
    );
  }
}
