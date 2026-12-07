import 'dart:convert';
import 'dart:typed_data';

enum WeightUnit {
  kg('kg'),
  lb('lb'),
  st('st');

  const WeightUnit(this.label);
  final String label;

  double fromKg(double kg) {
    switch (this) {
      case WeightUnit.kg:
        return kg;
      case WeightUnit.lb:
        return kg * 2.20462262;
      case WeightUnit.st:
        return kg * 0.15747304;
    }
  }

  String format(double kg, {int decimals = 1}) {
    final value = fromKg(kg);
    return '${value.toStringAsFixed(decimals)} $label';
  }
}

enum LengthUnit {
  cm('cm'),
  ftIn('ft/in');

  const LengthUnit(this.label);
  final String label;

  String formatCm(double cm) {
    if (this == LengthUnit.cm) return '${cm.toStringAsFixed(1)} cm';
    final totalInches = cm / 2.54;
    final feet = totalInches ~/ 12;
    final inches = (totalInches % 12).round();
    return "$feet'$inches\"";
  }
}

enum BiologicalSex {
  female('Female'),
  male('Male'),
  other('Other');

  const BiologicalSex(this.label);
  final String label;
}

enum ProfileMode {
  standard('Standard'),
  athlete('Athlete'),
  babyOrPet('Baby / Pet'),
  pregnancy('Pregnancy');

  const ProfileMode(this.label);
  final String label;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.targetWeightKg,
    this.mode = ProfileMode.standard,
    this.isPrimary = false,
    this.avatarBase64,
  });

  final String id;
  final String name;
  final BiologicalSex sex;
  final int age;
  final double heightCm;
  final double targetWeightKg;
  final ProfileMode mode;
  final bool isPrimary;
  final String? avatarBase64;

  Uint8List? get avatarBytes {
    if (avatarBase64 == null || avatarBase64!.isEmpty) return null;
    try {
      return base64Decode(avatarBase64!);
    } catch (_) {
      return null;
    }
  }

  UserProfile copyWith({
    String? id,
    String? name,
    BiologicalSex? sex,
    int? age,
    double? heightCm,
    double? targetWeightKg,
    ProfileMode? mode,
    bool? isPrimary,
    String? avatarBase64,
    bool clearAvatar = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      sex: sex ?? this.sex,
      age: age ?? this.age,
      heightCm: heightCm ?? this.heightCm,
      targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      mode: mode ?? this.mode,
      isPrimary: isPrimary ?? this.isPrimary,
      avatarBase64: clearAvatar ? null : (avatarBase64 ?? this.avatarBase64),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sex': sex.name,
        'age': age,
        'heightCm': heightCm,
        'targetWeightKg': targetWeightKg,
        'mode': mode.name,
        'isPrimary': isPrimary,
        if (avatarBase64 != null) 'avatarBase64': avatarBase64,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        name: json['name'] as String,
        sex: BiologicalSex.values.byName(json['sex'] as String),
        age: (json['age'] as num).toInt(),
        heightCm: (json['heightCm'] as num).toDouble(),
        targetWeightKg: (json['targetWeightKg'] as num).toDouble(),
        mode: ProfileMode.values.byName(
          (json['mode'] as String?) ?? ProfileMode.standard.name,
        ),
        isPrimary: (json['isPrimary'] as bool?) ?? false,
        avatarBase64: json['avatarBase64'] as String?,
      );
}

enum ScaleElectrodeType {
  fourElectrode('4-Electrode'),
  eightElectrode('8-Electrode Segmental');

  const ScaleElectrodeType(this.label);
  final String label;
}

enum ScaleProtocolType {
  mock('Simulator'),
  lefuFfb0('Lefu / Unique 0xFFB0'),
  lefuTorreFff0('Unique Health CF2005 (0xFFF0)'),
  lefuSdk('Lefu SDK'),
  standardSig('Bluetooth SIG 0x181D');

  const ScaleProtocolType(this.label);
  final String label;
}

class ScaleDevice {
  const ScaleDevice({
    required this.id,
    required this.name,
    required this.modelName,
    required this.macAddress,
    required this.electrodeType,
    required this.protocolType,
    this.voiceBroadcastEnabled = true,
    this.isConnected = false,
  });

  final String id;
  final String name;
  final String modelName;
  final String macAddress;
  final ScaleElectrodeType electrodeType;
  final ScaleProtocolType protocolType;
  final bool voiceBroadcastEnabled;
  final bool isConnected;

