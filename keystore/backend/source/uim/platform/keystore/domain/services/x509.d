/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Reading key material — a minimal DER walk, no signature checks:
///
///   certificates   PEM text or DER (base64): subject and issuer (RFC 4514,
///                  "CN=…, O=…, C=…"), serial number (hex), validity, the
///                  SHA-256 fingerprint, the public key algorithm and the
///                  length of a PEM chain
///   private keys   PKCS#8 ("PRIVATE KEY"), PKCS#1 ("RSA PRIVATE KEY") and
///                  SEC 1 ("EC PRIVATE KEY") in PEM or DER: the algorithm
///                  ("RSA 2048", "EC P-256", "Ed25519"); encrypted PKCS#8 is
///                  accepted without details
///   secret keys    raw bytes as base64 (16 to 64 bytes): "AES-<bits>"
///   keystore files JKS and JCEKS (magic number, version, entry count),
///                  PKCS#12 (DER structure, version 3), PEM (certificate and
///                  key blocks); size and SHA-256 fingerprint of the file
module uim.platform.keystore.domain.services.x509;

import std.base64 : Base64;
import std.digest.sha : sha256Of;
import uim.platform.keystore;

mixin(ShowModule!());

@safe:

struct X509Details {
  string subject;
  string issuer;
  string serialNumber;
  string fingerprint;
  string keyAlgorithm; /// of the public key ("EC P-256", "RSA 2048")
  long validFrom; /// std time
  long validTo; /// std time
  size_t certificates; /// number of certificates of a PEM chain (details: the first)
}

/// Algorithm and fingerprint of a key.
struct KeyDetails {
  string algorithm;
  string fingerprint;
}

/// What a keystore file contains, as far as it can be read without its password.
struct KeystoreFileInfo {
  long sizeBytes;
  string fingerprint;
  long entries = -1; /// JKS, JCEKS: the entry count of the header; PEM: blocks; PKCS#12: -1 (unknown)
  long certificates; /// PEM: certificate blocks
  long privateKeys; /// PEM: private key blocks
}

/// One block of a PEM text ("CERTIFICATE", "PRIVATE KEY", …) with its text.
struct PemBlock {
  string label;
  string text; /// the whole block including the BEGIN and END lines
  ubyte[] der;
}

/// Read a certificate (chain); throws invalid for unreadable content.
X509Details readCertificate(string content, EntryFormat format) {
  final switch (format) {
  case EntryFormat.pem:
    auto ders = pemBlocks(content, "CERTIFICATE");
    if (ders.length == 0)
      throw KstException.invalid("error.invalidContent", "no -----BEGIN CERTIFICATE----- block");
    auto d = parseDer(ders[0]);
    d.certificates = ders.length;
    return d;
  case EntryFormat.der:
    auto d = parseDer(decodeBase64(content));
    d.certificates = 1;
    return d;
  }
}

/// Read a private key; throws invalid for unreadable content.
KeyDetails readPrivateKey(string content, EntryFormat format) @trusted {
  KeyDetails k;
  if (format == EntryFormat.der) {
    auto der = decodeBase64(content);
    k.algorithm = privateKeyAlgorithm(der, "PRIVATE KEY");
    k.fingerprint = colonHex(sha256Of(der));
    return k;
  }
  foreach (b; allPemBlocks(content)) {
    if (!b.label.endsWith("PRIVATE KEY"))
      continue;
    k.algorithm = b.label == "ENCRYPTED PRIVATE KEY" ? "encrypted" : privateKeyAlgorithm(b.der, b.label);
    k.fingerprint = colonHex(sha256Of(b.der));
    return k;
  }
  throw KstException.invalid("error.invalidContent", "no -----BEGIN PRIVATE KEY----- block");
}

