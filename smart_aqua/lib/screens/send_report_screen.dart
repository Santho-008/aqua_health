import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/location_data.dart';

class SendReportScreen extends StatefulWidget {
  const SendReportScreen({super.key});

  @override
  State<SendReportScreen> createState() => _SendReportScreenState();
}

class _SendReportScreenState extends State<SendReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  // Controllers
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _waterSourceController = TextEditingController();
  final _waterDetailsController = TextEditingController();
  final _customSymptomController = TextEditingController();

  String? _selectedState;
  String? _selectedDistrict;
  String? _selectedSubDistrict;
  String? _selectedWaterBody;

  List<String> _districts = [];
  bool _hasSubDistricts = false;
  List<String> _subDistricts = [];
  List<String> _locationWaterBodies = [];

  String _waterUse = 'Drinking';
  String _waterSource = 'Tap Water';
  List<String> _selectedSymptoms = [];
  bool _isLoading = false;

  // ── Location string getter ──────────────────────────────────────────────
  String get _locationString => [
        _selectedState,
        _selectedDistrict,
        if (_selectedSubDistrict != null) _selectedSubDistrict,
      ].where((e) => e != null).join(', ');

  final List<String> _symptomsList = [
    'Fever',
    'Nausea',
    'Fatigue',
    'Diarrhea',
    'Vomiting',
    'Skin Rash',
    'Joint Pain',
    'Stiffness in Joints',
    'Bone Pain',
    'Back Pain',
    'Difficulty Walking',
    'Dental Stains',
    'Headache',
    'Stomach Pain',
    'Dizziness',
  ];

  final List<String> _waterSources = [
    'Tap Water',
    'Borewell',
    'River',
    'Lake',
    'Rainwater',
    'Tanker',
    'Other'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _phoneController.dispose();
    _waterSourceController.dispose();
    _waterDetailsController.dispose();
    _customSymptomController.dispose();
    super.dispose();
  }

  void _onStateChanged(String? state) {
    setState(() {
      _selectedState = state;
      _selectedDistrict = null;
      _selectedSubDistrict = null;
      _selectedWaterBody = null;

      _districts = [];
      _subDistricts = [];
      _locationWaterBodies = [];
      _hasSubDistricts = false;

      if (state != null && locationData[state] != null) {
        _districts =
            (locationData[state] as Map<String, dynamic>).keys.toList();
      }
    });
  }

  void _onDistrictChanged(String? district) {
    setState(() {
      _selectedDistrict = district;
      _selectedSubDistrict = null;
      _selectedWaterBody = null;

      _subDistricts = [];
      _locationWaterBodies = [];
      _hasSubDistricts = false;

      if (_selectedState != null && district != null) {
        final districtData =
            locationData[_selectedState]![district] as Map<String, dynamic>?;
        if (districtData != null) {
          _hasSubDistricts = districtData['hasSubDistricts'] ?? false;
          if (_hasSubDistricts) {
            final subMap =
                districtData['subDistricts'] as Map<String, dynamic>?;
            if (subMap != null) {
              _subDistricts = subMap.keys.toList();
            }
          } else {
            _locationWaterBodies =
                List<String>.from(districtData['waterBodies'] ?? []);
          }
        }
      }
    });
  }

  void _onSubDistrictChanged(String? subDistrict) {
    setState(() {
      _selectedSubDistrict = subDistrict;
      _selectedWaterBody = null;
      _locationWaterBodies = [];

      if (_selectedState != null &&
          _selectedDistrict != null &&
          subDistrict != null) {
        final districtData = locationData[_selectedState]![_selectedDistrict]
            as Map<String, dynamic>?;
        if (districtData != null) {
          final subMap = districtData['subDistricts'] as Map<String, dynamic>?;
          if (subMap != null && subMap.containsKey(subDistrict)) {
            _locationWaterBodies = List<String>.from(subMap[subDistrict] ?? []);
          }
        }
      }
    });
  }

  void _addCustomSymptom() {
    final s = _customSymptomController.text.trim();
    if (s.isEmpty) return;
    if (!_selectedSymptoms.contains(s)) {
      setState(() => _selectedSymptoms.add(s));
    }
    _customSymptomController.clear();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedState == null) {
      _snack('Please select a State');
      return;
    }
    if (_selectedDistrict == null) {
      _snack('Please select a District');
      return;
    }
    if (_hasSubDistricts && _selectedSubDistrict == null) {
      _snack('Please select a Sub-district / Region');
      return;
    }
    if (_locationWaterBodies.isNotEmpty && _selectedWaterBody == null) {
      _snack('Please select a Water Body');
      return;
    }
    if (_selectedSymptoms.isEmpty) {
      _snack('Please select at least one symptom');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      await _supabase.from('patient_reports').insert({
        'user_id':       user?.uid,
        'user_email':    user?.email,
        'name':          _nameController.text.trim(),
        'age':           int.tryParse(_ageController.text.trim()),
        'phone':         _phoneController.text.trim(),
        'location':      _locationString,
        'state':         _selectedState,
        'district':      _selectedDistrict,
        'sub_district':  _selectedSubDistrict,
        'water_body':    _selectedWaterBody,
        'water_use':     _waterUse,
        'water_source':  _waterSource,
        'water_details': _waterDetailsController.text.trim(),
        'symptoms':      _selectedSymptoms,
        'status':        'pending',
        'created_at':    DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      _showSuccess();
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String msg, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? Colors.green : Colors.redAccent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  void _showSuccess() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                shape: BoxShape.circle),
            child: const Icon(Icons.check_circle_rounded,
                color: Colors.green, size: 60),
          ),
          const SizedBox(height: 16),
          const Text('Report Submitted!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Your health report has been sent.\nAdmin will review and verify it shortly.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, height: 1.5),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Back to Home',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FF),
      appBar: AppBar(
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        title: const Text('Send Health Report',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Section 1: Personal Details ──
              _sectionTitle('👤 Personal Details'),
              const SizedBox(height: 12),
              _card(
                  child: Column(children: [
                _field(
                  controller: _nameController,
                  label: 'Full Name *',
                  icon: Icons.person_rounded,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Name is required'
                      : null,
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                      child: _field(
                    controller: _ageController,
                    label: 'Age *',
                    icon: Icons.cake_rounded,
                    isNumber: true,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      if (int.tryParse(v) == null) return 'Invalid';
                      return null;
                    },
                  )),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _field(
                    controller: _phoneController,
                    label: 'Phone *',
                    icon: Icons.phone_rounded,
                    isNumber: true,
                    maxLength: 10,
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (v.length != 10) return '10 digits';
                      return null;
                    },
                  )),
                ]),
                const SizedBox(height: 14),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _dropdownField(
                        label: 'State',
                        isRequired: true,
                        hint: 'Select State',
                        value: _selectedState,
                        items: locationData.keys.toList(),
                        onChanged: _onStateChanged,
                        validator: (v) => v == null ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dropdownField(
                        label: 'District',
                        isRequired: false,
                        hint: 'Select District',
                        value: _selectedDistrict,
                        items: _districts,
                        onChanged: _onDistrictChanged,
                        validator: (v) {
                          if (_districts.isNotEmpty && v == null)
                            return 'Required';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                if ((_hasSubDistricts && _subDistricts.isNotEmpty) ||
                    _locationWaterBodies.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_hasSubDistricts && _subDistricts.isNotEmpty)
                        Expanded(
                          child: _dropdownField(
                            label: 'Sub-district / Region',
                            isRequired: true,
                            hint: 'Select Region',
                            value: _selectedSubDistrict,
                            items: _subDistricts,
                            onChanged: _onSubDistrictChanged,
                            validator: (v) => v == null ? 'Required' : null,
                          ),
                        )
                      else
                        const Expanded(child: SizedBox()),
                      const SizedBox(width: 12),
                      if (_locationWaterBodies.isNotEmpty)
                        Expanded(
                          child: _dropdownField(
                            label: 'Water Body',
                            isRequired: true,
                            hint: 'Select Water Body',
                            value: _selectedWaterBody,
                            items: _locationWaterBodies,
                            onChanged: (v) =>
                                setState(() => _selectedWaterBody = v),
                            validator: (v) => v == null ? 'Required' : null,
                          ),
                        )
                      else
                        const Expanded(child: SizedBox()),
                    ],
                  ),
                ],
              ])),

              const SizedBox(height: 20),

              // ── Section 2: Drinking Water Details ──
              _sectionTitle('💧 Drinking Water Details'),
              const SizedBox(height: 12),
              _card(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    DropdownButtonFormField<String>(
                      initialValue: _waterUse,
                      decoration: _inputDecoration(
                          'Water Usage', Icons.opacity_rounded),
                      items: ['Drinking', 'Cooking', 'Bathing', 'All']
                          .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)))
                          .toList(),
                      onChanged: (v) => setState(() => _waterUse = v!),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _waterSource,
                      decoration:
                          _inputDecoration('Water Source', Icons.water_rounded),
                      items: _waterSources
                          .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)))
                          .toList(),
                      onChanged: (v) => setState(() => _waterSource = v!),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _waterDetailsController,
                      maxLines: 3,
                      decoration: _inputDecoration(
                        'Describe your water (color, smell, taste, etc.)',
                        Icons.edit_note_rounded,
                      ).copyWith(alignLabelWithHint: true),
                    ),
                  ])),

              const SizedBox(height: 20),

              // ── Section 3: Symptoms ──
              _sectionTitle('🤒 Symptoms'),
              const SizedBox(height: 12),
              _card(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Tap to select your symptoms:',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _symptomsList.map((s) {
                        final selected = _selectedSymptoms.contains(s);
                        return GestureDetector(
                          onTap: () => setState(() {
                            selected
                                ? _selectedSymptoms.remove(s)
                                : _selectedSymptoms.add(s);
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? Colors.teal : Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border:
                                  Border.all(color: Colors.teal, width: 1.5),
                            ),
                            child: Text(s,
                                style: TextStyle(
                                    color:
                                        selected ? Colors.white : Colors.teal,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextFormField(
                          controller: _customSymptomController,
                          decoration: _inputDecoration(
                              'Add other symptom', Icons.add_circle_outline),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _addCustomSymptom,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16, horizontal: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10))),
                        child: const Icon(Icons.add),
                      ),
                    ]),
                    if (_selectedSymptoms.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Selected:',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, color: Colors.grey)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _selectedSymptoms
                            .map((s) => Chip(
                                  label: Text(s),
                                  backgroundColor:
                                      Colors.teal.withValues(alpha: 0.1),
                                  labelStyle: const TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.w500),
                                  deleteIcon: const Icon(Icons.close, size: 16),
                                  deleteIconColor: Colors.red,
                                  onDeleted: () => setState(
                                      () => _selectedSymptoms.remove(s)),
                                ))
                            .toList(),
                      ),
                    ],
                  ])),

              const SizedBox(height: 28),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submit,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded),
                  label: Text(_isLoading ? 'Sending...' : 'Send Report',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 4,
                  ),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Text(title,
      style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal));

  Widget _card({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 3))
          ],
        ),
        child: child,
      );

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
    int? maxLength,
    String? Function(String?)? validator,
  }) =>
      TextFormField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        maxLength: maxLength,
        inputFormatters: isNumber
            ? [
                FilteringTextInputFormatter.digitsOnly,
                if (maxLength != null)
                  LengthLimitingTextInputFormatter(maxLength)
              ]
            : [],
        validator: validator,
        decoration: _inputDecoration(label, icon).copyWith(counterText: ''),
      );

  InputDecoration _inputDecoration(String label, IconData icon) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.teal),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      );

  Widget _dropdownField({
    required String label,
    required bool isRequired,
    required String hint,
    required String? value,
    required List<String> items,
    required void Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            children: [
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          hint: Text(hint,
              style: const TextStyle(fontSize: 14, color: Colors.black54)),
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: Colors.black54),
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Colors.black26),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Colors.black26),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Colors.teal),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            filled: true,
            fillColor: Colors.white,
          ),
          items: items
              .map((e) => DropdownMenuItem(
                  value: e,
                  child: Text(e,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14))))
              .toList(),
          onChanged: onChanged,
          validator: validator,
          isExpanded: true,
        ),
      ],
    );
  }
}