  ScaleDevice copyWith({
    String? id,
    String? name,
    String? modelName,
    String? macAddress,
    ScaleElectrodeType? electrodeType,
    ScaleProtocolType? protocolType,
    bool? voiceBroadcastEnabled,
    bool? isConnected,
  }) {
    return ScaleDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      modelName: modelName ?? this.modelName,
      macAddress: macAddress ?? this.macAddress,
      electrodeType: electrodeType ?? this.electrodeType,
      protocolType: protocolType ?? this.protocolType,
      voiceBroadcastEnabled:
          voiceBroadcastEnabled ?? this.voiceBroadcastEnabled,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'modelName': modelName,
        'macAddress': macAddress,
        'electrodeType': electrodeType.name,
        'protocolType': protocolType.name,
        'voiceBroadcastEnabled': voiceBroadcastEnabled,
      };

  factory ScaleDevice.fromJson(Map<String, dynamic> json) => ScaleDevice(
        id: json['id'] as String,
        name: json['name'] as String,
        modelName: json['modelName'] as String,
        macAddress: json['macAddress'] as String,
        electrodeType:
            ScaleElectrodeType.values.byName(json['electrodeType'] as String),
        protocolType:
            ScaleProtocolType.values.byName(json['protocolType'] as String),
        voiceBroadcastEnabled:
            (json['voiceBroadcastEnabled'] as bool?) ?? true,
      );
}

class SegmentalMetrics {
  const SegmentalMetrics({
    required this.leftArmMuscleKg,
    required this.rightArmMuscleKg,
    required this.trunkMuscleKg,
    required this.leftLegMuscleKg,
    required this.rightLegMuscleKg,
    required this.leftArmFatKg,
    required this.rightArmFatKg,
    required this.trunkFatKg,
    required this.leftLegFatKg,
    required this.rightLegFatKg,
  });

  final double leftArmMuscleKg;
  final double rightArmMuscleKg;
  final double trunkMuscleKg;
  final double leftLegMuscleKg;
  final double rightLegMuscleKg;

  final double leftArmFatKg;
  final double rightArmFatKg;
  final double trunkFatKg;
  final double leftLegFatKg;
  final double rightLegFatKg;

  Map<String, dynamic> toJson() => {
        'leftArmMuscleKg': leftArmMuscleKg,
        'rightArmMuscleKg': rightArmMuscleKg,
        'trunkMuscleKg': trunkMuscleKg,
        'leftLegMuscleKg': leftLegMuscleKg,
        'rightLegMuscleKg': rightLegMuscleKg,
        'leftArmFatKg': leftArmFatKg,
        'rightArmFatKg': rightArmFatKg,
        'trunkFatKg': trunkFatKg,
        'leftLegFatKg': leftLegFatKg,
        'rightLegFatKg': rightLegFatKg,
      };

  factory SegmentalMetrics.fromJson(Map<String, dynamic> json) =>
      SegmentalMetrics(
        leftArmMuscleKg: (json['leftArmMuscleKg'] as num).toDouble(),
        rightArmMuscleKg: (json['rightArmMuscleKg'] as num).toDouble(),
        trunkMuscleKg: (json['trunkMuscleKg'] as num).toDouble(),
        leftLegMuscleKg: (json['leftLegMuscleKg'] as num).toDouble(),
        rightLegMuscleKg: (json['rightLegMuscleKg'] as num).toDouble(),
        leftArmFatKg: (json['leftArmFatKg'] as num).toDouble(),
        rightArmFatKg: (json['rightArmFatKg'] as num).toDouble(),
        trunkFatKg: (json['trunkFatKg'] as num).toDouble(),
        leftLegFatKg: (json['leftLegFatKg'] as num).toDouble(),
        rightLegFatKg: (json['rightLegFatKg'] as num).toDouble(),
      );
}

class BodyMeasurement {
  const BodyMeasurement({
    required this.id,
    required this.profileId,
    required this.timestamp,
    required this.weightKg,
    required this.bmi,
    required this.bodyFatPercent,
    required this.fatMassKg,
    required this.leanBodyMassKg,
    required this.skeletalMuscleMassKg,
    required this.muscleRatePercent,
    required this.totalBodyWaterPercent,
    required this.totalBodyWaterKg,
    required this.intracellularWaterKg,
    required this.extracellularWaterKg,
    required this.proteinMassKg,
    required this.proteinPercent,
    required this.boneMassKg,
    required this.visceralFatIndex,
    required this.subcutaneousFatPercent,
    required this.bmrKcal,
    required this.metabolicAge,
    required this.bodyScore,
    required this.bodyTypeLabel,
    required this.bodyTypeRow,
    required this.bodyTypeCol,
    this.heartRateBpm,
    this.impedanceOhm,
    this.deviceName,
    this.isPregnancySafe = false,
    this.segmental,
  });

