/// Demo content of a tenant without customers, created through the driving
/// ports so every business rule applies: consent statements (terms and
/// privacy required, marketing and newsletter optional), identity
/// providers (Google, Facebook, a corporate SAML federation), screen sets,
/// a strict second site policy, customers registered on the site (verified
/// and pending), social and federated logins (one new customer, one linked
/// by e-mail), failed logins that lock a customer, a customer locked by
/// customer care, consent decisions, a new version of the terms (outdated
/// consents) and two applications.
module uim.platform.customer_identity.application.services.demo_data;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(CidPorts ports, TenantId t, UserId actor, long now = 0) {
  auto system = Caller.system(actor.value);
  if (ports.customers.list(t, system).length > 0)
    throw CidException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto architect = Caller.system("ines.architect");
  auto site = Caller.system("web-shop");
  auto care = Caller.system("sam.support");
  ports.policies.ensureDefault(t);

  // ── configuration ───────────────────────────────────────────────────────
  void statement(string id, ConsentStatementInput input) {
    ports.statements.create(createCommand(t, architect, id, input));
    r.statements++;
  }

  statement("terms", ConsentStatementInput("Terms of service", "General terms of the ACME online shop",
      "termsOfService", "contract", "1.0.0", "https://shop.example.com/terms", "I accept the terms of service.", true,
      true, 0));
  statement("privacy", ConsentStatementInput("Privacy statement", "How ACME processes personal data", "privacy",
      "legalObligation", "1.0.0", "https://shop.example.com/privacy", "I have read the privacy statement.", true, true,
      0));
  statement("marketing", ConsentStatementInput("Marketing", "Personalized offers by e-mail", "marketing", "consent",
      "1.0.0", "", "ACME may send me personalized offers.", false, true, 365));
  statement("newsletter", ConsentStatementInput("Newsletter", "The weekly newsletter", "newsletter", "consent",
      "1.0.0", "", "Send me the weekly newsletter.", false, true, 0));

  void provider(string id, IdentityProviderInput input) {
    ports.providers.create(createCommand(t, architect, id, input));
    r.providers++;
  }

  provider("google", IdentityProviderInput("Google", "Sign in with Google", "google",
      "123456789-demo.apps.googleusercontent.com", "demo-google-secret", "https://accounts.google.com", "",
      "https://shop.example.com/auth/callback", ["openid", "email", "profile"], [], "active", true, true,
      "Continue with Google"));
  provider("facebook", IdentityProviderInput("Facebook", "Facebook Login (not yet approved)", "facebook",
      "987654321", "demo-facebook-secret", "", "", "https://shop.example.com/auth/callback", ["email"], [], "inactive",
      true, true, "Continue with Facebook"));
  provider("acme-corp", IdentityProviderInput("ACME Corporate SSO", "Employees of ACME (SAML 2.0)", "saml", "",
      "", "", "https://sso.acme.example.com/saml/metadata", "https://shop.example.com/saml/acs", [],
      ["department=data.department", "givenName=firstName", "surname=lastName"], "active", true, true,
      "ACME employees"));

  void screenSet(string id, ScreenSetInput input, bool publish) {
    ports.screenSets.create(createCommand(t, architect, id, input));
    if (publish)
      ports.screenSets.publish(t, ScreenSetId(id), architect);
    r.screenSets++;
  }

  screenSet("login-default", ScreenSetInput("Default login", "E-mail and password plus the social buttons", "login",
      `<form class="cid-login"><input name="email" type="email"/><input name="password" type="password"/>`
      ~ `<button type="submit">Sign in</button><div class="cid-social"></div></form>`,
      `.cid-login { display: grid; gap: .5rem; max-width: 22rem; }`, ["en", "de"], "1.0.0"), true);
  screenSet("registration-default", ScreenSetInput("Default registration", "Registration with the consents",
      "registration", `<form class="cid-register"><input name="email"/><input name="password" type="password"/>`
      ~ `<div class="cid-consents"></div><button type="submit">Create account</button></form>`, "", ["en", "de"],
      "1.0.0"), true);
  screenSet("profile-2027", ScreenSetInput("Profile update 2027", "New profile page (draft)", "profileUpdate",
      `<form class="cid-profile"><input name="firstName"/><input name="lastName"/></form>`, "", ["en"], "0.9.0"),
    false);

  SitePolicyInput strict;
  strict.name = "Strict";
  strict.description = "Strong passwords, MFA with an authenticator app and short sessions";
  strict.passwordMinLength = 14;
  strict.passwordStrength = "strong";
  strict.mfaRequired = true;
  strict.mfaMethod = "totp";
  strict.sessionMinutes = 120;
  strict.maxLoginAttempts = 3;
  strict.lockoutMinutes = 60;
  strict.captchaEnabled = true;
  ports.policies.create(createCommand(t, architect, "strict", strict));

