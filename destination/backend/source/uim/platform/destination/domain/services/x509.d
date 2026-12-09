/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Reading X.509 certificates (PEM text or DER as base64): the details
/// shown for an uploaded certificate — subject and issuer (RFC 4514,
/// "CN=…, O=…, C=…"), serial number (hex), validity and the SHA-256
/// fingerprint. A minimal DER walk over the TBSCertificate; signatures are
/// not verified (the remote system does that). Binary keystores (PKCS#12,
/// JKS) are only checked for valid base64.
module uim.platform.destination.domain.services.x509;

import std.base64 : Base64;
import std.digest.sha : sha256Of;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct X509Details {
  string subject;
  string issuer;
  string serialNumber;
  string fingerprint;
  long validFrom; /// std time
  long validTo; /// std time
  size_t certificates; /// number of certificates of a PEM bundle (details: the first)
}

/// Read the certificate content of a format; throws invalid for unreadable
/// content. Binary keystores return empty details.
X509Details readCertificate(string content, CertificateFormat format) {
  final switch (format) {
  case CertificateFormat.pem:
    auto ders = pemBlocks(content, "CERTIFICATE");
    if (ders.length == 0)
      throw DstException.invalid("error.invalidCertificate", "no -----BEGIN CERTIFICATE----- block");
    auto d = parseDer(ders[0]);
    d.certificates = ders.length;
    return d;
  case CertificateFormat.der:
    auto d = parseDer(decodeBase64(content));
    d.certificates = 1;
    return d;
  case CertificateFormat.p12:
  case CertificateFormat.pfx:
  case CertificateFormat.jks:
    if (decodeBase64(content).length < 16)
      throw DstException.invalid("error.invalidCertificate", "keystore too short");
    return X509Details.init;
  }
}

/// Base64 with optional whitespace (also URL-safe) → bytes; throws invalid.
ubyte[] decodeBase64(string text) @trusted {
  string compact;
  foreach (c; text)
    if (c != ' ' && c != '\n' && c != '\r' && c != '\t')
      compact ~= c == '-' ? '+' : c == '_' ? '/' : c;
  while (compact.length % 4)
    compact ~= '=';
  try
    return Base64.decode(compact);
  catch (Exception)
    throw DstException.invalid("error.invalidCertificate", "invalid base64");
}

/// The DER contents of the PEM blocks of a label ("CERTIFICATE").
ubyte[][] pemBlocks(string pem, string label) {
  ubyte[][] blocks;
  auto begin = "-----BEGIN " ~ label ~ "-----";
  auto end = "-----END " ~ label ~ "-----";
  auto rest = pem;
  while (true) {
    auto b = rest.indexOf(begin);
    if (b < 0)
      break;
    rest = rest[b + begin.length .. $];
    auto e = rest.indexOf(end);
    if (e < 0)
      throw DstException.invalid("error.invalidCertificate", "missing " ~ end);
    blocks ~= decodeBase64(rest[0 .. e]);
    rest = rest[e + end.length .. $];
  }
  return blocks;
}

// ── DER ─────────────────────────────────────────────────────────────────────

private struct Tlv {
  ubyte tag;
  const(ubyte)[] value;
  size_t size; /// header + value
}

private Tlv readTlv(const(ubyte)[] data) {
  if (data.length < 2)
    throw DstException.invalid("error.invalidCertificate", "truncated");
  Tlv t;
  t.tag = data[0];
  size_t length = data[1];
  size_t header = 2;
  if (length & 0x80) {
    auto n = length & 0x7F;
    if (n == 0 || n > 4 || data.length < 2 + n)
      throw DstException.invalid("error.invalidCertificate", "bad length");
    length = 0;
    foreach (i; 0 .. n)
      length = (length << 8) | data[2 + i];
    header += n;
  }
  if (data.length < header + length)
    throw DstException.invalid("error.invalidCertificate", "truncated");
  t.value = data[header .. header + length];
  t.size = header + length;
  return t;
}

/// The children of a constructed value.
private Tlv[] children(const(ubyte)[] data) {
  Tlv[] items;
  while (data.length) {
    auto t = readTlv(data);
    items ~= t;
    data = data[t.size .. $];
  }
  return items;
}

private string hexText(const(ubyte)[] bytes, string separator = "") {
  import std.format : format;

  string s;
  foreach (i, b; bytes) {
    if (i && separator.length)
      s ~= separator;
    s ~= format("%02X", b);
  }
  return s;
}

