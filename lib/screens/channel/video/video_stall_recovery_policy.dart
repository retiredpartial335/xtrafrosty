bool shouldRunStallRecovery({
  required bool hasPlayedOnce,
  required bool isLoading,
  required bool isStalled,
  required bool userPaused,
  required bool initializing,
}) =>
    hasPlayedOnce &&
    (isLoading || isStalled) &&
    !userPaused &&
    !initializing;