  final String id;
  final String profileId;
  final DateTime timestamp;
  final double weightKg;
  final double bmi;
  final double bodyFatPercent;
  final double fatMassKg;
  final double leanBodyMassKg;
  final double skeletalMuscleMassKg;
  final double muscleRatePercent;
  final double totalBodyWaterPercent;
  final double totalBodyWaterKg;
  final double intracellularWaterKg;
  final double extracellularWaterKg;
  final double proteinMassKg;
  final double proteinPercent;
  final double boneMassKg;
  final double visceralFatIndex;
  final double subcutaneousFatPercent;
  final int bmrKcal;
  final int metabolicAge;
  final int bodyScore;
  final String bodyTypeLabel;
  final int bodyTypeRow; // 0: High muscle, 1: Normal muscle, 2: Low muscle
  final int bodyTypeCol; // 0: Low fat, 1: Standard fat, 2: High fat
  final int? heartRateBpm;
  final double? impedanceOhm;
  final String? deviceName;
  final bool isPregnancySafe;
  final SegmentalMetrics? segmental;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'timestamp': timestamp.toIso8601String(),
        'weightKg': weightKg,
        'bmi': bmi,
        'bodyFatPercent': bodyFatPercent,
        'fatMassKg': fatMassKg,
        'leanBodyMassKg': leanBodyMassKg,
        'skeletalMuscleMassKg': skeletalMuscleMassKg,
        'muscleRatePercent': muscleRatePercent,
        'totalBodyWaterPercent': totalBodyWaterPercent,
        'totalBodyWaterKg': totalBodyWaterKg,
        'intracellularWaterKg': intracellularWaterKg,
        'extracellularWaterKg': extracellularWaterKg,
        'proteinMassKg': proteinMassKg,
        'proteinPercent': proteinPercent,
        'boneMassKg': boneMassKg,
        'visceralFatIndex': visceralFatIndex,
        'subcutaneousFatPercent': subcutaneousFatPercent,
        'bmrKcal': bmrKcal,
        'metabolicAge': metabolicAge,
        'bodyScore': bodyScore,
        'bodyTypeLabel': bodyTypeLabel,
        'bodyTypeRow': bodyTypeRow,
        'bodyTypeCol': bodyTypeCol,
        'heartRateBpm': heartRateBpm,
        'impedanceOhm': impedanceOhm,
        'deviceName': deviceName,
        'isPregnancySafe': isPregnancySafe,
        'segmental': segmental?.toJson(),
      };

  factory BodyMeasurement.fromJson(Map<String, dynamic> json) =>
      BodyMeasurement(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        weightKg: (json['weightKg'] as num).toDouble(),
        bmi: (json['bmi'] as num).toDouble(),
        bodyFatPercent: (json['bodyFatPercent'] as num).toDouble(),
        fatMassKg: (json['fatMassKg'] as num).toDouble(),
        leanBodyMassKg: (json['leanBodyMassKg'] as num).toDouble(),
        skeletalMuscleMassKg: (json['skeletalMuscleMassKg'] as num).toDouble(),
        muscleRatePercent: (json['muscleRatePercent'] as num).toDouble(),
        totalBodyWaterPercent:
            (json['totalBodyWaterPercent'] as num).toDouble(),
        totalBodyWaterKg: (json['totalBodyWaterKg'] as num).toDouble(),
        intracellularWaterKg:
            (json['intracellularWaterKg'] as num).toDouble(),
        extracellularWaterKg:
            (json['extracellularWaterKg'] as num).toDouble(),
        proteinMassKg: (json['proteinMassKg'] as num).toDouble(),
        proteinPercent: (json['proteinPercent'] as num).toDouble(),
        boneMassKg: (json['boneMassKg'] as num).toDouble(),
        visceralFatIndex: (json['visceralFatIndex'] as num).toDouble(),
        subcutaneousFatPercent:
            (json['subcutaneousFatPercent'] as num).toDouble(),
        bmrKcal: (json['bmrKcal'] as num).toInt(),
        metabolicAge: (json['metabolicAge'] as num).toInt(),
        bodyScore: (json['bodyScore'] as num).toInt(),
        bodyTypeLabel: json['bodyTypeLabel'] as String,
        bodyTypeRow: (json['bodyTypeRow'] as num).toInt(),
        bodyTypeCol: (json['bodyTypeCol'] as num).toInt(),
        heartRateBpm: (json['heartRateBpm'] as num?)?.toInt(),
        impedanceOhm: (json['impedanceOhm'] as num?)?.toDouble(),
        deviceName: json['deviceName'] as String?,
        isPregnancySafe: (json['isPregnancySafe'] as bool?) ?? false,
        segmental: json['segmental'] == null
            ? null
            : SegmentalMetrics.fromJson(
                json['segmental'] as Map<String, dynamic>,
              ),
      );

  static String encodeList(List<BodyMeasurement> list) =>
      jsonEncode(list.map((e) => e.toJson()).toList());

  static List<BodyMeasurement> decodeList(String raw) =>
      (jsonDecode(raw) as List<dynamic>)
          .map((e) => BodyMeasurement.fromJson(e as Map<String, dynamic>))
          .toList();
}

