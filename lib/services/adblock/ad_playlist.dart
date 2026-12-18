/// Pure helpers for inspecting and rewriting Twitch HLS playlists.
///
/// The ad logic follows the same idea as the VAFT userscript
/// (TwitchAdSolutions): detect "stitched" ad playlists, then swap in a
/// playlist fetched with a different player type that has no ads.
library;

/// One `#EXT-X-STREAM-INF` entry of a master playlist.
class HlsVariant {
  const HlsVariant({
    required this.uri,
    this.resolution,
    this.bandwidth,
    this.frameRate,
  });

  /// Absolute URL of the media playlist.
  final String uri;

  /// e.g. `1920x1080`, or null for audio-only.
  final String? resolution;
  final int? bandwidth;
  final double? frameRate;
}

final RegExp _adMarkers = RegExp(
  r'stitched-ad|X-TV-TWITCH-AD|ID="(?:ad-|preroll-|midroll-)|'
  r'CLASS="[^"]*(?:twitch-)?ad|SCTE35-OUT|CUE-OUT',
  caseSensitive: false,
);

final RegExp _attribute = RegExp(r'([A-Z0-9-]+)=("[^"]*"|[^,]*)');

/// True if a media playlist currently contains Twitch ad markers.
bool isAdPlaylist(String playlist) => _adMarkers.hasMatch(playlist);

Map<String, String> _parseAttributes(String line) {
  final attrs = <String, String>{};
  final colon = line.indexOf(':');
  if (colon < 0) return attrs;
  for (final m in _attribute.allMatches(line.substring(colon + 1))) {
    var value = m.group(2) ?? '';
    if (value.startsWith('"') && value.endsWith('"') && value.length >= 2) {
      value = value.substring(1, value.length - 1);
    }
    attrs[m.group(1)!] = value;
  }
  return attrs;
}

/// Parses the variants out of a master playlist. Relative URIs are resolved
/// against [baseUrl].
List<HlsVariant> parseMasterVariants(String master, String baseUrl) {
  final base = Uri.parse(baseUrl);
  final variants = <HlsVariant>[];
  final lines = master.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (!line.startsWith('#EXT-X-STREAM-INF:')) continue;
    final attrs = _parseAttributes(line);
    var j = i + 1;
    while (j < lines.length &&
        (lines[j].trim().isEmpty || lines[j].trim().startsWith('#'))) {
      j++;
    }
    if (j >= lines.length) break;
    variants.add(
      HlsVariant(
        uri: base.resolve(lines[j].trim()).toString(),
        resolution: attrs['RESOLUTION'],
        bandwidth: int.tryParse(attrs['BANDWIDTH'] ?? ''),
        frameRate: double.tryParse(attrs['FRAME-RATE'] ?? ''),
      ),
    );
    i = j;
  }
  return variants;
}

/// Rewrites every variant URI in [master] using [rewrite], which receives the
/// variant index (same order as [parseMasterVariants]).
String rewriteMasterVariants(String master, String Function(int index) rewrite) {
  final lines = master.split('\n');
  final out = <String>[];
  var index = 0;
  var expectUri = false;
  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.startsWith('#EXT-X-STREAM-INF:')) {
      expectUri = true;
      out.add(line);
    } else if (expectUri && line.isNotEmpty && !line.startsWith('#')) {
      out.add(rewrite(index++));
      expectUri = false;
    } else {
      out.add(line);
    }
  }
  return out.join('\n');
}

/// Picks a backup with the same resolution as [target]. This is the
/// quality-preserving phase used before the classic VAFT-style fallback.
/// Frame rate is matched as closely as possible within that resolution.
HlsVariant? pickSameResolutionVariant(
  List<HlsVariant> candidates,
  HlsVariant target,
) {
  if (candidates.isEmpty) return null;
  if (target.resolution == null) {
    for (final candidate in candidates) {
      if (candidate.resolution == null) return candidate;
    }
    return null;
  }

  final sameResolution = candidates
      .where((candidate) => candidate.resolution == target.resolution)
      .toList();
  if (sameResolution.isEmpty) return null;
  return _closestFrameRate(sameResolution, target.frameRate);
}