/// Read a secret key (base64 of 16 to 64 raw bytes); throws invalid.
KeyDetails readSecretKey(string content) @trusted {
  auto bytes = decodeBase64(content);
  if (bytes.length < 16 || bytes.length > 64)
    throw KstException.invalid("error.invalidContent", "a secret key has 16 to 64 bytes, not " ~ bytes.length.to!string);
  return KeyDetails("AES-" ~ (bytes.length * 8).to!string, colonHex(sha256Of(bytes)));
}

/// Check a keystore file of a format; throws invalid for content that is
/// not of the format.
KeystoreFileInfo readKeystoreFile(string content, KeystoreFormat format) @trusted {
  KeystoreFileInfo info;
  if (format == KeystoreFormat.pem) {
    auto blocks = allPemBlocks(content);
    if (blocks.length == 0)
      throw KstException.invalid("error.invalidKeystore", "PEM", "no -----BEGIN …----- block");
    foreach (b; blocks) {
      if (b.label == "CERTIFICATE") {
        parseDer(b.der); // readable
        info.certificates++;
      } else if (b.label.endsWith("PRIVATE KEY"))
        info.privateKeys++;
    }
    info.entries = info.certificates + info.privateKeys;
    auto bytes = cast(const(ubyte)[]) content;
    info.sizeBytes = bytes.length;
    info.fingerprint = colonHex(sha256Of(bytes));
    return info;
  }
  ubyte[] bytes;
  try
    bytes = decodeBase64(content);
  catch (KeystoreException)
    throw KstException.invalid("error.invalidKeystore", (cast(string) format).toUpper, "invalid base64");
  info.sizeBytes = bytes.length;
  info.fingerprint = colonHex(sha256Of(bytes));
  uint word(size_t at) {
    return (uint(bytes[at]) << 24) | (uint(bytes[at + 1]) << 16) | (uint(bytes[at + 2]) << 8) | bytes[at + 3];
  }

  final switch (format) {
  case KeystoreFormat.jks:
  case KeystoreFormat.jceks:
    auto magic = format == KeystoreFormat.jks ? 0xFEEDFEED : 0xCECECECE;
    if (bytes.length < 32 || word(0) != magic)
      throw KstException.invalid("error.invalidKeystore", (cast(string) format).toUpper,
        bytes.length >= 4 && word(0) == (format == KeystoreFormat.jks ? 0xCECECECE : 0xFEEDFEED)
          ? "the file is a " ~ (format == KeystoreFormat.jks ? "JCEKS" : "JKS") ~ " keystore" : "wrong magic number");
    if (word(4) != 1 && word(4) != 2)
      throw KstException.invalid("error.invalidKeystore", (cast(string) format).toUpper, "unknown version " ~ word(4).to!string);
    info.entries = word(8);
    break;
  case KeystoreFormat.p12:
    try {
      auto pfx = readTlv(bytes);
      auto parts = children(pfx.value);
      if (pfx.tag != 0x30 || parts.length < 2 || parts[0].tag != 0x02 || parts[0].value != [3])
        throw KstException.invalid("error.invalidKeystore", "PKCS#12", "no PFX version 3 structure");
    } catch (KeystoreException e) {
      throw KstException.invalid("error.invalidKeystore", "PKCS#12", e.args.length > 1 ? e.args[$ - 1] : "unreadable");
    }
    break;
  case KeystoreFormat.pem:
    assert(false);
  }
  return info;
}

/// "AB:CD:…" of bytes.
string colonHex(const(ubyte)[] bytes) {
  return hexText(bytes, ":");
}