enum MetricStatusLevel {
  slightlyLow('Slightly low'),
  standard('Standard'),
  slightlyHigh('Slightly high'),
  high('High');

  const MetricStatusLevel(this.label);
  final String label;
}

class MetricInsight {
  const MetricInsight({
    required this.keyId,
    required this.category,
    required this.title,
    required this.formattedValue,
    required this.numericValue,
    required this.unit,
    required this.description,
    required this.status,
    required this.statusSummary,
    required this.tips,
    required this.thresholds,
    required this.zoneLabels,
    required this.minBound,
    required this.maxBound,
  });

  final String keyId;
  final String category;
  final String title;
  final String formattedValue;
  final double numericValue;
  final String unit;
  final String description;
  final MetricStatusLevel status;
  final String statusSummary;
  final String tips;
  final List<double> thresholds;
  final List<String> zoneLabels;
  final double minBound;
  final double maxBound;
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.fatPer100g,
    required this.carbsPer100g,
    this.isFavorite = false,
    this.category = 'General',
  });

  final String id;
  final String name;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double fatPer100g;
  final double carbsPer100g;
  final bool isFavorite;
  final String category;

  FoodItem copyWith({bool? isFavorite}) => FoodItem(
        id: id,
        name: name,
        caloriesPer100g: caloriesPer100g,
        proteinPer100g: proteinPer100g,
        fatPer100g: fatPer100g,
        carbsPer100g: carbsPer100g,
        isFavorite: isFavorite ?? this.isFavorite,
        category: category,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'caloriesPer100g': caloriesPer100g,
        'proteinPer100g': proteinPer100g,
        'fatPer100g': fatPer100g,
        'carbsPer100g': carbsPer100g,
        'isFavorite': isFavorite,
        'category': category,
      };

  factory FoodItem.fromJson(Map<String, dynamic> json) => FoodItem(
        id: json['id'] as String,
        name: json['name'] as String,
        caloriesPer100g: (json['caloriesPer100g'] as num).toDouble(),
        proteinPer100g: (json['proteinPer100g'] as num).toDouble(),
        fatPer100g: (json['fatPer100g'] as num).toDouble(),
        carbsPer100g: (json['carbsPer100g'] as num).toDouble(),
        isFavorite: (json['isFavorite'] as bool?) ?? false,
        category: (json['category'] as String?) ?? 'General',
      );
}

enum MealType {
  breakfast('Breakfast'),
  lunch('Lunch'),
  dinner('Dinner'),
  snack('Snack');

  const MealType(this.label);
  final String label;
}

class MealLogEntry {
  const MealLogEntry({
    required this.id,
    required this.profileId,
    required this.foodId,
    required this.foodName,
    required this.grams,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
    required this.mealType,
    required this.timestamp,
  });

  final String id;
  final String profileId;
  final String foodId;
  final String foodName;
  final double grams;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;
  final MealType mealType;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'foodId': foodId,
        'foodName': foodName,
        'grams': grams,
        'calories': calories,
        'proteinG': proteinG,
        'fatG': fatG,
        'carbsG': carbsG,
        'mealType': mealType.name,
        'timestamp': timestamp.toIso8601String(),
      };

  factory MealLogEntry.fromJson(Map<String, dynamic> json) => MealLogEntry(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        foodId: json['foodId'] as String,
        foodName: json['foodName'] as String,
        grams: (json['grams'] as num).toDouble(),
        calories: (json['calories'] as num).toDouble(),
        proteinG: (json['proteinG'] as num).toDouble(),
        fatG: (json['fatG'] as num).toDouble(),
        carbsG: (json['carbsG'] as num).toDouble(),
        mealType: MealType.values.byName(json['mealType'] as String),
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

enum AuthMethod {
  none('Guest'),
  email('Email'),
  google('Google');

  const AuthMethod(this.label);
  final String label;
}

class RegisteredAccount {
  const RegisteredAccount({
    required this.email,
    required this.name,
    required this.password,
    required this.authMethod,
  });

  final String email;
  final String name;
  final String password;
  final AuthMethod authMethod;

  Map<String, dynamic> toJson() => {
        'email': email,
        'name': name,
        'password': password,
        'authMethod': authMethod.name,
      };

  factory RegisteredAccount.fromJson(Map<String, dynamic> json) =>
      RegisteredAccount(
        email: json['email'] as String,
        name: json['name'] as String,
        password: (json['password'] as String?) ?? '',
        authMethod: AuthMethod.values.byName(
          (json['authMethod'] as String?) ?? AuthMethod.email.name,
        ),
      );
}