private string oidText(const(ubyte)[] oid) {
  if (oid.length == 0)
    return "";
  string s = (oid[0] / 40).to!string ~ "." ~ (oid[0] % 40).to!string;
  ulong v;
  foreach (b; oid[1 .. $]) {
    v = (v << 7) | (b & 0x7F);
    if (!(b & 0x80)) {
      s ~= "." ~ v.to!string;
      v = 0;
    }
  }
  return s;
}

private enum string[string] attributeNames = [
    "2.5.4.3": "CN", "2.5.4.6": "C", "2.5.4.7": "L", "2.5.4.8": "ST", "2.5.4.10": "O", "2.5.4.11": "OU",
    "2.5.4.5": "serialNumber", "1.2.840.113549.1.9.1": "emailAddress", "0.9.2342.19200300.100.1.25": "DC"
  ];

/// Name → "CN=…, OU=…, O=…, C=…" (RFC 4514: last RDN first).
private string nameText(const(ubyte)[] name) @trusted {
  string[] parts;
  foreach (rdn; children(name))
    foreach (atv; children(rdn.value)) {
      auto pair = children(atv.value);
      if (pair.length < 2 || pair[0].tag != 0x06)
        continue;
      auto oid = oidText(pair[0].value);
      auto key = attributeNames.get(oid, oid);
      parts ~= key ~ "=" ~ (cast(string) pair[1].value).idup;
    }
  parts.reverse();
  return parts.join(", ");
}

/// UTCTime (YYMMDDhhmmssZ; 50-99 → 19YY) or GeneralizedTime → std time.
private long timeOf(Tlv t) @trusted {
  auto s = (cast(string) t.value).idup;
  string year;
  if (t.tag == 0x17 && s.length >= 13) {
    auto yy = s[0 .. 2].to!int;
    year = (yy >= 50 ? "19" : "20") ~ s[0 .. 2];
    s = s[2 .. $];
  } else if (t.tag == 0x18 && s.length >= 15) {
    year = s[0 .. 4];
    s = s[4 .. $];
  } else
    throw DstException.invalid("error.invalidCertificate", "bad time");
  try
    return parseIsoTime(year ~ "-" ~ s[0 .. 2] ~ "-" ~ s[2 .. 4] ~ "T" ~ s[4 .. 6] ~ ":" ~ s[6 .. 8] ~ ":" ~ s[8 .. 10] ~ "Z");
  catch (Exception)
    throw DstException.invalid("error.invalidCertificate", "bad time");
}

/// Parse a DER certificate.
X509Details parseDer(const(ubyte)[] der) @trusted {
  auto cert = readTlv(der);
  if (cert.tag != 0x30)
    throw DstException.invalid("error.invalidCertificate", "not a certificate");
  auto parts = children(cert.value);
  if (parts.length < 3 || parts[0].tag != 0x30)
    throw DstException.invalid("error.invalidCertificate", "not a certificate");
  auto tbs = children(parts[0].value);
  size_t i = tbs.length && tbs[0].tag == 0xA0 ? 1 : 0; // [0] version
  if (tbs.length < i + 6 || tbs[i].tag != 0x02)
    throw DstException.invalid("error.invalidCertificate", "incomplete");
  X509Details d;
  d.serialNumber = hexText(tbs[i].value);
  d.issuer = nameText(tbs[i + 2].value);
  auto validity = children(tbs[i + 3].value);
  if (validity.length != 2)
    throw DstException.invalid("error.invalidCertificate", "bad validity");
  d.validFrom = timeOf(validity[0]);
  d.validTo = timeOf(validity[1]);
  d.subject = nameText(tbs[i + 4].value);
  d.fingerprint = hexText(sha256Of(der[0 .. cert.size])[], ":");
  return d;
}

