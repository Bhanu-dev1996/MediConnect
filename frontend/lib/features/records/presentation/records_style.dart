import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/medical_record.dart';

class RecordCategoryVisual {
  const RecordCategoryVisual({
    required this.icon,
    required this.accent,
    required this.tint,
    required this.description,
  });

  final IconData icon;
  final Color accent;
  final Color tint;
  final String description;
}

const List<RecordCategory> primaryBrowseCategories = [
  RecordCategory.prescription,
  RecordCategory.labResult,
  RecordCategory.imaging,
  RecordCategory.dischargeSummary,
  RecordCategory.visitSummary,
  RecordCategory.vaccination,
];

const List<RecordCategory> browseDocumentCategories = [
  RecordCategory.prescription,
  RecordCategory.labResult,
  RecordCategory.imaging,
  RecordCategory.dischargeSummary,
  RecordCategory.visitSummary,
  RecordCategory.vaccination,
  RecordCategory.healthCheckup,
  RecordCategory.medicalCertificate,
  RecordCategory.other,
];

const List<RecordCategory> extendedBrowseCategories = [
  RecordCategory.healthCheckup,
  RecordCategory.vitals,
  RecordCategory.medicalCertificate,
  RecordCategory.other,
];

RecordCategoryVisual recordCategoryVisual(
  RecordCategory category, {
  required bool isDark,
}) {
  return switch (category) {
    RecordCategory.prescription => RecordCategoryVisual(
        icon: LucideIcons.pill,
        accent: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
        tint: isDark ? const Color(0xFF0E2F26) : const Color(0xFFD1FAE5),
        description: 'Medication prescriptions and treatment instructions.',
      ),
    RecordCategory.labResult => RecordCategoryVisual(
        icon: LucideIcons.flaskConical,
        accent: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
        tint: isDark ? const Color(0xFF13263E) : const Color(0xFFDBEAFE),
        description: 'Blood tests and laboratory investigations.',
      ),
    RecordCategory.imaging => RecordCategoryVisual(
        icon: LucideIcons.scanLine,
        accent: isDark ? const Color(0xFFC084FC) : const Color(0xFF7C3AED),
        tint: isDark ? const Color(0xFF27183D) : const Color(0xFFF3E8FF),
        description: 'X-rays, MRI, CT and ultrasound reports.',
      ),
    RecordCategory.dischargeSummary => RecordCategoryVisual(
        icon: LucideIcons.fileText,
        accent: isDark ? const Color(0xFFF472B6) : const Color(0xFFDB2777),
        tint: isDark ? const Color(0xFF361529) : const Color(0xFFFCE7F3),
        description: 'Hospital discharge and treatment summaries.',
      ),
    RecordCategory.visitSummary => RecordCategoryVisual(
        icon: LucideIcons.stethoscope,
        accent: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
        tint: isDark ? const Color(0xFF0F293A) : const Color(0xFFE0F2FE),
        description: 'Doctor consultation notes and visit summaries.',
      ),
    RecordCategory.vaccination => RecordCategoryVisual(
        icon: Icons.vaccines_outlined,
        accent: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
        tint: isDark ? const Color(0xFF36270B) : const Color(0xFFFEF3C7),
        description: 'Vaccination records and immunization certificates.',
      ),
    RecordCategory.healthCheckup => RecordCategoryVisual(
        icon: LucideIcons.heartPulse,
        accent: isDark ? AppColors.secondary : AppColors.primary,
        tint: isDark ? const Color(0xFF12322F) : const Color(0xFFCCFBF1),
        description: 'Routine health assessments and screening reports.',
      ),
    RecordCategory.vitals => RecordCategoryVisual(
        icon: Icons.monitor_heart_outlined,
        accent: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
        tint: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
        description: 'Recorded blood pressure, heart rate and vitals logs.',
      ),
    RecordCategory.medicalCertificate => RecordCategoryVisual(
        icon: LucideIcons.badgeCheck,
        accent: isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9),
        tint: isDark ? const Color(0xFF241B40) : const Color(0xFFEDE9FE),
        description: 'Medical fitness, leave and other health certificates.',
      ),
    RecordCategory.other => RecordCategoryVisual(
        icon: LucideIcons.folder,
        accent: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
        tint: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        description: 'Additional health-related documents.',
      ),
  };
}

String recordFileTypeLabel(MedicalRecord record) {
  final raw = (record.attachmentLabel ?? '').trim().toLowerCase();
  if (raw.endsWith('.jpg') || raw.endsWith('.jpeg')) return 'JPG';
  if (raw.endsWith('.png')) return 'PNG';
  if (raw.endsWith('.pdf')) return 'PDF';
  if (raw.isNotEmpty) return 'DOC';
  return 'NOTE';
}

String formatRecordFileSummary(MedicalRecord record) {
  final attachment = (record.attachmentLabel ?? '').trim();
  if (attachment.isEmpty) {
    return record.findings.isEmpty
        ? 'Clinical Note • Summary only'
        : 'Clinical Data • ${record.findings.length} ${record.findings.length == 1 ? 'finding' : 'findings'}';
  }
  final ext = recordFileTypeLabel(record);
  return '$ext • 1 file';
}
