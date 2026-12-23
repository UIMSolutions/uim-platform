/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules of the private network: IP addresses, host names, ports,
/// regions and the resource ids of the IaaS providers.
module uim.platform.private_link.domain.types.network;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// Dotted IPv4 address ("10.0.4.12").
bool isValidIpv4(string ip) pure {
  auto parts = ip.split(".");
  if (parts.length != 4)
    return false;
  foreach (p; parts) {
    if (p.length == 0 || p.length > 3 || !p.all!(c => c >= '0' && c <= '9'))
      return false;
    if (p.length > 1 && p[0] == '0')
      return false; // no octal look-alikes
    if (p.to!int > 255)
      return false;
  }
  return true;
}

/// IPv6 address (hex groups, at most one "::"; no zone ids).
bool isValidIpv6(string ip) pure {
  if (ip.length < 2 || ip.length > 39 || !ip.all!(c => (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')
      || (c >= 'A' && c <= 'F') || c == ':'))
    return false;
  auto compressed = ip.indexOf("::");
  if (compressed >= 0 && ip[compressed + 2 .. $].indexOf("::") >= 0)
    return false;
  auto groups = ip.split(":");
  size_t filled;
  foreach (g; groups) {
    if (g.length > 4)
      return false;
    if (g.length)
      filled++;
  }
  return compressed >= 0 ? filled < 8 : groups.length == 8 && filled == 8;
}

/// Private address ranges (RFC 1918, RFC 6598 shared space, IPv6 unique local).
bool isPrivateAddress(string ip) pure {
  if (isValidIpv4(ip)) {
    auto o = ip.split(".").map!(p => p.to!int).array;
    return o[0] == 10 || (o[0] == 172 && o[1] >= 16 && o[1] <= 31) || (o[0] == 192 && o[1] == 168)
      || (o[0] == 100 && o[1] >= 64 && o[1] <= 127);
  }
  return isValidIpv6(ip) && (ip.toLower.startsWith("fc") || ip.toLower.startsWith("fd"));
}

/// "" or a private IPv4 / IPv6 address.
void requirePrivateIp(string ip, string field = "privateIpAddress") {
  if (ip.length == 0)
    return;
  if (!isValidIpv4(ip) && !isValidIpv6(ip))
    throw PrivateLinkException.invalid("error.invalidIp", "@field." ~ field, ip);
  if (!isPrivateAddress(ip))
    throw PrivateLinkException.invalid("error.publicIp", ip);
}

/// DNS host name: labels of [a-z0-9-] (1-63 characters, not starting or
/// ending with '-'), at most 253 characters, at least two labels.
bool isValidHostname(string host) pure {
  if (host.length == 0 || host.length > 253)
    return false;
  auto labels = host.split(".");
  if (labels.length < 2)
    return false;
  foreach (l; labels)
    if (l.length == 0 || l.length > 63 || l[0] == '-' || l[$ - 1] == '-' || !l.all!(c => (c >= 'a' && c <= 'z')
        || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-'))
      return false;
  return true;
}

void requireHostname(string host, string field = "hostname") {
  if (host.length && !isValidHostname(host))
    throw PrivateLinkException.invalid("error.invalidHostname", "@field." ~ field, host);
}

/// 0 (not set) or 1-65535.
void requirePort(long port, string field = "port") {
  requireRange(port, 0, 65_535, field);
}

/// Region of a cloud provider ("westeurope", "eu-central-1", "europe-west3").
void requireRegion(string region) {
  auto ok = region.length >= 2 && region.length <= 40 && region[0] != '-' && region[$ - 1] != '-'
    && region.all!(c => (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-');
  if (!ok)
    throw PrivateLinkException.invalid("error.invalidRegion", region);
}

/// Does the resource id have the form of the provider?
///   azure  /subscriptions/<id>/resourceGroups/<group>/providers/<namespace>/…
///   aws    arn:aws:… or com.amazonaws.vpce.<region>.vpce-svc-…
///   gcp    projects/<project>/regions/<region>/serviceAttachments/<name>
bool isValidResourceId(IaasProvider provider, string id) pure {
  if (id.length < 8 || id.length > 1024 || id.any!(c => c <= ' ' || c == '"' || c == '<' || c == '>'))
    return false;
  final switch (provider) {
  case IaasProvider.azure:
    return id.toLower.startsWith("/subscriptions/") && id.toLower.canFind("/providers/");
  case IaasProvider.aws:
    return id.startsWith("arn:aws") || id.startsWith("com.amazonaws.vpce.");
  case IaasProvider.gcp:
    return id.startsWith("projects/") && id.canFind("/serviceAttachments/");
  }
}

void requireResourceId(IaasProvider provider, string id) {
  requireText(id, "resourceId");
  if (!isValidResourceId(provider, id))
    throw PrivateLinkException.invalid("error.invalidResourceId", id, "@iaasProvider." ~ cast(string) provider);
}

///
unittest {
  assert(isValidIpv4("10.0.4.12") && !isValidIpv4("10.0.4") && !isValidIpv4("10.0.4.256") && !isValidIpv4("10.01.0.1"));
  assert(isValidIpv6("fd00::1") && isValidIpv6("2001:db8:0:0:0:0:0:1") && !isValidIpv6("fd00::1::2") && !isValidIpv6("g::1"));
  assert(isPrivateAddress("10.1.2.3") && isPrivateAddress("172.20.0.1") && isPrivateAddress("192.168.1.1")
      && isPrivateAddress("fd12::7") && !isPrivateAddress("8.8.8.8") && !isPrivateAddress("172.32.0.1"));
  assert(failsWith(PrivateLinkErrorKind.invalid, () { requirePrivateIp("8.8.8.8"); }));
  assert(failsWith(PrivateLinkErrorKind.invalid, () { requirePrivateIp("abc"); }));
  requirePrivateIp("");
  assert(isValidHostname("sql.privatelink.database.windows.net") && !isValidHostname("localhost")
      && !isValidHostname("-a.example.com") && !isValidHostname("a..b"));
  requireRegion("eu-central-1");
  assert(failsWith(PrivateLinkErrorKind.invalid, () { requireRegion("EU Central"); }));
  assert(failsWith(PrivateLinkErrorKind.invalid, () { requirePort(70_000); }));
  assert(isValidResourceId(IaasProvider.azure, "/subscriptions/1/resourceGroups/rg/providers/Microsoft.Sql/servers/s"));
  assert(isValidResourceId(IaasProvider.aws, "com.amazonaws.vpce.eu-central-1.vpce-svc-0a1b2c"));
  assert(isValidResourceId(IaasProvider.gcp, "projects/p/regions/europe-west3/serviceAttachments/hana"));
  assert(!isValidResourceId(IaasProvider.aws, "/subscriptions/1/providers/x"));
}
