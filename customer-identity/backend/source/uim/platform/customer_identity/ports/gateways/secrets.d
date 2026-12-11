/// Driven ports for secrets at rest and for the messages to customers.
module uim.platform.customer_identity.ports.gateways.secrets;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Marker of sealed values.
enum string sealedPrefix = "enc:v1:";

bool isSealed(string value) pure {
  return value.startsWith(sealedPrefix);
}

/// Seals the client secrets of identity providers.
interface ISecretCipher {
  /// Seal a secret ("" stays ""; sealed values are returned unchanged).
  string seal(string plain);
  /// Open a sealed secret (plain values are returned unchanged); throws
  /// invalid ("error.secret") if the value was sealed with another key.
  string open(string sealed);
}

/// A message to a customer (e-mail verification, password reset).
struct CustomerMessage {
  TenantId tenantId;
  string customerId;
  string email;
  string locale;
  string kind; /// "verification" | "passwordReset"
  string code; /// the one-time code
  long expiresAt; /// std time
}

/// Delivers the one-time codes to customers (the default adapter writes
/// them to the outbox of the structured log; a mail service can replace it).
interface ICustomerMessenger {
  void send(CustomerMessage message);
}

/// Keeps the messages (tests, demo content).
class MemoryCustomerMessenger : ICustomerMessenger {
  CustomerMessage[] sent;

  void send(CustomerMessage message) {
    sent ~= message;
  }

  /// The last code sent to the address ("" if none).
  string lastCode(string email, string kind) const {
    foreach_reverse (m; sent)
      if (m.email == email && m.kind == kind)
        return m.code;
    return "";
  }
}
