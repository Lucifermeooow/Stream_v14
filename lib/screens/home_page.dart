import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:rtmp_streaming/rtmp_streaming.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _rtmpController = TextEditingController(
    text:
        'rtmp://userId-3125-1b12964663-stream-proxy.cloud.red5.net:1935/live/multistream-test',
  );

  final TextEditingController _oauthBackendController =
      TextEditingController();

  CameraController? _camera;
  CameraDescription? _cameraDescription;

  bool _initialized = false;
  bool _live = false;
  bool _busy = false;
  bool _muted = false;

  String _status = 'جاهز للبث';

  final Map<String, bool> _destinations = {
    'YouTube': true,
    'Facebook': true,
    'TikTok': true,
  };

  @override
  void dispose() {
    _rtmpController.dispose();
    _oauthBackendController.dispose();
    _camera?.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _prepareCamera() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _status = 'جاري تجهيز الكاميرا والميكروفون...';
    });

    try {
      final cameraPermission = await Permission.camera.request();
      final microphonePermission = await Permission.microphone.request();

      if (!cameraPermission.isGranted || !microphonePermission.isGranted) {
        throw Exception('يجب السماح للكاميرا والميكروفون.');
      }

      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw Exception('لم يتم العثور على كاميرا.');
      }

      final description = cameras.first;

      final controller = CameraController(
        ResolutionPreset.high,
        enableAudio: true,
        androidUseOpenGL: true,
      );

      await controller.initialize(description);

      await controller.setAudioSettings(128 * 1024);
      await controller.setVideoSettings(bitrate: 1500 * 1024);
      await controller.setFrameRate(30);

      if (Platform.isAndroid) {
        await controller.setForceBt709Color(true);
        await controller.setRtmpShouldSendPings(true);
      }

      await _camera?.dispose();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _camera = controller;
        _cameraDescription = description;
        _initialized = true;
        _status = 'الكاميرا جاهزة';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'خطأ في الكاميرا: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _startStreaming() async {
    if (_busy || _live) return;

    final url = _rtmpController.text.trim();

    if (!url.startsWith('rtmp://') && !url.startsWith('rtmps://')) {
      _showMessage('اكتب RTMP URL صحيح.');
      return;
    }

    if (!_initialized || _camera == null) {
      await _prepareCamera();
      if (!_initialized || _camera == null) return;
    }

    setState(() {
      _busy = true;
      _status = 'جاري بدء البث...';
    });

    try {
      await _camera!.startVideoStreaming(url);
      await WakelockPlus.enable();

      if (!mounted) return;

      setState(() {
        _live = true;
        _status = '🔴 LIVE — البث متصل بالسيرفر';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _live = false;
          _status = 'فشل بدء البث: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _stopStreaming() async {
    if (_busy || !_live) return;

    setState(() {
      _busy = true;
      _status = 'جاري إيقاف البث...';
    });

    try {
      await _camera?.stopStreaming();
    } catch (e) {
      debugPrint('stopStreaming: $e');
    }

    await WakelockPlus.disable();

    if (!mounted) return;

    setState(() {
      _live = false;
      _busy = false;
      _status = 'تم إيقاف البث';
    });
  }

  Future<void> _toggleMute() async {
    if (_camera == null || !_initialized) return;

    try {
      final nextMuted = !_muted;
      await _camera!.setHasAudio(!nextMuted);

      if (!mounted) return;
      setState(() => _muted = nextMuted);
    } catch (e) {
      _showMessage('تعذر تغيير الميكروفون: $e');
    }
  }

  Future<void> _connectProvider(String provider) async {
    final base = _oauthBackendController.text.trim();

    if (base.isEmpty) {
      _showMessage('ضع رابط HTTPS للـOAuth Backend أولاً.');
      return;
    }

    final normalized = base.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse('$normalized/auth/$provider/start');

    if (uri == null) {
      _showMessage('رابط الـBackend غير صحيح.');
      return;
    }

    try {
      final ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!ok) {
        _showMessage('تعذر فتح تسجيل الدخول.');
      }
    } catch (e) {
      _showMessage('خطأ في تسجيل الدخول: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Widget _destination(String name, IconData icon) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon),
      title: Text(name),
      value: _destinations[name] ?? false,
      onChanged: _live
          ? null
          : (value) {
              setState(() => _destinations[name] = value);
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stream v14'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 260,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(20),
            ),
            child: _initialized && _camera != null
                ? CameraPreview(_camera!)
                : const Center(
                    child: Icon(
                      Icons.videocam_outlined,
                      size: 72,
                      color: Colors.white38,
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          Text(
            _status,
            style: TextStyle(
              color: _live ? Colors.redAccent : null,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _rtmpController,
            enabled: !_live,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Server RTMP Ingest URL',
              prefixIcon: Icon(Icons.link),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'الموبايل يرسل نسخة RTMP واحدة إلى السيرفر، والسيرفر يوزعها على الوجهات.',
            style: TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _oauthBackendController,
            enabled: !_live,
            decoration: const InputDecoration(
              labelText: 'OAuth Backend HTTPS URL',
              hintText: 'https://your-server.example.com',
              prefixIcon: Icon(Icons.cloud),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _live ? null : () => _connectProvider('youtube'),
                  child: const Text('YouTube Login'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _live ? null : () => _connectProvider('facebook'),
                  child: const Text('Facebook Login'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _live ? null : () => _connectProvider('tiktok'),
              child: const Text('TikTok Login'),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'الوجهات',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          _destination('YouTube', Icons.play_circle_fill),
          _destination('Facebook', Icons.facebook),
          _destination('TikTok', Icons.live_tv),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_busy || _live) ? null : _prepareCamera,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('الكاميرا'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _initialized && !_live ? _toggleMute : null,
                  icon: Icon(_muted ? Icons.mic_off : Icons.mic),
                  label: Text(_muted ? 'فتح الصوت' : 'كتم الصوت'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _busy
                  ? null
                  : (_live ? _stopStreaming : _startStreaming),
              icon: Icon(_live ? Icons.stop : Icons.live_tv),
              label: Text(
                _live ? 'إيقاف البث' : 'GO LIVE',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Stream v14',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38),
          ),
        ],
      ),
    );
  }
}
