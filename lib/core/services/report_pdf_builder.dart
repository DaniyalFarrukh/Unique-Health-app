import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/scale_models.dart';

/// Builds a formatted A4 PDF report for a single [BodyMeasurement].
abstract final class ReportPdfBuilder {
  static final PdfColor _cobalt = PdfColor.fromHex('#2563EB');
  static final PdfColor _cobaltSoft = PdfColor.fromHex('#EEF3FF');
  static final PdfColor _ink = PdfColor.fromHex('#111827');
  static final PdfColor _muted = PdfColor.fromHex('#64748B');
  static final PdfColor _line = PdfColor.fromHex('#E2E8F0');
  static final PdfColor _surfaceTint = PdfColor.fromHex('#F8FAFC');

  static String suggestedFileName(UserProfile profile, BodyMeasurement m) {
    final safeName = profile.name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final stamp = DateFormat('yyyyMMdd_HHmm').format(m.timestamp);
    return 'unique_health_${safeName.isEmpty ? 'report' : safeName}_$stamp.pdf';
  }

  static Future<Uint8List> buildPdf({
    required BodyMeasurement measurement,
    required UserProfile profile,
    required WeightUnit unit,
  }) async {
    final m = measurement;
    final doc = pw.Document(
      title: 'Unique Health - Body Composition Report',
      author: 'Unique Health',
    );
    final dateText = DateFormat('dd MMM yyyy, HH:mm').format(m.timestamp);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Header bar
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: _cobaltSoft,
                borderRadius: pw.BorderRadius.circular(10),
                border: pw.Border.all(color: _line),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Unique Health',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: _cobalt,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Body Composition Analysis Report',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: _ink,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${profile.name}  |  ${profile.sex.label}, ${profile.age} yrs  |  ${profile.heightCm.round()} cm',
                        style: pw.TextStyle(fontSize: 10, color: _muted),
                      ),
                      pw.Text(
                        'Measured: $dateText${m.deviceName != null ? '  |  Device: ${m.deviceName}' : ''}',
                        style: pw.TextStyle(fontSize: 9.5, color: _muted),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: _line),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          '${m.bodyScore}',
                          style: pw.TextStyle(
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                            color: _cobalt,
                          ),
                        ),
                        pw.Text(
                          'Score / 100',
                          style: pw.TextStyle(fontSize: 8.5, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // Top summary tiles
            pw.Row(
              children: [
                _metricTile('Weight', unit.format(m.weightKg)),
                pw.SizedBox(width: 8),
                _metricTile('BMI', m.bmi.toStringAsFixed(1)),
                pw.SizedBox(width: 8),
                _metricTile(
                  'Body Fat',
                  m.isPregnancySafe
                      ? 'Pregnancy Safe'
                      : '${m.bodyFatPercent.toStringAsFixed(1)}%',
                ),
                pw.SizedBox(width: 8),
                _metricTile('Body Type', m.bodyTypeLabel),
              ],
            ),
            pw.SizedBox(height: 16),

            // Body Composition & Metabolic side by side
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: _sectionTable(
                    title: 'Body Composition Breakdown',
                    headers: const ['Metric', 'Value'],
                    rows: [
                      ['Total Body Water', '${unit.format(m.totalBodyWaterKg)} (${m.totalBodyWaterPercent.toStringAsFixed(1)}%)'],
                      ['Intracellular Water', unit.format(m.intracellularWaterKg)],
                      ['Extracellular Water', unit.format(m.extracellularWaterKg)],
                      ['Protein Mass', '${unit.format(m.proteinMassKg)} (${m.proteinPercent.toStringAsFixed(1)}%)'],
                      ['Bone / Minerals', unit.format(m.boneMassKg)],
                      ['Fat Mass', unit.format(m.fatMassKg)],
                      ['Lean Body Mass', unit.format(m.leanBodyMassKg)],
                      ['Skeletal Muscle', '${unit.format(m.skeletalMuscleMassKg)} (${m.muscleRatePercent.toStringAsFixed(1)}%)'],
                    ],
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: _sectionTable(
                    title: 'Metabolic & Wellness Metrics',
                    headers: const ['Metric', 'Value'],
                    rows: [
                      ['BMR (Basal Metabolic Rate)', '${m.bmrKcal} kcal'],
                      ['Metabolic Age', '${m.metabolicAge} yrs'],
                      ['Visceral Fat Index', m.visceralFatIndex.toStringAsFixed(1)],
                      ['Subcutaneous Fat', '${m.subcutaneousFatPercent.toStringAsFixed(1)}%'],
                      if (m.heartRateBpm != null)
                        ['Heart Rate', '${m.heartRateBpm} bpm'],
                      if (m.impedanceOhm != null)
                        ['Impedance (50 kHz)', '${m.impedanceOhm!.toStringAsFixed(0)} ohm'],
                    ],
                  ),
                ),
              ],
            ),

            if (m.segmental != null) ...[
              pw.SizedBox(height: 16),
              _sectionTable(
                title: '8-Electrode Segmental Analysis',
                headers: const ['Body Segment', 'Muscle Mass', 'Fat Mass'],
                rows: [
                  [
                    'Left Arm',
                    unit.format(m.segmental!.leftArmMuscleKg),
                    unit.format(m.segmental!.leftArmFatKg),
                  ],
                  [
                    'Right Arm',
                    unit.format(m.segmental!.rightArmMuscleKg),
                    unit.format(m.segmental!.rightArmFatKg),
                  ],
                  [
                    'Trunk',
                    unit.format(m.segmental!.trunkMuscleKg),
                    unit.format(m.segmental!.trunkFatKg),
                  ],
                  [
                    'Left Leg',
                    unit.format(m.segmental!.leftLegMuscleKg),
                    unit.format(m.segmental!.leftLegFatKg),
                  ],
                  [
                    'Right Leg',
                    unit.format(m.segmental!.rightLegMuscleKg),
                    unit.format(m.segmental!.rightLegFatKg),
                  ],
                ],
              ),
            ],

            pw.Spacer(),
            pw.Divider(color: _line),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    'Smart scale metrics are for wellness tracking only and are not intended for medical diagnosis.',
                    style: pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                ),
                pw.Text(
                  'Generated by Unique Health',
                  style: pw.TextStyle(fontSize: 8.5, color: _muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static pw.Widget _metricTile(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: _surfaceTint,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: _line),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: _muted)),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _sectionTable({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 11.5,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: rows,
          border: pw.TableBorder.all(color: _line, width: 0.6),
          headerStyle: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
          headerDecoration: pw.BoxDecoration(color: _surfaceTint),
          cellStyle: pw.TextStyle(fontSize: 9.5, color: _ink),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 5,
          ),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerRight,
            if (headers.length > 2) 2: pw.Alignment.centerRight,
          },
        ),
      ],
    );
  }
}