/// Picks the backup variant closest to [target] (same resolution and frame
/// rate if possible, otherwise the nearest bandwidth).
HlsVariant? pickMatchingVariant(List<HlsVariant> candidates, HlsVariant target) {
  if (candidates.isEmpty) return null;

  if (target.resolution == null) {
    // Audio only.
    for (final v in candidates) {
      if (v.resolution == null) return v;
    }
    return _lowestBandwidth(candidates);
  }

  final sameRes =
      candidates.where((v) => v.resolution == target.resolution).toList();
  if (sameRes.isNotEmpty) return _closestFrameRate(sameRes, target.frameRate);

  final video = candidates.where((v) => v.resolution != null).toList();
  if (video.isEmpty) return candidates.first;
  HlsVariant best = video.first;
  var bestDiff = double.infinity;
  for (final v in video) {
    final diff = ((v.bandwidth ?? 0) - (target.bandwidth ?? 0)).abs().toDouble();
    if (diff < bestDiff) {
      best = v;
      bestDiff = diff;
    }
  }
  return best;
}

HlsVariant _closestFrameRate(List<HlsVariant> variants, double? target) {
  var best = variants.first;
  var bestDiff = double.infinity;
  for (final variant in variants) {
    final diff = ((variant.frameRate ?? 30) - (target ?? 30)).abs();
    if (diff < bestDiff) {
      best = variant;
      bestDiff = diff;
    }
  }
  return best;
}

HlsVariant _lowestBandwidth(List<HlsVariant> variants) {
  var best = variants.first;
  for (final v in variants) {
    if ((v.bandwidth ?? 1 << 30) < (best.bandwidth ?? 1 << 30)) best = v;
  }
  return best;
}

/// Last-resort fallback: drops non-live segments and ad date ranges from an
/// ad playlist. Returns [playlist] unchanged if nothing live would remain.
String stripAdSegments(String playlist) {
  final lines = playlist.split('\n');
  final out = <String>[];
  var liveSegments = 0;
  var leadingAdSegments = 0;
  var skipSegmentUri = false;

  for (final raw in lines) {
    final line = raw.trimRight();
    final trimmed = line.trim();

    // Remove only ad-specific metadata. Keep encryption keys, maps,
    // discontinuities and program-date-time tags needed by the live stream.
    if (trimmed.startsWith('#EXT-X-DATERANGE') && _adMarkers.hasMatch(trimmed)) {
      continue;
    }
    if (trimmed.startsWith('#EXT-X-CUE-OUT') ||
        trimmed.startsWith('#EXT-X-CUE-IN') ||
        trimmed.startsWith('#EXT-X-SCTE35')) {
      continue;
    }

    if (trimmed.startsWith('#EXTINF:')) {
      skipSegmentUri = !trimmed.toLowerCase().contains(',live');
      if (!skipSegmentUri) {
        out.add(line);
        liveSegments++;
      }
      continue;
    }

    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      out.add(line);
      continue;
    }

    // A URI immediately following EXTINF is the segment itself.
    if (skipSegmentUri) {
      if (liveSegments == 0) leadingAdSegments++;
      skipSegmentUri = false;
      continue;
    }
    out.add(line);
  }

  // Never return an empty/broken playlist: if the marker format changed,
  // leave the original untouched rather than making playback worse.
  if (liveSegments == 0) return playlist;

  if (leadingAdSegments > 0) {
    const sequenceTag = '#EXT-X-MEDIA-SEQUENCE:';
    var hasSequenceTag = false;
    for (var i = 0; i < out.length; i++) {
      final trimmed = out[i].trim();
      if (!trimmed.startsWith(sequenceTag)) continue;
      hasSequenceTag = true;
      final sequence = int.tryParse(trimmed.substring(sequenceTag.length));
      if (sequence != null) {
        out[i] = '$sequenceTag${sequence + leadingAdSegments}';
      }
      break;
    }
    if (!hasSequenceTag) {
      final headerIndex = out.indexWhere((line) => line.trim() == '#EXTM3U');
      out.insert(
        headerIndex < 0 ? 0 : headerIndex + 1,
        '$sequenceTag$leadingAdSegments',
      );
    }
  }

  return out.join('\n');
}

/// Rewrites a growing Twitch DVR event playlist for live playback.
String prepareLiveVodPlaylist(String playlist) {
  if (playlist.split('\n').any((line) => line.trim() == '#EXT-X-ENDLIST')) {
    return playlist;
  }

  final lines = playlist.split('\n');
  final out = <String>[];
  var hasStart = false;
  var insertedStart = false;

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.startsWith('#EXT-X-PLAYLIST-TYPE:')) continue;
    if (trimmed.startsWith('#EXT-X-START:')) {
      if (!insertedStart) {
        out.add('#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES');
        insertedStart = true;
      }
      hasStart = true;
      continue;
    }

    out.add(line);
    if (!insertedStart && trimmed == '#EXTM3U') {
      out.add('#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES');
      insertedStart = true;
    }
  }

  if (!hasStart && !insertedStart) {
    out.insert(0, '#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES');
  }
  return out.join('\n');
}
