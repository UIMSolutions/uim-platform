/// The configuration of the customer identity (read: Read; write: Configure):
///
///   statements   consent statements; unique names, versions only go up
///                (a new version makes earlier grants outdated); a
///                statement with consents cannot be deleted
///   providers    identity providers; unique names, the client secret is
///                sealed and write-only, the plan limits their number; a
///                provider with linked identities cannot be deleted
///   screen sets  markup of the flows; publishing archives the screen set
///                published before for the same flow
///   policies     site policies; exactly one is active (the first one, or
///                the one activated); the active one cannot be deleted
///   applications service accounts with hashed secrets for sites and apps
module uim.platform.customer_identity.application.usecases.configuration;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class ManageStatementsUseCase : ResourceInteractor!(ConsentStatement, ConsentStatementId, ConsentStatementInput),
IManageStatements {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ICidRepository!(ConsentStatement, ConsentStatementId) store() {
    return repos.statements;
  }

  protected override string term() {
    return "statement";
  }

  protected override string eventPrefix() {
    return "statement";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["consentType"];
  }

  protected override ConsentStatementInput toInput(const ConsentStatement e) {
    return ConsentStatementInput(e.name, e.description, cast(string) e.consentType, cast(string) e.legalBasis,
      e.version_, e.documentUrl, e.text, e.required, e.active, e.validDays);
  }

  protected override void fromInput(TenantId t, ref ConsentStatement e, ConsentStatementInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.consentType = parseDomainEnumOr!ConsentType(i.consentType, ConsentType.termsOfService, "consentType");
    e.legalBasis = parseDomainEnumOr!LegalBasis(i.legalBasis, LegalBasis.consent, "legalBasis");
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
    e.documentUrl = i.documentUrl.strip;
    e.text = i.text.strip;
    e.required = i.required;
    e.active = i.active;
    e.validDays = i.validDays;
  }

  protected override void beforeSave(TenantId t, ref ConsentStatement e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.statements.findAll(t), e, "statement");
    if (creating || !changed.canFind("version_"))
      return;
    auto before = repos.statements.findById(t, e.id).version_;
    if (compareSemVer(e.version_, before) < 0)
      throw CidException.ruleViolation("rule.versionDowngrade", e.version_, before);
    emit("statement.versioned", t, caller.user, e.id.value, Json(["from": Json(before), "to": Json(e.version_)]));
  }

  protected override Json beforeRemove(TenantId t, const ConsentStatement e, const Caller caller) {
    auto n = repos.consents.countByReference(t, "statementId", e.id.value);
    if (n > 0)
      throw CidException.ruleViolation("rule.statementInUse", e.id.value, n.to!string);
    return Json.emptyObject;
  }

  override ConsentStatement get(TenantId t, ConsentStatementId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ConsentStatement[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageProvidersUseCase : ResourceInteractor!(IdentityProvider, IdentityProviderId, IdentityProviderInput),
IManageProviders {
  protected ISecretCipher cipher;

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override ICidRepository!(IdentityProvider, IdentityProviderId) store() {
    return repos.providers;
  }

  protected override string term() {
    return "provider";
  }

  protected override string eventPrefix() {
    return "provider";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["providerType"];
  }

  /// The secret is write-only: "" in the input keeps the stored one.
  protected override IdentityProviderInput toInput(const IdentityProvider e) {
    return IdentityProviderInput(e.name, e.description, cast(string) e.providerType, e.clientId, "", e.issuerUrl,
      e.metadataUrl, e.redirectUri, e.scopes.dup, e.attributeMapping.dup, cast(string) e.status, e.allowRegistration,
      e.linkByEmail, e.buttonText);
  }

  protected override void fromInput(TenantId t, ref IdentityProvider e, IdentityProviderInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.providerType = parseDomainEnumOr!IdentityProviderType(i.providerType, IdentityProviderType.oidc, "providerType");
    e.clientId = i.clientId.strip;
    if (i.clientSecret.length) {
      requireMaxLength(i.clientSecret, 1024, "clientSecret");
      e.clientSecret = cipher.seal(i.clientSecret);
      e.secretHint = i.clientSecret.length > 4 ? i.clientSecret[$ - 4 .. $] : "";
    }
    e.issuerUrl = i.issuerUrl.strip;
    e.metadataUrl = i.metadataUrl.strip;
    e.redirectUri = i.redirectUri.strip;
    e.scopes = cleanList(i.scopes);
    e.attributeMapping = cleanList(i.attributeMapping);
    e.status = parseDomainEnumOr!ProviderStatus(i.status, ProviderStatus.inactive, "status");
    e.allowRegistration = i.allowRegistration;
    e.linkByEmail = i.linkByEmail;
    e.buttonText = i.buttonText.strip;
  }

  protected override void beforeSave(TenantId t, ref IdentityProvider e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.providers.findAll(t), e, "provider");
    if (creating) {
      auto limit = tenantQuotaOf(t).identityProviders;
      if (TenantQuota.exceeded(limit, repos.providers.countAll(t)))
        throw CidException.ruleViolation("rule.quotaProviders", t.value, limit.to!string);
    }
    if (changed.canFind("clientSecret"))
      emit("secret.stored", t, caller.user, e.id.value);
  }

  protected override Json beforeRemove(TenantId t, const IdentityProvider e, const Caller caller) {
    auto n = repos.identities.countByReference(t, "providerId", e.id.value);
    if (n > 0)
      throw CidException.ruleViolation("rule.providerInUse", e.id.value, n.to!string);
    return Json.emptyObject;
  }

  override IdentityProvider get(TenantId t, IdentityProviderId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override IdentityProvider[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageScreenSetsUseCase : ResourceInteractor!(ScreenSet, ScreenSetId, ScreenSetInput), IManageScreenSets {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ICidRepository!(ScreenSet, ScreenSetId) store() {
    return repos.screenSets;
  }

  protected override string term() {
    return "screenSet";
  }

  protected override string eventPrefix() {
    return "screenset";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["flow"];
  }

  protected override ScreenSetInput toInput(const ScreenSet e) {
    return ScreenSetInput(e.name, e.description, cast(string) e.flow, e.html, e.css, e.locales.dup, e.version_);
  }

  protected override void fromInput(TenantId t, ref ScreenSet e, ScreenSetInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.flow = parseDomainEnumOr!ScreenSetFlow(i.flow, ScreenSetFlow.login, "flow");
    e.html = i.html;
    e.css = i.css;
    e.locales = cleanList(i.locales);
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
  }

  protected override void beforeSave(TenantId t, ref ScreenSet e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.screenSets.findAll(t), e, "screenSet");
    if (creating || changed.canFind("html") || changed.canFind("css"))
      e.revision++;
  }

  override ScreenSet get(TenantId t, ScreenSetId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ScreenSet[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  ScreenSet publish(TenantId t, ScreenSetId id, const Caller caller) {
    caller.require(configureScope);
    auto s = get(t, id, caller);
    auto at = now;
    batch(() {
      foreach (other; repos.screenSets.findAll(t))
        if (other.id != s.id && other.flow == s.flow && other.isPublished) {
          other.status = ScreenSetStatus.archived;
          stampUpdated(other, caller.user, at);
          repos.screenSets.save(other);
        }
      s.status = ScreenSetStatus.published;
      s.publishedAt = at;
      s.publishedBy = caller.user.value;
      stampUpdated(s, caller.user, at);
      repos.screenSets.save(s);
    });
    emit("screenset.published", t, caller.user, s.id.value, Json(["flow": Json(cast(string) s.flow)]));
    return s;
  }
}

class ManagePoliciesUseCase : ResourceInteractor!(SitePolicy, SitePolicyId, SitePolicyInput), IManagePolicies {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ICidRepository!(SitePolicy, SitePolicyId) store() {
    return repos.policies;
  }

  protected override string term() {
    return "policy";
  }

  protected override string eventPrefix() {
    return "policy";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override SitePolicyInput toInput(const SitePolicy e) {
    return SitePolicyInput(e.name, e.description, e.passwordMinLength, cast(string) e.passwordStrength,
      e.emailVerificationRequired, e.verificationHours, e.mfaRequired, cast(string) e.mfaMethod, e.sessionMinutes,
      e.maxLoginAttempts, e.lockoutMinutes, e.captchaEnabled, e.socialLoginEnabled, e.registrationOpen, e.minimumAge,
      e.pendingDays, e.eventRetentionDays);
  }

  protected override void fromInput(TenantId t, ref SitePolicy e, SitePolicyInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.passwordMinLength = i.passwordMinLength;
    e.passwordStrength = parseDomainEnumOr!PasswordStrength(i.passwordStrength, PasswordStrength.medium,
      "passwordStrength");
    e.emailVerificationRequired = i.emailVerificationRequired;
    e.verificationHours = i.verificationHours;
    e.mfaRequired = i.mfaRequired;
    e.mfaMethod = parseDomainEnumOr!MfaMethod(i.mfaMethod, MfaMethod.none, "mfaMethod");
    e.sessionMinutes = i.sessionMinutes;
    e.maxLoginAttempts = i.maxLoginAttempts;
    e.lockoutMinutes = i.lockoutMinutes;
    e.captchaEnabled = i.captchaEnabled;
    e.socialLoginEnabled = i.socialLoginEnabled;
    e.registrationOpen = i.registrationOpen;
    e.minimumAge = i.minimumAge;
    e.pendingDays = i.pendingDays;
    e.eventRetentionDays = i.eventRetentionDays;
    if (creating)
      e.active = repos.policies.countAll(t) == 0;
  }

  protected override void beforeSave(TenantId t, ref SitePolicy e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.policies.findAll(t), e, "policy");
  }

  protected override Json beforeRemove(TenantId t, const SitePolicy e, const Caller caller) {
    if (e.active)
      throw CidException.ruleViolation("rule.activePolicy", e.id.value);
    return Json.emptyObject;
  }

  override SitePolicy get(TenantId t, SitePolicyId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override SitePolicy[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  SitePolicy activate(TenantId t, SitePolicyId id, const Caller caller) {
    caller.require(configureScope);
    auto p = get(t, id, caller);
    auto at = now;
    batch(() {
      foreach (other; repos.policies.findAll(t))
        if (other.id != p.id && other.active) {
          other.active = false;
          stampUpdated(other, caller.user, at);
          repos.policies.save(other);
        }
      p.active = true;
      stampUpdated(p, caller.user, at);
      repos.policies.save(p);
    });
    emit("policy.activated", t, caller.user, p.id.value);
    return p;
  }

  SitePolicy activePolicy(TenantId t) {
    return activePolicyOf(t);
  }

  bool ensureDefault(TenantId t) {
    if (repos.policies.countAll(t) > 0)
      return false;
    auto p = defaultSitePolicy();
    stampCreated!(SitePolicy, SitePolicyId)(p, t, UserId(systemActor), "default", nextTime);
    p.validate();
    repos.policies.save(p);
    return true;
  }
}

class ManageAccountsUseCase : ResourceInteractor!(ServiceAccount, ServiceAccountId, AccountInput), IManageAccounts {
  protected IPasswordHasher hasher;
  protected ITokenIssuer issuer;
  protected ISecretGenerator secrets;

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy,
    IPasswordHasher hasher, ITokenIssuer issuer, ISecretGenerator secrets) {
    super(repos, clock, audit, unitOfWork, policy);
    this.hasher = hasher;
    this.issuer = issuer;
    this.secrets = secrets;
  }

  protected override ICidRepository!(ServiceAccount, ServiceAccountId) store() {
    return repos.accounts;
  }

  protected override string term() {
    return "account";
  }

  protected override string eventPrefix() {
    return "account";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override AccountInput toInput(const ServiceAccount e) {
    return AccountInput(e.name, e.description, e.scopes.dup, cast(string) e.status, validityText(e.expiresAt, true));
  }

  protected override void fromInput(TenantId t, ref ServiceAccount e, AccountInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    auto scopes = normalizeScopes(i.scopes);
    foreach (s; scopes)
      if (!accountScopes.canFind(s))
        throw CidException.invalid("error.invalidValue", "@field.scopes", s, accountScopes.join(", "));
    e.scopes = scopes;
    e.status = parseDomainEnumOr!AccountStatus(i.status, AccountStatus.active, "status");
    e.expiresAt = validityTime(i.expiresAt, "expiresAt", true);
  }

  protected override void beforeSave(TenantId t, ref ServiceAccount e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.accounts.findAll(t), e, "account");
    if (creating) {
      auto limit = tenantQuotaOf(t).applications;
      if (TenantQuota.exceeded(limit, repos.accounts.countAll(t)))
        throw CidException.ruleViolation("rule.quotaApplications", t.value, limit.to!string);
    }
  }

  override ServiceAccount get(TenantId t, ServiceAccountId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ServiceAccount[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  string rotateSecret(TenantId t, ServiceAccountId id, const Caller caller) {
    caller.require(configureScope);
    auto a = get(t, id, caller);
    auto secret = secrets.generate();
    a.secretHash = hasher.hash(secret);
    a.secretHint = secret[$ - 4 .. $];
    a.secretCreatedAt = now;
    stampUpdated(a, caller.user, now);
    repos.accounts.save(a);
    emit("secret.generated", t, caller.user, a.id.value);
    return secret;
  }

  IssuedToken authenticate(TenantId t, string clientId, string clientSecret) {
    auto id = clientId.strip;
    if (id.length == 0 || clientSecret.length == 0)
      throw CidException.unauthorized("auth.missingCredentials");
    ServiceAccount a;
    if (isValidId(id))
      a = repos.accounts.findById(t, ServiceAccountId(id));
    if (a.isNull || a.secretHash.length == 0 || !hasher.verify(clientSecret, a.secretHash)) {
      emit("token.failed", t, UserId(id), id);
      throw CidException.unauthorized("auth.invalidCredentials");
    }
    if (!a.isUsableAt(now)) {
      emit("token.refused", t, UserId(id), id, Json(["status": Json(cast(string) a.status)]));
      throw CidException.unauthorized("auth.accountInactive", id);
    }
    a.lastUsedAt = now;
    repos.accounts.save(a);
    UserAccount principal;
    principal.id = UserAccountId(id);
    principal.tenantId = t;
    principal.displayName = a.name;
    emit("token.issued", t, UserId(id), id);
    return issuer.issue(t, principal, a.scopes);
  }
}

