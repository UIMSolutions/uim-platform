/// A social or federated identity linked to a customer (account linking):
/// the customer's user id at an identity provider of the tenant. One
/// external user id belongs to at most one customer per provider. No
/// provider tokens are kept.
module uim.platform.customer_identity.domain.entities.social_identity;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct SocialIdentity {
  mixin TenantEntity!SocialIdentityId;

  CustomerId customerId;
  string providerId; /// identity provider of the tenant
  IdentityProviderType providerType = IdentityProviderType.google;
  string externalId; /// the user id at the provider ("sub")
  string email; /// e-mail address at the provider
  string displayName;
  long linkedAt;
  long lastLoginAt;
  long logins;

  void validate() const {
    requireId(customerId.value, "customerId");
    requireId(providerId, "providerId");
    requireText(externalId, "externalId");
    requireMaxLength(externalId, 256, "externalId");
    requireEmail(email);
    requireMaxLength(displayName, 200, "displayName");
  }
}

///
unittest {
  SocialIdentity s;
  s.customerId = CustomerId("c1");
  s.providerId = "google";
  assert(failsWith(CidErrorKind.invalid, () { s.validate(); }));
  s.externalId = "1084";
  s.validate();
}
