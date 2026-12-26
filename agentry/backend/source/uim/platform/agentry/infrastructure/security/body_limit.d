/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Uploads need a high request limit of the HTTP server. This handler keeps
/// all other requests small, before anybody parses or stores them.
module uim.platform.agentry.infrastructure.security.body_limit;

import uim.platform.agentry;
import vibe.http.common : HTTPMethod;

mixin(ShowModule!());

@safe:

enum long defaultBodyLimit = 2 * 1024 * 1024;
enum long loginBodyLimit = 16 * 1024;

/// Refuses requests over the limit of their path; all others pass to the next route.
HTTPServerRequestDelegate bodyLimiter(long delegate(string path) @safe limitOf) {
  return (HTTPServerRequest req, HTTPServerResponse res) @safe {
    if (req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD)
      return;
    auto limit = limitOf(req.requestPath.toString);
    if ("Transfer-Encoding" in req.headers) {
      // without a length only the limit of the server applies: not for strangers
      if (limit <= loginBodyLimit)
        writeErrorBody(res, 411, "LengthRequired", "Send a Content-Length");
      return;
    }
    long length = 0;
    try
      length = req.headers.get("Content-Length", "0").to!long;
    catch (Exception)
      return writeErrorBody(res, 400, "InvalidLength", "Content-Length is not a number");
    if (length < 0 || length > limit)
      writeErrorBody(res, 413, "PayloadTooLarge", "The request is too large");
  };
}