/// Every PEM block of a text, in order.
PemBlock[] allPemBlocks(string pem) {
  PemBlock[] blocks;
  auto rest = pem;
  while (true) {
    auto b = rest.indexOf("-----BEGIN ");
    if (b < 0)
      break;
    auto labelEnd = rest[b + 11 .. $].indexOf("-----");
    if (labelEnd < 0)
      break;
    auto label = rest[b + 11 .. b + 11 + labelEnd];
    auto endMarker = "-----END " ~ label ~ "-----";
    auto bodyStart = b + 11 + labelEnd + 5;
    auto e = rest[bodyStart .. $].indexOf(endMarker);
    if (e < 0)
      throw KstException.invalid("error.invalidContent", "missing " ~ endMarker);
    auto body_ = rest[bodyStart .. bodyStart + e];
    // headers of encrypted PKCS#1 keys ("Proc-Type: …") are skipped
    if (body_.canFind(":")) {
      auto blank = body_.indexOf("\n\n");
      body_ = blank >= 0 ? body_[blank + 2 .. $] : body_;
    }
    blocks ~= PemBlock(label, rest[b .. bodyStart + e + endMarker.length], decodeBase64(body_));
    rest = rest[bodyStart + e + endMarker.length .. $];
  }
  return blocks;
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
    throw KstException.invalid("error.invalidContent", "invalid base64");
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
      throw KstException.invalid("error.invalidContent", "missing " ~ end);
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
    throw KstException.invalid("error.invalidContent", "truncated");
  Tlv t;
  t.tag = data[0];
  size_t length = data[1];
  size_t header = 2;
  if (length & 0x80) {
    auto n = length & 0x7F;
    if (n == 0 || n > 4 || data.length < 2 + n)
      throw KstException.invalid("error.invalidContent", "bad length");
    length = 0;
    foreach (i; 0 .. n)
      length = (length << 8) | data[2 + i];
    header += n;
  }
  if (data.length < header + length)
    throw KstException.invalid("error.invalidContent", "truncated");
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
    throw KstException.invalid("error.invalidContent", "bad time");
  try
    return parseIsoTime(year ~ "-" ~ s[0 .. 2] ~ "-" ~ s[2 .. 4] ~ "T" ~ s[4 .. 6] ~ ":" ~ s[6 .. 8] ~ ":" ~ s[8 .. 10] ~ "Z");
  catch (Exception)
    throw KstException.invalid("error.invalidContent", "bad time");
}

private enum string[string] curveNames = [
    "1.2.840.10045.3.1.7": "P-256", "1.3.132.0.34": "P-384", "1.3.132.0.35": "P-521", "1.3.132.0.10": "secp256k1",
    "1.3.36.3.3.2.8.1.1.7": "brainpoolP256r1"
  ];

/// Bits of an unsigned big endian integer (RSA modulus).
private long integerBits(const(ubyte)[] v) {
  while (v.length && v[0] == 0)
    v = v[1 .. $];
  if (v.length == 0)
    return 0;
  long bits = (v.length - 1) * 8;
  for (ubyte b = v[0]; b; b >>= 1)
    bits++;
  return bits;
}

/// "RSA 2048", "EC P-256", "Ed25519" of an AlgorithmIdentifier; rsaKey: the
/// value of the RSA key SEQUENCE (public: [modulus, …]; private: [version, modulus, …]).
private string algorithmName(Tlv algorithmId, const(ubyte)[] rsaKey, size_t modulusIndex) {
  auto parts = children(algorithmId.value);
  if (parts.length == 0 || parts[0].tag != 0x06)
    return "";
  auto oid = oidText(parts[0].value);
  switch (oid) {
  case "1.2.840.113549.1.1.1":
  case "1.2.840.113549.1.1.10":
    if (rsaKey.length) {
      auto ints = children(rsaKey);
      if (ints.length > modulusIndex && ints[modulusIndex].tag == 0x02)
        return "RSA " ~ integerBits(ints[modulusIndex].value).to!string;
    }
    return "RSA";
  case "1.2.840.10045.2.1":
    if (parts.length > 1 && parts[1].tag == 0x06)
      return "EC " ~ curveNames.get(oidText(parts[1].value), oidText(parts[1].value));
    return "EC";
  case "1.3.101.112":
    return "Ed25519";
  case "1.3.101.113":
    return "Ed448";
  case "1.2.840.10040.4.1":
    return "DSA";
  default:
    return oid;
  }
}

