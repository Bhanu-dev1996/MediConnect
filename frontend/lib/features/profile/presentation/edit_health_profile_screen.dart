import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/edit_health_profile_sheets.dart';
import 'package:mediconnect/features/profile/presentation/health_profile_data.dart';

class EditHealthProfileScreen extends ConsumerStatefulWidget {
  const EditHealthProfileScreen({
    super.key,
    this.initialSection = 'basic',
  });

  final String initialSection;

  @override
  ConsumerState<EditHealthProfileScreen> createState() =>
      _EditHealthProfileScreenState();
}

class _EditHealthProfileScreenState
    extends ConsumerState<EditHealthProfileScreen> {
  final _heightController = TextEditingController();
  final _lifestyleNotesController = TextEditingController();

  bool _loaded = false;
  bool _isSaving = false;
  String? _saveError;
  String? _heightError;
  late String _expandedSection;

  // Original snapshot for dirty tracking
  String _origBloodGroup = '';
  double? _origHeight;
  double? _origWeight;
  List<String> _origAllergies = const [];
  Map<String, AllergyDetail> _origAllergyMeta = const {};
  bool _origNoKnownConfirmed = false;
  List<ConditionItem> _origConditions = const [];
  String _origConditionsStatus = 'yes';
  List<SurgeryItem> _origSurgeries = const [];
  String _origSurgeriesStatus = 'yes';
  List<FamilyHistoryItem> _origFamilyHistory = const [];
  String _origFamilyStatus = 'yes';
  String _origActivity = 'Moderately active';
  String _origSmoking = 'Never smoked';
  String _origAlcohol = 'Occasionally';
  String _origDiet = 'No specific preference';
  String _origSleep = '7–8 hours';
  String _origLifestyleNotes = '';
  String _lastUpdatedIso = DateTime.now().toIso8601String();

  // Mutable working state
  String _bloodGroup = '';
  double? _weightKg;
  List<String> _allergies = [];
  Map<String, AllergyDetail> _allergyMeta = {};
  String _allergyStatus = 'not_provided'; // 'yes' | 'none' | 'not_provided'
  List<ConditionItem> _conditions = [];
  String _conditionsStatus = 'yes';
  List<SurgeryItem> _surgeries = [];
  String _surgeriesStatus = 'yes';
  List<FamilyHistoryItem> _familyHistory = [];
  String _familyStatus = 'yes';
  String _activity = 'Moderately active';
  String _smoking = 'Never smoked';
  String _alcohol = 'Occasionally';
  String _diet = 'No specific preference';
  String _sleep = '7–8 hours';

  @override
  void initState() {
    super.initState();
    _expandedSection =
        widget.initialSection.isEmpty ? 'basic' : widget.initialSection;
    _heightController.addListener(() {
      _validateHeightLive();
      if (mounted) setState(() {});
    });
    _lifestyleNotesController.addListener(() {
      if (mounted) setState(() {});
    });
    _initData();
  }

  @override
  void dispose() {
    _heightController.dispose();
    _lifestyleNotesController.dispose();
    super.dispose();
  }

  void _validateHeightLive() {
    final raw = _heightController.text.trim();
    if (raw.isEmpty) {
      _heightError = null;
      return;
    }
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed < 50 || parsed > 260) {
      _heightError = 'Enter a height between 50 and 260 cm.';
    } else {
      _heightError = null;
    }
  }

  Future<void> _initData() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    var data = await HealthProfileData.loadForUser(patient.id);
    if (!kUseMockData) {
      try {
        final remote =
            await ref.read(phase3ApiServiceProvider).fetchHealthProfile();
        data = await HealthProfileData.saveForUser(patient.id, remote.data);
      } catch (_) {}
    }
    if (!mounted) return;

    _origBloodGroup = patient.bloodGroup;
    _origHeight = data.heightCm;
    _origWeight = data.weightKg;
    _origAllergies = List<String>.from(patient.allergies);
    _origAllergyMeta = Map<String, AllergyDetail>.from(data.allergyMeta);
    _origNoKnownConfirmed = data.noKnownAllergiesConfirmed;
    _origConditions = List<ConditionItem>.from(data.conditions);
    _origConditionsStatus = data.conditions.isNotEmpty
        ? 'yes'
        : (data.conditionsReportingStatus == 'none' ? 'none' : 'not_provided');
    _origSurgeries = List<SurgeryItem>.from(data.surgeries);
    _origSurgeriesStatus = data.surgeries.isNotEmpty
        ? 'yes'
        : (data.surgeriesReportingStatus == 'none' ? 'none' : 'not_provided');
    _origFamilyHistory = List<FamilyHistoryItem>.from(data.familyHistory);
    _origFamilyStatus = data.familyHistory.isNotEmpty
        ? 'yes'
        : (data.familyReportingStatus == 'none' ? 'none' : 'not_provided');
    _origActivity = data.physicalActivity;
    _origSmoking = data.smokingStatus;
    _origAlcohol = data.alcoholConsumption;
    _origDiet = data.dietaryPreference;
    _origSleep = data.averageSleep;
    _origLifestyleNotes = data.lifestyleNotes;
    _lastUpdatedIso = data.lastUpdatedIso;

    _bloodGroup = _origBloodGroup;
    _weightKg = _origWeight;
    if (_origHeight != null) {
      _heightController.text = _origHeight! % 1 == 0
          ? _origHeight!.toStringAsFixed(0)
          : _origHeight!.toStringAsFixed(1);
    }
    _allergies = List<String>.from(_origAllergies);
    _allergyMeta = Map<String, AllergyDetail>.from(_origAllergyMeta);
    _allergyStatus = _origAllergies.isNotEmpty
        ? 'yes'
        : (_origNoKnownConfirmed ? 'none' : 'not_provided');
    _conditions = List<ConditionItem>.from(_origConditions);
    _conditionsStatus = _origConditionsStatus;
    _surgeries = List<SurgeryItem>.from(_origSurgeries);
    _surgeriesStatus = _origSurgeriesStatus;
    _familyHistory = List<FamilyHistoryItem>.from(_origFamilyHistory);
    _familyStatus = _origFamilyStatus;
    _activity = _origActivity;
    _smoking = _origSmoking;
    _alcohol = _origAlcohol;
    _diet = _origDiet;
    _sleep = _origSleep;
    _lifestyleNotesController.text = _origLifestyleNotes;

    setState(() => _loaded = true);
  }

  double? get _parsedHeight {
    final raw = _heightController.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  double? get _bmiPreview {
    final h = _parsedHeight;
    final w = _weightKg;
    if (h == null || w == null || h <= 0 || w <= 0) return null;
    final meters = h / 100.0;
    return w / (meters * meters);
  }

  bool get _basicEdited =>
      _bloodGroup != _origBloodGroup ||
      _parsedHeight != _origHeight ||
      _weightKg != _origWeight;

  bool get _allergiesEdited {
    final origStatus = _origAllergies.isNotEmpty
        ? 'yes'
        : (_origNoKnownConfirmed ? 'none' : 'not_provided');
    if (_allergyStatus != origStatus ||
        _allergies.length != _origAllergies.length) {
      return true;
    }
    for (var i = 0; i < _allergies.length; i++) {
      if (_allergies[i] != _origAllergies[i]) return true;
      final a = _allergyMeta[_allergies[i]];
      final b = _origAllergyMeta[_allergies[i]];
      if (a?.category != b?.category ||
          a?.severity != b?.severity ||
          a?.reaction != b?.reaction ||
          a?.notes != b?.notes) {
        return true;
      }
    }
    return false;
  }

  bool get _conditionsEdited {
    if (_conditionsStatus != _origConditionsStatus ||
        _conditions.length != _origConditions.length) {
      return true;
    }
    for (var i = 0; i < _conditions.length; i++) {
      if (_conditions[i].name != _origConditions[i].name ||
          _conditions[i].reportedSince != _origConditions[i].reportedSince ||
          _conditions[i].status != _origConditions[i].status ||
          _conditions[i].notes != _origConditions[i].notes) {
        return true;
      }
    }
    return false;
  }

  bool get _surgeriesEdited {
    if (_surgeriesStatus != _origSurgeriesStatus ||
        _surgeries.length != _origSurgeries.length) {
      return true;
    }
    for (var i = 0; i < _surgeries.length; i++) {
      if (_surgeries[i].name != _origSurgeries[i].name ||
          _surgeries[i].year != _origSurgeries[i].year ||
          _surgeries[i].hospital != _origSurgeries[i].hospital ||
          _surgeries[i].notes != _origSurgeries[i].notes) {
        return true;
      }
    }
    return false;
  }

  bool get _familyEdited {
    if (_familyStatus != _origFamilyStatus ||
        _familyHistory.length != _origFamilyHistory.length) {
      return true;
    }
    for (var i = 0; i < _familyHistory.length; i++) {
      if (_familyHistory[i].condition != _origFamilyHistory[i].condition ||
          _familyHistory[i].relationship !=
              _origFamilyHistory[i].relationship ||
          _familyHistory[i].notes != _origFamilyHistory[i].notes) {
        return true;
      }
    }
    return false;
  }

  bool get _lifestyleEdited =>
      _activity != _origActivity ||
      _smoking != _origSmoking ||
      _alcohol != _origAlcohol ||
      _diet != _origDiet ||
      _sleep != _origSleep ||
      _lifestyleNotesController.text.trim() != _origLifestyleNotes;

  bool get _hasChanges =>
      _basicEdited ||
      _allergiesEdited ||
      _conditionsEdited ||
      _surgeriesEdited ||
      _familyEdited ||
      _lifestyleEdited;

  int get _validationErrorCount {
    var count = 0;
    if (_heightError != null) count++;
    if (_allergyStatus == 'yes' && _allergies.isEmpty) count++;
    if (_conditionsStatus == 'yes' && _conditions.isEmpty) count++;
    if (_surgeriesStatus == 'yes' && _surgeries.isEmpty) count++;
    if (_familyStatus == 'yes' && _familyHistory.isEmpty) count++;
    return count;
  }

  Future<void> _handleCancel() async {
    if (!_hasChanges) {
      if (mounted) Navigator.of(context).pop(false);
      return;
    }
    final discard = await showDiscardHealthChangesSheet(context);
    if (discard && mounted) {
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _switchReportingStatus({
    required String target,
    required String sectionTitle,
    required String itemNoun,
    required bool hasItems,
    required VoidCallback apply,
    required VoidCallback clearItems,
  }) async {
    if (target != 'yes' && hasItems) {
      final label = target == 'none' ? 'No $itemNoun' : 'Not provided';
      final ok = await showReportingStatusChangeConfirmSheet(
        context,
        sectionTitle: sectionTitle,
        targetStatusLabel: label,
        itemNoun: itemNoun,
      );
      if (!ok || !mounted) return;
      setState(() {
        clearItems();
        apply();
      });
    } else {
      setState(apply);
    }
  }

  Future<void> _saveChanges(Patient patient) async {
    _validateHeightLive();
    if (_validationErrorCount > 0) {
      setState(() {
        if (_heightError != null) {
          _expandedSection = 'basic';
        } else if (_allergyStatus == 'yes' && _allergies.isEmpty) {
          _expandedSection = 'allergies';
        } else if (_conditionsStatus == 'yes' && _conditions.isEmpty) {
          _expandedSection = 'conditions';
        } else if (_surgeriesStatus == 'yes' && _surgeries.isEmpty) {
          _expandedSection = 'surgeries';
        } else {
          _expandedSection = 'family';
        }
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      final resolvedBg = _bloodGroup.isEmpty ? patient.bloodGroup : _bloodGroup;
      final savedAllergies =
          _allergyStatus == 'yes' ? _allergies : const <String>[];
      final savedConditions =
          _conditionsStatus == 'yes' ? _conditions : const <ConditionItem>[];
      final savedSurgeries =
          _surgeriesStatus == 'yes' ? _surgeries : const <SurgeryItem>[];
      final savedFamily =
          _familyStatus == 'yes' ? _familyHistory : const <FamilyHistoryItem>[];

      final nextHealthData = HealthProfileData(
        heightCm: _parsedHeight,
        weightKg: _weightKg,
        lastUpdatedIso: DateTime.now().toIso8601String(),
        allergyMeta: _allergyMeta,
        conditions: savedConditions,
        surgeries: savedSurgeries,
        familyHistory: savedFamily,
        physicalActivity: _activity,
        smokingStatus: _smoking,
        alcoholConsumption: _alcohol,
        dietaryPreference: _diet,
        averageSleep: _sleep,
        noKnownAllergiesConfirmed: _allergyStatus == 'none',
        conditionsReportingStatus: _conditionsStatus,
        surgeriesReportingStatus: _surgeriesStatus,
        familyReportingStatus: _familyStatus,
        lifestyleNotes: _lifestyleNotesController.text.trim(),
      );

      var savedToCache = nextHealthData;
      if (!kUseMockData) {
        final allergyDetails = [
          for (final name in savedAllergies)
            _allergyMeta[name] ?? AllergyDetail(name: name),
        ];
        savedToCache = await ref.read(phase3ApiServiceProvider).saveHealthProfile(
              bloodGroup: resolvedBg,
              data: nextHealthData,
              allergies: allergyDetails,
            );
      }

      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: patient.fullName,
            phone: patient.phone,
            bloodGroup: resolvedBg,
            allergies: savedAllergies,
            dateOfBirth: patient.dateOfBirth,
            gender: patient.gender,
          );
      await HealthProfileData.saveForUser(
        patient.id,
        savedToCache,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Health profile updated successfully.')),
        );
        Navigator.of(context).pop(true);
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError =
              "Couldn't save your health profile. Your unsaved edits are still preserved on this screen.";
        });
      }
    }
  }

  Widget _buildBasicSection(
    BuildContext context,
    String measuredDate,
    Color primaryColor,
    Color surfaceColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final bmi = _bmiPreview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Blood Group',
          style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final chosen = await showBloodGroupPickerSheet(
              context,
              current: _bloodGroup,
            );
            if (chosen != null && mounted) {
              setState(() => _bloodGroup = chosen);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceAlt : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bloodtype_outlined,
                  size: 18,
                  color: _bloodGroup.isEmpty ? subtleText : AppColors.error,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _bloodGroup.isEmpty ? 'Select blood group' : _bloodGroup,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          _bloodGroup.isEmpty ? FontWeight.w500 : FontWeight.w700,
                      color: _bloodGroup.isEmpty ? subtleText : null,
                    ),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: subtleText),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Height',
              style:
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (_heightController.text.isNotEmpty)
              InkWell(
                onTap: () => _heightController.clear(),
                child: Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _heightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: 'Enter your height',
            suffixText: 'cm',
            errorText: _heightError,
          ),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Latest Weight',
                        style: textTheme.labelSmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _weightKg != null
                            ? '${_weightKg!.toStringAsFixed(1)} kg'
                            : 'Not set',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        measuredDate,
                        style: textTheme.labelSmall?.copyWith(
                          color: subtleText,
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final res = await showUpdateWeightSheet(
                            context,
                            currentWeight: _weightKg,
                          );
                          if (res.updated && mounted) {
                            setState(() => _weightKg = res.weight);
                          }
                        },
                        child: Text(
                          'Update Weight',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: bmi != null
                        ? (isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFD8F6EF))
                        : (isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: bmi != null
                          ? (isDark
                              ? const Color(0xFF134E4A)
                              : const Color(0xFF99F6E4))
                          : borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'BMI Preview',
                        style: textTheme.labelSmall?.copyWith(
                          color: bmi != null ? primaryColor : subtleText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bmi != null
                            ? '${bmi.toStringAsFixed(1)} kg/m²'
                            : 'Not available',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: bmi != null ? primaryColor : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Informational',
                        style: textTheme.labelSmall?.copyWith(
                          color: subtleText,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAllergiesSection(
    BuildContext context,
    Color primaryColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Do you have any known allergies?',
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 10),
        _ReportingOptionTile(
          label: 'Yes, I have allergies.',
          selected: _allergyStatus == 'yes',
          onTap: () => _switchReportingStatus(
            target: 'yes',
            sectionTitle: 'Allergies',
            itemNoun: 'allergies',
            hasItems: false,
            apply: () => _allergyStatus = 'yes',
            clearItems: () {},
          ),
        ),
        _ReportingOptionTile(
          label: 'No known allergies.',
          selected: _allergyStatus == 'none',
          onTap: () => _switchReportingStatus(
            target: 'none',
            sectionTitle: 'Allergies',
            itemNoun: 'allergies',
            hasItems: _allergies.isNotEmpty,
            apply: () => _allergyStatus = 'none',
            clearItems: () => _allergies.clear(),
          ),
        ),
        _ReportingOptionTile(
          label: 'Not provided.',
          selected: _allergyStatus == 'not_provided',
          onTap: () => _switchReportingStatus(
            target: 'not_provided',
            sectionTitle: 'Allergies',
            itemNoun: 'allergies',
            hasItems: _allergies.isNotEmpty,
            apply: () => _allergyStatus = 'not_provided',
            clearItems: () => _allergies.clear(),
          ),
        ),
        if (_allergyStatus == 'none')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'You have explicitly indicated that you have no known allergies.',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          )
        else if (_allergyStatus == 'not_provided')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Allergy information has not been provided yet.',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          )
        else ...[
          const SizedBox(height: 8),
          if (_allergies.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Allergen name is required when "Yes, I have allergies" is selected.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontSize: 11.5,
                ),
              ),
            )
          else
            for (final item in _allergies) ...[
              Builder(
                builder: (_) {
                  final detail = _allergyMeta[item] ??
                      AllergyDetail(name: item);
                  final isSevere = detail.severity.toLowerCase() == 'severe';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSevere
                          ? (isDark
                              ? const Color(0xFF3A181B)
                              : const Color(0xFFFEF2F2))
                          : (isDark
                              ? const Color(0xFF2B2412)
                              : const Color(0xFFFFFCEB)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSevere
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${detail.category} · ${detail.severity}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                  fontSize: 11.5,
                                ),
                              ),
                              Text(
                                'Reaction: ${detail.reaction}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final edited = await showAllergyEditorSheet(
                              context,
                              initial: detail,
                            );
                            if (edited != null && mounted) {
                              setState(() {
                                final idx = _allergies.indexOf(item);
                                if (idx != -1) _allergies[idx] = edited.name;
                                _allergyMeta.remove(item);
                                _allergyMeta[edited.name] = edited;
                              });
                            }
                          },
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 16,
                            color: primaryColor,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final confirmed = await showRemoveEntryConfirmSheet(
                              context,
                              title: 'Remove this allergy?',
                              message:
                                  'This allergy will be removed from your health profile when you save your changes.',
                              removeLabel: 'Remove Allergy',
                              keepLabel: 'Keep Allergy',
                            );
                            if (confirmed && mounted) {
                              setState(() => _allergies.remove(item));
                            }
                          },
                          icon: const Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          OutlinedButton.icon(
            onPressed: () async {
              final added = await showAllergyEditorSheet(context);
              if (added != null && mounted) {
                setState(() {
                  if (!_allergies.contains(added.name)) {
                    _allergies.add(added.name);
                  }
                  _allergyMeta[added.name] = added;
                });
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Allergy'),
          ),
        ],
      ],
    );
  }

  Widget _buildConditionsSection(
    BuildContext context,
    Color primaryColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Do you have any medical conditions you would like to record?',
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 10),
        _ReportingOptionTile(
          label: 'Yes, add medical conditions.',
          selected: _conditionsStatus == 'yes',
          onTap: () => _switchReportingStatus(
            target: 'yes',
            sectionTitle: 'Medical Conditions',
            itemNoun: 'conditions',
            hasItems: false,
            apply: () => _conditionsStatus = 'yes',
            clearItems: () {},
          ),
        ),
        _ReportingOptionTile(
          label: 'No conditions to report.',
          selected: _conditionsStatus == 'none',
          onTap: () => _switchReportingStatus(
            target: 'none',
            sectionTitle: 'Medical Conditions',
            itemNoun: 'conditions',
            hasItems: _conditions.isNotEmpty,
            apply: () => _conditionsStatus = 'none',
            clearItems: () => _conditions.clear(),
          ),
        ),
        _ReportingOptionTile(
          label: 'Not provided.',
          selected: _conditionsStatus == 'not_provided',
          onTap: () => _switchReportingStatus(
            target: 'not_provided',
            sectionTitle: 'Medical Conditions',
            itemNoun: 'conditions',
            hasItems: _conditions.isNotEmpty,
            apply: () => _conditionsStatus = 'not_provided',
            clearItems: () => _conditions.clear(),
          ),
        ),
        if (_conditionsStatus == 'yes') ...[
          const SizedBox(height: 8),
          if (_conditions.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Add at least one condition or select "No conditions to report."',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontSize: 11.5,
                ),
              ),
            )
          else
            for (var i = 0; i < _conditions.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _conditions[i].name,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_conditions[i].status} · Reported since ${_conditions[i].reportedSince}',
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final edited = await showConditionEditorSheet(
                          context,
                          initial: _conditions[i],
                        );
                        if (edited != null && mounted) {
                          setState(() => _conditions[i] = edited);
                        }
                      },
                      icon: Icon(
                        LucideIcons.pencil,
                        size: 16,
                        color: primaryColor,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _conditions.removeAt(i)),
                      icon: const Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
          OutlinedButton.icon(
            onPressed: () async {
              final added = await showConditionEditorSheet(context);
              if (added != null && mounted) {
                setState(() => _conditions.add(added));
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Condition'),
          ),
        ],
      ],
    );
  }

  Widget _buildSurgeriesSection(
    BuildContext context,
    Color primaryColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Have you had any surgeries or medical procedures you would like to record?',
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 10),
        _ReportingOptionTile(
          label: 'Yes, add surgical history.',
          selected: _surgeriesStatus == 'yes',
          onTap: () => _switchReportingStatus(
            target: 'yes',
            sectionTitle: 'Surgical History',
            itemNoun: 'procedures',
            hasItems: false,
            apply: () => _surgeriesStatus = 'yes',
            clearItems: () {},
          ),
        ),
        _ReportingOptionTile(
          label: 'No surgeries to report.',
          selected: _surgeriesStatus == 'none',
          onTap: () => _switchReportingStatus(
            target: 'none',
            sectionTitle: 'Surgical History',
            itemNoun: 'procedures',
            hasItems: _surgeries.isNotEmpty,
            apply: () => _surgeriesStatus = 'none',
            clearItems: () => _surgeries.clear(),
          ),
        ),
        _ReportingOptionTile(
          label: 'Not provided.',
          selected: _surgeriesStatus == 'not_provided',
          onTap: () => _switchReportingStatus(
            target: 'not_provided',
            sectionTitle: 'Surgical History',
            itemNoun: 'procedures',
            hasItems: _surgeries.isNotEmpty,
            apply: () => _surgeriesStatus = 'not_provided',
            clearItems: () => _surgeries.clear(),
          ),
        ),
        if (_surgeriesStatus == 'yes') ...[
          const SizedBox(height: 8),
          if (_surgeries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Add a procedure or select "No surgeries to report."',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontSize: 11.5,
                ),
              ),
            )
          else
            for (var i = 0; i < _surgeries.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_surgeries[i].name} — ${_surgeries[i].year}',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_surgeries[i].hospital.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Facility: ${_surgeries[i].hospital}',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final res = await showSurgeryEditorSheet(
                          context,
                          initial: _surgeries[i],
                        );
                        if (!mounted) return;
                        if (res.deleted) {
                          setState(() => _surgeries.removeAt(i));
                        } else if (res.item != null) {
                          setState(() => _surgeries[i] = res.item!);
                        }
                      },
                      icon: Icon(
                        LucideIcons.pencil,
                        size: 16,
                        color: primaryColor,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _surgeries.removeAt(i)),
                      icon: const Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
          OutlinedButton.icon(
            onPressed: () async {
              final res = await showSurgeryEditorSheet(context);
              if (res.item != null && mounted) {
                setState(() => _surgeries.add(res.item!));
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Procedure'),
          ),
        ],
      ],
    );
  }

  Widget _buildFamilySection(
    BuildContext context,
    Color primaryColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reporting status',
          style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _ReportingOptionTile(
          label: 'Has family medical history',
          selected: _familyStatus == 'yes',
          onTap: () => _switchReportingStatus(
            target: 'yes',
            sectionTitle: 'Family Medical History',
            itemNoun: 'entries',
            hasItems: false,
            apply: () => _familyStatus = 'yes',
            clearItems: () {},
          ),
        ),
        _ReportingOptionTile(
          label: 'No known family medical history',
          selected: _familyStatus == 'none',
          onTap: () => _switchReportingStatus(
            target: 'none',
            sectionTitle: 'Family Medical History',
            itemNoun: 'entries',
            hasItems: _familyHistory.isNotEmpty,
            apply: () => _familyStatus = 'none',
            clearItems: () => _familyHistory.clear(),
          ),
        ),
        _ReportingOptionTile(
          label: 'Not provided',
          selected: _familyStatus == 'not_provided',
          onTap: () => _switchReportingStatus(
            target: 'not_provided',
            sectionTitle: 'Family Medical History',
            itemNoun: 'entries',
            hasItems: _familyHistory.isNotEmpty,
            apply: () => _familyStatus = 'not_provided',
            clearItems: () => _familyHistory.clear(),
          ),
        ),
        if (_familyStatus == 'yes') ...[
          const SizedBox(height: 8),
          if (_familyHistory.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Add a family history entry or choose another status.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontSize: 11.5,
                ),
              ),
            )
          else
            for (var i = 0; i < _familyHistory.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _familyHistory[i].condition,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : const Color(0xFFD8F6EF),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _familyHistory[i].relationCategory,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_familyHistory[i].notes.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              _familyHistory[i].notes,
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final res = await showFamilyHistoryEditorSheet(
                          context,
                          initial: _familyHistory[i],
                        );
                        if (!mounted) return;
                        if (res.deleted) {
                          setState(() => _familyHistory.removeAt(i));
                        } else if (res.item != null) {
                          setState(() => _familyHistory[i] = res.item!);
                        }
                      },
                      icon: Icon(
                        LucideIcons.pencil,
                        size: 16,
                        color: primaryColor,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setState(() => _familyHistory.removeAt(i)),
                      icon: const Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
          OutlinedButton.icon(
            onPressed: () async {
              final res = await showFamilyHistoryEditorSheet(context);
              if (res.item != null && mounted) {
                setState(() => _familyHistory.add(res.item!));
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Family History'),
          ),
        ],
      ],
    );
  }

  Widget _buildLifestyleSection(
    BuildContext context,
    Color primaryColor,
    Color borderColor,
    Color subtleText,
    bool isDark,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LifestyleChipGroup(
          label: 'Smoking status',
          options: const [
            'Never smoked',
            'Former smoker',
            'Occasional',
            'Current smoker',
            'Prefer not to say',
          ],
          selected: _smoking,
          onSelect: (v) => setState(() => _smoking = v),
        ),
        const SizedBox(height: 14),
        _LifestyleChipGroup(
          label: 'Alcohol consumption',
          options: const [
            'None',
            'Occasionally',
            'Moderately',
            'Regularly',
            'Prefer not to say',
          ],
          selected: _alcohol,
          onSelect: (v) => setState(() => _alcohol = v),
        ),
        const SizedBox(height: 14),
        _LifestyleChipGroup(
          label: 'Exercise frequency',
          options: const [
            'Sedentary',
            'Lightly active',
            'Moderately active',
            'Very active',
          ],
          selected: _activity,
          onSelect: (v) => setState(() => _activity = v),
        ),
        const SizedBox(height: 14),
        _LifestyleChipGroup(
          label: 'Average sleep duration',
          options: const [
            '< 5 hours',
            '5–6 hours',
            '7–8 hours',
            '8+ hours',
          ],
          selected: _sleep,
          onSelect: (v) => setState(() => _sleep = v),
        ),
        const SizedBox(height: 14),
        Text(
          'Dietary preference',
          style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final chosen = await showDietaryPreferencesSheet(
              context,
              current: _diet,
            );
            if (chosen != null && mounted) {
              setState(() => _diet = chosen);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceAlt : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.utensils, size: 17, color: primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _diet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: subtleText),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Additional notes (Optional)',
          style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _lifestyleNotesController,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Add routine or lifestyle notes...',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    if (patient == null || !_loaded) {
      return const _EditHealthProfileSkeleton();
    }

    final parsedUpdated = DateTime.tryParse(_lastUpdatedIso);
    final measuredDate = parsedUpdated != null
        ? DateFormat('dd MMM y').format(parsedUpdated)
        : '09 Dec 2026';

    final heightText = _parsedHeight != null
        ? '${_parsedHeight!.toStringAsFixed(0)} cm'
        : '--';
    final weightText =
        _weightKg != null ? '${_weightKg!.toStringAsFixed(1)} kg' : '--';
    final bgSummary = _bloodGroup.isEmpty ? 'Not set' : _bloodGroup;
    final basicSummary = '$bgSummary · $heightText · $weightText';
    final allergySummary = switch (_allergyStatus) {
      'yes' =>
        '${_allergies.length} ${_allergies.length == 1 ? 'allergy' : 'allergies'} reported',
      'none' => 'No known allergies',
      _ => 'Not provided',
    };
    final conditionSummary = switch (_conditionsStatus) {
      'yes' =>
        '${_conditions.length} ${_conditions.length == 1 ? 'condition' : 'conditions'} reported',
      'none' => 'No conditions',
      _ => 'Not provided',
    };
    final surgerySummary = switch (_surgeriesStatus) {
      'yes' =>
        '${_surgeries.length} ${_surgeries.length == 1 ? 'procedure' : 'procedures'}',
      'none' => 'No surgeries',
      _ => 'Not provided',
    };
    final familySummary = switch (_familyStatus) {
      'yes' => _familyHistory.isEmpty
          ? 'Has family history'
          : '${_familyHistory.first.relationDisplay} — ${_familyHistory.first.condition}',
      'none' => 'No known family history',
      _ => 'Not provided',
    };
    final lifestyleSummary = '$_activity · $_smoking · $_sleep';

    final errorCount = _validationErrorCount;

    final statusBanners = <Widget>[
      if (_saveError != null) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF3A181B) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Couldn't save your health profile",
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _saveError!,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isSaving ? null : () => _saveChanges(patient),
                  child: const Text('Retry Save'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (errorCount > 0) ...[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF3A181B) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: AppColors.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Please review $errorCount ${errorCount == 1 ? 'field' : 'fields'} highlighted below before saving.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];

    final sections = [
      (
        id: 'basic',
        icon: LucideIcons.activity,
        iconBg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
        iconColor: primaryColor,
        title: 'Basic Health Information',
        subtitle: basicSummary,
        edited: _basicEdited,
        child: _buildBasicSection(
          context,
          measuredDate,
          primaryColor,
          surfaceColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
      (
        id: 'allergies',
        icon: LucideIcons.wind,
        iconBg: isDark ? const Color(0xFF3E3216) : const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFB45309),
        title: 'Allergies',
        subtitle: allergySummary,
        edited: _allergiesEdited,
        child: _buildAllergiesSection(
          context,
          primaryColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
      (
        id: 'conditions',
        icon: LucideIcons.stethoscope,
        iconBg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
        iconColor: primaryColor,
        title: 'Medical Conditions',
        subtitle: conditionSummary,
        edited: _conditionsEdited,
        child: _buildConditionsSection(
          context,
          primaryColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
      (
        id: 'surgeries',
        icon: LucideIcons.activity,
        iconBg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
        iconColor: primaryColor,
        title: 'Surgical History',
        subtitle: surgerySummary,
        edited: _surgeriesEdited,
        child: _buildSurgeriesSection(
          context,
          primaryColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
      (
        id: 'family',
        icon: LucideIcons.users,
        iconBg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
        iconColor: primaryColor,
        title: 'Family Medical History',
        subtitle: familySummary,
        edited: _familyEdited,
        child: _buildFamilySection(
          context,
          primaryColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
      (
        id: 'lifestyle',
        icon: LucideIcons.moon,
        iconBg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
        iconColor: primaryColor,
        title: 'Lifestyle Information',
        subtitle: lifestyleSummary,
        edited: _lifestyleEdited,
        child: _buildLifestyleSection(
          context,
          primaryColor,
          borderColor,
          subtleText,
          isDark,
        ),
      ),
    ];

    final controlBanner = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF134E4A) : const Color(0xFF99F6E4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 18, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "You're in control.",
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'All health information is optional. Share only what you feel comfortable providing.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final medCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(LucideIcons.pill, size: 18, color: primaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Manage your medications',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Coming Soon',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: subtleText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Add and manage prescription & supplement lists.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              if (GoRouter.maybeOf(context) != null) {
                context.push('/medications');
              }
            },
            child: Text(
              'Manage',
              style: TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: 68,
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _handleCancel,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 19),
              ),
            ),
          ),
        ),
        title: Text(
          'Edit Health Profile',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          if (isWide) {
            final active = sections.firstWhere(
              (s) => s.id == _expandedSection,
              orElse: () => sections.first,
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 280,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        controlBanner,
                        const SizedBox(height: 14),
                        Container(
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            children: [
                              for (final s in sections)
                                ListTile(
                                  selected: s.id == active.id,
                                  selectedTileColor: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : const Color(0xFFD8F6EF),
                                  leading: Icon(s.icon, size: 18, color: primaryColor),
                                  title: Text(
                                    s.title,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  onTap: () =>
                                      setState(() => _expandedSection = s.id),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(8, 16, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...statusBanners,
                              _EditAccordionCard(
                                icon: active.icon,
                                iconBg: active.iconBg,
                                iconColor: active.iconColor,
                                title: active.title,
                                subtitle: active.subtitle,
                                edited: active.edited,
                                expanded: true,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                onToggle: () {},
                                child: active.child,
                              ),
                              const SizedBox(height: 12),
                              medCard,
                            ],
                          ),
                        ),
                      ),
                      _BottomSaveBar(
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                        hasChanges: _hasChanges,
                        isSaving: _isSaving,
                        hasError: _saveError != null,
                        onSave: () => _saveChanges(patient),
                        onCancel: _handleCancel,
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...statusBanners,
                      Text(
                        "Let's update your health information.",
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Keep your personal health details organized and up to date.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 14),
                      controlBanner,
                      const SizedBox(height: 16),
                      for (final s in sections) ...[
                        _EditAccordionCard(
                          icon: s.icon,
                          iconBg: s.iconBg,
                          iconColor: s.iconColor,
                          title: s.title,
                          subtitle: s.subtitle,
                          edited: s.edited,
                          expanded: _expandedSection == s.id,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          onToggle: () => setState(() {
                            _expandedSection =
                                _expandedSection == s.id ? '' : s.id;
                          }),
                          child: s.child,
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 2),
                      medCard,
                    ],
                  ),
                ),
              ),
              _BottomSaveBar(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                hasChanges: _hasChanges,
                isSaving: _isSaving,
                hasError: _saveError != null,
                onSave: () => _saveChanges(patient),
                onCancel: _handleCancel,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReportingOptionTile extends StatelessWidget {
  const _ReportingOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.secondary : AppColors.primary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF))
                : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? primary : border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? primary : null,
                  ),
                ),
              ),
              if (selected)
                Icon(LucideIcons.circleCheck, size: 17, color: primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _LifestyleChipGroup extends StatelessWidget {
  const _LifestyleChipGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.secondary : AppColors.primary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final opt in options)
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onSelect(opt),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: selected == opt ? primary : null,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected == opt ? primary : border,
                    ),
                  ),
                  child: Text(
                    opt,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          selected == opt ? FontWeight.w700 : FontWeight.w500,
                      color: selected == opt ? Colors.white : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BottomSaveBar extends StatelessWidget {
  const _BottomSaveBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.hasChanges,
    required this.isSaving,
    required this.hasError,
    required this.onSave,
    required this.onCancel,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final bool hasChanges;
  final bool isSaving;
  final bool hasError;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: (!hasChanges || isSaving) ? null : onSave,
                icon: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  isSaving
                      ? 'Saving Health Profile...'
                      : (hasError ? 'Retry Save' : 'Save Health Profile'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: isSaving ? null : onCancel,
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: subtleText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditHealthProfileSkeleton extends StatelessWidget {
  const _EditHealthProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    final mintColor =
        isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Edit Health Profile'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 22,
              width: 220,
              decoration: BoxDecoration(
                color: boxColor,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 14,
              decoration: BoxDecoration(
                color: boxColor,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              height: 68,
              decoration: BoxDecoration(
                color: mintColor,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < 4; i++) ...[
              Container(
                height: i == 0 ? 150 : 62,
                decoration: BoxDecoration(
                  color: boxColor.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditAccordionCard extends StatelessWidget {
  const _EditAccordionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.edited,
    required this.expanded,
    required this.surfaceColor,
    required this.borderColor,
    required this.onToggle,
    required this.child,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool edited;
  final bool expanded;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 18, color: iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (edited) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3E3216)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Edited',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: Column(
                      children: [
                        Divider(height: 1, color: borderColor),
                        const SizedBox(height: 14),
                        child,
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
