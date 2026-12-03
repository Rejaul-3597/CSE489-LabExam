import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/api_client.dart';
import '../data/landmark_store.dart';
import '../data/location_service.dart';
import '../widgets/dialogs.dart';
import '../widgets/landmark_image.dart';
import '../widgets/landmark_sheet.dart';
import '../utils/format.dart';

/// Tab 4 "Add / View": add a new landmark, or view/delete/restore landmarks.
class AddTab extends StatelessWidget {
  const AddTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(tabs: [Tab(text: 'Add'), Tab(text: 'View / Manage')]),
          Expanded(
            child: TabBarView(children: [_AddForm(), _ManageView()]),
          ),
        ],
      ),
    );
  }
}

class _AddForm extends StatefulWidget {
  const _AddForm();

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  File? _image;
  bool _locating = false;
  bool _saving = false;
  String? _locError;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetchLocation(); // auto-fetch GPS for the new entry
  }

  @override
  void dispose() {
    _title.dispose();
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  Future<void> _fetchLocation() async {
    setState(() {
      _locating = true;
      _locError = null;
    });
    try {
      final p = await LocationService.current();
      if (!mounted) return;
      _lat.text = p.latitude.toStringAsFixed(6);
      _lon.text = p.longitude.toStringAsFixed(6);
    } on LocationException catch (e) {
      if (mounted) setState(() => _locError = e.message);
    } catch (e) {
      if (mounted) setState(() => _locError = 'Could not get location: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      if (x == null) return;
      final file = File(x.path);
      if (await file.length() > 2 * 1024 * 1024) {
        if (!mounted) return;
        await showErrorDialog(context, 'Image too large',
            'The server accepts images up to 2 MB. Please choose a smaller one.');
        return;
      }
      if (mounted) setState(() => _image = file);
    } catch (e) {
      if (!mounted) return;
      await showErrorDialog(context, 'Could not pick image', '$e');
    }
  }

  String? _validateCoord(String? v, double limit, String name) {
    final d = double.tryParse((v ?? '').trim());
    if (d == null) return 'Enter a valid $name';
    if (d.abs() > limit) return '$name must be between -$limit and $limit';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await LandmarkStore.instance.add(
        title: _title.text.trim(),
        lat: double.parse(_lat.text.trim()),
        lon: double.parse(_lon.text.trim()),
        image: _image,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Landmark added successfully')));
      _title.clear();
      setState(() => _image = null);
    } on ApiException catch (e) {
      if (!mounted) return;
      await showErrorDialog(
          context,
          e.network ? 'You are offline' : 'Could not add landmark',
          e.network
              ? 'Landmarks can only be added while online. Please reconnect and try again.'
              : e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                    labelText: 'Title', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a title'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _lat,
                      keyboardType: const TextInputType.numberWithOptions(
                          signed: true, decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Latitude', border: OutlineInputBorder()),
                      validator: (v) => _validateCoord(v, 90, 'latitude'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _lon,
                      keyboardType: const TextInputType.numberWithOptions(
                          signed: true, decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Longitude',
                          border: OutlineInputBorder()),
                      validator: (v) => _validateCoord(v, 180, 'longitude'),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _locating ? null : _fetchLocation,
                  icon: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  label: Text(
                      _locating ? 'Getting location...' : 'Use my current location'),
                ),
              ),
              if (_locError != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_locError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ),
              const SizedBox(height: 8),
              if (_image != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(_image!,
                      height: 180, width: double.infinity, fit: BoxFit.cover),
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera),
                      label: const Text('Camera'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Add landmark'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ManageView extends StatelessWidget {
  const _ManageView();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LandmarkStore.instance,
      builder: (context, _) {
        final store = LandmarkStore.instance;
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text('Active (${store.landmarks.length})',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            for (final lm in store.landmarks)
              ListTile(
                leading: LandmarkImage(path: lm.image, width: 48, height: 48),
                title: Text(lm.title),
                subtitle: Text('Score: ${formatScore(lm.score)}'),
                onTap: () => showLandmarkSheet(context, lm),
                trailing: IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => confirmAndDelete(context, lm),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Deleted (${store.trash.length})',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            if (store.trash.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text('Nothing deleted.'),
              ),
            for (final lm in store.trash)
              ListTile(
                leading: LandmarkImage(path: lm.image, width: 48, height: 48),
                title: Text(lm.title),
                trailing: TextButton.icon(
                  icon: const Icon(Icons.restore),
                  label: const Text('Restore'),
                  onPressed: () => restoreWithMessage(context, lm),
                ),
              ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
