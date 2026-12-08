/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// IP addresses and CIDR blocks of the access rules (IPv4 and IPv6, pure
/// parsing without name resolution). IPv4 addresses are kept as IPv4-mapped
/// IPv6 addresses (::ffff:a.b.c.d), so one comparison serves both families.
module uim.platform.redis.domain.types.network;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct IpAddress {
  ubyte[16] bytes;
  bool v4;
}

struct CidrBlock {
  IpAddress address; /// the network address (host bits cleared)
  int prefix; /// prefix length in the address family (0-32 or 0-128)

  /// Canonical text ("10.0.0.0/8", "2001:db8::/32").
  string toString() const {
    return addressText(address) ~ "/" ~ prefix.to!string;
  }

  bool contains(const IpAddress ip) const pure {
    if (ip.v4 != address.v4)
      return false;
    auto bits = address.v4 ? prefix + 96 : prefix;
    foreach (i; 0 .. 16) {
      auto keep = bits >= 8 * (i + 1) ? 8 : bits > 8 * i ? bits - 8 * i : 0;
      if (keep == 0)
        break;
      auto mask = cast(ubyte)(0xFF << (8 - keep));
      if ((ip.bytes[i] & mask) != (address.bytes[i] & mask))
        return false;
    }
    return true;
  }
}

private bool parseV4(string text, ref ubyte[4] octets) pure {
  auto parts = text.split(".");
  if (parts.length != 4)
    return false;
  foreach (i, p; parts) {
    if (p.length == 0 || p.length > 3 || !p.all!(c => c >= '0' && c <= '9') || (p.length > 1 && p[0] == '0'))
      return false;
    auto v = p.to!int;
    if (v > 255)
      return false;
    octets[i] = cast(ubyte) v;
  }
  return true;
}

private bool parseHexGroup(string g, ref ushort value) pure {
  if (g.length == 0 || g.length > 4)
    return false;
  uint v;
  foreach (c; g) {
    uint d;
    if (c >= '0' && c <= '9')
      d = c - '0';
    else if (c >= 'a' && c <= 'f')
      d = c - 'a' + 10;
    else if (c >= 'A' && c <= 'F')
      d = c - 'A' + 10;
    else
      return false;
    v = v * 16 + d;
  }
  value = cast(ushort) v;
  return true;
}

/// Parse "a.b.c.d" or an IPv6 address ("2001:db8::1", "::ffff:10.0.0.1").
bool parseIpAddress(string text, out IpAddress ip) pure {
  auto t = text.strip;
  ubyte[4] v4;
  if (parseV4(t, v4)) {
    ip.v4 = true;
    ip.bytes[10] = 0xFF;
    ip.bytes[11] = 0xFF;
    ip.bytes[12 .. 16] = v4[];
    return true;
  }
  if (!t.canFind(':') || t.count("::") > 1)
    return false;
  ushort[] groupsOf(string part, bool allowV4Tail) {
    ushort[] groups;
    if (part.length == 0)
      return groups;
    auto items = part.split(":");
    foreach (i, g; items) {
      if (allowV4Tail && i + 1 == items.length && g.canFind('.')) {
        ubyte[4] tail;
        if (!parseV4(g, tail))
          return null;
        groups ~= cast(ushort)(tail[0] << 8 | tail[1]);
        groups ~= cast(ushort)(tail[2] << 8 | tail[3]);
        continue;
      }
      ushort value;
      if (!parseHexGroup(g, value))
        return null;
      groups ~= value;
    }
    return groups;
  }
  ushort[] head, tail;
  auto gap = t.indexOf("::");
  if (gap >= 0) {
    auto left = t[0 .. gap];
    auto right = t[gap + 2 .. $];
    head = groupsOf(left, false);
    tail = groupsOf(right, true);
    if ((left.length && head is null) || (right.length && tail is null) || head.length + tail.length > 7)
      return false;
  } else {
    head = groupsOf(t, true);
    if (head.length != 8)
      return false;
  }
  ushort[8] all;
  all[0 .. head.length] = head[];
  all[8 - tail.length .. 8] = tail[];
  foreach (i, g; all) {
    ip.bytes[2 * i] = cast(ubyte)(g >> 8);
    ip.bytes[2 * i + 1] = cast(ubyte)(g & 0xFF);
  }
  ip.v4 = false;
  return true;
}

