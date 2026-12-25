/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP adapter of the push gateway port: every message is posted as JSON to
/// pushGatewayUrl, a service that forwards it to APNs, FCM or WNS.
module uim.platform.agentry.infrastructure.clients.push_gateway;

import core.time : seconds;
import vibe.http.client : HTTPClientSettings, requestHTTP;
import vibe.http.common : HTTPMethod;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class HttpPushGateway : IPushGateway {
  protected string url;
  protected string token;

  this(string url, string token) {
    this.url = url;
    this.token = token;
  }

  bool isConfigured() {
    return url.length > 0;
  }

  PushResult push(const MobileDevice device, const PushMessage message) {
    if (!isConfigured)
      return PushResult(false, "no push gateway configured");
    PushResult result;
    auto settings = new HTTPClientSettings;
    settings.connectTimeout = 5.seconds;
    settings.readTimeout = 10.seconds;
    try
      requestHTTP(url, (scope req) {
        req.method = HTTPMethod.POST;
        if (token.length)
          req.headers["Authorization"] = "Bearer " ~ token;
        req.writeJsonBody(Json.emptyObject.set("deviceToken", device.pushToken).set("platform", enumValue(device.platform))
            .set("title", message.title).set("body", message.body_).set("messageId", message.id.value));
      }, (scope res) {
        result.accepted = res.statusCode >= 200 && res.statusCode < 300;
        result.message = "HTTP %d".format(res.statusCode);
        res.dropBody();
      }, settings);
    catch (Exception e)
      result.message = e.msg;
    return result;
  }
}
