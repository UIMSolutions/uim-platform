/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The outbox adapter of the customer messenger: verification and reset
/// messages are written to the structured service log (component
/// uim-customer-identity, message "outbox"), where a mail relay or a
/// developer picks them up. It keeps the last messages for diagnostics.
/// A production installation replaces it by a mail or SMS gateway.
module uim.platform.customer_identity.infrastructure.clients.messenger;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class LogCustomerMessenger : ICustomerMessenger {
  protected CustomerMessage[] recent;
  size_t capacity = 50;
  bool log = true;

  void send(CustomerMessage m) {
    recent ~= m;
    if (recent.length > capacity)
      recent = recent[$ - capacity .. $];
    if (!log)
      return;
    auto fields = Json.emptyObject;
    fields["tenantId"] = m.tenantId.value;
    fields["customerId"] = m.customerId;
    fields["to"] = m.email;
    fields["locale"] = m.locale;
    fields["kind"] = m.kind;
    fields["code"] = m.code;
    fields["expiresAt"] = isoTimeText(m.expiresAt);
    logServiceEvent("info", "outbox", fields);
  }

  /// The last messages (newest last).
  const(CustomerMessage)[] messages() const {
    return recent;
  }
}

///
unittest {
  auto m = new LogCustomerMessenger;
  m.log = false;
  m.capacity = 2;
  foreach (i; 0 .. 3)
    m.send(CustomerMessage(TenantId("t"), "c" ~ i.to!string, "a@b.c", "en", "verification", "12345" ~ i.to!string));
  assert(m.messages.length == 2 && m.messages[$ - 1].code == "123452");
}
