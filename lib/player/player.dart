import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/prefs.dart';
import '../src/rust/api/app.dart' as rapi;
import 'playlist_duration.dart';

@immutable
class PlayerValue {
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final bool playing;
  final bool buffering;
  final bool completed;
  final bool initialized;
  final double speed;
  final double aspectRatio;
  final String? error;

  /// 会话已关闭：画面停在封面，再次播放才会重新打开。
  final bool suspended;

  const PlayerValue({
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.playing = false,
    this.buffering = false,
    this.completed = false,
    this.initialized = false,
    this.speed = 1.0,
    this.aspectRatio = 16 / 9,
    this.error,
    this.suspended = false,
  });

  PlayerValue copyWith({
    Duration? position,
    Duration? duration,
    Duration? buffered,
    bool? playing,
    bool? buffering,
    bool? completed,
    bool? initialized,
    double? speed,
    double? aspectRatio,
    String? error,
    bool? suspended,
    bool clearError = false,
  }) =>
      PlayerValue(
        position: position ?? this.position,
        duration: duration ?? this.duration,
        buffered: buffered ?? this.buffered,
        playing: playing ?? this.playing,
        buffering: buffering ?? this.buffering,
        completed: completed ?? this.completed,
        initialized: initialized ?? this.initialized,
        speed: speed ?? this.speed,
        aspectRatio: aspectRatio ?? this.aspectRatio,
        error: clearError ? null : (error ?? this.error),
        suspended: suspended ?? this.suspended,
      );
}

/// 全平台 libmpv（media_kit）。画面和控制条仍由 [PlayerView] 画。
abstract class HPlayer {
  final ValueNotifier<PlayerValue> value = ValueNotifier(const PlayerValue());

  factory HPlayer.create() => _MediaKitHPlayer();

  HPlayer._();

  /// 还没 open 过时，由详情页补上地址再打开。
  Future<void> Function()? resumeHook;

  /// 页面还在前台才自动开播。用户点播放时走 [open] 的 forcePlay。
  bool Function()? shouldPlay;

  int _openGen = 0;
  int _playlistTicket = 0;
  Timer? _durationPoll;
  Duration _reported = Duration.zero;
  Duration? _playlistDuration;

  bool get hasSource;

  void cancelPendingOpen() => _openGen++;

  int _claimOpen() => ++_openGen;

  bool _sameOpen(int gen) => gen == _openGen;

  void _resetClock() {
    _reported = Duration.zero;
    _playlistDuration = null;
    _durationPoll?.cancel();
    _playlistTicket++;
  }

  Duration _durationOf(Duration reported) {
    if (reported > Duration.zero) {
      _reported = reported;
      _durationPoll?.cancel();
      return reported;
    }
    if (_reported > Duration.zero) return _reported;
    return _playlistDuration ?? Duration.zero;
  }

  void _loadPlaylistDuration(String source, Map<String, String>? headers, bool isFile, void Function() onReady) {
    if (isFile || !shouldProbePlaylist(source)) return;
    final ticket = _playlistTicket;
    playlistDuration(source, headers).then((d) {
      if (ticket != _playlistTicket || d == null || d <= Duration.zero) return;
      _playlistDuration = d;
      if (_reported <= Duration.zero) onReady();
    });
  }

  Future<void> open(String source, {Map<String, String>? headers, bool isFile = false, Duration? start, bool forcePlay = false});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);

  /// 停掉本次播放。页面还在，状态变为暂停。
  Future<void> closeSession();

  Widget surface();
  Future<void> dispose();

  Future<void> togglePlay() => value.value.playing ? pause() : play();
}

class _MediaKitHPlayer extends HPlayer {
  _MediaKitHPlayer() : super._() {
    final s = _p.stream;
    _subs.addAll([
      s.position.listen((d) => _set(value.value.copyWith(position: d))),
      s.duration.listen((d) {
        final dur = _durationOf(d);
        _set(value.value.copyWith(duration: dur, initialized: dur > Duration.zero || value.value.initialized));
      }),
      s.buffer.listen((d) => _set(value.value.copyWith(buffered: d))),
      s.playing.listen((p) {
        _set(value.value.copyWith(playing: _finished ? false : p, completed: _finished ? true : (p ? false : null)));
      }),
      s.buffering.listen((b) => _set(value.value.copyWith(buffering: _finished ? false : b))),
      s.completed.listen((c) {
        if (!c) return;
        _finished = true;
        if (_p.state.playing) _p.pause();
        _set(value.value.copyWith(completed: true, playing: false, buffering: false));
      }),
      s.rate.listen((r) => _set(value.value.copyWith(speed: r))),
      s.error.listen((e) => _set(value.value.copyWith(error: e, buffering: false))),
      s.width.listen((_) => _aspect()),
      s.height.listen((_) => _aspect()),
    ]);
  }

  /// 创建时的缓冲。media_kit 会把前向和后向都设成这个值，所以保持 32MB，
  /// 前向再按设置单独加大。
  static const int _backBufferBytes = 32 * 1024 * 1024;

  /// media_kit 默认白名单没有 HLS。补上 `hls` / `applehttp`，其余保持默认。
  static const List<String> _protocols = [
    'udp',
    'rtp',
    'tcp',
    'tls',
    'data',
    'file',
    'http',
    'https',
    'crypto',
    'hls',
    'applehttp',
  ];