  // ── customers ───────────────────────────────────────────────────────────
  ClientInfo browser = ClientInfo("203.0.113.10", "Mozilla/5.0 (X11; Linux x86_64) Firefox/133.0", "desktop");
  ClientInfo phone = ClientInfo("198.51.100.23", "ACME Shop/4.2 (iOS 18.1)", "iPhone");

  Customer register(string email, string first, string last, string country, string locale, string[] consents,
    bool verify, string birthDate = "") {
    RegistrationRequest q;
    q.tenantId = t;
    q.caller = site;
    q.email = email;
    q.password = "Sunshine-2026";
    q.firstName = first;
    q.lastName = last;
    q.country = country;
    q.locale = locale;
    q.birthDate = birthDate;
    q.consents = consents;
    q.client = browser;
    auto c = ports.flows.register(q).customer;
    r.customers++;
    r.consents += consents.length;
    if (verify)
      c = ports.customers.markVerified(t, c.id, care);
    return c;
  }

  SessionResult login(string email, string password, ClientInfo client) {
    CustomerLoginRequest q;
    q.tenantId = t;
    q.caller = site;
    q.email = email;
    q.password = password;
    q.client = client;
    auto s = ports.flows.login(q);
    r.sessions++;
    return s;
  }

  auto ada = register("ada.lovelace@example.com", "Ada", "Lovelace", "GB", "en", ["terms", "privacy", "marketing"],
    true, "1985-12-10");
  register("max.mustermann@example.de", "Max", "Mustermann", "DE", "de", ["terms", "privacy", "newsletter"], true,
    "1979-03-14");
  auto erika = register("erika.musterfrau@example.de", "Erika", "Musterfrau", "DE", "de", ["terms", "privacy"], true);
  register("grace.hopper@example.com", "Grace", "Hopper", "US", "en", ["terms", "privacy"], false);
  auto linus = register("linus@example.org", "Linus", "Berg", "SE", "en", ["terms", "privacy", "marketing",
      "newsletter"], true);

  login("ada.lovelace@example.com", "Sunshine-2026", browser);
  login("ada.lovelace@example.com", "Sunshine-2026", phone);
  login("max.mustermann@example.de", "Sunshine-2026", phone);
  // failed logins lock Erika temporarily (policy: 5 attempts)
  foreach (_; 0 .. 5)
    try
      login("erika.musterfrau@example.de", "wrong password", browser);
    catch (CustomerIdentityException) {
      r.sessions--;
    }
  // customer care locks Linus after a fraud report
  ports.customers.lock(t, linus.id, "Fraud report #4711 — chargeback", care);
  // Ada withdraws the marketing permission
  ports.consents.decide(ConsentDecision(t, care, ada.id.value, "marketing", false, ConsentSource.support,
      "Phone call with customer care"));

  // ── social and federated logins ─────────────────────────────────────────
  SocialLoginRequest social;
  social.tenantId = t;
  social.caller = site;
  social.providerId = "google";
  social.externalId = "108234567890123456789";
  social.claims = ["email": "noah.fischer@gmail.example", "email_verified": "true", "given_name": "Noah",
    "family_name": "Fischer", "locale": "de", "name": "Noah Fischer"];
  social.client = phone;
  auto noah = ports.flows.socialLogin(social);
  r.customers++;
  r.identities++;
  r.sessions++;
  foreach (s; noah.pendingConsents) {
    ports.consents.decide(ConsentDecision(t, site, noah.customer.id.value, s, true, ConsentSource.profile, "",
        phone));
    r.consents++;
  }
  social.externalId = "108999888777666555444";
  social.claims = ["email": "ada.lovelace@example.com", "email_verified": "true", "name": "Ada Lovelace"];
  ports.flows.socialLogin(social); // linked to Ada by her verified e-mail address
  r.identities++;
  r.sessions++;
  social.providerId = "acme-corp";
  social.externalId = "EMP-00042";
  social.claims = ["email": "tom.weber@acme.example.com", "givenName": "Tom", "surname": "Weber",
    "department": "Purchasing"];
  social.client = browser;
  ports.flows.socialLogin(social);
  r.customers++;
  r.identities++;
  r.sessions++;

  // ── a new version of the terms: the earlier grants are outdated ─────────
  ConsentStatementInput terms;
  terms.version_ = "2.0.0";
  ports.statements.update(updateCommand(t, architect, "terms", terms, "version_"));

  // ── applications ────────────────────────────────────────────────────────
  ports.accounts.create(createCommand(t, system, "web-shop", AccountInput("ACME web shop",
      "Registration, logins and consents of shop.example.com", ["Authenticate"], "active", "")));
  ports.accounts.rotateSecret(t, ServiceAccountId("web-shop"), system);
  ports.accounts.create(createCommand(t, system, "care-desk", AccountInput("Customer care desk",
      "Ticket system of the customer care", ["Support"], "active", isoDateText(plusDays(now, 10)))));
  ports.accounts.rotateSecret(t, ServiceAccountId("care-desk"), system);
  r.applications = 2;
  cast(void) erika;
  return r;
}
