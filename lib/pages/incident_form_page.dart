import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; 
import 'package:test_run/pages/location_utils.dart';

class IncidentFormPage extends StatefulWidget {
  final String authority;
  final bool isEmergency;
  final String? initialLocation;
  final Position? currentPosition;

  IncidentFormPage({
    required this.authority,
    required this.isEmergency,
    this.initialLocation,
    this.currentPosition, 
  });

  @override
  _IncidentFormPageState createState() => _IncidentFormPageState();
}

class _IncidentFormPageState extends State<IncidentFormPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController locationController = TextEditingController();
  String? _imagePath;
  final supabase = Supabase.instance.client; // Supabase client instance
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLocation != null) {
      locationController.text = widget.initialLocation!;
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.photo_library),
            title: Text("Choose from Gallery"),
            onTap: () async {
              Navigator.pop(context);
              final pickedFile = await picker.pickImage(source: ImageSource.gallery);
              if (pickedFile != null) {
                setState(() {
                  _imagePath = pickedFile.path;
                });
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.camera_alt),
            title: Text("Take a Photo"),
            onTap: () async {
              Navigator.pop(context);
              final pickedFile = await picker.pickImage(source: ImageSource.camera);
              if (pickedFile != null) {
                setState(() {
                  _imagePath = pickedFile.path;
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_imagePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Please upload a photo of the incident."),
          backgroundColor: Colors.red,
        ),
      );
      return; // Stop submission if photo is missing
    }

    setState(() {
      _isSubmitting = true;
    });
    
    try {
      // Upload image to Supabase Storage
      final file = File(_imagePath!);
      final fileName = 'incident_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final storageResponse = await supabase.storage
          .from('assets')
          .upload(fileName, file);

      final imageUrl = supabase.storage
          .from('assets')
          .getPublicUrl(fileName);

      // Insert the incident report into the Supabase table
      final Map<String, dynamic> reportData = {
        'Type': widget.authority,
        'description': descriptionController.text,
        'Location': locationController.text,
        'STATUS': false,
        'created_at': DateTime.now().toIso8601String(),
        'LatLng': widget.currentPosition != null
            ? 'LatLng(${widget.currentPosition!.latitude}, ${widget.currentPosition!.longitude})'
            : null,
        'image_url': imageUrl,
      };

      final response = await supabase.from('IncidentReport').insert(reportData);

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Incident reported to ${widget.authority}"),
          backgroundColor: Colors.green,
        ),
      );

      // Navigate back
      Navigator.pop(context);
    } catch (e) {
      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Report to ${widget.authority}"),
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                widget.isEmergency ? "Emergency Incident" : "Non-Emergency Incident",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: descriptionController,
                decoration: InputDecoration(labelText: "Incident Description"),
                maxLines: 3,
                validator: (value) => value!.isEmpty ? "Enter a description" : null,
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: locationController,
                decoration: InputDecoration(
                  labelText: "Location",
                  hintText: "Enter the incident location",
                  suffixIcon: IconButton(
                    icon: Icon(Icons.my_location),
                    onPressed: () async {
                      final position = await Geolocator.getCurrentPosition();
                      final address = await getAddressFromLatLng(position.latitude, position.longitude);
                      setState(() {
                        locationController.text = address;
                      });
                    },
                  ),
                ),
                validator: (value) => value!.isEmpty ? "Enter a location" : null,
              ),
              SizedBox(height: 16),
              if (_imagePath != null)
                Container(
                  margin: EdgeInsets.only(bottom: 16),
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    image: DecorationImage(
                      image: FileImage(File(_imagePath!)),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ElevatedButton(
                onPressed: _pickImage,
                child: Text(_imagePath == null ? "Upload Photo *" : "Change Photo"),
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitReport,
                child: _isSubmitting 
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text("Submitting..."),
                        ],
                      )
                    : Text("Submit Report"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
