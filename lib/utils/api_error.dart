const String faceNotMatchMessage = "Face doesn't match";
const String serverNotRespondingMessage = 'Server is not responding';

/// The message shown for any failed API call. [source] is the response body,
/// server message or exception: a liveness failure means the face didn't
/// match, anything else is reported as the server not responding.
String apiErrorMessage([Object? source]) {
  final text = (source ?? '').toString().toLowerCase();
  return text.contains('liveness')
      ? faceNotMatchMessage
      : serverNotRespondingMessage;
}
