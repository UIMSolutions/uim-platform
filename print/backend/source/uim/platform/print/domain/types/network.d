/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Network values of printers and print clients.
module uim.platform.print.domain.types.network;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// A host name or address: 1..253 characters of [A-Za-z0-9.-_:] (IPv6
/// addresses may be written in brackets).
bool isValidHost(string host) pure {
  auto h = host;
  if (h.length > 2 && h[0] == '[' && h[$ - 1] == ']')
    h = h[1 .. $ - 1];
  if (h.length == 0 || h.length > 253 || h[0] == '-' || h[0] == '.')
    return false;
  foreach (c; h) {
    auto ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-'
      || c == '_' || c == ':';
    if (!ok)
      return false;
  }
  return true;
}

/// "" or a valid host.
void requireOptionalHost(string host, string field) {
  if (host.length && !isValidHost(host))
    throw PrtException.invalid("error.invalidHost", "@field." ~ field, host);
}

///
unittest {
  assert(isValidHost("printer-01.example.com") && isValidHost("10.0.0.7") && isValidHost("[fe80::1]"));
  assert(!isValidHost("") && !isValidHost("a b") && !isValidHost("-x") && !isValidHost("http://x"));
  assert(failsWith(PrtErrorKind.invalid, () { requireOptionalHost("bad host", "host"); }));
  requireOptionalHost("", "host");
}