  final Player _p = Player(
    configuration: const PlayerConfiguration(
      title: 'HaVF',
      bufferSize: _backBufferBytes,
      protocolWhitelist: _protocols,
    ),
  );
  late final VideoController _vc = VideoController(_p);
  final List<StreamSubscription<dynamic>> _subs = [];
  late final Future<void> _tuned = _tune();
  bool _disposed = false;
  bool _finished = false;
  bool _sessionClosed = false;
  bool _lastIsFile = false;
  String? _lastSource;
  Map<String, String>? _lastHeaders;

  /// media_kit 把 `network-timeout` 写成 5 秒，慢 CDN 会自己拆连接。
  /// 只改这一项。不要改 `ao`（Android 默认 opensles；改成 audiotrack 后叠两个
  /// 播放器再返回会崩），也不要改 `demuxer-lavf-o`（整体替换会丢掉协议白名单）。
  Future<void> _tune() async {
    final platform = _p.platform;
    if (platform is! NativePlayer) return;
    try {
      await platform.setProperty('network-timeout', '30');
    } catch (_) {}
  }

  /// 前向缓冲按设置来。后向仍是创建时的 32MB，避免 512MB 选项占两份内存。
  Future<void> _applyBuffer() async {
    final platform = _p.platform;
    if (platform is! NativePlayer) return;
    final mb = Prefs.bufferMb.value;
    final chosen = Prefs.bufferChoices.contains(mb) ? mb : 128;
    try {
      await platform.setProperty('demuxer-max-bytes', '${chosen * 1024 * 1024}');
    } catch (_) {}
  }

  @override
  bool get hasSource => _lastSource != null;

  void _set(PlayerValue v) {
    if (!_disposed && !_sessionClosed) value.value = v;
  }

  void _aspect() {
    final w = _p.state.width, h = _p.state.height;
    if (w != null && h != null && w > 0 && h > 0) _set(value.value.copyWith(aspectRatio: w / h));
  }

  Map<String, String>? _headersFor(String source, Map<String, String>? headers, bool isFile) {
    if (isFile) return headers;
    final out = <String, String>{...?headers};
    try {
      final cookie = rapi.cookieHeader(url: source);
      if (cookie.isNotEmpty) out['Cookie'] = cookie;
    } catch (_) {}
    return out.isEmpty ? null : out;
  }

  @override
  Future<void> open(String source, {Map<String, String>? headers, bool isFile = false, Duration? start, bool forcePlay = false}) async {
    final gen = _claimOpen();
    _resetClock();
    _loadPlaylistDuration(source, headers, isFile, () {
      final dur = _durationOf(Duration.zero);
      if (dur > Duration.zero) _set(value.value.copyWith(duration: dur, initialized: true));
    });
    _lastSource = source;
    _lastHeaders = headers;
    _lastIsFile = isFile;
    _finished = false;
    await _p.stop();
    if (!_sameOpen(gen) || _disposed) return;
    _sessionClosed = false;
    value.value = PlayerValue(buffering: true, position: start ?? Duration.zero);
    await _tuned;
    if (!_sameOpen(gen) || _disposed) return;
    await _applyBuffer();
    if (!_sameOpen(gen) || _disposed) return;
    await _p.open(
      Media(source, httpHeaders: _headersFor(source, headers, isFile), start: start),
      play: false,
    );
    if (_disposed || _sessionClosed) return;
    final fallback = _durationOf(Duration.zero);
    if (fallback > Duration.zero) _set(value.value.copyWith(duration: fallback, initialized: true));
    if (!_sameOpen(gen)) return;
    final wantPlay = forcePlay || (shouldPlay?.call() ?? false);
    if (!wantPlay) return;
    await _p.play();
    if (!_sameOpen(gen) || _disposed || (!forcePlay && shouldPlay?.call() == false)) {
      await _p.pause();
    }
  }

  @override
  Future<void> play() async {
    if (_sessionClosed) {
      if (_lastSource != null) {
        final start = value.value.completed ? Duration.zero : value.value.position;
        await open(_lastSource!, headers: _lastHeaders, isFile: _lastIsFile, start: start, forcePlay: true);
      } else {
        await resumeHook?.call();
      }
      return;
    }
    _finished = false;
    if (value.value.completed) await _p.seek(Duration.zero);
    await _p.play();
  }

  @override
  Future<void> closeSession() async {
    cancelPendingOpen();
    if (_sessionClosed) return;
    final snap = value.value;
    _sessionClosed = true;
    await _p.stop();
    if (_disposed) return;
    value.value = PlayerValue(
      position: snap.position,
      duration: snap.duration,
      aspectRatio: snap.aspectRatio,
      suspended: true,
      initialized: true,
    );
  }

  @override
  Future<void> pause() => _p.pause();

  @override
  Future<void> seek(Duration to) {
    if (_sessionClosed) {
      value.value = value.value.copyWith(completed: false, position: to, suspended: true, initialized: true);
      return Future.value();
    }
    _set(value.value.copyWith(completed: false, position: to));
    return _p.seek(to);
  }

  @override
  Future<void> setSpeed(double speed) => _p.setRate(speed);

  @override
  Widget surface() => Video(controller: _vc, controls: NoVideoControls, fit: BoxFit.contain, fill: Colors.black);

  @override
  Future<void> dispose() async {
    cancelPendingOpen();
    _durationPoll?.cancel();
    _disposed = true;
    _sessionClosed = true;
    for (final s in _subs) {
      await s.cancel();
    }
    await _p.dispose();
  }
}
