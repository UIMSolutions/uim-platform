sap.ui.define([
  "uim/customeridentity/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults. */
  function compact(object) {
    var result = {};
    Object.keys(object).forEach(function (key) {
      var v = object[key];
      if (v !== "" && v !== null && v !== undefined && !(Array.isArray(v) && v.length === 0)) {
        result[key] = v;
      }
    });
    return result;
  }

  function without(object, names) {
    var result = Object.assign({}, object);
    names.forEach(function (n) { delete result[n]; });
    return result;
  }

  /** Secrets are write-only: an empty field keeps the stored value, so it is not sent. */
  var SECRETS = ["password", "adminPassword", "clientSecret"];

  /** Read-only members of the forms (shown, never sent). */
  var DISPLAY = ["edit", "number", "parameters"];

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values, empty secrets keep theirs. immutable: members fixed
   * after the create (not sent on PATCH).
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, DISPLAY);
        if (transform) {
          p = transform(p, !!f.edit);
        }
        SECRETS.forEach(function (name) {
          if (p[name] === "") {
            delete p[name];
          }
        });
        return f.edit ? without(p, ["id"].concat(immutable || [])) : compact(p);
      }
    };
  }

  /** An unbound OData action of a dialog. */
  function action(fragment, name, required, payload, extra) {
    return Object.assign({ fragment: fragment, required: required, action: function () { return name; },
      payload: payload }, extra || {});
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action (or of a create: createdResult) instead of the
   * generic toast.
   */
  /** Number inputs: "" → undefined (create: the default) or 0 (edit: cleared). */
  function numbers(p, names, edit) {
    names.forEach(function (name) {
      var n = models.number(p[name]);
      p[name] = n === undefined ? (edit ? 0 : undefined) : n;
    });
    return p;
  }

  return {
    // ── customers (Manage) ───────────────────────────────────────────────
    customer: resource("CustomerDialog", "Customers", ["email"], function (p) {
      p.segments = models.list(p.segments);
      p.emailVerified = !!p.emailVerified;
      return p;
    }),
    // ── customer care (Support) ─────────────────────────────────────────
    lock: action("LockDialog", "LockCustomer", ["id"], function (f) {
      return compact({ id: f.id, reason: f.reason.trim() });
    }, { doneText: "customerLocked" }),
    revoke: action("RevokeDialog", "RevokeCustomerSessions", ["id"], function (f) {
      return compact({ id: f.id, reason: f.reason.trim() });
    }, { result: "showRevoked" }),
    consentDecision: { fragment: "ConsentDecisionDialog", required: ["customerId", "statementId"],
      action: function (f) { return f.grant ? "GrantConsent" : "WithdrawConsent"; },
      payload: function (f) {
        return compact({ customerId: f.customerId, statementId: f.statementId, note: f.note.trim() });
      }, doneText: "consentRecorded" },
    link: { fragment: "LinkDialog", set: "Identities", required: ["customerId", "providerId", "externalId"],
      patch: function () { return ""; },
      payload: function (f) {
        return compact({ customerId: f.customerId, providerId: f.providerId, externalId: f.externalId.trim(),
          email: f.email.trim(), displayName: f.displayName.trim() });
      } },

    // ── configuration (Configure) ───────────────────────────────────────
    statement: resource("StatementDialog", "ConsentStatements", ["name", "consentType"], function (p, edit) {
      p.required = !!p.required;
      p.active = !!p.active;
      return numbers(p, ["validDays"], edit);
    }),
    provider: resource("ProviderDialog", "IdentityProviders", ["name", "providerType"], function (p) {
      p.scopes = models.list(p.scopes);
      p.attributeMapping = models.lines(p.attributeMapping);
      p.allowRegistration = !!p.allowRegistration;
      p.linkByEmail = !!p.linkByEmail;
      return p;
    }, ["providerType"]),
    screenSet: resource("ScreenSetDialog", "ScreenSets", ["name", "flow"], function (p) {
      p.locales = models.list(p.locales);
      return p;
    }),
    policy: resource("PolicyDialog", "SitePolicies", ["name"], function (p, edit) {
      ["emailVerificationRequired", "mfaRequired", "captchaEnabled", "socialLoginEnabled", "registrationOpen"]
        .forEach(function (name) { p[name] = !!p[name]; });
      return numbers(p, ["passwordMinLength", "verificationHours", "sessionMinutes", "maxLoginAttempts",
        "lockoutMinutes", "minimumAge", "pendingDays", "eventRetentionDays"], edit);
    }),

    // ── applications (Configure): the secret is shown once ──────────────
    account: Object.assign(resource("AccountDialog", "ServiceAccounts", ["name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }), { createdResult: "showSecret" }),

    // ── identity and access management (Admin) ──────────────────────────
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }),
    user: { fragment: "UserDialog", set: "Users", required: ["id"],
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var result = { displayName: f.displayName, email: f.email, language: f.language, roles: models.list(f.roles),
          locked: !!f.locked };
        if (f.password) {
          result.password = f.password;
        }
        return f.edit ? result : compact(Object.assign(result, { id: f.id, password: f.password }));
      } },
    // tenants (Admin of the provider tenant): limits empty → the plan's quota
    tenant: resource("TenantDialog", "Tenants", ["id", "name", "plan"], function (p, edit) {
      numbers(p, ["maxCustomers", "maxIdentityProviders", "maxApplications"], edit);
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
