/// An identity provider of the tenant: a social network (Google, Facebook,
/// Apple, LinkedIn, Microsoft, X/Twitter) or an enterprise federation
/// (SAML 2.0, OpenID Connect). Customers log in with it and link it to
/// their account. The client secret is sealed at rest and never returned;
/// the attribute mapping copies provider claims onto new customers
/// ("given_name=firstName", "custom.tier=data.tier").
module uim.platform.customer_identity.domain.entities.identity_provider;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct IdentityProvider {
  mixin TenantEntity!IdentityProviderId;

  string name;
  string description;
  IdentityProviderType providerType = IdentityProviderType.oidc;
  string clientId;
  string clientSecret; /// sealed ("enc:v1:…"); write-only
  string secretHint; /// last 4 characters of the secret
  string issuerUrl; /// OIDC issuer
  string metadataUrl; /// SAML metadata
  string redirectUri;
  string[] scopes; /// requested scopes / claims ("openid", "email")
  string[] attributeMapping; /// "claim=attribute" lines
  ProviderStatus status = ProviderStatus.inactive;
  bool allowRegistration = true; /// unknown users become customers on their first login
  bool linkByEmail = true; /// a first login links to the customer with the same verified e-mail
  string buttonText;
  long logins;
  long lastLoginAt;

  bool isActive() const {
    return status == ProviderStatus.active;
  }

  /// Federation (SAML, OIDC) or a social network.
  bool isFederation() const {
    return providerType == IdentityProviderType.saml || providerType == IdentityProviderType.oidc;
  }

  void validate() const {
    requireId(id.value, "providerId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(clientId, 256, "clientId");
    requireUrl(issuerUrl, "issuerUrl");
    requireUrl(metadataUrl, "metadataUrl");
    requireUrl(redirectUri, "redirectUri");
    requireMaxLength(buttonText, 100, "buttonText");
    requireLabels(scopes, "scopes");
    if (providerType == IdentityProviderType.saml) {
      if (metadataUrl.strip.length == 0)
        throw CidException.invalid("error.required", "@field.metadataUrl");
    } else if (clientId.strip.length == 0)
      throw CidException.invalid("error.required", "@field.clientId");
    if (providerType == IdentityProviderType.oidc && issuerUrl.strip.length == 0)
      throw CidException.invalid("error.required", "@field.issuerUrl");
    if (attributeMapping.length > 50)
      throw CidException.invalid("error.tooManyValues", "@field.attributeMapping", "50");
    foreach (line; attributeMapping)
      parseMapping(line);
  }
}

/// Customer attributes a mapping may write ("data.<key>": profileData).
enum string[] mappableAttributes = ["email", "firstName", "lastName", "phone", "locale", "country", "birthDate",
    "gender"];

/// "claim=attribute" → [claim, attribute]; throws invalid.
string[2] parseMapping(string line) {
  auto eq = line.indexOf('=');
  if (eq <= 0)
    throw CidException.invalid("error.invalidMapping", line);
  auto claim = line[0 .. eq].strip, target = line[eq + 1 .. $].strip;
  auto dataKey = target.startsWith("data.") ? target[5 .. $] : "";
  if (claim.length == 0 || (!mappableAttributes.canFind(target) && (dataKey.length == 0 || !isValidId(dataKey))))
    throw CidException.invalid("error.invalidMapping", line);
  return [claim, target];
}

///
unittest {
  IdentityProvider p;
  p.id = IdentityProviderId("corp");
  p.name = "Corporate SSO";
  p.providerType = IdentityProviderType.saml;
  assert(failsWith(CidErrorKind.invalid, () { p.validate(); }), "SAML needs the metadata");
  p.metadataUrl = "https://idp.example.com/metadata";
  p.attributeMapping = ["givenName=firstName", "department=data.department"];
  p.validate();
  assert(p.isFederation && !p.isActive);
  p.attributeMapping = ["x=password"];
  assert(failsWith(CidErrorKind.invalid, () { p.validate(); }));
  p.providerType = IdentityProviderType.google;
  p.attributeMapping = null;
  assert(failsWith(CidErrorKind.invalid, () { p.validate(); }), "social needs a client id");
  p.clientId = "123.apps.googleusercontent.com";
  p.validate();
  assert(parseMapping(" sub = data.sub ") == ["sub", "data.sub"]);
}
