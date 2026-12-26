sap.ui.define([], function () {
  "use strict";

  /** Resource types as the backend names them (search hits, notifications) → where the app shows them. */
  return {
    environment: { set: "Environments", table: "environmentTable", rest: "environments", tab: "environments", icon: "sap-icon://cloud" },
    namespace: { set: "Namespaces", table: "namespaceTable", rest: "namespaces", tab: "namespaces", icon: "sap-icon://folder-blank" },
    "function": { set: "Functions", table: "functionTable", rest: "functions", tab: "functions", icon: "sap-icon://syntax" },
    apirule: { set: "ApiRules", table: "apiRuleTable", rest: "api-rules", tab: "apiRules", icon: "sap-icon://chain-link" },
    serviceinstance: { set: "ServiceInstances", table: "serviceInstanceTable", rest: "service-instances", tab: "serviceInstances", icon: "sap-icon://database" },
    servicebinding: { set: "ServiceBindings", table: "serviceBindingTable", rest: "service-bindings", tab: "serviceBindings", icon: "sap-icon://key" },
    subscription: { set: "EventSubscriptions", table: "subscriptionTable", rest: "event-subscriptions", tab: "subscriptions", icon: "sap-icon://message-popup" },
    module: { set: "Modules", table: "moduleTable", rest: "modules", tab: "modules", icon: "sap-icon://puzzle" },
    application: { set: "Applications", table: "applicationTable", rest: "applications", tab: "applications", icon: "sap-icon://connected" },
    user: { admin: "users", icon: "sap-icon://person-placeholder" },
    role: { admin: "roles", icon: "sap-icon://role" },
    tenant: { admin: "tenants", icon: "sap-icon://building" },
    file: { console: "files", icon: "sap-icon://document" }
  };
});
