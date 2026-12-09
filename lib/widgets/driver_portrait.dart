import '../core/session.dart';
import '../services/auth_service.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_colors.dart';
import '../core/ui_helpers.dart';
import '../models/models.dart';
import '../state/app_state.dart';

/// The demo keeps one thumbnail per driver on this device.
class DriverPortrait extends StatefulWidget {
  const DriverPortrait(this.driver, {super.key, required this.radius, this.editable = false});

  final AppUser driver;
  final double radius;
  final bool editable;

  @override
  State<DriverPortrait> createState() => _DriverPortraitState();
}

class _DriverPortraitState extends State<DriverPortrait> {
  final _preferences = SharedPreferencesAsync();
  late Future<Uint8List?> _image = _load();
  bool _busy = false;

  String get _key => 'driver-portrait.${widget.driver.username}';

  Future<Uint8List?> _load() async {
    final encoded = AuthService.enabled
        ? await Session.auth.client.rpc('profile_photo',params:{'handle':widget.driver.username}) as String?
        : await _preferences.getString(_key);
    return encoded == null ? null : base64Decode(encoded);
  }

  @override
  void didUpdateWidget(DriverPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driver.username != widget.driver.username) _image = _load();
  }

  Future<void> _edit({required bool remove}) async {
    if (_busy) return;
    final owner = widget.driver;
    final key = _key;
    if (AppState.instance.currentUser != owner) return;
    setState(() => _busy = true);
    try {
      Uint8List? bytes;
      if (remove) {
        if(AuthService.enabled) {
          await Session.auth.client.rpc('save_photo',params:{'picture_text':null});
        } else { await _preferences.remove(key); }
      } else {
        final file = await ImagePicker().pickImage(source: ImageSource.gallery,
            maxWidth: 400, maxHeight: 400, imageQuality: 80, requestFullMetadata: false);
        if (file == null || !mounted || AppState.instance.currentUser != owner) return;
        if (await file.length() > 512 * 1024) {
          if (mounted) showMessage(context, 'Choose a smaller JPG or PNG photo.', error: true);
          return;
        }
        bytes = await file.readAsBytes();
        final preview = await decodeImageFromList(bytes);
        preview.dispose();
        if(AuthService.enabled) {
          await Session.auth.client.rpc('save_photo',params:{'picture_text':base64Encode(bytes)});
        } else { await _preferences.setString(key, base64Encode(bytes)); }
      }
      if (mounted && widget.driver == owner) setState(() => _image = Future.value(bytes));
    } catch (_) {
      if (mounted) showMessage(context, 'Could not update your photo. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) {
        if(snapshot.hasError) {
          return IconButton(tooltip:'Retry profile photo',icon:const Icon(Icons.refresh),
            onPressed:()=>setState(()=>_image=_load()));
        }
        final photo = snapshot.data;
        final avatar = CircleAvatar(
          radius: widget.radius,
          backgroundColor: AppColors.greenTint,
          foregroundImage: photo == null ? null : MemoryImage(photo),
          child: Text(widget.driver.initials,
              style: TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.bold)),
        );
        final preview=InkWell(onTap:photo==null ? null : ()=>showDialog<void>(context:context,builder:(ctx)=>Dialog(
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            Flexible(child:InteractiveViewer(child:Image.memory(photo,fit:BoxFit.contain))),
            TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
          ]))),child:avatar);
        if (!widget.editable) return preview;
        return Column(children: [
          preview,
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton.icon(
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(photo == null ? 'Add profile photo' : 'Change photo'),
              onPressed: _busy ? null : () => _edit(remove: false),
            ),
            if (photo != null)
              TextButton(onPressed: _busy ? null : () => _edit(remove: true),
                  child: const Text('Remove photo')),
          ]),
        ]);
      },
    );
  }
}