/// The public key algorithm of a SubjectPublicKeyInfo.
private string publicKeyAlgorithm(Tlv spki) {
  auto parts = children(spki.value);
  if (parts.length < 2 || parts[0].tag != 0x30 || parts[1].tag != 0x03 || parts[1].value.length < 2)
    return "";
  auto key = parts[1].value[1 .. $]; // unused bits byte
  const(ubyte)[] rsa;
  if (key.length && key[0] == 0x30)
    rsa = readTlv(key).value;
  return algorithmName(parts[0], rsa, 0);
}

/// The algorithm of a private key (DER of a PEM label).
private string privateKeyAlgorithm(const(ubyte)[] der, string label) {
  auto key = readTlv(der);
  if (key.tag != 0x30)
    throw KstException.invalid("error.invalidContent", "not a private key");
  auto parts = children(key.value);
  if (label == "RSA PRIVATE KEY") {
    if (parts.length < 2 || parts[1].tag != 0x02)
      throw KstException.invalid("error.invalidContent", "not an RSA private key");
    return "RSA " ~ integerBits(parts[1].value).to!string;
  }
  if (label == "EC PRIVATE KEY") {
    foreach (p; parts)
      if (p.tag == 0xA0) {
        auto curve = readTlv(p.value);
        if (curve.tag == 0x06)
          return "EC " ~ curveNames.get(oidText(curve.value), oidText(curve.value));
      }
    return "EC";
  }
  // PKCS#8: version, AlgorithmIdentifier, OCTET STRING privateKey
  if (parts.length < 3 || parts[0].tag != 0x02 || parts[1].tag != 0x30 || parts[2].tag != 0x04)
    throw KstException.invalid("error.invalidContent", "not a PKCS#8 private key");
  const(ubyte)[] rsa;
  if (parts[2].value.length && parts[2].value[0] == 0x30)
    rsa = readTlv(parts[2].value).value;
  return algorithmName(parts[1], rsa, 1);
}

