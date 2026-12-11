/// An entry of a customer's activity (registrations, logins, failed logins,
/// password changes, consent decisions, linked identities, …) — what the
/// customer and customer care see about an account. Kept for the event
/// retention of the site policy; removed with the customer.
module uim.platform.customer_identity.domain.entities.customer_event;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CustomerEvent {
  mixin TenantEntity!CustomerEventId;

  CustomerId customerId;
  CustomerAction action = CustomerAction.loginSucceeded;
  bool success = true;
  string ipAddress;
  string userAgent;
  string details; /// short text (provider, statement, reason; never secrets)

  void validate() const {
    requireId(customerId.value, "customerId");
    requireMaxLength(ipAddress, 64, "ipAddress");
    requireMaxLength(userAgent, 512, "userAgent");
    requireMaxLength(details, 2000, "details");
  }
}

///
unittest {
  CustomerEvent e;
  assert(failsWith(CidErrorKind.invalid, () { e.validate(); }));
  e.customerId = CustomerId("c1");
  e.validate();
}
