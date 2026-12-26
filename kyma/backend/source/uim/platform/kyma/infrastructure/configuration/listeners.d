/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The HTTP and HTTPS listeners of the server. Each can be switched on and off
/// in the configuration; they serve the same routes and may run side by side.
module uim.platform.kyma.infrastructure.configuration.listeners;

import std.exception : enforce;
import std.file : exists;
import vibe.http.server : HTTPServerSettings;
import vibe.stream.tls : createTLSContext, TLSContextKind;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Refuse settings that would leave the server unreachable or half protected.
void validateListeners(const KymaConfig c) {
  enforce(c.httpEnabled || c.httpsEnabled, "httpEnabled and httpsEnabled are both off: nothing to listen on");
  enforce(!c.httpEnabled || c.port > 0, "port must not be 0");
  if (!c.httpsEnabled)
    return;
  enforce(c.httpsPort > 0, "httpsPort must not be 0");
  enforce(!c.httpEnabled || c.httpsPort != c.port, "port and httpsPort must differ");
  enforce(c.tlsCertFile.length > 0 && c.tlsKeyFile.length > 0, "httpsEnabled needs tlsCertFile and tlsKeyFile");
  foreach (file; [c.tlsCertFile, c.tlsKeyFile])
    enforce(file.exists, "TLS file not found: " ~ file);
}

/// One settings object per enabled listener.
HTTPServerSettings[] listenerSettings(const KymaConfig c, ulong maxRequestSize) {
  validateListeners(c);
  HTTPServerSettings common(ushort port) {
    auto s = new HTTPServerSettings();
    s.port = port;
    s.bindAddresses = [c.host];
    s.useCompressionIfPossible = true;
    s.maxRequestSize = maxRequestSize;
    return s;
  }

  HTTPServerSettings[] all;
  if (c.httpEnabled)
    all ~= common(c.port);
  if (c.httpsEnabled) {
    auto s = common(c.httpsPort);
    s.tlsContext = createTLSContext(TLSContextKind.server);
    s.tlsContext.useCertificateChainFile(c.tlsCertFile);
    s.tlsContext.usePrivateKeyFile(c.tlsKeyFile);
    all ~= s;
  }
  return all;
}

/// "http://0.0.0.0:8095, https://0.0.0.0:8443"
string listenerText(const KymaConfig c) {
  string[] all;
  if (c.httpEnabled)
    all ~= "http://%s:%d".format(c.host, c.port);
  if (c.httpsEnabled)
    all ~= "https://%s:%d".format(c.host, c.httpsPort);
  return all.join(", ");
}

///
unittest {
  import std.exception : assertThrown;

  mixin(ShowTest!("listeners"));

  KymaConfig c;
  assert(listenerSettings(c, 1000).length == 1 && listenerText(c) == "http://0.0.0.0:8095");
  c.httpEnabled = false;
  assertThrown(validateListeners(c));
  c.httpsEnabled = true;
  assertThrown(validateListeners(c)); // no certificate
  c.tlsCertFile = c.tlsKeyFile = "/no/such/file.pem";
  assertThrown(validateListeners(c));
  c.tlsCertFile = c.tlsKeyFile = "/dev/null";
  validateListeners(c);
  assert(listenerText(c) == "https://0.0.0.0:8443");
  c.httpEnabled = true;
  c.httpsPort = c.port;
  assertThrown(validateListeners(c));
}