///
unittest {
  // openssl req -x509 -newkey ec … -subj "/C=DE/O=UIM Demo/CN=erp.example.com" -set_serial 4660 -days 3650
  enum pem = "-----BEGIN CERTIFICATE-----
MIIBtjCCAV2gAwIBAgICEjQwCgYIKoZIzj0EAwIwOjELMAkGA1UEBhMCREUxETAP
BgNVBAoMCFVJTSBEZW1vMRgwFgYDVQQDDA9lcnAuZXhhbXBsZS5jb20wHhcNMjYx
MjA5MjAyODExWhcNMzYxMjA2MjAyODExWjA6MQswCQYDVQQGEwJERTERMA8GA1UE
CgwIVUlNIERlbW8xGDAWBgNVBAMMD2VycC5leGFtcGxlLmNvbTBZMBMGByqGSM49
AgEGCCqGSM49AwEHA0IABLXjbUSiKKWMETaPlfG+1nmG1htZqwyfCvxb01VvqAQG
zxRUspjfUq1zxPNEddrIGkkYHL/PlrR2oqva71EbPDijUzBRMB0GA1UdDgQWBBSA
2zAi8Q4tOALEpoh+ilNLv2JzwTAfBgNVHSMEGDAWgBSA2zAi8Q4tOALEpoh+ilNL
v2JzwTAPBgNVHRMBAf8EBTADAQH/MAoGCCqGSM49BAMCA0cAMEQCIDBn/axWMTAM
2Vh9L+0O3eDmuTc+VGDkxnQryV7OJ0t1AiApQO36E52MSLghCzzE4og+dk2eSUV1
ixpVgrIPcsurDg==
-----END CERTIFICATE-----
";
  auto d = readCertificate("key material first\n" ~ pem ~ pem, CertificateFormat.pem);
  assert(d.subject == "CN=erp.example.com, O=UIM Demo, C=DE", d.subject);
  assert(d.issuer == d.subject && d.serialNumber == "1234" && d.certificates == 2);
  assert(isoTimeText(d.validFrom) == "2026-12-09T20:28:11Z" && isoTimeText(d.validTo) == "2036-12-06T20:28:11Z");
  assert(d.fingerprint == "6D:92:3E:2F:F2:CE:13:DC:47:8B:A7:67:19:B5:46:2A:3D:8E:D1:6F:BA:E9:A3:07:32:D5:D4:7C:38:7F:27:07",
    d.fingerprint);
  // the same certificate as DER (base64 of the PEM block)
  auto body_ = pem["-----BEGIN CERTIFICATE-----".length .. pem.indexOf("-----END")];
  assert(readCertificate(body_, CertificateFormat.der).serialNumber == "1234");
  // GeneralizedTime (after 2049)
  enum ca = "-----BEGIN CERTIFICATE-----
MIIB1TCCAXygAwIBAgIBATAKBggqhkjOPQQDAjBJMQswCQYDVQQGEwJERTERMA8G
A1UECgwIVUlNIERlbW8xDDAKBgNVBAsMA1BLSTEZMBcGA1UEAwwQVUlNIERlbW8g
Um9vdCBDQTAgFw0yNjEyMDkyMDI4MTdaGA8yMDUyMTIxMjIwMjgxN1owSTELMAkG
A1UEBhMCREUxETAPBgNVBAoMCFVJTSBEZW1vMQwwCgYDVQQLDANQS0kxGTAXBgNV
BAMMEFVJTSBEZW1vIFJvb3QgQ0EwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAAT7
SC6vz3cBsUWMl0HcciUwy3IU+H9xR6umMfPidyKxRdyKvPebg9V8OznQlbUEEgEE
gVn8+qA5VQgZfecpnX6go1MwUTAdBgNVHQ4EFgQU5Nna/VlXgt0mMKL/qFb2MlO0
FsswHwYDVR0jBBgwFoAU5Nna/VlXgt0mMKL/qFb2MlO0FsswDwYDVR0TAQH/BAUw
AwEB/zAKBggqhkjOPQQDAgNHADBEAiAftCNUn5NmaflG/uMqc93puGCd08+123Ow
AZnChbwQZAIgCl/StsJFtP6UrTV4+p/KMAIMgVAaRP7BORrrgH0l9fI=
-----END CERTIFICATE-----";
  auto c = readCertificate(ca, CertificateFormat.pem);
  assert(c.subject == "CN=UIM Demo Root CA, OU=PKI, O=UIM Demo, C=DE" && c.serialNumber == "01", c.subject);
  assert(isoTimeText(c.validTo) == "2052-12-12T20:28:17Z");
  assert(failsWith(DstErrorKind.invalid, () { readCertificate("garbage", CertificateFormat.pem); }));
  assert(failsWith(DstErrorKind.invalid, () { readCertificate("bm90IGEgY2VydA==", CertificateFormat.der); }));
  assert(failsWith(DstErrorKind.invalid, () { readCertificate("-----BEGIN CERTIFICATE-----\nMIIB", CertificateFormat.pem); }));
  assert(readCertificate("MIIKZgIBAzCCCiwGCSqGSIb3DQEHAaCCCh0EggoZMIIKFTCCBK8GCSqG", CertificateFormat.p12).subject == "");
  assert(failsWith(DstErrorKind.invalid, () { readCertificate("!!", CertificateFormat.p12); }));
}
