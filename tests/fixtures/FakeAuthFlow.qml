import QtQuick

// Stands in for a Quickshell AuthFlow in t18: "right" succeeds, anything else fails once.
QtObject {
  property string message: "Authentication is needed to run `/usr/bin/true' as the super user"
  property string inputPrompt: "Password: "
  property bool isResponseRequired: true
  property bool failed: false
  property string supplementaryMessage: ""
  property bool supplementaryIsError: false
  property bool isCompleted: false
  property bool isSuccessful: false
  property bool isCancelled: false
  property var tries: []

  function submit(value) {
    tries = tries.concat([value]);
    if (value === "right") {
      isSuccessful = true;
      isCompleted = true;
    } else failed = true;
  }
  function cancelAuthenticationRequest() {
    isCancelled = true;
    isCompleted = true;
  }
}
