/// A screen set: the hosted markup (HTML and CSS) of one flow of the sites
/// — registration, login, profile update, password reset, account linking,
/// progressive profiling or consent. One screen set per flow is published;
/// publishing another archives it. Scripts are not allowed (the sites load
/// the markup under a strict content security policy).
module uim.platform.customer_identity.domain.entities.screen_set;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct ScreenSet {
  mixin TenantEntity!ScreenSetId;

  string name;
  string description;
  ScreenSetFlow flow = ScreenSetFlow.login;
  string html;
  string css;
  string[] locales; /// languages of the texts ("en", "de")
  string version_ = "1.0.0";
  ScreenSetStatus status = ScreenSetStatus.draft;
  long publishedAt;
  string publishedBy;
  long revision; /// counts the changes of the markup

  bool isPublished() const {
    return status == ScreenSetStatus.published;
  }

  void validate() const {
    requireId(id.value, "screenSetId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(html, 200_000, "html");
    requireMaxLength(css, 100_000, "css");
    requireSemVer(version_);
    requireLabels(locales, "locales");
    foreach (l; locales)
      requireLocale(l, "locales");
    auto markup = html.toLower;
    if (markup.canFind("<script") || markup.canFind("javascript:") || markup.canFind(" onload=")
      || markup.canFind(" onclick=") || markup.canFind(" onerror="))
      throw CidException.invalid("error.screenSetScript");
  }
}

///
unittest {
  ScreenSet s;
  s.id = ScreenSetId("login-default");
  s.name = "Default login";
  s.html = `<form class="cid-login"><input name="email"/></form>`;
  s.locales = ["en", "de"];
  s.validate();
  s.html ~= `<SCRIPT>alert(1)</SCRIPT>`;
  assert(failsWith(CidErrorKind.invalid, () { s.validate(); }));
  s.html = `<img src=x onerror="alert(1)">`;
  assert(failsWith(CidErrorKind.invalid, () { s.validate(); }));
}