/// Parse a DER certificate.
X509Details parseDer(const(ubyte)[] der) @trusted {
  auto cert = readTlv(der);
  if (cert.tag != 0x30)
    throw KstException.invalid("error.invalidContent", "not a certificate");
  auto parts = children(cert.value);
  if (parts.length < 3 || parts[0].tag != 0x30)
    throw KstException.invalid("error.invalidContent", "not a certificate");
  auto tbs = children(parts[0].value);
  size_t i = tbs.length && tbs[0].tag == 0xA0 ? 1 : 0; // [0] version (absent: v1)
  if (tbs.length < i + 6 || tbs[i].tag != 0x02)
    throw KstException.invalid("error.invalidContent", "incomplete certificate");
  X509Details d;
  d.serialNumber = hexText(tbs[i].value);
  d.issuer = nameText(tbs[i + 2].value);
  auto validity = children(tbs[i + 3].value);
  if (validity.length != 2)
    throw KstException.invalid("error.invalidContent", "bad validity");
  d.validFrom = timeOf(validity[0]);
  d.validTo = timeOf(validity[1]);
  d.subject = nameText(tbs[i + 4].value);
  d.keyAlgorithm = publicKeyAlgorithm(tbs[i + 5]);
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
  auto d = readCertificate("key material first\n" ~ pem ~ pem, EntryFormat.pem);
  assert(d.subject == "CN=erp.example.com, O=UIM Demo, C=DE", d.subject);
  assert(d.issuer == d.subject && d.serialNumber == "1234" && d.certificates == 2 && d.keyAlgorithm == "EC P-256");
  assert(isoTimeText(d.validFrom) == "2026-12-09T20:28:11Z" && isoTimeText(d.validTo) == "2036-12-06T20:28:11Z");
  assert(d.fingerprint == "6D:92:3E:2F:F2:CE:13:DC:47:8B:A7:67:19:B5:46:2A:3D:8E:D1:6F:BA:E9:A3:07:32:D5:D4:7C:38:7F:27:07",
    d.fingerprint);
  // the same certificate as DER (base64 of the PEM block)
  auto body_ = pem["-----BEGIN CERTIFICATE-----".length .. pem.indexOf("-----END")];
  assert(readCertificate(body_, EntryFormat.der).serialNumber == "1234");
  // a v1 certificate (no version field) that expired on 2026-03-31
  enum v1 = "-----BEGIN CERTIFICATE-----
MIIBdzCCAR0CAhAAMAoGCCqGSM49BAMCMEcxHzAdBgNVBAMMFmxlZ2FjeS5wYXJ0
bmVyLmV4YW1wbGUxFzAVBgNVBAoMDkxlZ2FjeSBQYXJ0bmVyMQswCQYDVQQGEwJE
RTAeFw0yNTAxMDEwMDAwMDBaFw0yNjAzMzEwMDAwMDBaMEcxHzAdBgNVBAMMFmxl
Z2FjeS5wYXJ0bmVyLmV4YW1wbGUxFzAVBgNVBAoMDkxlZ2FjeSBQYXJ0bmVyMQsw
CQYDVQQGEwJERTBZMBMGByqGSM49AgEGCCqGSM49AwEHA0IABAFXb6arKS4zDCJJ
cb2wLWwBeZ28p3pYsfHV7dWo+QhO9rQTzLACbKANNIvYDhciGVHPxG6ybbfvW0B1
gIlkkSUwCgYIKoZIzj0EAwIDSAAwRQIgVFgiqO7X0/EsKOXtVTPUdkL0ZiQFU9pI
q8rcBfzStIkCIQDpCk2vR2Q59zUyZvUQ+GQVO+mH9MhOHRhSadYpaLHKFw==
-----END CERTIFICATE-----";
  auto old = readCertificate(v1, EntryFormat.pem);
  assert(old.subject == "C=DE, O=Legacy Partner, CN=legacy.partner.example", old.subject);
  assert(isoTimeText(old.validTo) == "2026-03-31T00:00:00Z" && old.serialNumber == "1000");
  assert(old.fingerprint == "50:12:A4:95:9A:F7:40:45:B5:14:EA:BD:33:2D:F8:81:AA:F9:7E:8E:25:A7:A9:88:C3:AB:9A:6B:5D:E9:C4:8A");
  assert(failsWith(KstErrorKind.invalid, () { readCertificate("garbage", EntryFormat.pem); }));
  assert(failsWith(KstErrorKind.invalid, () { readCertificate("bm90IGEgY2VydA==", EntryFormat.der); }));
  assert(failsWith(KstErrorKind.invalid, () { readCertificate("-----BEGIN CERTIFICATE-----\nMIIB", EntryFormat.pem); }));

  // private keys: PKCS#8 EC and RSA
  enum ec = "-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgFelCj3qfIVI92mbf
FLpF3+gupy8o5TTMw+CdcJ2aFO2hRANCAAQLwsMqGfBzA1hf44SY/hlOzhvsCO5R
K5jqL+yBI1qdA7Yi20MmX7Qh+iz9Tdzy7SaQDROy518Dj8W+ub9uZRqB
-----END PRIVATE KEY-----";
  auto k = readPrivateKey(ec, EntryFormat.pem);
  assert(k.algorithm == "EC P-256" && k.fingerprint.startsWith("8C:BC:D5:07"), k.algorithm ~ " " ~ k.fingerprint);
  enum rsa = "-----BEGIN PRIVATE KEY-----
MIICdwIBADANBgkqhkiG9w0BAQEFAASCAmEwggJdAgEAAoGBAKzqW3GoS5Ui8DZI
M1ZS3GgBzgCH4SqlUeepxwVlpjX7v07jVPYULrOd/qv43D6F5Dcrp7hyYDxMRy1Z
Be0Fk+wS/yaCpz5uGLajt0R2c8oR7H1HM4lFgH/GD/H6m8tk5po73sehBHmn+18/
ag4tE5IEwNlRAXIK+VglFmMW69QbAgMBAAECgYBJxf9XwZ7ltS9ZaXqFtPqWYVa7
wT1fDYOhXD0uX00HsS3RAYrJJpk6RwlV4+pLvqI8q6J2Pk4yy7R+c4Hku0F9fnEJ
77FfK2g/kzCI7FIhIlfoPbfqyxEr+5zXlaKJGr8xlHL361X0xWlKT2ACGnVhN4vl
uMlTFLqPt91Nq/LcWQJBANxF73uma0XrSWVghRdY2mXWgUBTxLJBbvNlhV7434kz
4sPr/OXc8ezuYYmEl6mC5LC37t9t1q8HQCF+53+gE1UCQQDI9g9GsiuVdtF5oSwm
j0gTDwL/aSuq4JapXco87f/suY2MXELb6hFPA5TmchRe5Hs4ZJtVOvtWQRDlbtYL
zimvAkEAtwyvLXRo5RvYTJTfRT2jkMmnc4upg/D4gPA222u6Z8xkgChWa7cmnJyl
FaDIYCfUYD8aFTa0F5PQ6YUKYHboWQJBAIusaaWrRBuX/7PXz4XlZCTK9Dxs7orP
mieRJnT+vjfcJ4N8xINwxiLyzFT2yS3DA9mII2YznmiuxH2ScXa3DcUCQBXGGs22
pHPql48DQ5ww4CMvuxnipzV8ZOyft+I2+6Mu2EvYXel6mJ/w53Cstba4Z9GbhMog
vf3PCThA5DxVBZQ=
-----END PRIVATE KEY-----";
  assert(readPrivateKey(rsa, EntryFormat.pem).algorithm == "RSA 1024");
  assert(readPrivateKey("-----BEGIN ENCRYPTED PRIVATE KEY-----\nMAA=\n-----END ENCRYPTED PRIVATE KEY-----",
      EntryFormat.pem).algorithm == "encrypted");
  assert(failsWith(KstErrorKind.invalid, () { readPrivateKey(pem, EntryFormat.pem); }), "a certificate is no key");

  // secret keys
  assert(readSecretKey("AAECAwQFBgcICQoLDA0ODw==").algorithm == "AES-128");
  assert(failsWith(KstErrorKind.invalid, () { readSecretKey("AAEC"); }));

  // keystore files: JKS / JCEKS headers, PKCS#12, PEM
  auto jks = readKeystoreFile("/u3+7QAAAAIAAAABAAAAAgAGbGVnYWN5AAABoovBbWMABVguNTA5", KeystoreFormat.jks);
  assert(jks.entries == 1 && jks.sizeBytes == 39 && jks.fingerprint.length == 95);
  assert(readKeystoreFile("zs7OzgAAAAIAAAABAAAAAwAJdG9rZW4ta2V5AAABoovDUeys7QAF", KeystoreFormat.jceks).entries == 1);
  assert(failsWith(KstErrorKind.invalid, () {
      readKeystoreFile("zs7OzgAAAAIAAAABAAAAAwAJdG9rZW4ta2V5AAABoovDUeys7QAF", KeystoreFormat.jks);
    }), "a JCEKS file is no JKS");
  assert(failsWith(KstErrorKind.invalid, () { readKeystoreFile("MIIBtjCCAV2gAwIBAgIC", KeystoreFormat.p12); }));
  auto p = readKeystoreFile(ec ~ "\n" ~ pem, KeystoreFormat.pem);
  assert(p.certificates == 1 && p.privateKeys == 1 && p.entries == 2);
  assert(failsWith(KstErrorKind.invalid, () { readKeystoreFile("hello", KeystoreFormat.pem); }));
  auto blocks = allPemBlocks(ec ~ "\n" ~ pem);
  assert(blocks.length == 2 && blocks[0].label == "PRIVATE KEY" && blocks[1].text.endsWith("-----END CERTIFICATE-----"));
}