/// Text of an address (dotted for IPv4, eight hex groups for IPv6).
string addressText(const IpAddress ip) pure {
  if (ip.v4)
    return format("%d.%d.%d.%d", ip.bytes[12], ip.bytes[13], ip.bytes[14], ip.bytes[15]);
  // RFC 5952: lower case hex, the first longest run of two or more zero groups as "::"
  uint[8] g;
  foreach (i; 0 .. 8)
    g[i] = ip.bytes[2 * i] << 8 | ip.bytes[2 * i + 1];
  size_t bestStart, bestLength, runStart, runLength;
  foreach (i; 0 .. 8) {
    if (g[i] == 0) {
      if (runLength == 0)
        runStart = i;
      runLength++;
      if (runLength > bestLength) {
        bestStart = runStart;
        bestLength = runLength;
      }
    } else
      runLength = 0;
  }
  string hex(size_t from, size_t to) {
    string[] parts;
    foreach (i; from .. to)
      parts ~= format("%x", g[i]);
    return parts.join(":");
  }
  if (bestLength < 2)
    return hex(0, 8);
  return hex(0, bestStart) ~ "::" ~ hex(bestStart + bestLength, 8);
}

/// Parse "a.b.c.d/n" or "<ipv6>/n"; an address without prefix is a host
/// (/32, /128). Host bits must be zero ("10.0.0.1/8" is refused).
bool parseCidr(string text, out CidrBlock block) pure {
  auto t = text.strip;
  auto slash = t.indexOf('/');
  auto addressPart = slash >= 0 ? t[0 .. slash] : t;
  IpAddress ip;
  if (!parseIpAddress(addressPart, ip))
    return false;
  auto max = ip.v4 ? 32 : 128;
  auto prefix = max;
  if (slash >= 0) {
    auto p = t[slash + 1 .. $];
    if (p.length == 0 || p.length > 3 || !p.all!(c => c >= '0' && c <= '9'))
      return false;
    prefix = p.to!int;
    if (prefix > max)
      return false;
  }
  // host bits must be zero
  auto bits = ip.v4 ? prefix + 96 : prefix;
  foreach (i; 0 .. 16) {
    auto keep = bits >= 8 * (i + 1) ? 8 : bits > 8 * i ? bits - 8 * i : 0;
    auto mask = cast(ubyte)(keep == 0 ? 0 : 0xFF << (8 - keep));
    if ((ip.bytes[i] & ~mask & 0xFF) != 0)
      return false;
  }
  block = CidrBlock(ip, prefix);
  return true;
}

/// The canonical CIDR text or invalid.
string requireCidr(string text) {
  CidrBlock block;
  if (!parseCidr(text, block))
    throw RdsException.invalid("error.invalidCidr", text);
  return block.toString;
}

///
unittest {
  IpAddress a;
  assert(parseIpAddress("10.1.2.3", a) && a.v4 && addressText(a) == "10.1.2.3");
  assert(!parseIpAddress("10.1.2", a) && !parseIpAddress("256.1.1.1", a) && !parseIpAddress("01.1.1.1", a));
  assert(parseIpAddress("2001:db8::1", a) && !a.v4 && addressText(a) == "2001:db8::1");
  assert(parseIpAddress("::", a) && addressText(a) == "::");
  assert(parseIpAddress("1:0:0:2:0:0:0:3", a) && addressText(a) == "1:0:0:2::3", "the longest run");
  assert(parseIpAddress("1:0:2:3:4:5:6:7", a) && addressText(a) == "1:0:2:3:4:5:6:7", "no single group");
  assert(parseIpAddress("::", a) && parseIpAddress("::ffff:10.0.0.1", a) && !parseIpAddress("1::2::3", a));
  assert(!parseIpAddress("2001:db8::g", a) && !parseIpAddress("hello", a));

  CidrBlock b;
  assert(parseCidr("10.0.0.0/8", b) && b.toString == "10.0.0.0/8");
  assert(!parseCidr("10.0.0.1/8", b), "host bits set");
  assert(parseCidr("192.168.1.7", b) && b.prefix == 32);
  assert(!parseCidr("10.0.0.0/33", b) && !parseCidr("10.0.0.0/", b));
  assert(parseCidr("0.0.0.0/0", b));
  IpAddress x;
  parseIpAddress("8.8.8.8", x);
  assert(b.contains(x));
  parseCidr("10.0.0.0/8", b);
  parseIpAddress("10.200.3.4", x);
  assert(b.contains(x));
  parseIpAddress("11.0.0.1", x);
  assert(!b.contains(x));
  parseCidr("172.16.0.0/12", b);
  parseIpAddress("172.31.255.255", x);
  assert(b.contains(x));
  parseIpAddress("172.32.0.0", x);
  assert(!b.contains(x));
  assert(parseCidr("2001:db8::/32", b) && b.toString == "2001:db8::/32");
  parseIpAddress("2001:db8:ffff::1", x);
  assert(b.contains(x));
  parseIpAddress("10.0.0.1", x);
  assert(!b.contains(x), "other family");
  assert(requireCidr(" 10.0.0.0/8 ") == "10.0.0.0/8");
  assert(failsWith(RdsErrorKind.invalid, () { requireCidr("10.0.0.0/99"); }));
}
