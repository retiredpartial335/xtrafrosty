import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/screens/channel/video/video_stall_recovery_policy.dart';

void main() {
  test('does not recover while the first playback is still loading', () {
    expect(
      shouldRunStallRecovery(
        hasPlayedOnce: false,
        isLoading: true,
        isStalled: false,
        userPaused: false,
        initializing: false,
      ),
      isFalse,
    );
  });

  test('recovers a stall after playback has started', () {
    expect(
      shouldRunStallRecovery(
        hasPlayedOnce: true,
        isLoading: false,
        isStalled: true,
        userPaused: false,
        initializing: false,
      ),
      isTrue,
    );
  });

  test('does not recover while paused or still initializing', () {
    expect(
      shouldRunStallRecovery(
        hasPlayedOnce: true,
        isLoading: true,
        isStalled: false,
        userPaused: true,
        initializing: false,
      ),
      isFalse,
    );
    expect(
      shouldRunStallRecovery(
        hasPlayedOnce: true,
        isLoading: true,
        isStalled: false,
        userPaused: false,
        initializing: true,
      ),
      isFalse,
    );
  });
}
