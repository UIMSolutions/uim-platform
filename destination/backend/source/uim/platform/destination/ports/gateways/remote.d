/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports towards remote systems: the HTTP gateway of the
/// connection checks and of the token services (OAuth2 flows of a lookup),
/// and the cipher that seals the secrets of destinations, fragments and
/// certificates at rest (adapters in infrastructure/clients and
/// infrastructure/security).
module uim.platform.destination.ports.gateways.remote;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// One outbound HTTP request.
struct HttpExchange {
  string method = "GET";
  string url;
  string[string] headers;
  string body;
  long timeoutMs = 5000;
}

/// Its outcome: reached = an HTTP answer arrived (any status).
struct HttpOutcome {
  bool reached;
  int status;
  string body; /// at most a few KB (token responses)
  string error; /// why it was not reached
  long durationMs;
}

interface IHttpGateway {
  /// Never throws: failures come back as reached = false with the error.
  HttpOutcome send(HttpExchange x);
}

/// A gateway that reaches nothing (allowOutbound off, tests).
class OfflineHttpGateway : IHttpGateway {
  HttpOutcome send(HttpExchange x) {
    return HttpOutcome(false, 0, "", "offline");
  }
}

/// Prefix of sealed values ("enc:v1:<base64>").
enum string sealedPrefix = "enc:v1:";

bool isSealed(string value) pure {
  return value.startsWith(sealedPrefix);
}

interface ISecretCipher {
  /// Seal a secret ("" stays ""; sealed values are returned unchanged).
  string seal(string plain);
  /// Open a sealed secret (plain values are returned unchanged); throws
  /// invalid ("error.secret") if the value was sealed with another key.
  string open(string sealed);
}
