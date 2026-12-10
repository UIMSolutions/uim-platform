/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the destinations, fragments and certificates, of the
/// lookup (find, export, import), of the tenant registry and of the
/// housekeeping.
module uim.platform.destination.ports.usecases.destination;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Destinations (read: Read — never their secrets; write: Manage).
/// Unique names per tenant, level and service instance; the referenced
/// fragments and certificates must exist; quotas of the tenant's plan.
interface IManageDestinations : IManageResource!(Destination, DestinationId, DestinationInput) {
  /// Check the configuration and — for HTTP destinations on the internet —
  /// the reachability of the URL (with a token of the token service for
  /// OAuth2 flows); the result is stored with the destination (Manage).
  Destination checkConnection(TenantId t, DestinationId id, const Caller caller);
}

/// Fragments (read: Read; write: Manage); used fragments are not deleted.
interface IManageFragments : IManageResource!(DestinationFragment, FragmentId, FragmentInput) {
}

/// Certificates (read: Read — never their content; write: Manage). PEM and
/// DER certificates are read on upload; used certificates are not deleted.
interface IManageCertificates : IManageResource!(Certificate, CertificateId, CertificateInput) {
}

/// What consuming applications call (Lookup).
interface IFindDestinations {
  /// The destination as SAP BTP returns it: the merged configuration with
  /// credentials, auth tokens and certificates (Lookup).
  LookupResult find(LookupRequest r);
  /// The destinations in the SAP BTP export format, without secrets (Lookup).
  Json exportDestinations(TenantId t, const Caller caller);
  /// Import destinations of the SAP BTP format (Manage): new names are
  /// created, existing ones updated with overwrite, else skipped.
  ImportResult importDestinations(TenantId t, Json content, bool overwrite, const Caller caller);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Count expired and expiring certificates, re-check due destinations
  /// and purge the audit log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
